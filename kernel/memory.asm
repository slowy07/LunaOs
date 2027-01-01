
KERNEL_MEMORY_MAP_SIZE_page equ 0x01 ; default size 4088 Bytes (~128 MiB of the describable address space)

kernel_memory_map_address dq STATIC_EMPTY
kernel_memory_map_address_end dq STATIC_EMPTY

kernel_memory_high_mask dq STATIC_EMPTY ; KERNEL_MEMORY_HIGH_mask
kernel_memory_real_address dq STATIC_EMPTY ; KERNEL_MEMORY_HIGH_REAL_address

kernel_memory_lock_semaphore db STATIC_FALSE

; input:
;	rcx - number of pages to mark as allocated
;	rsi - pointer to the binary memory map
kernel_memory_secure:
 ; preserve the original registers
 push rax
 push rcx
 push rsi

 ; start blocking the pages from the beginning of the binary memory map
 mov rax, STATIC_MAX_unsigned

.loop:
 ; block access to the first page of the "set"
 inc rax
 lock btr qword [rsi], rax

 ; block the remaining pages?
 dec rcx
 jnz .loop ; yes

 ; restore the original registers
 pop rsi
 pop rcx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_memory_secure"

; input:
;	rbp - number of pages reserved for use
; output:
;	CF flag, if none is available
;	rax - error code, if the CF flag is raised
;	rdi - pointer to the allocated area
;	rbp - number of the remaining reserved pages
kernel_memory_alloc_page:
 ; preserve the original registers
 push rcx

 ; allocate an area of one page in size
 mov ecx, 0x01
 call kernel_memory_alloc

 ; restore the original registers
 pop rcx

 ; return from the procedure
 ret

 macro_debug "kernel_memory_alloc_page"

; input:
;	rcx - size of the area in pages
;	rbp - number of pages reserved for use
; output:
;	CF flag, if none is available
;	rax - error code, if the CF flag is raised
;	rdi - pointer to the allocated area
;	rbp - number of the remaining reserved pages
kernel_memory_alloc:
 ; preserve the original registers
 push rbx
 push rdx
 push rsi
 push rax
 push rcx

 ; block the access to the binary memory map
 macro_lock kernel_memory_lock_semaphore, 0

 ; reset the bit number of the first page of the searched area
 mov rax, STATIC_MAX_unsigned

 ; fetch the number of the pages described in the binary memory map
 mov rcx, qword [rel kernel_page_total_count]

 ; search the binary memory map from the beginning
 mov rsi, qword [rel kernel_memory_map_address]

.reload:
 ;	number of the pages belonging to the considered area
 xor edx, edx

.search:
 ; check the next page
 inc rax

 ;	end of the binary memory map?
 cmp rax, rcx
 je .error ;	yes

 ;	a free page found?
 bt qword [rsi], rax
 jnc .search ;	no

 ;	save the bit number of the first page belonging to the searched area
 mov rbx, rax

.check:
 ; check the next page
 inc rax

 ; count the current page into the searched area
 inc rdx

 ;	the full size of the area has been found
 cmp rdx, qword [rsp + STATIC_QWORD_SIZE_byte]
 je .found ;	yes

 ;	end of the binary memory map?
 cmp rax, rcx
 je .error ;	yes

 ;	next page belonging to the searched area?
 bt qword [rsi], rax
 jc .check ;	yes

 ;	the considered area is incomplete, find the next one
 jmp .reload

.error:
 ;	return the error code
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], KERNEL_ERROR_memory_low

 ;	release the access to the binary memory map
 macro_unlock kernel_memory_lock_semaphore, 0

 ;	flag, error
 stc
 jmp .restore

.found:
 ;	set the page number of the first page of the area to block
 mov rax, rbx

.lock:
 ;	release the following pages belonging to the found area
 lock btr qword [rsi], rax

 ;	use a reserved page?
 test rbp, rbp
 jz .next ;	no

 ;	the number of the reserved pages decreased
 dec rbp
 lock dec qword [rel kernel_page_reserved_count]

 ; a reserved page was used
 jmp .reserved

.next:
 ; the number of the available pages decreased
 lock dec qword [rel kernel_page_free_count]

.reserved:
 ;	next page
 inc rax

 ;	end of the area processing?
 dec rdx
 jnz .lock ;	no, continue

 ;	convert the page number of the first page of the area into a RELATIVE address
 mov rdi, rbx
 shl rdi, STATIC_MULTIPLE_BY_PAGE_shift

 ;	correct it by the start address of the area described by the binary memory map
 add rdi, KERNEL_BASE_address

 ;	release the access to the binary memory map
 macro_unlock kernel_memory_lock_semaphore, 0
 clc
 jmp .restore

.restore:
 ; restore the original registers
 pop rcx
 pop rax
 pop rsi
 pop rdx
 pop rbx

 ; return from the procedure
 ret

 macro_debug "kernel_memory_alloc"

; input:
;	rdi - address of the page to release
; output:
;	CF flag, if the address is invalid or the page was already free
kernel_memory_release_page:
 ; preserve the original registers and flags
 push rax
 push rcx
 push rdx
 push rsi
 push rdi

 ; the page must be aligned and inside the physical map
 test rdi, STATIC_PAGE_SIZE_byte - 1
 jnz .error

 mov rax, rdi
 sub rax, KERNEL_BASE_address
 jc .error

 shr rax, STATIC_PAGE_SIZE_shift
 cmp rax, qword [rel kernel_page_total_count]
 jae .error

 ; block the access to the binary memory map
 macro_lock kernel_memory_lock_semaphore, 0

 ;	fetch the address of the beginning of the binary memory map
 mov rsi, qword [rel kernel_memory_map_address]

 ;	compute the offset relative to the beginning of the binary memory map
 mov rcx, 64
 xor rdx, rdx
 div rcx

 ; shift the pointer to the map word
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add rsi, rax

 ; set the bit of the page being released
 lock bts qword [rsi], rdx
 jc .already_free

 ;	we increase the number of the available pages by one
 lock inc qword [rel kernel_page_free_count]

 ; release the access to the binary memory map
 macro_unlock kernel_memory_lock_semaphore, 0
 clc
 jmp .restore

.already_free:
 ; release the access to the binary memory map
 macro_unlock kernel_memory_lock_semaphore, 0

.error:
 ; flag, invalid release
 stc

.restore:
 ; restore the original registers and flags
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_memory_release_page"

; input:
;	rcx - number of consecutive pages to release
;	rdi - pointer to the first page
; output:
;	CF flag, if the range is invalid or already free
kernel_memory_release:
 ; preserve the original registers
 push rax
 push rcx
 push rdx
 push rsi
 push rdi
 push r8
 push r9
 push r10

 test rcx, rcx
 jz .done
 test rdi, STATIC_PAGE_SIZE_byte - 1
 jnz .error

 ; validate the whole range before releasing anything
 mov rax, rdi
 sub rax, KERNEL_BASE_address
 jc .error
 shr rax, STATIC_PAGE_SIZE_shift
 mov r8, rax
 add rax, rcx
 jc .error
 cmp rax, qword [rel kernel_page_total_count]
 ja .error
 mov r10, rcx

 ; keep the range check and bitmap update in one critical section
 macro_lock kernel_memory_lock_semaphore, 0
 mov rsi, qword [rel kernel_memory_map_address]

 ; reject the whole range before changing any bitmap bit
 mov r9, r8
 mov rcx, r10
.check:
 mov rax, r9
 shr rax, STATIC_MULTIPLE_BY_64_shift
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add rax, rsi
 mov rdx, r9
 and edx, STATIC_QWORD_SIZE_byte * 8 - 1
 bt qword [rax], rdx
 jc .already_free_locked
 inc r9
 dec rcx
 jnz .check

 ; release all pages only after every page passed the check
 mov r9, r8
 mov rcx, r10
.release:
 mov rax, r9
 shr rax, STATIC_MULTIPLE_BY_64_shift
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add rax, rsi
 mov rdx, r9
 and edx, STATIC_QWORD_SIZE_byte * 8 - 1
 lock bts qword [rax], rdx
 inc r9
 dec rcx
 jnz .release

 lock add qword [rel kernel_page_free_count], r10
 macro_unlock kernel_memory_lock_semaphore, 0
 clc
 jmp .restore

.already_free_locked:
 macro_unlock kernel_memory_lock_semaphore, 0

.error:
 stc
 jmp .restore

.done:
 clc

.restore:
 ; restore the original registers
 pop r10
 pop r9
 pop r8
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_memory_release"

; input:
;	rax - pointer to the beginning of the area
;	rcx - size of the area in pages
;	r11 - pointer to the PML4 table of the area
; output:
;	CF flag, if the page tables end unexpectedly
kernel_memory_release_task:
 ; preserve the original registers
 push rax
 push rcx
 push rdi
 push r8
 push r9
 push r10
 push r11
 push r12
 push r13
 push r14
 push r15

 ; validate the complete range before changing page tables
 mov r15, r11
 mov r14, rax
 mov r13, rcx

.validate_page:
 test r13, r13
 jz .validated

 ; PML4 record
 mov rax, r14
 shr rax, 39
 and eax, KERNEL_PAGE_RECORDS_amount - 1
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add rax, r15
 mov r9, rax
 cmp qword [r9], STATIC_EMPTY
 je .invalid

 ; PML3 record
 mov r10, qword [r9]
 and r10w, STATIC_PAGE_mask
 mov rax, r14
 shr rax, 30
 and eax, KERNEL_PAGE_RECORDS_amount - 1
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add r10, rax
 cmp qword [r10], STATIC_EMPTY
 je .invalid

 ; PML2 record
 mov r11, qword [r10]
 and r11w, STATIC_PAGE_mask
 mov rax, r14
 shr rax, 21
 and eax, KERNEL_PAGE_RECORDS_amount - 1
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add r11, rax
 cmp qword [r11], STATIC_EMPTY
 je .invalid

 ; PML1 record
 mov r12, qword [r11]
 and r12w, STATIC_PAGE_mask
 mov rax, r14
 shr rax, 12
 and eax, KERNEL_PAGE_RECORDS_amount - 1
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add r12, rax
 mov rdi, qword [r12]
 test rdi, rdi
 jz .invalid
 test di, KERNEL_PAGE_FLAG_virtual
 jnz .invalid

 add r14, STATIC_PAGE_SIZE_byte
 dec r13
 jmp .validate_page

.validated:
 ; reload the saved start, count and PML4 table
 mov r14, qword [rsp + STATIC_QWORD_SIZE_byte * 0x0A]
 mov r13, qword [rsp + STATIC_QWORD_SIZE_byte * 0x09]
 mov r15, qword [rsp + STATIC_QWORD_SIZE_byte * 0x04]

.page:
 ; done?
 test r13, r13
 jz .done

 ; PML4 record
 mov rax, r14
 shr rax, 39
 and eax, KERNEL_PAGE_RECORDS_amount - 1
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add rax, r15
 mov r9, rax

 ; PML3 record
 mov r10, qword [r9]
 and r10w, STATIC_PAGE_mask
 mov rax, r14
 shr rax, 30
 and eax, KERNEL_PAGE_RECORDS_amount - 1
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add r10, rax

 ; PML2 record
 mov r11, qword [r10]
 and r11w, STATIC_PAGE_mask
 mov rax, r14
 shr rax, 21
 and eax, KERNEL_PAGE_RECORDS_amount - 1
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add r11, rax

 ; PML1 record
 mov r12, qword [r11]
 and r12w, STATIC_PAGE_mask
 mov rax, r14
 shr rax, 12
 and eax, KERNEL_PAGE_RECORDS_amount - 1
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add r12, rax
 mov rdi, qword [r12]

 ; clear the mapping before returning its backing pages
 mov qword [r12], STATIC_EMPTY
 invlpg [r14]
 and di, STATIC_PAGE_mask
 call kernel_memory_release_page

 ; release the empty PML1 table after detaching it
 mov rdi, qword [r11]
 and di, STATIC_PAGE_mask
 call kernel_page_empty
 jnz .next
 mov qword [r11], STATIC_EMPTY
 call kernel_memory_release_page
 lock dec qword [rel kernel_page_paged_count]

 ; release the empty PML2 table after detaching it
 mov rdi, qword [r10]
 and di, STATIC_PAGE_mask
 call kernel_page_empty
 jnz .next
 mov qword [r10], STATIC_EMPTY
 call kernel_memory_release_page
 lock dec qword [rel kernel_page_paged_count]

 ; release the empty PML3 table after detaching it
 mov rdi, qword [r9]
 and di, STATIC_PAGE_mask
 call kernel_page_empty
 jnz .next
 mov qword [r9], STATIC_EMPTY
 call kernel_memory_release_page
 lock dec qword [rel kernel_page_paged_count]

.next:
 add r14, STATIC_PAGE_SIZE_byte
 dec r13
 jnz .page

.done:
 clc
 jmp .restore

.invalid:
 stc

.restore:
 ; restore the original registers
 pop r15
 pop r14
 pop r13
 pop r12
 pop r11
 pop r10
 pop r9
 pop r8
 pop rdi
 pop rcx
 pop rax
 ret

 macro_debug "kernel_memory_release_task"

; input:
;	rcx % 256 = 0 - size of the area to copy in Bytes
;	rsi - source location
;	rdi - destination location
kernel_memory_copy:
 ; preserve the original registers
 push rcx
 push rsi
 push rdi

 ;	we copy the area in packets of 256 Bytes
 shr rcx, STATIC_DIVIDE_BY_256_shift

.loop:
 ; copy
 macro_copy

 ; move the pointers to the next packet of data
 add rsi, 256
 add rdi, 256

 ;	end of the area?
 dec rcx
 jnz .loop ;	no

 ; restore the original registers
 pop rdi
 pop rsi
 pop rcx

 ; return from the procedure
 ret

 macro_debug "kernel_memory_copy"

; input:
;	rcx - expected size of the area in pages
; output:
;	CF flag - if there is no space
;	rdi - pointer to the allocated area
kernel_memory_alloc_task:
 ; preserve the original registers
 push rax
 push rbx
 push r8
 push r11

 ;	reserve the given size of the area
 call kernel_memory_alloc_task_secure
 jc .error ;	not enough memory

 ;	map the area
 mov rax, rdi
 mov bx, KERNEL_PAGE_FLAG_write | KERNEL_PAGE_FLAG_user | KERNEL_PAGE_FLAG_available
 mov r11, cr3
 call kernel_page_map_logical
 jnc .ready ;	allocated

 ;	no free RAM space, unregister the area of the process
 call kernel_memory_release_task_secured

.error:
 ;	flag, error
 stc

.ready:
 ; restore the original registers
 pop r11
 pop r8
 pop rbx
 pop rax

 ; return from the procedure
 ret

 macro_debug "kernel_memory_alloc_task"

; input:
;	rcx - size of the area in pages
; output:
;	CF flag, if none is available
;	rax - error code, if the CF flag is raised
;	rdi - pointer to the allocated area
kernel_memory_alloc_task_secure:
 ; preserve the original registers
 push rbx
 push rdx
 push rsi
 push rdi
 push rax
 push rcx

 ; block the access to the binary memory map
 macro_lock kernel_memory_lock_semaphore, 0

 ;	bit number of the first page of the free area
 mov rax, STATIC_MAX_unsigned

 ;	fetch the pointer to the properties of the process
 call kernel_task_active

 ;	the calling process is a service?
 test qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_service
 jnz .success ;	ignore the call

 ;	fetch the pointer and the number of pages in the binary memory map of the process
 mov rcx, qword [rdi + KERNEL_TASK_STRUCTURE.map_size]
 mov rsi, qword [rdi + KERNEL_TASK_STRUCTURE.map]

.reload:
 ;	number of the pages belonging to the considered area
 xor edx, edx

.search:
 ; check the next page
 inc rax

 ;	end of the binary memory map?
 cmp rax, rcx
 je .error ;	yes

 ;	a free page found?
 bt qword [rsi], rax
 jnc .search ;	no

 ;	save the bit number of the first page belonging to the searched area
 mov rbx, rax

.check:
 ; check the next page
 inc rax

 ; count the current page into the searched area
 inc rdx

 ;	the full size of the area has been found
 cmp rdx, qword [rsp + STATIC_QWORD_SIZE_byte]
 je .found ;	yes

 ;	end of the binary memory map?
 cmp rax, rcx
 je .error ;	yes

 ;	next page belonging to the searched area?
 bt qword [rsi], rax
 jc .check ;	yes

 ;	the considered area is incomplete, find the next one
 jmp .reload

.error:
 ;	return the error code
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], KERNEL_ERROR_memory_low
 jmp .unlock_error

.found:
 ;	set the page number of the first page of the area to block
 mov rax, rbx

.lock:
 ;	release the following pages belonging to the found area
 lock btr qword [rsi], rax

 ;	next page
 inc rax

 ;	end of the area processing?
 dec rdx
 jnz .lock ;	no, continue

 ;	convert the page number of the first page of the area into a RELATIVE address
 shl rbx, STATIC_MULTIPLE_BY_PAGE_shift

 ;	correct it by the start address of the area described by the binary memory map of the process
 mov rax, SOFTWARE_BASE_address
 add rbx, rax

 ;	return the address to the process
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x03], rbx

.success:
 ; release the access to the binary memory map
 macro_unlock kernel_memory_lock_semaphore, 0
 clc
 jmp .restore

.unlock_error:
 ; release the access to the binary memory map
 macro_unlock kernel_memory_lock_semaphore, 0
 stc

.restore:
 ; restore the original registers
 pop rcx
 pop rax
 pop rdi
 pop rsi
 pop rdx
 pop rbx

 ; return from the procedure
 ret

 macro_debug "kernel_memory_alloc_task_secure"

; input:
;	rcx - size of the area in pages
;	rdi - address of the area to release
kernel_memory_release_task_secured:
 ; preserve the original registers
 push rax
 push rdx
 push rsi
 push rdi
 push rcx

 ; block the access to the binary memory map
 macro_lock kernel_memory_lock_semaphore, 0

 ; fetch the pointer to the properties of the process
 call kernel_task_active
 test rdi, rdi
 jz .invalid

 ; services do not own a software map
 test qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_service
 jnz .invalid

 ; validate the release range against the process software map
 ; inside macro_lock: [rsp] = rflags, [rsp+8] = rcx, [rsp+16] = rdi
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte * 0x02]
 mov rdx, SOFTWARE_BASE_address
 cmp rax, rdx
 jb .invalid
 sub rax, rdx
 test rax, STATIC_PAGE_SIZE_byte - 1
 jnz .invalid
 shr rax, STATIC_DIVIDE_BY_PAGE_shift

 ; the code and binary map pages stay reserved
 movzx edx, word [rdi + KERNEL_TASK_STRUCTURE.software_reserved]
 cmp rax, rdx
 jb .invalid

 mov rdx, qword [rsp + STATIC_QWORD_SIZE_byte]
 test rdx, rdx
 jz .invalid
 add rax, rdx
 jc .invalid

 cmp rax, qword [rdi + KERNEL_TASK_STRUCTURE.map_size]
 ja .invalid
 cmp qword [rdi + KERNEL_TASK_STRUCTURE.map], STATIC_EMPTY
 je .invalid

 ;	fetch the pointer to the binary memory map of the process
 mov rsi, qword [rdi + KERNEL_TASK_STRUCTURE.map]

 ;	convert the page address into a bit number
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte * 0x02]
 mov rdx, SOFTWARE_BASE_address
 sub rax, rdx
 shr rax, STATIC_PAGE_SIZE_shift

 ; compute the first word and the bit within it
 mov rdx, rax
 shr rax, STATIC_MULTIPLE_BY_64_shift
 shl rax, STATIC_MULTIPLE_BY_8_shift
 add rsi, rax
 and edx, STATIC_QWORD_SIZE_byte * 8 - 1

 ; only allocated pages can be released
 mov rax, rdx
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte]
.check:
 bt qword [rsi], rdx
 jc .invalid
 inc rdx
 dec rdi
 jnz .check

 ; release all the pages belonging to the area
 mov rdx, rax
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte]
.loop:
 lock bts qword [rsi], rdx
 inc rdx
 dec rdi
 jnz .loop

 ; release the access to the binary memory map
 macro_unlock kernel_memory_lock_semaphore, 0
 clc
 jmp .restore

.invalid:
 ; release the access to the binary memory map
 macro_unlock kernel_memory_lock_semaphore, 0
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

 macro_debug "kernel_memory_release_task_secured"
