
KERNEL_TASK_EFLAGS_if equ 000000000000001000000000b
KERNEL_TASK_EFLAGS_zf equ 000000000000000001000000b
KERNEL_TASK_EFLAGS_cf equ 000000000000000000000001b
KERNEL_TASK_EFLAGS_df equ 000000000000000100000000b
KERNEL_TASK_EFLAGS_default equ KERNEL_TASK_EFLAGS_if

KERNEL_TASK_STACK_address equ SOFTWARE_STACK_pointer - (KERNEL_TASK_STACK_SIZE_page << STATIC_MULTIPLE_BY_PAGE_shift)
KERNEL_TASK_STACK_SIZE_page equ 1

KERNEL_TASK_QUEUE_capacity equ STATIC_STRUCTURE_BLOCK.link / KERNEL_TASK_STRUCTURE.SIZE

 struc KERNEL_TASK_STRUCTURE
.cr3 resq 1 ; address of the PML4 table of the process
.rsp resq 1 ; last known pointer to the top of the context stack of the process
.fpu resq 1 ; pointer to the FPU/XMM save area of the process
.cpu resq 1 ; identifier of the logical processor currently handling the process
.pid resq 1 ; identifier of the process
.parent resq 1 ; identifier of the parent process
.time resq 1 ; start time of the process relative to the kernel lifetime
.wake resq 1 ; wake up time of the sleeping process
.cpu_time resq 1 ; accumulated processor time of the process
.account resq 1 ; time stamp of the last processor time accounting
.memory resq 1 ; size of the taken logical area in pages (without the page tables)
.knot resq 1 ; pointer to the spool of the working directory of the process
.map resq 1 ; pointer to the area of the binary memory map of the process
.map_size resq 1 ; size of the area of the binary memory map of the process in bits
.in resq 1 ; stdin
.out resq 1 ; stdout
.stack resw 1 ; size of the context stack area in pages
.length resb 1 ; number of characters in the process name
.name resb 255 ; name of the process
.software_reserved resw 1 ; code and binary map pages kept out of user release
.pad resb 4 ; align the state flags to a full qword
.flags resq 1 ; state flags of the process
.SIZE:
 endstruc

 struc KERNEL_TASK_STRUCTURE_IRETQ
.rip resb 8
.cs resb 8
.eflags resb 8
.rsp resb 8
.ds resb 8
 endstruc

kernel_task_address dq STATIC_EMPTY
kernel_task_size_page dq KERNEL_TASK_STACK_SIZE_page
kernel_task_count dq STATIC_EMPTY
kernel_task_free dq KERNEL_TASK_QUEUE_capacity
kernel_task_active_list dq STATIC_EMPTY
kernel_task_idle_list dq STATIC_EMPTY

kernel_task_semaphore db STATIC_FALSE
kernel_task_pid dq STATIC_EMPTY

kernel_task:
 ; disable interrupts while the task context is switched
 cli
 cld

 ; save the original registers on the context stack of the process/kernel
 push rax
 push rdi

 ; fetch the identifier of the logical processor
 call kernel_apic_id_get

 ; save the remaining original registers on the context stack
 push rbx
 push rcx
 push rdx
 push rsi
 push rbp
 push r8
 push r9
 push r10
 push r11
 push r12
 push r13
 push r14
 push r15

 ; r8 - identifier of the logical processor
 mov r8, rax

 ; fetch the task assigned to the logical processor
 mov r9, qword [rel kernel_task_active_list]
 mov r10, qword [r9 + r8 * STATIC_QWORD_SIZE_byte]
 test r10, r10
 jnz .owner_normal

 ; the processor is idle, fetch the task that owns the idle stack
 mov r11d, STATIC_TRUE ; an interrupt during the idle wait
 mov rax, qword [rel kernel_task_idle_list]
 mov r10, qword [rax + r8 * STATIC_QWORD_SIZE_byte]
 jmp .owner_ready

.owner_normal:
 xor r11d, r11d

.owner_ready:
 ; a nested interrupt during the idle wait does not own the saved context
 test r11d, r11d
 jnz .no_owner_save

 test r10, r10
 jz .no_owner_save

 ; save the context stack pointer
 mov qword [r10 + KERNEL_TASK_STRUCTURE.rsp], rsp

 ; save the address of the PML4 table
 mov rax, cr3
 mov qword [r10 + KERNEL_TASK_STRUCTURE.cr3], rax

 ; save the floating point state of the task
 mov rax, qword [r10 + KERNEL_TASK_STRUCTURE.fpu]
 FXSAVE64 [rax]

 ; the task is not assigned to the processor while it is not running
 mov qword [r10 + KERNEL_TASK_STRUCTURE.cpu], STATIC_EMPTY

 ; account the elapsed processor time of the task
 mov rbp, qword [rel driver_rtc_microtime]
 mov rax, rbp
 sub rax, qword [r10 + KERNEL_TASK_STRUCTURE.account]
 jc .account_done

 add qword [r10 + KERNEL_TASK_STRUCTURE.cpu_time], rax

.account_done:
 mov qword [r10 + KERNEL_TASK_STRUCTURE.account], rbp
 jmp .scan_setup

.no_owner_save:
 mov rbp, qword [rel driver_rtc_microtime]

.scan_setup:
 ; number of slots to review in the circular task queue
 mov r14, qword [rel kernel_task_size_page]
 mov rax, KERNEL_TASK_QUEUE_capacity
 imul r14, rax

 test r10, r10
 jz .scan_from_head

 ; start the scan right after the task that was just interrupted
 mov rax, r10
 and ax, STATIC_PAGE_mask
 mov rdx, rax
 xor ecx, ecx

.find_owner_index:
 cmp rdx, r10
 je .owner_index_found
 add rdx, KERNEL_TASK_STRUCTURE.SIZE
 inc ecx
 jmp .find_owner_index

.owner_index_found:
 inc ecx
 cmp ecx, KERNEL_TASK_QUEUE_capacity
 jb .owner_next_in_block

 mov r12, qword [rax + STATIC_STRUCTURE_BLOCK.link]
 mov r13, KERNEL_TASK_QUEUE_capacity
 jmp .scan_loop

.owner_next_in_block:
 mov r12, rdx
 add r12, KERNEL_TASK_STRUCTURE.SIZE
 mov r13, KERNEL_TASK_QUEUE_capacity
 sub r13, rcx
 jmp .scan_loop

.scan_from_head:
 mov r12, qword [rel kernel_task_address]
 mov r13, KERNEL_TASK_QUEUE_capacity
 jmp .scan_loop

 ; AP initialisation enters here with the first task to select
.ap_entry:
 cli
 cld
 lock inc word [rel kernel_init_ap_count]
%ifdef LUNA_TEST
 jmp kernel_test_smp_worker
%endif
 call kernel_apic_id_get
 mov r8, rax
 mov r9, qword [rel kernel_task_active_list]
 xor r10d, r10d
 xor r11d, r11d
 mov rbp, qword [rel driver_rtc_microtime]
 mov r14, qword [rel kernel_task_size_page]
 mov rax, KERNEL_TASK_QUEUE_capacity
 imul r14, rax
 mov r12, qword [rel kernel_task_address]
 mov r13, KERNEL_TASK_QUEUE_capacity
 jmp .scan_loop

.scan_loop:
 test r14, r14
 jz .no_candidate

 ; is the entry occupied, active and not closed?
 mov rax, qword [r12 + KERNEL_TASK_STRUCTURE.flags]
 test rax, KERNEL_TASK_FLAG_secured
 jz .scan_next
 test rax, KERNEL_TASK_FLAG_closed
 jnz .scan_next
 test rax, KERNEL_TASK_FLAG_active
 jz .scan_next

 ; is the task sleeping?
 test rax, KERNEL_TASK_FLAG_sleep
 jz .candidate_runnable
 cmp qword [r12 + KERNEL_TASK_STRUCTURE.wake], rbp
 ja .scan_next

.candidate_runnable:
 ; the task owning the current stack cannot be claimed again
 cmp r12, r10
 je .candidate_owner

 ; try to claim the task for this logical processor
 lock bts qword [r12 + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_processing_bit
 jc .scan_next

 ; revalidate the claimed task
 mov rax, qword [r12 + KERNEL_TASK_STRUCTURE.flags]
 test rax, KERNEL_TASK_FLAG_secured
 jz .release_candidate
 test rax, KERNEL_TASK_FLAG_closed
 jnz .release_candidate
 test rax, KERNEL_TASK_FLAG_active
 jz .release_candidate
 test rax, KERNEL_TASK_FLAG_sleep
 jz .selected

 cmp qword [r12 + KERNEL_TASK_STRUCTURE.wake], rbp
 ja .release_candidate
 lock btr qword [r12 + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_sleep_bit
 jmp .selected

.release_candidate:
 lock btr qword [r12 + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_processing_bit
 jmp .scan_next

.candidate_owner:
 ; keep the processing bit of the task that owns this stack
 mov rax, qword [r12 + KERNEL_TASK_STRUCTURE.flags]
 test rax, KERNEL_TASK_FLAG_secured
 jz .scan_next
 test rax, KERNEL_TASK_FLAG_closed
 jnz .scan_next
 test rax, KERNEL_TASK_FLAG_active
 jz .scan_next
 test rax, KERNEL_TASK_FLAG_sleep
 jz .selected

 cmp qword [r12 + KERNEL_TASK_STRUCTURE.wake], rbp
 ja .scan_next
 lock btr qword [r12 + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_sleep_bit

.selected:
 mov r15, r12
 jmp .select_common

.scan_next:
 add r12, KERNEL_TASK_STRUCTURE.SIZE
 dec r13
 jnz .scan_after_advance

 and r12w, STATIC_PAGE_mask
 mov r12, qword [r12 + STATIC_STRUCTURE_BLOCK.link]
 mov r13, KERNEL_TASK_QUEUE_capacity

.scan_after_advance:
 dec r14
 jmp .scan_loop

.no_candidate:
 test r11d, r11d
 jnz .idle_return

.idle_enter:
 ; mark the processor as idle and remember the owner of the idle stack
 mov qword [r9 + r8 * STATIC_QWORD_SIZE_byte], STATIC_EMPTY
 mov rax, qword [rel kernel_task_idle_list]
 mov qword [rax + r8 * STATIC_QWORD_SIZE_byte], r10

.idle_wait:
 ; rearm the timer and acknowledge the interrupt before halting
 mov rdi, qword [rel kernel_apic_base_address]
 mov dword [rdi + KERNEL_APIC_TICR_register], DRIVER_RTC_Hz
 mov dword [rdi + KERNEL_APIC_EOI_register], STATIC_EMPTY

 sti
 hlt
 cli

 ; rescan the queue after the timer tick
 mov rbp, qword [rel driver_rtc_microtime]
 mov r9, qword [rel kernel_task_active_list]
 mov r14, qword [rel kernel_task_size_page]
 mov rax, KERNEL_TASK_QUEUE_capacity
 imul r14, rax

 test r10, r10
 jz .idle_from_head

 mov rax, r10
 and ax, STATIC_PAGE_mask
 mov rdx, rax
 xor ecx, ecx

.idle_owner_index:
 cmp rdx, r10
 je .idle_owner_index_found
 add rdx, KERNEL_TASK_STRUCTURE.SIZE
 inc ecx
 jmp .idle_owner_index

.idle_owner_index_found:
 inc ecx
 cmp ecx, KERNEL_TASK_QUEUE_capacity
 jb .idle_next_in_block

 mov r12, qword [rax + STATIC_STRUCTURE_BLOCK.link]
 mov r13, KERNEL_TASK_QUEUE_capacity
 jmp .scan_loop

.idle_next_in_block:
 mov r12, rdx
 add r12, KERNEL_TASK_STRUCTURE.SIZE
 mov r13, KERNEL_TASK_QUEUE_capacity
 sub r13, rcx
 jmp .scan_loop

.idle_from_head:
 mov r12, qword [rel kernel_task_address]
 mov r13, KERNEL_TASK_QUEUE_capacity
 jmp .scan_loop

.idle_return:
 ; acknowledge the interrupt and return to the idle wait loop
 mov rdi, qword [rel kernel_apic_base_address]
 mov dword [rdi + KERNEL_APIC_TICR_register], DRIVER_RTC_Hz
 mov dword [rdi + KERNEL_APIC_EOI_register], STATIC_EMPTY

 pop r15
 pop r14
 pop r13
 pop r12
 pop r11
 pop r10
 pop r9
 pop r8
 pop rbp
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rdi
 pop rax
 iretq

.select_common:
 ; serialize the final task commit with kill, GC, and task allocation
.select_lock:
 mov al, STATIC_TRUE
 xchg byte [rel kernel_task_semaphore], al
 test al, al
 jz .select_lock

 ; revalidate the selected task at the final switch point
 mov rax, qword [r15 + KERNEL_TASK_STRUCTURE.flags]
 test rax, KERNEL_TASK_FLAG_secured
 jz .select_abort
 test rax, KERNEL_TASK_FLAG_closed
 jnz .select_abort
 test rax, KERNEL_TASK_FLAG_active
 jz .select_abort
 jmp .select_valid

.select_abort:
 ; the current owner keeps its claim until its stack is left
 cmp r15, r10
 je .select_skip
 lock btr qword [r15 + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_processing_bit

.select_skip:
 mov byte [rel kernel_task_semaphore], STATIC_FALSE
 mov r12, r15
 jmp .scan_next

.select_valid:
 ; record the processor and accounting start of the next task
 mov qword [r15 + KERNEL_TASK_STRUCTURE.cpu], r8
 mov qword [r15 + KERNEL_TASK_STRUCTURE.account], rbp

 ; leaving the idle state?
 mov rax, qword [r9 + r8 * STATIC_QWORD_SIZE_byte]
 test rax, rax
 jnz .selected_not_idle

 mov rax, qword [rel kernel_task_idle_list]
 mov qword [rax + r8 * STATIC_QWORD_SIZE_byte], STATIC_EMPTY

.selected_not_idle:
 mov qword [r9 + r8 * STATIC_QWORD_SIZE_byte], r15

 ; switch to the context stack and address space of the next task
 mov rsp, qword [r15 + KERNEL_TASK_STRUCTURE.rsp]
 mov rax, qword [r15 + KERNEL_TASK_STRUCTURE.cr3]
 mov cr3, rax

 ; release the previous task after leaving its stack and address space
 test r10, r10
 jz .restore_incoming
 cmp r10, r15
 je .restore_incoming

 mov qword [r10 + KERNEL_TASK_STRUCTURE.cpu], STATIC_EMPTY
 lock btr qword [r10 + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_processing_bit

.restore_incoming:
 mov byte [rel kernel_task_semaphore], STATIC_FALSE

 ; restore the floating point state of the next task
 mov rbp, qword [r15 + KERNEL_TASK_STRUCTURE.fpu]
 FXRSTOR64 [rbp]

 ; invoke the timer interrupt after the elapse of (one time unit) etc.
 ; this must happen before the saved registers are restored
 mov rdi, qword [rel kernel_apic_base_address]
 mov dword [rdi + KERNEL_APIC_TICR_register], DRIVER_RTC_Hz

 ; inform the APIC that the current hardware interrupt has been handled
 mov dword [rdi + KERNEL_APIC_EOI_register], STATIC_EMPTY

 ; restore the original registers of the task
 pop r15
 pop r14
 pop r13
 pop r12
 pop r11
 pop r10
 pop r9
 pop r8
 pop rbp
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rdi
 pop rax

 ; return to the task using its saved flags
 iretq

 macro_debug "kernel_task"

; input:
;\trsi - pointer to the parent process
; output:
;\tCF flag - if there are no child processes/threads
;\trdi - pointer to the child process/thread
kernel_task_child:
 ; preserve the original registers
 push rax
 push rcx
 push rdi

 ; the wanted PID of the parent
 mov rax, qword [rsi + KERNEL_TASK_STRUCTURE.pid]

 ; block the access to the task queue
 macro_lock kernel_task_semaphore, 0

 ; search the queue from the beginning for the child process
 mov rdi, qword [rel kernel_task_address]
 mov rcx, qword [rel kernel_task_size_page]

.child_block:
 push rcx

 ; number of the entries in a block of the task queue data
 mov rcx, KERNEL_TASK_QUEUE_capacity

.child_search:
 ; the child process/thread found?
 cmp qword [rdi + KERNEL_TASK_STRUCTURE.parent], rax
 jne .child_next

 ; is the process active, running and not a service?
 test qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_active
 jz .child_next
 test qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_closed
 jnz .child_next
 test qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_service
 jnz .child_next

 ; return the pointer to the child process/thread
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], rdi
 jmp .child_found

.child_next:
 ; move the pointer to the next entry
 add rdi, KERNEL_TASK_STRUCTURE.SIZE

 ; any entries left in the block?
 dec rcx
 jnz .child_search

 ; fetch the address of the next queue block
 and di, STATIC_PAGE_mask
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]

 ; have we scanned every block?
 pop rcx
 dec rcx
 jnz .child_block

 ; flag, error
 macro_unlock kernel_task_semaphore, 0
 stc
 jmp .child_end

.child_found:
 add rsp, STATIC_QWORD_SIZE_byte
 macro_unlock kernel_task_semaphore, 0
 clc

.child_end:
 ; restore the original registers
 pop rdi
 pop rcx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_task_child"

; input:
;\trbx - pointer to the top of the context stack of the task
;\tcl - number of characters in the process name
;\trsi - pointer to the process name
;\tr11 - address of the PML4 table of the task
;\tRBP - number of reserved pages available for queue extension
; output:
;\tCF flag, if there is no free space in the queue
;\trcx - identifier of the new process
;\trdi - pointer to the task
kernel_task_add:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rsi
 push rdi
 push r11

 ; block the task queue, PID allocation and counters
 macro_lock kernel_task_semaphore, 0

 ; search the queue from the beginning for a free record
 mov rdi, qword [rel kernel_task_address]
 mov r8, qword [rel kernel_task_size_page]
 xor r9d, r9d

.queue_block:
 mov r10, rdi ; remember the base of this block
 mov rsi, KERNEL_TASK_QUEUE_capacity

.queue_slot:
 ; the entry is free?
 lock bts qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_secured_bit
 jnc .slot_found

 ; move the pointer to the next entry
 add rdi, KERNEL_TASK_STRUCTURE.SIZE

 ; any entries left in the block?
 dec rsi
 jnz .queue_slot

 ; fetch the address of the next block
 and di, STATIC_PAGE_mask
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]

 dec r8
 jnz .queue_block

 ; the queue is full, extend it by one block
 call kernel_memory_alloc_page
 jc .queue_error

 ; clear the new block
 call kernel_page_drain

 ; publish the new block before linking it from the old tail
 mov rax, qword [rel kernel_task_address]
 mov qword [rdi + STATIC_STRUCTURE_BLOCK.link], rax
 mov qword [r10 + STATIC_STRUCTURE_BLOCK.link], rdi

 ; the queue has grown by one block
 inc qword [rel kernel_task_size_page]
 add qword [rel kernel_task_free], KERNEL_TASK_QUEUE_capacity

 ; claim the first entry of the new block
 lock bts qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_secured_bit
 jc .queue_error

.slot_found:
 ; remember the slot pointer
 mov r9, rdi

 ; counters are protected by the task queue semaphore
 dec qword [rel kernel_task_free]
 inc qword [rel kernel_task_count]

 ; clear the previous contents of the slot, keeping the secured bit
 xor eax, eax
 mov rcx, KERNEL_TASK_STRUCTURE.flags / STATIC_QWORD_SIZE_byte
 mov rdi, r9
 rep stosq

 ; store the address of the PML4 table of the task
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte] ; saved r11
 mov qword [r9 + KERNEL_TASK_STRUCTURE.cr3], rax

 ; store the context stack pointer and its FPU save area
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte * 0x05] ; saved rbx
 mov qword [r9 + KERNEL_TASK_STRUCTURE.rsp], rax
 lea rax, [rax + STATIC_QWORD_SIZE_byte * 0x14]
 mov qword [r9 + KERNEL_TASK_STRUCTURE.fpu], rax

 ; clear the FPU area and set the default state through the new PML4
 mov rax, qword [r9 + KERNEL_TASK_STRUCTURE.fpu]
 mov r11, qword [rsp + STATIC_QWORD_SIZE_byte] ; saved r11
 push r8
 push r9
 push r10
 push r12
 push r13
 push r14
 push r15
 call kernel_page_convert
 mov rdi, qword [r8]
 and di, STATIC_PAGE_mask
 mov rdx, rdi
 xor eax, eax
 mov ecx, 0x0200 / STATIC_QWORD_SIZE_byte
 rep stosq
 mov word [rdx], 0x037F ; x87 control word
 mov dword [rdx + 0x18], 0x1F80 ; MXCSR
 pop r15
 pop r14
 pop r13
 pop r12
 pop r10
 pop r9
 pop r8

 ; mark the start and accounting time of the task
 mov rax, qword [rel driver_rtc_microtime]
 mov qword [r9 + KERNEL_TASK_STRUCTURE.time], rax
 mov qword [r9 + KERNEL_TASK_STRUCTURE.account], rax

 ; default stack size
 mov word [r9 + KERNEL_TASK_STRUCTURE.stack], KERNEL_STACK_SIZE_byte >> STATIC_DIVIDE_BY_PAGE_shift

 ; inherit the working directory and parent PID from the active task
 call kernel_task_active
 test rdi, rdi
 jz .no_parent

 mov rax, qword [rdi + KERNEL_TASK_STRUCTURE.knot]
 mov qword [r9 + KERNEL_TASK_STRUCTURE.knot], rax
 mov rax, qword [rdi + KERNEL_TASK_STRUCTURE.pid]
 mov qword [r9 + KERNEL_TASK_STRUCTURE.parent], rax

.no_parent:
 ; fetch a unique PID, checking every occupied slot including closed ones
.pid_next:
 mov rcx, qword [rel kernel_task_pid]
 inc qword [rel kernel_task_pid]
 call kernel_task_pid_used_locked
 jc .pid_next

 mov qword [r9 + KERNEL_TASK_STRUCTURE.pid], rcx

 ; store the process name
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x03] ; saved rsi
 movzx ecx, byte [rsp + STATIC_QWORD_SIZE_byte * 0x04] ; saved rcx low byte
 mov byte [r9 + KERNEL_TASK_STRUCTURE.length], cl
 lea rdi, [r9 + KERNEL_TASK_STRUCTURE.name]
 rep movsb

 ; prepare the outputs in the saved registers
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], r9 ; saved rdi -> task
 mov rcx, qword [r9 + KERNEL_TASK_STRUCTURE.pid]
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x04], rcx ; saved rcx -> PID

 macro_unlock kernel_task_semaphore, 0
 clc
 jmp .add_restore

.queue_error:
 macro_unlock kernel_task_semaphore, 0
 stc

.add_restore:
 ; restore the original registers
 pop r11
 pop rdi
 pop rsi
 pop rcx
 pop rbx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_task_add"

; input:
;\trcx - PID to check
;\tr9 - slot to ignore (the slot being allocated)
; output:
;\tCF flag - if the PID is already used by an occupied slot
; notes:
;\tthe task queue semaphore must be held
kernel_task_pid_used_locked:
 mov rdi, qword [rel kernel_task_address]
 mov r10, qword [rel kernel_task_size_page]

.used_block:
 mov rdx, KERNEL_TASK_QUEUE_capacity

.used_slot:
 cmp rdi, r9
 je .used_next

 cmp qword [rdi + KERNEL_TASK_STRUCTURE.flags], STATIC_EMPTY
 je .used_next
 cmp qword [rdi + KERNEL_TASK_STRUCTURE.pid], rcx
 je .used_found

.used_next:
 add rdi, KERNEL_TASK_STRUCTURE.SIZE
 dec rdx
 jnz .used_slot

 and di, STATIC_PAGE_mask
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]
 dec r10
 jnz .used_block

 clc
 ret

.used_found:
 stc
 ret

; input:
;\trcx - PID of the searched process
; output:
;\tCF flag - if the process does not exist
kernel_task_pid_check:
 ; preserve the original registers
 push rax
 push r8
 push r9

 ; block the access to the task queue
 macro_lock kernel_task_semaphore, 0

 ; search the queue from the beginning
 mov rdi, qword [rel kernel_task_address]
 mov r8, qword [rel kernel_task_size_page]

.check_block:
 mov r9, KERNEL_TASK_QUEUE_capacity

.check_slot:
 ; skip empty slots
 cmp qword [rdi + KERNEL_TASK_STRUCTURE.flags], STATIC_EMPTY
 je .check_next

 ; skip closed slots
 bt qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_closed_bit
 jc .check_next

 ; the wanted entry found?
 cmp qword [rdi + KERNEL_TASK_STRUCTURE.pid], rcx
 je .check_found

.check_next:
 ; move the pointer to the next entry
 add rdi, KERNEL_TASK_STRUCTURE.SIZE

 ; any entries left in the block?
 dec r9
 jnz .check_slot

 ; fetch the address of the next queue block
 and di, STATIC_PAGE_mask
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]

 dec r8
 jnz .check_block

 ; the process is not in the queue
 macro_unlock kernel_task_semaphore, 0
 stc
 jmp .check_end

.check_found:
 macro_unlock kernel_task_semaphore, 0
 clc

.check_end:
 ; restore the original registers
 pop r9
 pop r8
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_task_pid_check"

; input:
;\trcx - PID of the process to close
; output:
;\tCF flag - if the process was not found or cannot be closed
kernel_task_pid_kill:
 ; preserve the original registers
 push rax
 push rdi
 push r8
 push r9
 push r10

 ; block the task queue during lookup
 macro_lock kernel_task_semaphore, 0

 mov rdi, qword [rel kernel_task_address]
 mov r8, qword [rel kernel_task_size_page]

.kill_block:
 mov r9, KERNEL_TASK_QUEUE_capacity

.kill_slot:
 mov rax, qword [rdi + KERNEL_TASK_STRUCTURE.flags]
 test rax, KERNEL_TASK_FLAG_secured
 jz .kill_next
 test rax, KERNEL_TASK_FLAG_closed
 jnz .kill_next
 cmp qword [rdi + KERNEL_TASK_STRUCTURE.pid], rcx
 je .kill_match

.kill_next:
 add rdi, KERNEL_TASK_STRUCTURE.SIZE
 dec r9
 jnz .kill_slot

 and di, STATIC_PAGE_mask
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]
 dec r8
 jnz .kill_block

 macro_unlock kernel_task_semaphore, 0
 stc
 jmp .kill_restore

.kill_match:
 test rax, KERNEL_TASK_FLAG_active
 jz .kill_error
 test rax, KERNEL_TASK_FLAG_service
 jnz .kill_error

 ; close the task and stop future scheduling; its processing claim
 ; still protects the stack and address space until the owner leaves
 lock bts qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_closed_bit
 lock btr qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_active_bit

 macro_unlock kernel_task_semaphore, 0
 clc
 jmp .kill_restore

.kill_error:
 macro_unlock kernel_task_semaphore, 0
 stc

.kill_restore:
 pop r10
 pop r9
 pop r8
 pop rdi
 pop rax
 ret

 macro_debug "kernel_task_pid_kill"

; output:
;\trax - PID of the active process
kernel_task_active_pid:
 ; preserve the original registers
 push rdi

 ; fetch the pointer to the active process
 call kernel_task_active

 ; return the PID of the process
 mov rax, qword [rdi + KERNEL_TASK_STRUCTURE.pid]

 ; restore the original registers
 pop rdi

 ; return from the subprocedure
 ret

 macro_debug "kernel_task_active_pid"

; output:
;\tZF flag - if there is no process pointer for the logical processor
;\trdi - pointer to the task position of the logical processor
kernel_task_active:
 ; preserve the original registers and the interrupt state
 push rax
 pushfq
 cli

 ; fetch the identifier of the logical processor
 call kernel_apic_id_get

 ; set the pointer to the task position of the logical processor
 shl rax, STATIC_MULTIPLE_BY_8_shift
 mov rdi, qword [rel kernel_task_active_list]
 mov rdi, qword [rdi + rax]

 ; restore the interrupt state and the original registers
 popfq
 pop rax

 ; return the state of the procedure execution
 test rdi, rdi

 ; return from the procedure
 ret

 macro_debug "kernel_task_active"

kernel_task_kill:
 ; fetch the pointer to the thread in the task queue
 call kernel_task_active

 ; mark the thread as finished while serialized with the scheduler
 macro_lock kernel_task_semaphore, 0
 lock bts qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_closed_bit
 lock btr qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_active_bit
 macro_unlock kernel_task_semaphore, 0

 ; stop any further code execution of the thread and let the timer switch away
 ; the processing claim stays set until the scheduler leaves this stack
.stall:
 sti
 hlt
 jmp .stall

 macro_debug "kernel_task_kill"
