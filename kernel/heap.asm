; Kernel heap allocator layered above the physical page allocator.
;
; Chunks are page-backed areas linked through a 16-byte header. Each chunk
; ends with a used sentinel block. Blocks use a 16-byte header holding the
; previous block size and the block size with a used flag in bit 0. All
; block sizes and returned pointers are aligned to 16 bytes.

KERNEL_HEAP_ALIGNMENT_byte equ 0x10
KERNEL_HEAP_CHUNK_HEADER_byte equ 0x10
KERNEL_HEAP_BLOCK_HEADER_byte equ 0x10
KERNEL_HEAP_BLOCK_MINIMUM_byte equ KERNEL_HEAP_BLOCK_HEADER_byte * 0x02
KERNEL_HEAP_SENTINEL_SIZE_flags equ KERNEL_HEAP_BLOCK_HEADER_byte | 1

kernel_heap_lock_semaphore db STATIC_FALSE

 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
kernel_heap_chunk_head dq STATIC_EMPTY

; input:
;	r8 - chunk pointer
; output:
;	CF clear, r9 - first block header, r10 - sentinel header
;	CF set when the chunk or its block chain is malformed
;	clobbers rax, rbx, rcx, rdx, rsi, r9, r10, r11
kernel_heap_chunk_validate:
 test r8, STATIC_PAGE_SIZE_byte - 1
 jnz .invalid

 mov rax, r8
 sub rax, KERNEL_BASE_address
 jc .invalid
 shr rax, STATIC_PAGE_SIZE_shift
 cmp rax, qword [rel kernel_page_total_count]
 jae .invalid

 mov rcx, qword [r8 + STATIC_QWORD_SIZE_byte]
 test rcx, rcx
 jz .invalid
 mov rdx, rax
 add rdx, rcx
 jc .invalid
 cmp rdx, qword [rel kernel_page_total_count]
 ja .invalid

 mov rdx, qword [r8]
 test rdx, rdx
 jz .next_valid
 test rdx, STATIC_PAGE_SIZE_byte - 1
 jnz .invalid
 mov rsi, rdx
 sub rsi, KERNEL_BASE_address
 jc .invalid
 shr rsi, STATIC_PAGE_SIZE_shift
 cmp rsi, qword [rel kernel_page_total_count]
 jae .invalid
 cmp rdx, r8
 je .invalid

.next_valid:
 mov r10, rcx
 shl r10, STATIC_MULTIPLE_BY_PAGE_shift
 mov rdx, r8
 add rdx, r10
 jc .invalid
 lea r10, [r8 + r10 - KERNEL_HEAP_BLOCK_HEADER_byte]
 lea r9, [r8 + KERNEL_HEAP_CHUNK_HEADER_byte]

 xor ebx, ebx
 xor r11d, r11d
.block_loop:
 cmp r9, r10
 je .sentinel
 ja .invalid

 mov rax, qword [r9 + STATIC_QWORD_SIZE_byte]
 test al, 0x0E
 jnz .invalid
 mov rcx, rax
 and rcx, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)
 cmp rcx, KERNEL_HEAP_BLOCK_MINIMUM_byte
 jb .invalid
 cmp qword [r9], rbx
 jne .invalid
 mov rdx, r10
 sub rdx, r9
 cmp rcx, rdx
 ja .invalid

 test al, 1
 jnz .used_block
 test r11d, 1
 jnz .invalid
 mov r11d, 1
 jmp .next_block
.used_block:
 xor r11d, r11d
.next_block:
 mov rbx, rcx
 add r9, rcx
 jmp .block_loop

.sentinel:
 cmp qword [r10], rbx
 jne .invalid
 cmp qword [r10 + STATIC_QWORD_SIZE_byte], KERNEL_HEAP_SENTINEL_SIZE_flags
 jne .invalid
 lea r9, [r8 + KERNEL_HEAP_CHUNK_HEADER_byte]
 clc
 ret

.invalid:
 stc
 ret

 macro_debug "kernel_heap_chunk_validate"

; input:
;	rcx - requested size in bytes
; output:
;	CF flag, if the request is invalid or memory is exhausted
;	rax - error code, if the CF flag is raised
;	rdi - 16-byte aligned pointer, if successful
kernel_heap_alloc:
 ; preserve the original registers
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

 ; reject empty and overflowing requests
 test rcx, rcx
 jz .invalid

 mov r13, rcx
 add r13, KERNEL_HEAP_ALIGNMENT_byte - 1
 jc .invalid
 and r13, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)
 add r13, KERNEL_HEAP_BLOCK_HEADER_byte
 jc .invalid

 ; pages required when a new chunk has to be reserved
 mov r12, r13
 add r12, KERNEL_HEAP_CHUNK_HEADER_byte + KERNEL_HEAP_BLOCK_HEADER_byte
 jc .invalid
 add r12, STATIC_PAGE_SIZE_byte - 1
 jc .invalid
 shr r12, STATIC_PAGE_SIZE_shift

 ; block the access to the chunk list
 macro_lock kernel_heap_lock_semaphore, 0

 ; find the first free block that fits
 xor ebp, ebp
 mov r8, qword [rel kernel_heap_chunk_head]
.chunk_search:
 test r8, r8
 jz .new_chunk

 inc rbp
 cmp rbp, qword [rel kernel_page_total_count]
 ja .invalid_locked

 call kernel_heap_chunk_validate
 jc .invalid_locked

.block_search:
 cmp r9, r10
 jae .next_chunk

 mov rax, qword [r9 + STATIC_QWORD_SIZE_byte]
 mov r11, rax
 and r11, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)
 test al, 1
 jnz .advance
 cmp r11, r13
 jae .carve

.advance:
 add r9, r11
 jmp .block_search

.next_chunk:
 mov r8, qword [r8]
 jmp .chunk_search

.new_chunk:
 ; grow the heap by the pages required for one block
 mov rcx, r12
 xor ebp, ebp
 call kernel_memory_alloc
 jc .no_memory

 mov r8, rdi
 mov rax, qword [rel kernel_heap_chunk_head]
 mov qword [r8], rax
 mov qword [r8 + STATIC_QWORD_SIZE_byte], r12
 mov qword [rel kernel_heap_chunk_head], r8

 mov r11, r12
 shl r11, STATIC_MULTIPLE_BY_PAGE_shift
 sub r11, KERNEL_HEAP_CHUNK_HEADER_byte + KERNEL_HEAP_BLOCK_HEADER_byte

 lea r9, [r8 + KERNEL_HEAP_CHUNK_HEADER_byte]
 mov qword [r9], STATIC_EMPTY
 mov qword [r9 + STATIC_QWORD_SIZE_byte], r11

 lea r10, [r9 + r11]
 mov qword [r10], r11
 mov qword [r10 + STATIC_QWORD_SIZE_byte], KERNEL_HEAP_BLOCK_HEADER_byte | 1

.carve:
 ; mark the requested part used and split the remainder when it fits a block
 mov rax, r11
 sub rax, r13
 cmp rax, KERNEL_HEAP_BLOCK_MINIMUM_byte
 jb .whole_block

 lea r14, [r9 + r13]
 mov qword [r9 + STATIC_QWORD_SIZE_byte], r13
 or qword [r9 + STATIC_QWORD_SIZE_byte], 1

 mov qword [r14], r13
 mov qword [r14 + STATIC_QWORD_SIZE_byte], rax

 lea r15, [r14 + rax]
 mov qword [r15], rax
 jmp .allocated

.whole_block:
 mov qword [r9 + STATIC_QWORD_SIZE_byte], r11
 or qword [r9 + STATIC_QWORD_SIZE_byte], 1
 lea r15, [r9 + r11]
 mov qword [r15], r11

.allocated:
 lea rdi, [r9 + KERNEL_HEAP_BLOCK_HEADER_byte]
 macro_unlock kernel_heap_lock_semaphore, 0
 clc
 jmp .restore

.no_memory:
 macro_unlock kernel_heap_lock_semaphore, 0
 mov rax, KERNEL_ERROR_memory_low
 stc
 jmp .restore

.invalid_locked:
 macro_unlock kernel_heap_lock_semaphore, 0

.invalid:
 mov rax, KERNEL_ERROR_memory_invalid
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
 pop rbp
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 ret

 macro_debug "kernel_heap_alloc"

; input:
;	rdi - pointer returned by kernel_heap_alloc
; output:
;	CF flag, if the pointer is null, misaligned, or not an allocated block
kernel_heap_free:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rbp
 push rdi
 push r8
 push r9
 push r10
 push r11
 push r12
 push r13
 push r14
 push r15

 test rdi, rdi
 jz .invalid
 test rdi, KERNEL_HEAP_ALIGNMENT_byte - 1
 jnz .invalid

 ; block the access to the chunk list
 macro_lock kernel_heap_lock_semaphore, 0

 lea r14, [rdi - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov r8, qword [rel kernel_heap_chunk_head]
 xor r13d, r13d
 xor ebp, ebp

.chunk_search:
 test r8, r8
 jz .invalid_locked

 inc rbp
 cmp rbp, qword [rel kernel_page_total_count]
 ja .invalid_locked

 call kernel_heap_chunk_validate
 jc .invalid_locked

 cmp r14, r9
 jb .next_chunk
 cmp r14, r10
 jae .next_chunk

.block_search:
 cmp r9, r14
 je .found
 ja .invalid_locked

 mov rax, qword [r9 + STATIC_QWORD_SIZE_byte]
 and rax, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)
 add r9, rax
 jmp .block_search

.next_chunk:
 mov r13, r8
 mov r8, qword [r8]
 jmp .chunk_search

.found:
 mov rax, qword [r9 + STATIC_QWORD_SIZE_byte]
 test al, 1
 jz .invalid_locked

 mov r11, r9
 mov r12, rax
 and r12, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)

 ; size the merged block before changing any metadata
 lea rdx, [r11 + r12]
 mov rsi, qword [rdx + STATIC_QWORD_SIZE_byte]
 test sil, 1
 jnz .forward_sized
 and rsi, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)
 add r12, rsi
.forward_sized:

 mov rax, qword [r11]
 test rax, rax
 jz .backward_sized
 mov rdx, r11
 sub rdx, rax
 mov rsi, qword [rdx + STATIC_QWORD_SIZE_byte]
 test sil, 1
 jnz .backward_sized
 and rsi, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)
 add r12, rsi
 mov r11, rdx

.backward_sized:
 ; release the chunk when every block in it is free
 lea rax, [r8 + KERNEL_HEAP_CHUNK_HEADER_byte]
 cmp r11, rax
 jne .commit_free
 lea rdx, [r11 + r12]
 cmp rdx, r10
 jne .commit_free

 ; unlink before returning the pages, since another CPU could allocate
 ; and overwrite the chunk as soon as the page allocator releases them
 mov rax, qword [r8]
 test r13, r13
 jz .unlink_head
 mov qword [r13], rax
 jmp .release_chunk

.unlink_head:
 mov qword [rel kernel_heap_chunk_head], rax

.release_chunk:
 mov rcx, qword [r8 + STATIC_QWORD_SIZE_byte]
 mov rdi, r8
 call kernel_memory_release
 jc .relink_chunk
 jmp .success_locked

.relink_chunk:
 test r13, r13
 jz .relink_head
 mov qword [r13], r8
 jmp .invalid_locked

.relink_head:
 mov qword [rel kernel_heap_chunk_head], r8
 jmp .invalid_locked

.commit_free:
 ; write the merged free block and update the following prev_size
 mov qword [r11 + STATIC_QWORD_SIZE_byte], r12
 lea rdx, [r11 + r12]
 mov qword [rdx], r12

.success_locked:
 macro_unlock kernel_heap_lock_semaphore, 0
 clc
 jmp .restore

.invalid_locked:
 macro_unlock kernel_heap_lock_semaphore, 0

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
 pop rbp
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax
 ret

 macro_debug "kernel_heap_free"
