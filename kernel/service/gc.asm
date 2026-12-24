
kernel_gc:
 ; local slot for the process being released
 sub rsp, STATIC_QWORD_SIZE_byte

.loop:
 ; search for a finished process
 call kernel_gc_search
 jc .wait

 mov qword [rsp], rsi

 ; close all windows created by the process
 mov rcx, qword [rsi + KERNEL_TASK_STRUCTURE.pid]
 call kernel_wm_object_drain

 ; release the process input stream
 mov rsi, qword [rsp]
 mov rdi, qword [rsi + KERNEL_TASK_STRUCTURE.in]
 test rdi, rdi
 jz .no_stream_in
 call kernel_stream_drop

.no_stream_in:
 ; release the process output stream
 mov rsi, qword [rsp]
 mov rdi, qword [rsi + KERNEL_TASK_STRUCTURE.out]
 test rdi, rdi
 jz .no_stream_out
 call kernel_stream_drop

.no_stream_out:
 ; set the base and size of the process context stack
 mov rsi, qword [rsp]
 mov r11, qword [rsi + KERNEL_TASK_STRUCTURE.cr3]
 movzx ecx, word [rsi + KERNEL_TASK_STRUCTURE.stack]
 shl rcx, STATIC_PAGE_SIZE_shift

 test qword [rsi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_service
 jnz .stack_service

 mov rax, SOFTWARE_BASE_address
 sub rax, rcx
 jmp .stack_ready

.stack_service:
 mov rax, KERNEL_STACK_address

.stack_ready:
 shr rcx, STATIC_PAGE_SIZE_shift
 call kernel_memory_release_task

 ; release the private page tables and maps
 mov rsi, qword [rsp]
 mov r11, qword [rsi + KERNEL_TASK_STRUCTURE.cr3]
 test qword [rsi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_service
 jnz .service_maps

 mov rax, SOFTWARE_BASE_address
 mov rcx, KERNEL_PAGE_SOFTWARE_PML4_records
 call kernel_page_purge_safe
 jmp .pml4_release

.service_maps:
 mov rdi, r11
 call kernel_page_purge_service

.pml4_release:
 ; release the process PML4 table space
 mov rsi, qword [rsp]
 mov rdi, qword [rsi + KERNEL_TASK_STRUCTURE.cr3]
 call kernel_memory_release_page

 ; page recovered from the paging tables
 lock dec qword [rel kernel_page_paged_count]

 ; close all child processes and threads
.child:
 mov rsi, qword [rsp]
 call kernel_task_child
 jc .child_done

 ; force the child process to close
 lock btr qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_active_bit
 lock bts qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_closed_bit
 jmp .child

.child_done:
 ; release the entry in the task queue
 mov rsi, qword [rsp]
 macro_lock kernel_task_semaphore, 0

 ; clear the slot contents and release the flags last
 mov rdi, rsi
 xor eax, eax
 mov ecx, KERNEL_TASK_STRUCTURE.flags / STATIC_QWORD_SIZE_byte
 rep stosq
 mfence
 mov qword [rsi + KERNEL_TASK_STRUCTURE.flags], STATIC_EMPTY

 ; number of tasks and free records in the queue
 dec qword [rel kernel_task_count]
 inc qword [rel kernel_task_free]

 macro_unlock kernel_task_semaphore, 0
 jmp .loop

.wait:
 ; let the other tasks run, then look again
 call kernel_sleep
 jmp .loop

 macro_debug "kernel_gc"

; output:
;	rsi - pointer to the claimed closed record
;	CF flag - if there is no finished process
kernel_gc_search:
 ; preserve the original registers
 push rax
 push rcx
 push rdi
 push r8

 ; keep the queue stable while looking for work
 macro_lock kernel_task_semaphore, 0

 mov rsi, qword [rel kernel_task_address]
 mov r8, qword [rel kernel_task_size_page]

.block:
 mov rcx, KERNEL_TASK_QUEUE_capacity

.next:
 ; check the closed process flag
 mov rax, qword [rsi + KERNEL_TASK_STRUCTURE.flags]
 test rax, KERNEL_TASK_FLAG_secured
 jz .advance
 test rax, KERNEL_TASK_FLAG_closed
 jz .advance
 test rax, KERNEL_TASK_FLAG_active
 jnz .advance

 ; claim the record for the garbage collector
 lock bts qword [rsi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_processing_bit
 jc .advance

 ; revalidate the claimed record
 mov rax, qword [rsi + KERNEL_TASK_STRUCTURE.flags]
 test rax, KERNEL_TASK_FLAG_secured
 jz .release
 test rax, KERNEL_TASK_FLAG_closed
 jz .release
 test rax, KERNEL_TASK_FLAG_active
 jz .found

.release:
 lock btr qword [rsi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_processing_bit

.advance:
 ; move the pointer to the next record
 add rsi, KERNEL_TASK_STRUCTURE.SIZE

 ; keep searching?
 dec rcx
 jnz .next

 ; fetch the address of the next task queue block
 and si, STATIC_PAGE_mask
 mov rsi, qword [rsi + STATIC_STRUCTURE_BLOCK.link]

 dec r8
 jnz .block

 ; no finished task in the queue
 macro_unlock kernel_task_semaphore, 0
 stc
 jmp .end

.found:
 macro_unlock kernel_task_semaphore, 0
 clc

.end:
 ; restore the original registers
 pop r8
 pop rdi
 pop rcx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_gc_search"

kernel_gc_end:
