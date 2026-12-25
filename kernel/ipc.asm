
KERNEL_IPC_SIZE_page_default equ 1
KERNEL_IPC_ENTRY_limit equ (KERNEL_IPC_SIZE_page_default << STATIC_PAGE_SIZE_shift) / KERNEL_IPC_STRUCTURE.SIZE

KERNEL_IPC_TTL_default equ DRIVER_RTC_Hz / 10 ; ~100ms

KERNEL_IPC_FLAG_clear equ 0
KERNEL_IPC_FLAG_set equ 1

kernel_ipc_semaphore db STATIC_FALSE
kernel_ipc_base_address dq STATIC_EMPTY
kernel_ipc_entry_count dq STATIC_EMPTY
kernel_ipc_sequence dd STATIC_EMPTY

; input:
;\trbx - PID of the target process
;\tecx - size of the data area in Bytes, or if the value is empty, 48 Bytes of the template from the RSI pointer position
;\trsi - pointer to the data area
; output:
;\tCF flag - if the message was rejected
kernel_ipc_insert:
 ; preserve the original registers
 push rbp
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rdi
 push r8
 push r9
 push r10
 push r11

 ; payload copies do not spend the caller's reserved pages
 xor ebp, ebp

 ; fetch the PID of the calling process
 call kernel_task_active
 mov rdx, qword [rdi + KERNEL_TASK_STRUCTURE.pid]

 ; remember the message type from the caller template
 mov r10b, byte [rsi + KERNEL_IPC_STRUCTURE.type]

 ; no copied payload yet
 xor r8, r8
 xor r9, r9

 ; zero sized message is copied inline from the template
 test rcx, rcx
 jz .acquire

 ; the copied payload must fit in one page
 cmp rcx, STATIC_PAGE_SIZE_byte
 ja .error

 ; allocate the payload page before taking the message list lock
 call kernel_memory_alloc_page
 jc .error

 ; clear the page so bytes beyond the payload cannot leak stale kernel memory
 call kernel_page_drain

 ; copy the payload into the IPC owned page
 mov r8, rdi
 mov r9, rcx
 mov rdi, r8
 rep movsb

.acquire:
 ; get the access to the message list
 macro_lock kernel_ipc_semaphore, 0

 ; fetch the current system time
 mov rax, qword [rel driver_rtc_microtime]

 ; set the pointer to the beginning of the list
 mov rdi, qword [rel kernel_ipc_base_address]

 ; number of entries to scan
 mov rcx, KERNEL_IPC_ENTRY_limit

.scan:
 ; is the entry free?
 cmp byte [rdi + KERNEL_IPC_STRUCTURE_flag_occupied], KERNEL_IPC_FLAG_clear
 je .ready ; yes

 ; has the entry expired?
 cmp rax, qword [rdi + KERNEL_IPC_STRUCTURE.ttl]
 ja .expired ; yes

.next:
 ; move the pointer to the next entry
 add rdi, KERNEL_IPC_STRUCTURE.SIZE

 ; check the next entry?
 dec rcx
 jnz .scan

 ; the message list is full
 macro_unlock kernel_ipc_semaphore, 0
 jmp .error_release

.expired:
 ; release the page owned by the expired entry
 cmp byte [rdi + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_clear
 je .expired_clear

 mov r11, rdi
 mov rdi, qword [rdi + KERNEL_IPC_STRUCTURE.pointer]
 call kernel_memory_release_page
 mov rdi, r11

.expired_clear:
 ; drop the expired entry
 mov qword [rdi + KERNEL_IPC_STRUCTURE.ttl], STATIC_EMPTY
 mov byte [rdi + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_clear
 mov byte [rdi + KERNEL_IPC_STRUCTURE_flag_occupied], KERNEL_IPC_FLAG_clear
 dec qword [rel kernel_ipc_entry_count]

.ready:
 ; set the PID of the sender and receiver
 mov qword [rdi + KERNEL_IPC_STRUCTURE.pid_source], rdx
 mov qword [rdi + KERNEL_IPC_STRUCTURE.pid_destination], rbx

 ; message type
 mov byte [rdi + KERNEL_IPC_STRUCTURE.type], r10b

 ; copied payload?
 test r8, r8
 jnz .store_payload_page

 ; copy the inline template into the entry
 add rsi, KERNEL_IPC_STRUCTURE.data
 add rdi, KERNEL_IPC_STRUCTURE.data
 mov ecx, KERNEL_IPC_STRUCTURE.SIZE - KERNEL_IPC_STRUCTURE.data
 rep movsb
 sub rdi, KERNEL_IPC_STRUCTURE.SIZE
 mov byte [rdi + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_clear
 jmp .publish

.store_payload_page:
 ; store the owned payload page
 mov qword [rdi + KERNEL_IPC_STRUCTURE.size], r9
 mov qword [rdi + KERNEL_IPC_STRUCTURE.pointer], r8
 mov qword [rdi + KERNEL_IPC_STRUCTURE.other], STATIC_EMPTY
 mov qword [rdi + KERNEL_IPC_STRUCTURE.other + STATIC_QWORD_SIZE_byte], STATIC_EMPTY
 mov qword [rdi + KERNEL_IPC_STRUCTURE.other + STATIC_QWORD_SIZE_byte * 0x02], STATIC_EMPTY
 mov qword [rdi + KERNEL_IPC_STRUCTURE.other + STATIC_QWORD_SIZE_byte * 0x03], STATIC_EMPTY
 mov byte [rdi + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_set

.publish:
 ; set the expiry time of the message
 add rax, KERNEL_IPC_TTL_default
 mov qword [rdi + KERNEL_IPC_STRUCTURE.ttl], rax

 ; tag the message so slot reuse cannot reorder delivery
 inc dword [rel kernel_ipc_sequence]
 mov eax, dword [rel kernel_ipc_sequence]
 mov dword [rdi + KERNEL_IPC_STRUCTURE_sequence], eax

 ; publish the entry
 mov byte [rdi + KERNEL_IPC_STRUCTURE_flag_occupied], KERNEL_IPC_FLAG_set
 inc qword [rel kernel_ipc_entry_count]

 ; release the access
 macro_unlock kernel_ipc_semaphore, 0
 clc
 jmp .restore

.error_release:
 ; release the payload page that could not be enqueued
 test r8, r8
 jz .error
 mov rdi, r8
 call kernel_memory_release_page

.error:
 stc

.restore:
 ; restore the original registers
 pop r11
 pop r10
 pop r9
 pop r8
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax
 pop rbp

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_ipc_insert"

; input:
;\trdi - pointer to the destination location
; output:
;\tCF flag if there is no message
kernel_ipc_receive:
 ; preserve the original registers
 push rax
 push rcx
 push rsi
 push rdi
 push rdx
 push rbx
 push r8
 push r10
 push r11

 ; block the access to the message list
 macro_lock kernel_ipc_semaphore, 0

 ; are there any messages on the list?
 cmp qword [rel kernel_ipc_entry_count], STATIC_EMPTY
 je .empty

 ; fetch the PID of the calling process
 call kernel_task_active_pid

 ; number of the available entries on the list
 mov rcx, KERNEL_IPC_ENTRY_limit

 ; set the pointer to the beginning of the list
 mov rsi, qword [rel kernel_ipc_base_address]

 ; fetch the current system time
 mov r10, qword [rel driver_rtc_microtime]

 ; no candidate yet
 xor edx, edx
 xor r8d, r8d

.loop:
 ; is the entry occupied?
 cmp byte [rsi + KERNEL_IPC_STRUCTURE_flag_occupied], KERNEL_IPC_FLAG_clear
 je .next

 ; has the entry expired?
 cmp r10, qword [rsi + KERNEL_IPC_STRUCTURE.ttl]
 ja .expire

 ; an entry for the process?
 cmp qword [rsi + KERNEL_IPC_STRUCTURE.pid_destination], rax
 jne .next

 ; pick the oldest message by its insertion sequence
 mov ebx, dword [rsi + KERNEL_IPC_STRUCTURE_sequence]
 test rdx, rdx
 jz .take
 mov r11d, ebx
 sub r11d, r8d
 jns .next

.take:
 mov rdx, rsi
 mov r8d, ebx
 jmp .next

.expire:
 ; release the page owned by the expired entry
 cmp byte [rsi + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_clear
 je .expire_clear

 mov rdi, qword [rsi + KERNEL_IPC_STRUCTURE.pointer]
 call kernel_memory_release_page

.expire_clear:
 ; drop the expired entry
 mov qword [rsi + KERNEL_IPC_STRUCTURE.ttl], STATIC_EMPTY
 mov byte [rsi + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_clear
 mov byte [rsi + KERNEL_IPC_STRUCTURE_flag_occupied], KERNEL_IPC_FLAG_clear
 dec qword [rel kernel_ipc_entry_count]

.next:
 ; move the pointer to the next entry
 add rsi, KERNEL_IPC_STRUCTURE.SIZE

 ; any entries left to review?
 dec rcx
 jnz .loop

 ; any message for the process?
 test rdx, rdx
 jz .empty ; no

 ; pass the message into the area of the process
 mov rsi, rdx
 mov rbx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x06] ; caller destination
 mov rdi, rbx
 mov ecx, KERNEL_IPC_STRUCTURE.SIZE
 rep movsb

 ; owned payloads are only handed to services, never exposed as raw pointers to user processes
 cmp byte [rdx + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_set
 jne .entry_release

 call kernel_task_active
 test qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_service
 jnz .entry_release

 mov qword [rbx + KERNEL_IPC_STRUCTURE.pointer], STATIC_EMPTY
 mov byte [rbx + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_clear
 mov rdi, qword [rdx + KERNEL_IPC_STRUCTURE.pointer]
 call kernel_memory_release_page

.entry_release:
 ; release the entry on the list
 mov qword [rdx + KERNEL_IPC_STRUCTURE.ttl], STATIC_EMPTY
 mov byte [rdx + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_clear
 mov byte [rdx + KERNEL_IPC_STRUCTURE_flag_occupied], KERNEL_IPC_FLAG_clear

 ; number of the messages on the list
 dec qword [rel kernel_ipc_entry_count]

 ; release the access to the message list
 macro_unlock kernel_ipc_semaphore, 0

 ; flag, success
 clc
 jmp .restore

.empty:
 ; release the access to the message list
 macro_unlock kernel_ipc_semaphore, 0

 ; flag, error
 stc

.restore:
 ; restore the original registers
 pop r11
 pop r10
 pop r8
 pop rbx
 pop rdx
 pop rdi
 pop rsi
 pop rcx
 pop rax

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_ipc_receive"
