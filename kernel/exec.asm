
KERNEL_EXEC_FLAG_accept_childrens equ 00000001b ; accept the streams of the child processes on the standard input
KERNEL_EXEC_FLAG_forward_out equ 00000010b ; redirect the output of the parent to the input of the child process

KERNEL_EXEC_CONTEXT_PML4_offset equ ((SOFTWARE_BASE_address - KERNEL_STACK_SIZE_byte) / (512 * 512 * 512 * STATIC_PAGE_SIZE_byte)) * STATIC_QWORD_SIZE_byte
KERNEL_EXEC_SOFTWARE_PML4_records equ 192

; input:
;\trcx - number of characters representing the name of the program to run
;\trsi - pointer to the program name together with the arguments
;\trdi - pointer to the file spool
;\tr8 - size of the arguments in Bytes
; output:
;\tCF flag - an error occurred
;\trax - error code, if the CF flag is raised
;\trcx - PID of the new process
;\trdi - pointer to the task structure
kernel_exec:
 ; preserve the original registers
 push r15
 push rdx
 push rsi
 push rbp
 push r8
 push r11
 push r12
 push r13
 push r14
 push rax
 push rbx
 push rcx
 push rdi

 ; local slot: [rsp + 8] child PML4 (the first slot keeps the offsets aligned)
 sub rsp, STATIC_QWORD_SIZE_byte * 0x02

 ; no pages or mappings have been prepared yet
 xor r15d, r15d

 ; compute the number of pages needed to load the file into the memory
 mov rcx, qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.size]
 call library_page_from_size

 ; save the size of the code area in pages
 mov r12, rcx

 ; limit the number of the arguments passed to the process
 mov eax, KERNEL_ERROR_memory_low ; error code
 cmp qword [rsp + STATIC_QWORD_SIZE_byte * 0x0A], STATIC_PAGE_SIZE_byte ; saved r8
 ja .error ; overflow

 ; reserve the number of pages needed to initialise the process
 add rcx, 15 ; 14 pages for the process area, +1 to extend the serpentine if there is no space
 call kernel_page_secure
 jc .error ; not enough memory

 ; remember the remaining reserved pages
 mov rbp, rcx
 or r15b, 0x02

 ; create the PML4 table of the process
 call kernel_memory_alloc_page
 jc .error

 ; clear it
 call kernel_page_drain

 ; the page has been used for paging
 lock inc qword [rel kernel_page_paged_count]

 ; remember the child PML4 table
 mov qword [rsp + STATIC_QWORD_SIZE_byte], rdi
 mov r11, rdi
 or r15b, 0x01

 ; prepare the space for the code area of the process
 mov rax, SOFTWARE_BASE_address
 mov bx, KERNEL_PAGE_FLAG_available | KERNEL_PAGE_FLAG_write | KERNEL_PAGE_FLAG_user
 mov rcx, r12
 call kernel_page_map_logical
 jc .error

 ; prepare the space for the binary memory map of the process
 shl r12, STATIC_PAGE_SIZE_shift
 add rax, r12 ; behind the code area of the process
 and bx, ~KERNEL_PAGE_FLAG_user ; accessible from the kernel side only
 mov rcx, KERNEL_MEMORY_MAP_SIZE_page
 call kernel_page_map_logical
 jc .error

 ; save the direct address of the binary memory map of the process
 mov r13, rax

 ; fetch the physical address of the page destined for the binary memory map of the process
 mov rdi, qword [r8]
 and di, STATIC_PAGE_mask ; remove the flags from the page address
 push rdi ; save

 ; clear the binary memory map of the process
 mov rax, STATIC_MAX_unsigned
 mov ecx, (KERNEL_MEMORY_MAP_SIZE_page << STATIC_PAGE_SIZE_shift) >> STATIC_DIVIDE_BY_QWORD_shift
 rep stosq

 ; mark in the binary memory map of the process the area taken by the code and the binary map
 pop rsi
 mov rcx, r12
 shr rcx, STATIC_DIVIDE_BY_PAGE_shift
 add rcx, KERNEL_MEMORY_MAP_SIZE_page
 call kernel_memory_secure

 ; prepare the space for the stack of the process
 mov rax, KERNEL_TASK_STACK_address
 or bx, KERNEL_PAGE_FLAG_user
 mov rcx, SOFTWARE_STACK_limit
 call kernel_page_map_logical
 jc .error

 ; save the passed arguments on the stack of the process

 ; size of the list of the passed arguments in Bytes
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte * 0x0A]

 ; physical address of the user stack page
 mov rdi, qword [r8]
 and di, STATIC_PAGE_mask ; remove the flags from the address

 ; move the pointer N Bytes deep into the area
 add rdi, STATIC_PAGE_SIZE_byte
 sub rdi, rax
 and di, 0xFFF8 ; bring the pointer to a full address

 ; space for the data size counter on the stack of the process
 sub rdi, STATIC_QWORD_SIZE_byte

 ; remember the address of the top of the stack of the process
 mov r14, KERNEL_TASK_STACK_address
 or r14w, di

 ; put the data size on the stack for the process
 stosq

 ; no argument list?
 test rax, rax
 jz .no_arguments ; yes

 ; set the pointer to the beginning of the argument list
 mov rcx, rax ; counter of the data to copy
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x0C] ; saved rsi
 add rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x03] ; saved rcx (program name length)
 rep movsb ; copy

.no_arguments:
 ; prepare the space for the context stack (belongs to the kernel)
 mov rax, SOFTWARE_BASE_address - KERNEL_STACK_SIZE_byte
 mov rbx, KERNEL_PAGE_FLAG_available | KERNEL_PAGE_FLAG_write
 mov rcx, KERNEL_STACK_SIZE_byte >> STATIC_DIVIDE_BY_PAGE_shift
 call kernel_page_map_logical
 jc .error

 ; map the kernel address space
 mov rsi, qword [rel kernel_page_pml4_address]
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte]
 call kernel_page_merge

 ; back up to the start of the task context stack, the prepared return data from the "kernel_task" hardware interrupt
 mov rdi, qword [r8]
 and di, STATIC_PAGE_mask ; remove the flags of the PML1 table record
 add rdi, STATIC_PAGE_SIZE_byte - ( STATIC_QWORD_SIZE_byte * 0x05 ) ; put back 5 registers

 ; RIP
 mov rax, SOFTWARE_BASE_address
 stosq

 ; CS
 mov rax, KERNEL_STRUCTURE_GDT.cs_ring3 | 0x03
 stosq ; store

 ; EFLAGS
 mov rax, KERNEL_TASK_EFLAGS_default
 stosq ; store

 ; RSP
 mov rax, r14
 stosq ; store

 ; DS
 mov rax, KERNEL_STRUCTURE_GDT.ds_ring3 | 0x03
 stosq ; store

 ; load the program into the physical pages of the child without changing CR3,
 ; because the calling service stack is not mapped in the child address space
 push r12
 push r13
 push r15

 ; resolve the file knot
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x05] ; saved rdi (knot)
.load_symlink:
 test word [rsi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_symbolic_link
 jz .load_regular
 mov rsi, qword [rsi + KERNEL_VFS_STRUCTURE_KNOT.data]
 jmp .load_symlink

.load_regular:
 ; number of the bytes to load
 mov rdx, qword [rsi + KERNEL_VFS_STRUCTURE_KNOT.size]
 test rdx, rdx
 jz .loaded

 ; first data block, destination address and remaining space in the block
 mov rsi, qword [rsi + KERNEL_VFS_STRUCTURE_KNOT.data]
 mov rdi, SOFTWARE_BASE_address
 mov r15, STATIC_STRUCTURE_BLOCK.link

.load_chunk:
 ; fetch the next block when the current one is exhausted
 test r15, r15
 jnz .load_source_ready
 mov rsi, qword [rsi]
 mov r15, STATIC_STRUCTURE_BLOCK.link

.load_source_ready:
 ; translate the destination page when a new page starts
 test di, STATIC_PAGE_SIZE_byte - 1
 jnz .load_page_ready
 push rsi
 push rdi
 push rdx
 push r15
 mov rax, rdi
 mov r11, qword [rsp + STATIC_QWORD_SIZE_byte * 0x08] ; child PML4
 call kernel_page_convert
 mov r14, qword [r8]
 and r14w, STATIC_PAGE_mask
 pop r15
 pop rdx
 pop rdi
 pop rsi

.load_page_ready:
 ; chunk = min(remaining bytes, block bytes, page bytes)
 mov rcx, rdi
 and ecx, STATIC_PAGE_SIZE_byte - 1
 neg rcx
 add rcx, STATIC_PAGE_SIZE_byte
 cmp rcx, rdx
 jbe .load_limit_block
 mov rcx, rdx
.load_limit_block:
 cmp rcx, r15
 jbe .load_copy
 mov rcx, r15
.load_copy:
 ; copy the chunk into the physical page of the child
 mov rbx, rcx
 push rdi
 mov rdi, r14
 rep movsb
 mov r14, rdi
 pop rdi
 add rdi, rbx
 sub rdx, rbx
 sub r15, rbx
 test rdx, rdx
 jnz .load_chunk

.loaded:
 pop r15
 pop r13
 pop r12

 ; restore the pointer to the file spool
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x02] ; saved rdi (knot)

 ; insert the process into the task queue
 mov eax, KERNEL_ERROR_memory_low ; error code
 movzx ecx, byte [rsi + KERNEL_VFS_STRUCTURE_KNOT.length]
 add rsi, KERNEL_VFS_STRUCTURE_KNOT.name
 mov rbx, (SOFTWARE_BASE_address - STATIC_PAGE_SIZE_byte) - (STATIC_QWORD_SIZE_byte * 0x14)
 mov r11, qword [rsp + STATIC_QWORD_SIZE_byte]
 call kernel_task_add
 jc .error

 ; size of the area taken by the process in pages
 shr r12, STATIC_DIVIDE_BY_PAGE_shift
 inc r12 ; area of the binary memory map of the process in pages
 mov word [rdi + KERNEL_TASK_STRUCTURE.software_reserved], r12w
 add r12, SOFTWARE_STACK_limit ; together with the user stack area
 add r12, KERNEL_STACK_SIZE_byte >> STATIC_DIVIDE_BY_PAGE_shift ; and the context stack area
 mov qword [rdi + KERNEL_TASK_STRUCTURE.memory], r12

 ; complete the entry with the address of the binary memory map of the process and its size
 add r13, qword [rel kernel_memory_high_mask]
 mov qword [rdi + KERNEL_TASK_STRUCTURE.map], r13
 mov qword [rdi + KERNEL_TASK_STRUCTURE.map_size], (KERNEL_MEMORY_MAP_SIZE_page << STATIC_PAGE_SIZE_shift) << STATIC_MULTIPLE_BY_8_shift

 ; save the outputs before returning the unused reserved pages
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x03], rcx ; saved rcx -> PID
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], rdi ; saved rdi -> task

 ; release the unused reserved pages
 mov rcx, rbp
 call kernel_page_release_reserved

 ; flag, success
 clc
 jmp .end

.error:
 ; return the error code in the saved RAX slot
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x05], rax

 ; return the unused reserved pages
 test r15b, 0x02
 jz .no_reserved
 mov rcx, rbp
 call kernel_page_release_reserved

.no_reserved:
 ; clean up the partial process mappings
 test r15b, 0x01
 jz .error_done

 ; release the partial context stack tree at PML4 record 31
 mov r11, qword [rsp + STATIC_QWORD_SIZE_byte]
 mov rax, qword [r11 + KERNEL_EXEC_CONTEXT_PML4_offset]
 test rax, rax
 jz .no_context

 and ax, STATIC_PAGE_mask
 mov rdi, rax
 mov ecx, 0x03
 call kernel_page_purge_tree

 mov r11, qword [rsp + STATIC_QWORD_SIZE_byte]
 mov qword [r11 + KERNEL_EXEC_CONTEXT_PML4_offset], STATIC_EMPTY

.no_context:
 ; release the software area mappings
 mov rax, SOFTWARE_BASE_address
 mov rcx, KERNEL_EXEC_SOFTWARE_PML4_records
 mov r11, qword [rsp + STATIC_QWORD_SIZE_byte]
 call kernel_page_purge_safe

 ; release the child PML4 table
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte]
 call kernel_memory_release_page
 lock dec qword [rel kernel_page_paged_count]

.error_done:
 ; flag, error
 stc

.end:
 ; release the local slots and restore the original registers
 lea rsp, [rsp + STATIC_QWORD_SIZE_byte * 0x02]
 pop rdi
 pop rcx
 pop rbx
 pop rax
 pop r14
 pop r13
 pop r12
 pop r11
 pop r8
 pop rbp
 pop rsi
 pop rdx
 pop r15

 ; return from the procedure
 ret

 macro_debug "kernel_exec"
