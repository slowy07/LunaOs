
KERNEL_STREAM_FLAG_active equ 00000001b ; the stream is in use
KERNEL_STREAM_FLAG_meta equ 00000010b ; the metadata are up to date

 struc KERNEL_STREAM_STRUCTURE_ENTRY
.address resb 8
.data:
.start resb 2
.end resb 2
.free resb 2
.flags resb 1
.semaphore resb 1
.lock resb 8
.meta resb KERNEL_STREAM_META_SIZE_byte
.SIZE:
 endstruc

kernel_stream_semaphore db STATIC_FALSE

kernel_stream_address dq STATIC_EMPTY

kernel_stream_out_default dq STATIC_EMPTY

; input:
;\tCF flag - if an error occurred
;\tbl - the stream configuration flag
;\trdi - pointer to the task in the queue
kernel_stream_set:
 ; preserve the original registers
 push rbx
 push rsi
 push rdi
 push r12
 push r13

 ; remember the process structure
 mov r12, rdi

 ; forget any streams left from a previous task in this entry
 mov qword [r12 + KERNEL_TASK_STRUCTURE.in], STATIC_EMPTY
 mov qword [r12 + KERNEL_TASK_STRUCTURE.out], STATIC_EMPTY

 ; create the input pipe of the process
 call kernel_stream
 jc .error ; not enough memory

 ; remember the input stream of the process
 mov r13, rsi
 mov qword [r12 + KERNEL_TASK_STRUCTURE.in], r13

 ; use the same output stream as the parent?
 test bl, KERNEL_SERVICE_PROCESS_RUN_FLAG_out_default
 jnz .parent_out ; yes

 ; redirect the output of the child to the input of the parent?
 test bl, KERNEL_SERVICE_PROCESS_RUN_FLAG_out_to_in_parent
 jnz .parent_in ; yes

 ; prepare the output stream of the process
 call kernel_stream
 jc .drop_input ; not enough memory

 ; save the pointer to the output stream
 mov qword [r12 + KERNEL_TASK_STRUCTURE.out], rsi
 clc
 jmp .end

.parent_out:
 ; fetch the active process properties
 call kernel_task_active
 test rdi, rdi
 jz .drop_input
 mov rdx, KERNEL_TASK_STRUCTURE.out
 jmp .claim_parent

.parent_in:
 ; fetch the active process properties
 call kernel_task_active
 test rdi, rdi
 jz .drop_input
 mov rdx, KERNEL_TASK_STRUCTURE.in

.claim_parent:
 ; retain the parent stream atomically with the table scan
 macro_lock kernel_stream_semaphore, 0
 mov rax, qword [rdi + rdx]
 test rax, rax
 jz .claim_error
 test byte [rax + KERNEL_STREAM_STRUCTURE_ENTRY.flags], KERNEL_STREAM_FLAG_active
 jz .claim_error
 inc qword [rax + KERNEL_STREAM_STRUCTURE_ENTRY.lock]
 macro_unlock kernel_stream_semaphore, 0

 ; attach the claimed stream
 mov qword [r12 + KERNEL_TASK_STRUCTURE.out], rax
 clc
 jmp .end

.claim_error:
 ; unblock the access to the stream table
 macro_unlock kernel_stream_semaphore, 0

.drop_input:
 ; clear the dangling task reference before releasing the input stream
 mov qword [r12 + KERNEL_TASK_STRUCTURE.in], STATIC_EMPTY
 mov rdi, r13
 call kernel_stream_drop

.error:
 ; flag, error
 stc

.end:
 ; restore the original registers
 pop r13
 pop r12
 pop rdi
 pop rsi
 pop rbx

 ; return from the procedure
 ret

 macro_debug "kernel_stream_set"

; output:
;\tCF flag, if there is no space
;\trsi - identifier of the stream
kernel_stream:
 ; preserve the original registers
 push rcx
 push rdi
 push rsi

 ; beginning of the stream table
 mov rsi, qword [rel kernel_stream_address]

 ; block the access to the modifications of the stream table
 macro_lock kernel_stream_semaphore, 0

.reload:
 ; number of the streams in the table
 mov rcx, ( STATIC_PAGE_SIZE_byte / KERNEL_STREAM_STRUCTURE_ENTRY.SIZE) - 0x01

.search:
 ; the stream is free?
 test byte [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.flags], KERNEL_STREAM_FLAG_active
 jz .found ; yes, no processes are using it

 ; move the pointer to the next stream in the table
 add rsi, KERNEL_STREAM_STRUCTURE_ENTRY.SIZE

 ; end of the streams in the table?
 dec rcx
 jnz .search ; no

 ; save the address of the current part of the stream table
 and si, STATIC_PAGE_mask
 mov rcx, rsi

 ; fetch the address of the next part of the table
 mov rsi, qword [rsi + STATIC_STRUCTURE_BLOCK.link]

 ; the complete end of the stream table?
 cmp rsi, qword [rel kernel_stream_address]
 jne .search ; no

 ; prepare the extension of the table
 call kernel_memory_alloc_page
 jc .error ; no free space

 ; clear the area
 call kernel_page_drain

 ; attach the area to the stream table
 mov qword [rcx + STATIC_STRUCTURE_BLOCK.link], rdi

 ; set the pointer to the next part of the table to the beginning
 mov qword [rdi + STATIC_STRUCTURE_BLOCK.link], rsi

 ; continue in the new part of the table
 mov rsi, rdi
 jmp .reload

.error:
 ; flag, no free stream found
 stc

 ; end of the procedure
 jmp .unlock_error

.found:
 ; prepare the area for the stream
 mov ecx, KERNEL_STREAM_SIZE_byte >> STATIC_DIVIDE_BY_PAGE_shift
 call kernel_memory_alloc
 jc .error ; no free area

 ; clear the area of the stream
 call kernel_page_drain_few

 ; save the address of the stream area
 mov qword [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.address], rdi

 ; clear the pointers of the beginning and the end of the data in the stream
 mov dword [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.data], STATIC_EMPTY

 ; the stream holds no data
 mov word [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.free], KERNEL_STREAM_SIZE_byte

 ; unblock the access to the stream
 mov byte [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.semaphore], STATIC_FALSE

 ; number of the processes using the stream
 mov qword [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.lock], 1

 ; the stream is registered
 mov byte [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.flags], KERNEL_STREAM_FLAG_active

 ; return the "identifier" of the stream
 mov qword [rsp + STATIC_QWORD_SIZE_byte], rsi

 ; unblock the access to the modifications of the stream table
 macro_unlock kernel_stream_semaphore, 0
 clc
 jmp .restore

.unlock_error:
 ; unblock the access to the modifications of the stream table
 macro_unlock kernel_stream_semaphore, 0
 stc

.restore:
 ; restore the original registers
 pop rsi
 pop rdi
 pop rcx

 ; return from the procedure
 ret

 macro_debug "kernel_stream"

; input:
;\trdi - identifier of the stream
kernel_stream_retain:
 ; block the access to the stream table
 macro_lock kernel_stream_semaphore, 0

 ; number of the processes using the stream
 inc qword [rdi + KERNEL_STREAM_STRUCTURE_ENTRY.lock]

 ; unblock the access to the stream table
 macro_unlock kernel_stream_semaphore, 0

 ; return from the procedure
 ret

 macro_debug "kernel_stream_retain"

kernel_stream_drop:
 ; preserve the pointer to the stream
 push rdi

 ; block the access to the stream table
 macro_lock kernel_stream_semaphore, 0

 ; number of the processes using the stream
 dec qword [rdi + KERNEL_STREAM_STRUCTURE_ENTRY.lock]
 jnz .unlock

 ; release the area of the stream
 mov rdi, qword [rdi + KERNEL_STREAM_STRUCTURE_ENTRY.address]
 call kernel_memory_release_page

 ; restore the pointer to the stream entry
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte]

 ; release the entry in the stream table
 mov qword [rdi + KERNEL_STREAM_STRUCTURE_ENTRY.address], STATIC_EMPTY
 mov qword [rdi + KERNEL_STREAM_STRUCTURE_ENTRY.data], STATIC_EMPTY
 mov qword [rdi + KERNEL_STREAM_STRUCTURE_ENTRY.lock], STATIC_EMPTY
 mov byte [rdi + KERNEL_STREAM_STRUCTURE_ENTRY.flags], STATIC_EMPTY

.unlock:
 ; unblock the access to the stream table
 macro_unlock kernel_stream_semaphore, 0

 ; restore the pointer to the stream entry
 pop rdi

 ; return from the procedure
 ret

 macro_debug "kernel_stream_drop"

; input:
;	rbx - identifier of the stream
; output:
;	CF flag - if the stream is not active
kernel_stream_pin:
 ; block the access to the stream table
 macro_lock kernel_stream_semaphore, 0

 ; is the stream active?
 test rbx, rbx
 jz .error
 test byte [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.flags], KERNEL_STREAM_FLAG_active
 jz .error

 ; pin the stream entry
 inc qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.lock]

 ; unblock the access to the stream table
 macro_unlock kernel_stream_semaphore, 0
 clc

 ; return from the procedure
 ret

.error:
 ; unblock the access to the stream table
 macro_unlock kernel_stream_semaphore, 0
 stc

 ; return from the procedure
 ret

 macro_debug "kernel_stream_pin"

; input:
;	rbx - identifier of the stream
kernel_stream_unpin:
 ; preserve the original register
 push rdi

 ; block the access to the stream table
 macro_lock kernel_stream_semaphore, 0

 ; number of the references to the stream
 dec qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.lock]
 jnz .unlock

 ; release the area of the stream
 mov rdi, qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.address]
 call kernel_memory_release_page

 ; release the entry in the stream table
 mov qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.address], STATIC_EMPTY
 mov qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.data], STATIC_EMPTY
 mov qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.lock], STATIC_EMPTY
 mov byte [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.flags], STATIC_EMPTY

.unlock:
 ; unblock the access to the stream table
 macro_unlock kernel_stream_semaphore, 0

 ; restore the original register
 pop rdi

 ; return from the procedure
 ret

 macro_debug "kernel_stream_unpin"

; input:
;\trbx - identifier of the stream
;\trcx - size of the destination buffer
;\trdi - destination pointer of the data
; output:
;\trcx - number of the transferred data
kernel_stream_receive:
 ; preserve the original registers
 push rax
 push rdx
 push rsi
 push rdi
 push r8
 push rcx

 ; pin the stream entry while it is used
 call kernel_stream_pin
 jc .empty_fast

 ; block the access to the stream
 macro_lock rbx, KERNEL_STREAM_STRUCTURE_ENTRY.semaphore

 ; is there any data in the stream?
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free], KERNEL_STREAM_SIZE_byte
 je .empty ; no

 ; reset the accumulator
 xor al, al

 ; fetch the current pointer to the beginning of the data of the stream
 movzx edx, word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.start]

 ; set the destination pointer in the area of the stream
 mov rsi, qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.address]

 ; reset the number of the data transferred to the process
 xor r8, r8

.load:
 ; fetch a value from the stream
 mov al, byte [rsi + rdx]

 ; load it into the buffer of the process
 stosb

 ; move the pointer to the beginning of the data of the stream to the next position
 inc dx

 ; end of the area of the stream?
 cmp dx, KERNEL_STREAM_SIZE_byte
 jne .continue ; no

 ; reset the pointer to the beginning of the data area of the stream
 xor dx, dx

.continue:
 ; number of the data transferred into the buffer of the process
 inc r8

 ; was the required number transferred?
 dec rcx
 jz .close ; yes

 ; end of the data in the stream?
 cmp dx, word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.end]
 jne .load ; no

.close:
 ; save the current position of the beginning of the stream
 mov word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.start], dx

 ; return the number of the transferred data
 mov qword [rsp + STATIC_QWORD_SIZE_byte], r8

 ; current amount of the free space in the stream
 add word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free], r8w
 jmp .end

.empty:
 ; no data transferred
 mov qword [rsp + STATIC_QWORD_SIZE_byte], STATIC_EMPTY

.end:
 ; unblock the access to the pipe
 macro_unlock rbx, KERNEL_STREAM_STRUCTURE_ENTRY.semaphore

 ; release the pinned stream entry
 call kernel_stream_unpin
 jmp .restore

.empty_fast:
 ; no data transferred
 mov qword [rsp], STATIC_EMPTY

.restore:
 ; restore the original registers
 pop rcx
 pop r8
 pop rdi
 pop rsi
 pop rdx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_stream_receive"

; input:
;\trbx - identifier of the pipe
;\tcx - number of the data to transfer
;\trsi - source pointer of the data
kernel_stream_insert:
 ; preserve the original registers
 push rax
 push rdx
 push rsi
 push rdi
 push rcx

 ; pin the stream entry while it is used
 call kernel_stream_pin
 jc .error

 ; nothing to insert?
 test rcx, rcx
 jz .success_pinned

 ; block the access to the pipe
 macro_lock rbx, KERNEL_STREAM_STRUCTURE_ENTRY.semaphore

 ; is there enough free space in the stream?
 movzx eax, word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free]
 cmp rcx, rax
 ja .full_locked ; no, reject the whole write

 ; fetch the current pointer to the end of the data of the stream
 movzx edx, word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.end]

 ; set the destination pointer in the area of the stream
 mov rdi, qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.address]

.copy:
 ; fetch a value from the string
 lodsb

 ; save it in the stream
 mov byte [rdi + rdx], al

 ; move the pointer to the end of the data of the stream to the next position
 inc dx

 ; end of the area of the stream?
 cmp dx, KERNEL_STREAM_SIZE_byte
 jne .continue ; no

 ; set the pointer to the end of the data area of the stream to the beginning
 xor dx, dx

.continue:
 ; end of the string of the data?
 dec rcx
 jnz .copy ; no, continue

 ; save the current pointer to the end of the data of the stream
 mov word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.end], dx

 ; remaining amount of the free space in the stream
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte]
 sub word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free], ax

 ; clear the flag: meta
 and byte [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.flags], ~KERNEL_STREAM_FLAG_meta

 ; unblock the access to the pipe
 macro_unlock rbx, KERNEL_STREAM_STRUCTURE_ENTRY.semaphore

 ; release the pinned stream entry
 call kernel_stream_unpin
 clc
 jmp .restore

.full_locked:
 ; unblock the access to the pipe
 macro_unlock rbx, KERNEL_STREAM_STRUCTURE_ENTRY.semaphore

 ; release the pinned stream entry
 call kernel_stream_unpin
 stc
 jmp .restore

.success_pinned:
 ; release the pinned stream entry
 call kernel_stream_unpin
 clc
 jmp .restore

.error:
 ; flag, invalid stream
 stc

.restore:
 ; restore the original registers
 pop rcx
 pop rdi
 pop rsi
 pop rdx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_stream_insert"
