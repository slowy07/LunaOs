
; input:
;	ax - number of the procedure to execute
;	rsi - pointer to the object properties
kernel_wm_irq:
 ; is the manager ready to process the reports?
 cmp byte [rel kernel_wm_semaphore], STATIC_FALSE
 je kernel_wm_irq ; no, wait

 ; preserve the original registers
 push rbp
 push rax

 ; services do not start with reserved pages
 xor ebp, ebp

 ; disable the Direction Flag
 cld

 ; validate the caller-supplied window structure before any handler uses it
 push rax
 push rcx
 push rdi
 push r8
 mov rdi, rsi
 mov rcx, KERNEL_WM_OBJECT_SOURCE_SIZE
 xor r8d, r8d
 cmp al, KERNEL_WM_WINDOW_create
 sete r8b
 call kernel_page_user_validate
 pop r8
 pop rdi
 pop rcx
 pop rax
 jc .error

 ; destroy the object?
 cmp al, KERNEL_WM_WINDOW_close
 je .window_close ; yes

 ; register a new object?
 cmp al, KERNEL_WM_WINDOW_create
 je .window_create ; yes

 ; update the object properties?
 cmp al, KERNEL_WM_WINDOW_update
 je .window_update ; yes

 ; toggle the visibility of the object?
 cmp al, KERNEL_WM_WINDOW_minimize
 je .window_minimize ; yes

.error:
 ; flag, error
 stc

.end:
 ; fetch the current processor flags
 pushf
 pop rax

 ; return the flags to the process (remove those not taking part in the communication)
 and ax, KERNEL_TASK_EFLAGS_cf | KERNEL_TASK_EFLAGS_zf
 or word [rsp + KERNEL_TASK_STRUCTURE_IRETQ.eflags + STATIC_QWORD_SIZE_byte * 0x02], ax

 ; restore the original registers
 pop rax
 pop rbp

 ; end of the software interrupt handling
 iretq

 macro_debug "kernel_wm_irq"

; input:
;	rsi - pointer to the window structure
.window_close:
 ; preserve the original registers
 push rax
 push rbx
 push rsi

 ; block object list access
 macro_lock kernel_wm_object_semaphore, 0

 ; look for the object with the given identifier
 mov rbx, qword [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.id]
 call kernel_wm_object_by_id
 jc .window_close_error

 ; fetch the process PID
 call kernel_task_active_pid

 ; does the object belong to the process?
 cmp rax, qword [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.pid]
 jne .window_close_error ; no

 ; keep the object unreachable to other lookups while it is deleted
 and word [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.flags], ~KERNEL_WM_OBJECT_FLAG_visible
 or word [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.flags], KERNEL_WM_OBJECT_FLAG_deleting

 macro_unlock kernel_wm_object_semaphore, 0
 call kernel_wm_object_delete_claimed
 jmp .window_close_end

.window_close_error:
 macro_unlock kernel_wm_object_semaphore, 0
 stc

.window_close_end:
 ; restore the original registers
 pop rsi
 pop rbx
 pop rax

 ; end of the option handling
 jmp kernel_wm_irq.end

 macro_debug "kernel_wm_irq.window_close"

; input:
;	rsi - pointer to the window structure
.window_minimize:
 ; preserve the original registers
 push rax
 push rbx
 push rsi

 ; block object list access
 macro_lock kernel_wm_object_semaphore, 0

 ; look for the object with the given identifier
 mov rbx, qword [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.id]
 call kernel_wm_object_by_id
 jc .window_minimize_error

 ; fetch the process PID
 call kernel_task_active_pid

 ; does the object belong to the process?
 cmp rax, qword [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.pid]
 jne .window_minimize_error ; no

 ; change the visibility of the object
 xor word [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.flags], KERNEL_WM_OBJECT_FLAG_visible

 ; notify the window manager
 or word [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.flags], KERNEL_WM_OBJECT_FLAG_undraw
 macro_unlock kernel_wm_object_semaphore, 0
 clc
 jmp .window_minimize_end

.window_minimize_error:
 macro_unlock kernel_wm_object_semaphore, 0
 stc

.window_minimize_end:
 ; restore the original registers
 pop rsi
 pop rbx
 pop rax

 ; end of the option handling
 jmp kernel_wm_irq.end

 macro_debug "kernel_wm_irq.window_minimize"


; input:
;	rsi - pointer to the object structure
; output:
;	CF flag - if there is not enough memory
;	rcx - object identifier
.window_create:
 ; preserve the original registers
 push r8
 push rax
 push rbx
 push rdx
 push rdi
 push rcx
 push rsi

 ; local state
 ; [rsp + 0x00] - kernel backing address
 ; [rsp + 0x08] - process mapping address
 ; [rsp + 0x10] - object table record
 ; [rsp + 0x18] - size in pages
 ; [rsp + 0x20] - non-zero for a service caller
 sub rsp, STATIC_QWORD_SIZE_byte * 0x05
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x00], STATIC_EMPTY
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x01], STATIC_EMPTY
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], STATIC_EMPTY
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x03], STATIC_EMPTY
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x04], STATIC_EMPTY

 ; prepare space for the object data
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x05]
 mov ecx, dword [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.size]
 call library_page_from_size
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x03], rcx
 call kernel_memory_alloc
 jc .window_create_fail

 ; clear the object space before it is exposed to the process
 call kernel_page_drain_few

 ; preserve the pointer to the kernel space
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x00], rdi

 ; is the caller a service?
 call kernel_task_active
 test qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_service
 jz .window_create_user
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x04], STATIC_TRUE
 jmp .window_create_allocated

.window_create_user:
 ; prepare space for the object data in the process
 mov rcx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x03]
 call kernel_memory_alloc_task_secure
 jc .window_create_fail
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x01], rdi

 ; map the kernel space into the process
 mov rcx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x03]
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x00]
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x01]
 mov bx, KERNEL_PAGE_FLAG_user | KERNEL_PAGE_FLAG_write | KERNEL_PAGE_FLAG_available
 call kernel_page_map_virtual
 jc .window_create_fail

.window_create_allocated:
 ; restore the pointer to the object properties
 mov rdx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x05]

 ; return the address of the object space in the kernel to the source
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte * 0x00]
 mov qword [rdx + KERNEL_WM_STRUCTURE_OBJECT.address], rax
 ; remember that the source address was exposed before insertion
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], STATIC_TRUE

 ; allocate an identifier for the window
 call kernel_wm_object_id_new
 mov qword [rdx + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.id], rcx

 ; place the window in the middle of the workbench space
 call .window_create_position

 ; register the object with its optional process mapping
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x05]
 mov r8, qword [rsp + STATIC_QWORD_SIZE_byte * 0x01]
 call kernel_wm_object_insert
 jc .window_create_fail
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], rsi

 ; mark the object as active if it is still registered
 call kernel_wm_object_active_set
 jc .window_create_active_fail

 ; is the process a service?
 cmp qword [rsp + STATIC_QWORD_SIZE_byte * 0x04], STATIC_EMPTY
 jne .window_create_success ; yes

 ; return the address of the window space in the process to the process
 mov rdx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x05]
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte * 0x01]
 mov qword [rdx + KERNEL_WM_STRUCTURE_OBJECT.address], rax

.window_create_success:
 ; return the object identifier
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x02]
 mov rcx, qword [rdi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.id]
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x06], rcx
 clc
 jmp .window_create_restore

.window_create_active_fail:
 ; do not leave the temporary kernel address in the source structure
 mov rdx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x05]
 mov qword [rdx + KERNEL_WM_STRUCTURE_OBJECT.address], STATIC_EMPTY
 ; the record is registered, release it through the normal delete path
 call kernel_wm_object_delete_claimed
 stc
 jmp .window_create_restore

.window_create_fail:
 ; do not leave the temporary kernel address in the source structure
 cmp qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], STATIC_EMPTY
 je .window_create_fail_cleanup
 mov rdx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x05]
 mov qword [rdx + KERNEL_WM_STRUCTURE_OBJECT.address], STATIC_EMPTY
.window_create_fail_cleanup:
 ; detach any partial process mapping and release the process reservation
 mov r8, qword [rsp + STATIC_QWORD_SIZE_byte * 0x01]
 test r8, r8
 jz .window_create_fail_backing
 mov rcx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x03]
 mov rdi, r8
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x00]
 call kernel_page_unmap_virtual
 mov rcx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x03]
 mov rdi, r8
 call kernel_memory_release_task_secured

.window_create_fail_backing:
 ; release the kernel backing space
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x00]
 test rdi, rdi
 jz .window_create_fail_done
 mov rcx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x03]
 call kernel_memory_release

.window_create_fail_done:
 stc

.window_create_restore:
 ; restore the original registers without changing the return flags
 lea rsp, [rsp + STATIC_QWORD_SIZE_byte * 0x05]
 pop rsi
 pop rcx
 pop rdi
 pop rdx
 pop rbx
 pop rax
 pop r8

 ; end of the option handling
 jmp kernel_wm_irq.end

 macro_debug "kernel_wm_irq.window_create"

.window_create_position:
 ; position the object by default in the middle of the workbench space

 ; X axis
 mov ax, word [rel kernel_video_width_pixel]
 mov bx, word [rdx + KERNEL_WM_STRUCTURE_OBJECT.field + KERNEL_WM_STRUCTURE_FIELD.width]
 shr ax, STATIC_DIVIDE_BY_2_shift
 shr bx, STATIC_DIVIDE_BY_2_shift
 sub ax, bx
 mov word [rdx + KERNEL_WM_STRUCTURE_OBJECT.field + KERNEL_WM_STRUCTURE_FIELD.x], ax

 ; Y axis
 mov ax, word [rel kernel_video_height_pixel]
 mov bx, word [rdx + KERNEL_WM_STRUCTURE_OBJECT.field + KERNEL_WM_STRUCTURE_FIELD.height]
 shr ax, STATIC_DIVIDE_BY_2_shift
 shr bx, STATIC_DIVIDE_BY_2_shift
 sub ax, bx
 mov word [rdx + KERNEL_WM_STRUCTURE_OBJECT.field + KERNEL_WM_STRUCTURE_FIELD.y], ax

 ; return from the subprocedure
 ret

; input:
;	rsi - pointer to the object structure
.window_update:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdi
 push rsi

 ; block object list access
 macro_lock kernel_wm_object_semaphore, 0

 ; look for the object with the given identifier
 mov rbx, qword [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.id]
 call kernel_wm_object_by_id
 jc .window_flags_error

 ; fetch the process PID
 call kernel_task_active_pid

 ; does the object belong to the process?
 cmp rax, qword [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.pid]
 jne .window_flags_error ; no

 ; update the window properties
 mov rbx, qword [rsp + STATIC_QWORD_SIZE_byte]

 ; has the object data content changed?
 test word [rbx + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.flags], KERNEL_WM_OBJECT_FLAG_flush
 jz .unchanged ; no

 ; preserve the information
 or word [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.flags], KERNEL_WM_OBJECT_FLAG_flush

.unchanged:
 ; number of characters representing the window name
 mov cl, byte [rbx + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.length]
 mov byte [rsi + KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.length], cl

 ; object name
 mov ecx, KERNEL_WM_OBJECT_NAME_length
 mov rdi, rsi
 add rdi, KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.name
 mov rsi, rbx
 add rsi, KERNEL_WM_STRUCTURE_OBJECT.SIZE + KERNEL_WM_STRUCTURE_OBJECT_EXTRA.name
 rep movsb

 ; preserve the time of the last modification of the list
 mov rax, qword [rel driver_rtc_microtime]
 mov qword [rel kernel_wm_object_list_modify_time], rax

 macro_unlock kernel_wm_object_semaphore, 0
 clc

 ; end of the procedure
 jmp .window_flags_end

.window_flags_error:
 macro_unlock kernel_wm_object_semaphore, 0
 stc

.window_flags_end:
 ; restore the original registers
 pop rsi
 pop rdi
 pop rcx
 pop rbx
 pop rax

 ; end of the option handling
 jmp kernel_wm_irq.end

 macro_debug "kernel_wm_irq.window_update"
