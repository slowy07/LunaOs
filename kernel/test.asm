; Test-only kernel selftests, compiled into the kernel only with -dLUNA_TEST.

%macro test_run 2
 call %2
 test eax, eax
 jnz %%fail
 lea rsi, [rel test_msg_pass]
 call driver_serial_send
 lea rsi, [rel %1]
 call driver_serial_send
 lea rsi, [rel test_msg_newline]
 call driver_serial_send
 inc qword [rel test_passed_count]
 jmp %%done
%%fail:
 lea rsi, [rel test_msg_fail]
 call driver_serial_send
 lea rsi, [rel %1]
 call driver_serial_send
 lea rsi, [rel test_msg_newline]
 call driver_serial_send
 inc qword [rel test_failed_count]
%%done:
%endmacro

kernel_test:
 cld

%ifdef LUNA_TEST_PANIC
 ; read an unmapped address to exercise the page-fault panic path
 xor eax, eax
 mov rbx, qword [rax]
 jmp $
%endif

 lea rsi, [rel test_msg_begin]
 call driver_serial_send

 test_run test_name_memory_alloc_release, test_memory_alloc_release
 test_run test_name_heap_alloc_free, test_heap_alloc_free
 test_run test_name_page_reserve_release, test_page_reserve_release
 test_run test_name_page_map_purge, test_page_map_purge
 test_run test_name_page_user_validate, test_page_user_validate
 test_run test_name_vfs_file_roundtrip, test_vfs_file_roundtrip
 test_run test_name_ipc_order_ownership_expiry, test_ipc_order_ownership_expiry
 test_run test_name_stream_circular_fifo, test_stream_circular_fifo
 test_run test_name_task_service_state, test_task_service_state
 test_run test_name_rtc_tick_sleep, test_rtc_tick_sleep
 test_run test_name_dma_guard_selftest, test_dma_guard_selftest
 test_run test_name_sb16_optional_state, test_sb16_optional_state
 test_run test_name_storage_device_state, test_storage_device_state
 test_run test_name_network_stack_state, test_network_stack_state
 test_run test_name_gdt_idt_descriptors, test_gdt_idt_descriptors
 test_run test_name_real_mode_boot, test_real_mode_boot
 test_run test_name_protected_mode_boot, test_protected_mode_boot
 test_run test_name_long_mode_state, test_long_mode_state
 test_run test_name_compatibility_mode_execution, test_compatibility_mode_execution
 test_run test_name_vfs_builtin_files, test_vfs_builtin_files
 test_run test_name_ps2_keyboard_ring_fifo, test_ps2_keyboard_ring_fifo
 test_run test_name_pci_enumeration_state, test_pci_enumeration_state

 lea rsi, [rel test_msg_done_passed]
 call driver_serial_send
 mov rax, qword [rel test_passed_count]
 call test_print_uint

 lea rsi, [rel test_msg_done_failed]
 call driver_serial_send
 mov rax, qword [rel test_failed_count]
 call test_print_uint

 lea rsi, [rel test_msg_newline]
 call driver_serial_send

 cli
.halt:
 hlt
 jmp .halt

kernel_test_end:

TEST_SMP_HEAP_ITERATIONS equ 256
TEST_SMP_ATOMIC_PAGES equ 4
TEST_SMP_ATOMIC_ROUNDS equ 64

; AP-side allocator contention worker for the SMP selftest variant.
; Runs with interrupts disabled and never enters the task scheduler.
kernel_test_smp_worker:
 cld
 mov qword [rel test_smp_ready], 1
.wait_start:
 cmp qword [rel test_smp_start], 0
 je .wait_start

 mov qword [rel test_smp_running], 1
 xor r15d, r15d
.stress_loop:
 ; vary heap sizes to force splits, coalescing, and page return
 mov eax, r15d
 and eax, 3
 mov ecx, 0x20
 cmp eax, 1
 jne .size_2
 mov ecx, 0x300
.size_2:
 cmp eax, 2
 jne .size_3
 mov ecx, 0x1100
.size_3:
 cmp eax, 3
 jne .size_ready
 mov ecx, 0x40
.size_ready:
 call kernel_heap_alloc
 jc .stress_fail
 mov rbx, rdi
 mov r12, rcx

 mov eax, r15d
 and eax, 0x1F
 add al, 0x40
 mov r14b, al
 mov rdi, rbx
 mov rcx, r12
 mov al, r14b
 rep stosb
 mov rdi, rbx
 mov rcx, r12
 mov al, r14b
 cmp al, al
 repe scasb
 jne .stress_fail

 mov rdi, rbx
 call kernel_heap_free
 jc .stress_fail

 ; direct page allocation can reuse pages just released by the heap
 mov ecx, 1
 xor ebp, ebp
 call kernel_memory_alloc
 jc .stress_fail
 mov rbx, rdi

 mov eax, r15d
 and eax, 0x1F
 add al, 0xC0
 mov r14b, al
 mov rdi, rbx
 mov rcx, STATIC_PAGE_SIZE_byte
 mov al, r14b
 rep stosb
 mov rdi, rbx
 mov rcx, STATIC_PAGE_SIZE_byte
 mov al, r14b
 cmp al, al
 repe scasb
 jne .stress_fail

 mov rdi, rbx
 call kernel_memory_release_page
 jc .stress_fail

 inc r15
 inc qword [rel test_smp_worker_count]
 cmp qword [rel test_smp_stop], 0
 je .stress_loop

 mov qword [rel test_smp_done], 1
 cmp qword [rel test_smp_fail], 0
 jne .halt
 cmp qword [rel test_smp_abort], 0
 jne .halt

 ; both CPUs attempt to release the same range each round
 mov r15d, 1
.atomic_round:
 cmp r15d, TEST_SMP_ATOMIC_ROUNDS
 ja .atomic_done
 mov qword [rel test_smp_worker_ready], r15
.wait_bsp_ready:
 cmp qword [rel test_smp_abort], 0
 jne .halt
 cmp qword [rel test_smp_bsp_ready], r15
 jne .wait_bsp_ready
 mov rdi, qword [rel test_smp_range]
 mov ecx, TEST_SMP_ATOMIC_PAGES
 call kernel_memory_release
 setc al
 movzx eax, al
 mov qword [rel test_smp_worker_cf], rax
 mov qword [rel test_smp_worker_done], r15
 inc r15d
 jmp .atomic_round
.atomic_done:
 mov qword [rel test_smp_finish], 1
.halt:
 cli
 hlt
 jmp .halt
.stress_fail:
 mov qword [rel test_smp_fail], 1
 mov qword [rel test_smp_done], 1
 jmp .halt

; input:
;	rax - value 0..99
test_print_uint:
 push rax
 push rbx
 push rcx
 push rdx
 push r8

 mov rbx, 10
 xor edx, edx
 div rbx ; tens in rax, ones in rdx
 mov r8, rdx

 cmp rax, 0
 je .ones

 add al, '0'
 mov byte [rel test_number_buffer], al
 add r8b, '0'
 mov byte [rel test_number_buffer + 1], r8b
 mov byte [rel test_number_buffer + 2], 0
 lea rsi, [rel test_number_buffer]
 jmp .send

.ones:
 add r8b, '0'
 mov byte [rel test_number_buffer + 1], r8b
 mov byte [rel test_number_buffer + 2], 0
 lea rsi, [rel test_number_buffer + 1]

.send:
 call driver_serial_send

 pop r8
 pop rdx
 pop rcx
 pop rbx
 pop rax
 ret

; input:
;	rdi - page-aligned physical address
; output:
;	rsi - bitmap qword containing the page bit
;	rdx - bit index inside the qword
test_memory_bitmap_entry:
 push rax
 push rcx

 mov rax, rdi
 sub rax, KERNEL_BASE_address
 shr rax, STATIC_PAGE_SIZE_shift
 mov rdx, rax

 shr rax, STATIC_MULTIPLE_BY_64_shift
 shl rax, STATIC_MULTIPLE_BY_8_shift
 mov rsi, qword [rel kernel_memory_map_address]
 add rsi, rax

 and edx, STATIC_QWORD_SIZE_byte * 8 - 1

 pop rcx
 pop rax
 ret

; memory allocator and release validation
test_memory_alloc_release:
 cli

 ; free bitmap bits match the free and reserved counters
 mov rcx, qword [rel kernel_page_total_count]
 mov rsi, qword [rel kernel_memory_map_address]
 xor r8d, r8d
 xor r9d, r9d
.count_free:
 bt qword [rsi], r9
 jnc .next_free
 inc r8
.next_free:
 inc r9
 cmp r9, rcx
 jb .count_free
 mov rax, qword [rel kernel_page_free_count]
 add rax, qword [rel kernel_page_reserved_count]
 cmp r8, rax
 jne .fail

 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_free_before], rax

 ; a zero-page release is a successful no-op
 xor ecx, ecx
 xor edi, edi
 call kernel_memory_release
 jc .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; allocate four contiguous pages
 mov rcx, 4
 xor ebp, ebp
 call kernel_memory_alloc
 jc .fail
 test rdi, STATIC_PAGE_SIZE_byte - 1
 jnz .fail
 mov qword [rel test_area], rdi

 ; all four pages accounted
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 4
 cmp rax, rdx
 jne .fail

 ; touch each page
 mov rcx, 4
 mov al, 0xA5
.fill:
 mov byte [rdi], al
 mov byte [rdi + STATIC_PAGE_SIZE_byte - 1], al
 add rdi, STATIC_PAGE_SIZE_byte
 dec rcx
 jnz .fill

 ; unaligned release is rejected without partially freeing
 mov rdi, qword [rel test_area]
 inc rdi
 mov rcx, 4
 call kernel_memory_release
 jnc .fail

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 4
 cmp rax, rdx
 jne .fail

 ; aligned but out of range release is rejected
 mov rax, qword [rel kernel_page_total_count]
 shl rax, STATIC_PAGE_SIZE_shift
 add rax, KERNEL_BASE_address
 mov rdi, rax
 call kernel_memory_release_page
 jnc .fail

 ; release the valid range and verify counters
 mov rdi, qword [rel test_area]
 mov rcx, 4
 call kernel_memory_release
 jc .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; double release is rejected
 mov rdi, qword [rel test_area]
 mov rcx, 4
 call kernel_memory_release
 jnc .fail

 ; a range containing a free page fails atomically
 mov rcx, 2
 xor ebp, ebp
 call kernel_memory_alloc
 jc .fail
 mov qword [rel test_area], rdi

 lea rdi, [rdi + STATIC_PAGE_SIZE_byte]
 call kernel_memory_release_page
 jc .fail

 mov rdi, qword [rel test_area]
 mov rcx, 2
 call kernel_memory_release
 jnc .fail

 ; only the separately released page is free so far
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 ; the first page is untouched and can still be released
 mov rdi, qword [rel test_area]
 call kernel_memory_release_page
 jc .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; requesting more pages than available fails cleanly
 mov rcx, qword [rel kernel_page_free_count]
 inc rcx
 xor ebp, ebp
 call kernel_memory_alloc
 jnc .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; kernel heap allocation, reuse, coalescing, and page return
test_heap_alloc_free:
 cli

 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_free_before], rax

 ; the heap starts empty
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail

 ; zero and overflowing requests fail with the invalid error
 xor ecx, ecx
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov rcx, STATIC_MAX_unsigned
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov rcx, STATIC_MAX_unsigned - 0x0F
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov rcx, STATIC_MAX_unsigned - 0x100F
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail

 ; a request larger than RAM fails with memory_low and leaks nothing
 mov ecx, 0x40000000
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_low
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail

 ; three small blocks fit in one page-backed chunk
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0xA1
 mov byte [rdi + 0x1F], 0xA1

 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_b], rdi
 mov byte [rdi], 0xB2
 mov byte [rdi + 0x1F], 0xB2

 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_c], rdi
 mov byte [rdi], 0xC3
 mov byte [rdi + 0x1F], 0xC3

 mov rax, qword [rel test_heap_a]
 cmp rax, qword [rel test_heap_b]
 je .fail
 cmp rax, qword [rel test_heap_c]
 je .fail
 mov rdx, qword [rel test_heap_b]
 cmp rdx, qword [rel test_heap_c]
 je .fail

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 ; a freed middle block is reused without growing the heap
 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail

 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 cmp rdi, qword [rel test_heap_b]
 jne .fail
 mov qword [rel test_heap_b], rdi

 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0xA1
 jne .fail
 cmp byte [rdi + 0x1F], 0xA1
 jne .fail
 mov rdi, qword [rel test_heap_c]
 cmp byte [rdi], 0xC3
 jne .fail
 cmp byte [rdi + 0x1F], 0xC3
 jne .fail
 mov rdi, qword [rel test_heap_b]
 mov byte [rdi], 0xB2

 ; invalid, double, unaligned, and interior frees are rejected
 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jnc .fail
 mov rdi, qword [rel test_heap_a]
 inc rdi
 call kernel_heap_free
 jnc .fail
 mov rdi, qword [rel test_heap_a]
 add rdi, 0x10
 call kernel_heap_free
 jnc .fail
 mov rdi, qword [rel test_heap_a]
 sub rdi, 0x10
 call kernel_heap_free
 jnc .fail
 mov rdi, qword [rel test_heap_a]
 sub rdi, 0x20
 call kernel_heap_free
 jnc .fail
 xor edi, edi
 call kernel_heap_free
 jnc .fail

 ; failed frees leave live blocks and accounting intact
 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0xA1
 jne .fail
 cmp byte [rdi + 0x1F], 0xA1
 jne .fail
 mov rdi, qword [rel test_heap_c]
 cmp byte [rdi], 0xC3
 jne .fail
 cmp byte [rdi + 0x1F], 0xC3
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 ; freeing every block coalesces the chunk and returns its page
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_c]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; one-byte, unaligned, and 16-byte requests round to minimum blocks
 mov ecx, 0x01
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0xA6

 mov ecx, 0x0F
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_b], rdi
 mov byte [rdi], 0xB7
 mov byte [rdi + 0x0E], 0xB7

 mov ecx, 0x11
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_c], rdi
 mov byte [rdi], 0xC8
 mov byte [rdi + 0x10], 0xC8

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0xA6
 jne .fail
 mov rdi, qword [rel test_heap_b]
 cmp byte [rdi], 0xB7
 jne .fail
 cmp byte [rdi + 0x0E], 0xB7
 jne .fail
 mov rdi, qword [rel test_heap_c]
 cmp byte [rdi], 0xC8
 jne .fail
 cmp byte [rdi + 0x10], 0xC8
 jne .fail

 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_c]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; a 32-byte remainder is kept and reused without another page
 mov ecx, 0xFB0
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0x19
 mov byte [rdi + 0xFAF], 0x19

 mov ecx, 0x10
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_b], rdi
 mov byte [rdi], 0x2A
 mov byte [rdi + 0x0F], 0x2A

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0x19
 jne .fail
 cmp byte [rdi + 0xFAF], 0x19
 jne .fail
 mov rdi, qword [rel test_heap_b]
 cmp byte [rdi], 0x2A
 jne .fail
 cmp byte [rdi + 0x0F], 0x2A
 jne .fail

 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; a 16-byte remainder cannot form a block, so the tail is absorbed
 mov ecx, 0xFC0
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0x3B
 mov byte [rdi + 0xFBF], 0x3B

 mov ecx, 0x10
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_b], rdi
 mov byte [rdi], 0x4C
 mov byte [rdi + 0x0F], 0x4C

 ; no free block remains, so the second allocation took a fresh page
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 2
 cmp rax, rdx
 jne .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 je .fail

 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail
 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0x3B
 jne .fail
 cmp byte [rdi + 0xFBF], 0x3B
 jne .fail

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; freeing a block between two free neighbors merges both sides
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_b], rdi
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_c], rdi

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_c]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 je .fail

 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; a stale pointer inside a backward-merged free block is rejected
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_b], rdi
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_c], rdi

 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_c]
 call kernel_heap_free
 jc .fail

 mov rdi, qword [rel test_heap_c]
 call kernel_heap_free
 jnc .fail
 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jnc .fail

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; a smaller request splits a freed block and reuses its remainder
 mov ecx, 0x80
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov ecx, 0x10
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_b], rdi

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail

 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 cmp rdi, qword [rel test_heap_a]
 jne .fail
 mov qword [rel test_heap_c], rdi
 mov byte [rdi], 0x5D
 mov byte [rdi + 0x1F], 0x5D

 mov ecx, 0x50
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0x6E
 mov byte [rdi + 0x4F], 0x6E

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 mov rdi, qword [rel test_heap_c]
 cmp byte [rdi], 0x5D
 jne .fail
 cmp byte [rdi + 0x1F], 0x5D
 jne .fail
 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0x6E
 jne .fail
 cmp byte [rdi + 0x4F], 0x6E
 jne .fail

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_c]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 mov rdi, KERNEL_BASE_address
 call kernel_heap_free
 jnc .fail

 ; a large allocation gets its own multi-page chunk
 mov ecx, 0x10
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov ecx, 5000
 call kernel_heap_alloc
 jc .fail
 test rdi, 0x0F
 jnz .fail
 mov qword [rel test_heap_b], rdi
 mov byte [rdi], 0x5A
 mov byte [rdi + 4999], 0xA5

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 3
 cmp rax, rdx
 jne .fail

 ; freeing the older chunk returns only that chunk's page
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_b]
 cmp byte [rdi], 0x5A
 jne .fail
 cmp byte [rdi + 4999], 0xA5
 jne .fail

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 2
 cmp rax, rdx
 jne .fail

 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; freeing the head chunk keeps its successor linked
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0x7C
 mov byte [rdi + 0x1F], 0x7C
 mov ecx, 5000
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_b], rdi
 mov byte [rdi], 0x8D
 mov byte [rdi + 4999], 0x8D

 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 je .fail
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail
 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0x7C
 jne .fail
 cmp byte [rdi + 0x1F], 0x7C
 jne .fail

 ; the surviving chunk serves a small allocation without a new page
 mov ecx, 0x10
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_c], rdi
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 mov rdi, qword [rel test_heap_c]
 call kernel_heap_free
 jc .fail
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; repeated full-chunk allocate/free cycles keep accounting stable
 mov ebp, 16
.stress_alloc:
 mov ecx, 0x30
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0x5A
 mov byte [rdi + 0x2F], 0xA5
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 dec ebp
 jnz .stress_alloc

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; successful allocation preserves all registers except rax and rdi
 mov rbx, 0x22
 mov rdx, 0x44
 mov rsi, 0x55
 mov rbp, 0x66
 mov r8, 0x77
 mov r9, 0x88
 mov r10, 0x99
 mov r11, 0xAA
 mov r12, 0xBB
 mov r13, 0xCC
 mov r14, 0xDD
 mov r15, 0xEE
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 cmp rbx, 0x22
 jne .fail
 cmp rcx, 0x20
 jne .fail
 cmp rdx, 0x44
 jne .fail
 cmp rsi, 0x55
 jne .fail
 cmp rbp, 0x66
 jne .fail
 cmp r8, 0x77
 jne .fail
 cmp r9, 0x88
 jne .fail
 cmp r10, 0x99
 jne .fail
 cmp r11, 0xAA
 jne .fail
 cmp r12, 0xBB
 jne .fail
 cmp r13, 0xCC
 jne .fail
 cmp r14, 0xDD
 jne .fail
 cmp r15, 0xEE
 jne .fail

 ; free preserves every general purpose register
 mov rax, 0x11
 mov rbx, 0x22
 mov rcx, 0x33
 mov rdx, 0x44
 mov rsi, 0x55
 mov rbp, 0x66
 mov r8, 0x77
 mov r9, 0x88
 mov r10, 0x99
 mov r11, 0xAA
 mov r12, 0xBB
 mov r13, 0xCC
 mov r14, 0xDD
 mov r15, 0xEE
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp rax, 0x11
 jne .fail
 cmp rbx, 0x22
 jne .fail
 cmp rcx, 0x33
 jne .fail
 cmp rdx, 0x44
 jne .fail
 cmp rsi, 0x55
 jne .fail
 cmp rbp, 0x66
 jne .fail
 cmp rdi, qword [rel test_heap_a]
 jne .fail
 cmp r8, 0x77
 jne .fail
 cmp r9, 0x88
 jne .fail
 cmp r10, 0x99
 jne .fail
 cmp r11, 0xAA
 jne .fail
 cmp r12, 0xBB
 jne .fail
 cmp r13, 0xCC
 jne .fail
 cmp r14, 0xDD
 jne .fail
 cmp r15, 0xEE
 jne .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; failed growth with an existing chunk leaves it intact
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0x6B
 mov byte [rdi + 0x1F], 0x6B

 mov ecx, 0x40000000
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_low
 jne .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 je .fail
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail
 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0x6B
 jne .fail
 cmp byte [rdi + 0x1F], 0x6B
 jne .fail

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; failed whole-chunk release relinks a head chunk unchanged
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0x7C
 mov byte [rdi + 0x1F], 0x7C

 mov rdi, qword [rel test_heap_a]
 sub rdi, KERNEL_HEAP_BLOCK_HEADER_byte + KERNEL_HEAP_CHUNK_HEADER_byte
 call test_memory_bitmap_entry
 lock bts qword [rsi], rdx
 jc .fail

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jnc .fail
 mov rax, qword [rel test_heap_a]
 sub rax, KERNEL_HEAP_BLOCK_HEADER_byte + KERNEL_HEAP_CHUNK_HEADER_byte
 cmp qword [rel kernel_heap_chunk_head], rax
 jne .fail
 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0x7C
 jne .fail
 cmp byte [rdi + 0x1F], 0x7C
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 mov rdi, qword [rel test_heap_a]
 sub rdi, KERNEL_HEAP_BLOCK_HEADER_byte + KERNEL_HEAP_CHUNK_HEADER_byte
 call test_memory_bitmap_entry
 lock btr qword [rsi], rdx
 jnc .fail

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; failed whole-chunk release relinks a non-head chunk unchanged
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov byte [rdi], 0x8D
 mov byte [rdi + 0x1F], 0x8D

 mov ecx, 5000
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_b], rdi
 mov byte [rdi], 0x9E
 mov byte [rdi + 4999], 0x9E

 mov rax, qword [rel test_heap_a]
 sub rax, KERNEL_HEAP_BLOCK_HEADER_byte + KERNEL_HEAP_CHUNK_HEADER_byte
 mov rdx, qword [rel kernel_heap_chunk_head]
 cmp qword [rdx], rax
 jne .fail

 mov rdi, rax
 call test_memory_bitmap_entry
 lock bts qword [rsi], rdx
 jc .fail

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jnc .fail
 mov rax, qword [rel test_heap_a]
 sub rax, KERNEL_HEAP_BLOCK_HEADER_byte + KERNEL_HEAP_CHUNK_HEADER_byte
 mov rdx, qword [rel kernel_heap_chunk_head]
 cmp qword [rdx], rax
 jne .fail
 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0x8D
 jne .fail
 cmp byte [rdi + 0x1F], 0x8D
 jne .fail
 mov rdi, qword [rel test_heap_b]
 cmp byte [rdi], 0x9E
 jne .fail
 cmp byte [rdi + 4999], 0x9E
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 3
 cmp rax, rdx
 jne .fail

 mov rax, qword [rel test_heap_a]
 sub rax, KERNEL_HEAP_BLOCK_HEADER_byte + KERNEL_HEAP_CHUNK_HEADER_byte
 mov rdi, rax
 call test_memory_bitmap_entry
 lock btr qword [rsi], rdx
 jnc .fail

 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 mov rdx, qword [rel kernel_heap_chunk_head]
 test rdx, rdx
 jz .fail
 cmp qword [rdx], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 2
 cmp rax, rdx
 jne .fail

 mov rdi, qword [rel test_heap_b]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; malformed heap metadata is rejected without hanging or mutating state
 mov ecx, 0x20
 call kernel_heap_alloc
 jc .fail
 mov qword [rel test_heap_a], rdi
 mov rdx, rdi
 sub rdx, KERNEL_HEAP_BLOCK_HEADER_byte + KERNEL_HEAP_CHUNK_HEADER_byte
 mov qword [rel test_heap_chunk], rdx
 mov byte [rdi], 0xE1

 ; a zero block size must not loop or write outside the chunk
 lea rsi, [rdi - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rsi + STATIC_QWORD_SIZE_byte]
 mov qword [rel test_heap_saved], rax
 mov qword [rsi + STATIC_QWORD_SIZE_byte], 0

 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jnc .fail

 mov rdi, qword [rel test_heap_a]
 cmp byte [rdi], 0xE1
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail
 mov rax, qword [rel test_heap_chunk]
 cmp qword [rel kernel_heap_chunk_head], rax
 jne .fail
 lea rsi, [rdi - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rel test_heap_saved]
 mov qword [rsi + STATIC_QWORD_SIZE_byte], rax

 ; invalid chunk page counts are rejected
 mov r8, qword [rel test_heap_chunk]
 mov rax, qword [r8 + STATIC_QWORD_SIZE_byte]
 mov qword [rel test_heap_saved], rax
 mov qword [r8 + STATIC_QWORD_SIZE_byte], 0
 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov r8, qword [rel test_heap_chunk]
 mov rax, qword [rel kernel_page_total_count]
 inc rax
 mov qword [r8 + STATIC_QWORD_SIZE_byte], rax
 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov r8, qword [rel test_heap_chunk]
 mov rax, qword [rel test_heap_saved]
 mov qword [r8 + STATIC_QWORD_SIZE_byte], rax

 ; cyclic and misaligned next pointers are rejected
 mov r8, qword [rel test_heap_chunk]
 mov rax, qword [r8]
 mov qword [rel test_heap_saved], rax
 mov qword [r8], r8
 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov r8, qword [rel test_heap_chunk]
 lea rax, [r8 + 1]
 mov qword [r8], rax
 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov r8, qword [rel test_heap_chunk]
 mov rax, qword [rel test_heap_saved]
 mov qword [r8], rax

 ; a mismatched previous-block size is rejected
 mov rdi, qword [rel test_heap_a]
 lea rsi, [rdi - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rsi]
 mov qword [rel test_heap_saved], rax
 mov qword [rsi], 0x10
 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jnc .fail

 mov rdi, qword [rel test_heap_a]
 lea rsi, [rdi - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rel test_heap_saved]
 mov qword [rsi], rax

 ; a corrupted sentinel is rejected
 mov r8, qword [rel test_heap_chunk]
 lea rsi, [r8 + STATIC_PAGE_SIZE_byte - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rsi + STATIC_QWORD_SIZE_byte]
 mov qword [rel test_heap_saved], rax
 mov qword [rsi + STATIC_QWORD_SIZE_byte], 0
 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail
 mov r8, qword [rel test_heap_chunk]
 lea rsi, [r8 + STATIC_PAGE_SIZE_byte - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rel test_heap_saved]
 mov qword [rsi + STATIC_QWORD_SIZE_byte], rax

 mov rax, qword [rsi]
 mov qword [rel test_heap_saved], rax
 mov qword [rsi], 0
 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail
 mov r8, qword [rel test_heap_chunk]
 lea rsi, [r8 + STATIC_PAGE_SIZE_byte - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rel test_heap_saved]
 mov qword [rsi], rax

 ; a zero-sized free block is rejected before carving can use it
 mov rdi, qword [rel test_heap_a]
 lea rsi, [rdi - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rsi + STATIC_QWORD_SIZE_byte]
 and rax, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)
 add rsi, rax
 mov rax, qword [rsi + STATIC_QWORD_SIZE_byte]
 mov qword [rel test_heap_saved], rax
 mov qword [rsi + STATIC_QWORD_SIZE_byte], 0
 mov ecx, 0x10
 call kernel_heap_alloc
 jnc .fail
 cmp rax, KERNEL_ERROR_memory_invalid
 jne .fail

 mov rdi, qword [rel test_heap_a]
 lea rsi, [rdi - KERNEL_HEAP_BLOCK_HEADER_byte]
 mov rax, qword [rsi + STATIC_QWORD_SIZE_byte]
 and rax, ~(KERNEL_HEAP_ALIGNMENT_byte - 1)
 add rsi, rax
 mov rax, qword [rel test_heap_saved]
 mov qword [rsi + STATIC_QWORD_SIZE_byte], rax

 ; a pointer to the sentinel is not a valid allocation
 mov rdi, qword [rel test_heap_chunk]
 add rdi, STATIC_PAGE_SIZE_byte
 call kernel_heap_free
 jnc .fail

 ; restored metadata frees cleanly
 mov rdi, qword [rel test_heap_a]
 call kernel_heap_free
 jc .fail
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 ; on SMP test boots, contend the allocator with the AP worker
 cmp word [rel kernel_apic_count], 1
 jbe .smp_done
 cld
.wait_smp_ready:
 cmp qword [rel test_smp_ready], 0
 je .wait_smp_ready
 mov qword [rel test_smp_start], 1
.wait_smp_running:
 cmp qword [rel test_smp_running], 0
 je .wait_smp_running

 mov r15d, TEST_SMP_HEAP_ITERATIONS
.smp_heap_loop:
 mov eax, r15d
 and eax, 3
 mov ecx, 0x20
 cmp eax, 1
 jne .smp_size_2
 mov ecx, 0x300
.smp_size_2:
 cmp eax, 2
 jne .smp_size_3
 mov ecx, 0x1100
.smp_size_3:
 cmp eax, 3
 jne .smp_size_ready
 mov ecx, 0x40
.smp_size_ready:
 call kernel_heap_alloc
 jc .smp_abort
 mov rbx, rdi
 mov r12, rcx

 mov eax, r15d
 and eax, 0x1F
 add al, 0x80
 mov r14b, al
 mov rdi, rbx
 mov rcx, r12
 mov al, r14b
 rep stosb
 mov rdi, rbx
 mov rcx, r12
 mov al, r14b
 cmp al, al
 repe scasb
 jne .smp_abort

 mov rdi, rbx
 call kernel_heap_free
 jc .smp_abort
 dec r15d
 jnz .smp_heap_loop

 mov qword [rel test_smp_stop], 1
.wait_smp_done:
 cmp qword [rel test_smp_done], 0
 je .wait_smp_done
 cmp qword [rel test_smp_fail], 0
 jne .smp_abort
 cmp qword [rel test_smp_worker_count], 0
 je .smp_abort
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .smp_abort
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .smp_abort

 ; both CPUs race the same range release each round
 mov r15d, 1
.smp_atomic_round:
 cmp r15d, TEST_SMP_ATOMIC_ROUNDS
 ja .smp_atomic_done
 mov ecx, TEST_SMP_ATOMIC_PAGES
 xor ebp, ebp
 call kernel_memory_alloc
 jc .smp_abort
 mov qword [rel test_smp_range], rdi
 mov qword [rel test_smp_bsp_ready], r15
.wait_smp_worker_ready:
 cmp qword [rel test_smp_worker_ready], r15
 jne .wait_smp_worker_ready
 mov rdi, qword [rel test_smp_range]
 mov ecx, TEST_SMP_ATOMIC_PAGES
 call kernel_memory_release
 setc al
 movzx eax, al
 mov r14d, eax
.wait_smp_worker_done:
 cmp qword [rel test_smp_worker_done], r15
 jne .wait_smp_worker_done
 mov rax, qword [rel test_smp_worker_cf]
 add rax, r14
 cmp rax, 1
 jne .smp_abort
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .smp_abort
 inc r15d
 jmp .smp_atomic_round
.smp_atomic_done:
.wait_smp_finish:
 cmp qword [rel test_smp_finish], 0
 je .wait_smp_finish
 cmp qword [rel kernel_heap_chunk_head], STATIC_EMPTY
 jne .fail
 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail
 jmp .smp_done
.smp_abort:
 mov qword [rel test_smp_abort], 1
 mov qword [rel test_smp_stop], 1
.wait_smp_abort_done:
 cmp qword [rel test_smp_done], 0
 je .wait_smp_abort_done
 jmp .fail
.smp_done:

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; reserved page accounting and use
test_page_reserve_release:
 cli

 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_free_before], rax
 mov rax, qword [rel kernel_page_reserved_count]
 mov qword [rel test_reserved_before], rax

 ; reserve three pages
 mov rcx, 3
 call kernel_page_secure
 jc .fail

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 3
 cmp rax, rdx
 jne .fail

 mov rax, qword [rel kernel_page_reserved_count]
 mov rdx, qword [rel test_reserved_before]
 add rdx, 3
 cmp rax, rdx
 jne .fail

 ; consume one reserved page
 mov rcx, 1
 mov rbp, 1
 call kernel_memory_alloc
 jc .fail
 mov qword [rel test_area], rdi

 mov rax, qword [rel kernel_page_reserved_count]
 mov rdx, qword [rel test_reserved_before]
 add rdx, 2
 cmp rax, rdx
 jne .fail

 ; release it back to the free pool
 mov rdi, qword [rel test_area]
 call kernel_memory_release_page
 jc .fail

 ; return the two remaining reserved pages
 mov rcx, 2
 call kernel_page_release_reserved

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 3
 add rdx, 1
 add rdx, 2
 cmp rax, rdx
 jne .fail

 mov rax, qword [rel kernel_page_reserved_count]
 cmp rax, qword [rel test_reserved_before]
 jne .fail

 ; absurd reservation request fails and leaves counters intact
 mov rcx, qword [rel kernel_page_free_count]
 add rcx, 0x1000
 call kernel_page_secure
 jnc .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; map logical pages in a temporary PML4 and purge them
test_page_map_purge:
 cli

 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_free_before], rax
 mov rax, qword [rel kernel_page_paged_count]
 mov qword [rel test_paged_before], rax

 ; temporary PML4 table
 xor ebp, ebp
 call kernel_memory_alloc_page
 jc .fail
 mov qword [rel test_page_table], rdi
 call kernel_page_drain

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 ; map two pages at 2 MiB in the temporary table
 mov rax, 0x00200000
 mov bx, KERNEL_PAGE_FLAG_available | KERNEL_PAGE_FLAG_write | KERNEL_PAGE_FLAG_user
 mov rcx, 2
 mov r11, qword [rel test_page_table]
 call kernel_page_map_logical
 jc .fail

 ; three page-table pages and two data pages were taken
 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 sub rdx, 6
 cmp rax, rdx
 jne .fail

 mov rax, qword [rel kernel_page_paged_count]
 mov rdx, qword [rel test_paged_before]
 add rdx, 3
 cmp rax, rdx
 jne .fail

 ; verify both PML1 records are populated with the requested flags
 mov rax, 0x00200000
 mov r11, qword [rel test_page_table]
 call kernel_page_convert
 mov rax, qword [r8]
 test eax, KERNEL_PAGE_FLAG_available | KERNEL_PAGE_FLAG_write | KERNEL_PAGE_FLAG_user
 jz .fail
 cmp qword [r8 + STATIC_QWORD_SIZE_byte], 0
 je .fail

 ; purge the PML4 record starting at 2 MiB
 mov rax, 0x00200000
 mov rcx, 1
 mov r11, qword [rel test_page_table]
 call kernel_page_purge

 ; verify the temporary PML4 record was cleared and counters restored
 mov rax, qword [rel test_page_table]
 cmp qword [rax], 0
 jne .fail

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 mov rax, qword [rel kernel_page_paged_count]
 cmp rax, qword [rel test_paged_before]
 jne .fail

 ; release the temporary PML4 page itself
 mov rdi, qword [rel test_page_table]
 call kernel_memory_release_page
 jc .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; user buffer validation against a temporary process page table
test_page_user_validate:
 cli

 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_free_before], rax

 ; temporary PML4 table
 xor ebp, ebp
 call kernel_memory_alloc_page
 jc .fail
 mov qword [rel test_page_table], rdi
 call kernel_page_drain

 ; first page is user readable only, second page is writable
 mov rax, SOFTWARE_BASE_address
 mov bx, KERNEL_PAGE_FLAG_available | KERNEL_PAGE_FLAG_user
 mov rcx, 1
 mov r11, qword [rel test_page_table]
 call kernel_page_map_logical
 jc .fail

 mov rax, SOFTWARE_BASE_address + STATIC_PAGE_SIZE_byte
 mov bx, KERNEL_PAGE_FLAG_available | KERNEL_PAGE_FLAG_user | KERNEL_PAGE_FLAG_write
 mov rcx, 1
 mov r11, qword [rel test_page_table]
 call kernel_page_map_logical
 jc .fail

 ; keep the running task stack and the kernel mapped while the temporary table is active
 call kernel_task_active
 jz .fail
 mov qword [rel test_task_pointer], rdi
 mov rax, qword [rdi + KERNEL_TASK_STRUCTURE.flags]
 mov qword [rel test_saved_flags], rax
 and qword [rdi + KERNEL_TASK_STRUCTURE.flags], ~KERNEL_TASK_FLAG_service

 mov rsi, qword [rdi + KERNEL_TASK_STRUCTURE.cr3]
 mov rdi, qword [rel test_page_table]
 call kernel_page_merge

 mov rax, cr3
 mov qword [rel test_saved_cr3], rax
 mov rax, qword [rel test_page_table]
 mov cr3, rax

 ; read spanning the read-only and writable pages is allowed
 mov rdi, SOFTWARE_BASE_address + STATIC_PAGE_SIZE_byte - 0x20
 mov rcx, 0x40
 xor r8d, r8d
 call kernel_page_user_validate
 jc .fail_service_cleared

 ; writing the writable page is allowed
 mov rdi, SOFTWARE_BASE_address + STATIC_PAGE_SIZE_byte
 mov rcx, 0x40
 mov r8d, 1
 call kernel_page_user_validate
 jc .fail_service_cleared

 ; writing the read-only page is rejected
 mov rdi, SOFTWARE_BASE_address
 mov rcx, 0x40
 mov r8d, 1
 call kernel_page_user_validate
 jnc .fail_service_cleared

 ; writing a range that starts in the read-only page is rejected
 mov rdi, SOFTWARE_BASE_address + STATIC_PAGE_SIZE_byte - 0x20
 mov rcx, 0x40
 mov r8d, 1
 call kernel_page_user_validate
 jnc .fail_service_cleared

 ; unmapped pages and ranges outside the user areas are rejected
 mov rdi, SOFTWARE_BASE_address + STATIC_PAGE_SIZE_byte * 0x02
 mov rcx, 0x10
 xor r8d, r8d
 call kernel_page_user_validate
 jnc .fail_service_cleared

 mov rdi, SOFTWARE_BASE_address - 0x01
 mov rcx, 0x01
 call kernel_page_user_validate
 jnc .fail_service_cleared

 mov rdi, SOFTWARE_STACK_pointer
 mov rcx, 0x10
 call kernel_page_user_validate
 jnc .fail_service_cleared

 mov rdi, KERNEL_BASE_address
 mov rcx, 0x10
 call kernel_page_user_validate
 jnc .fail_service_cleared

 ; empty and wrap-around ranges are rejected
 mov rdi, SOFTWARE_BASE_address
 mov rcx, 0
 call kernel_page_user_validate
 jnc .fail_service_cleared

 mov rdi, 0xFFFFFFFFFFFFFFF0
 mov rcx, 0x20
 call kernel_page_user_validate
 jnc .fail_service_cleared

 ; restore the task state and address space
 mov rdi, qword [rel test_task_pointer]
 mov rax, qword [rel test_saved_flags]
 mov qword [rdi + KERNEL_TASK_STRUCTURE.flags], rax
 mov rax, qword [rel test_saved_cr3]
 mov cr3, rax

 ; free the temporary page table and verify the allocator counters
 mov rax, SOFTWARE_BASE_address
 mov rcx, 1
 mov r11, qword [rel test_page_table]
 call kernel_page_purge
 jc .fail

 mov rdi, qword [rel test_page_table]
 call kernel_memory_release_page
 jc .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 sti
 xor eax, eax
 ret

.fail_service_cleared:
 mov rdi, qword [rel test_task_pointer]
 or qword [rdi + KERNEL_TASK_STRUCTURE.flags], KERNEL_TASK_FLAG_service
.fail_switched:
 mov rax, qword [rel test_saved_cr3]
 mov cr3, rax
.fail:
 sti
 mov eax, 1
 ret

; VFS file and directory operations
test_vfs_file_roundtrip:
 cli
 cld
 macro_lock kernel_vfs_semaphore, 0

 ; resolve and create /var/lunatest_file
 mov rcx, test_vfs_file_path_end - test_vfs_file_path
 lea rsi, [rel test_vfs_file_path]
 call kernel_vfs_path_resolve
 jc .fail_unlock
 test rdi, rdi
 jz .fail_unlock
 test rcx, rcx
 jz .fail_unlock
 mov qword [rel test_vfs_parent], rdi
 mov qword [rel test_vfs_leaf], rsi
 mov qword [rel test_vfs_leaf_len], rcx

 mov rdi, qword [rel test_vfs_parent]
 mov rsi, qword [rel test_vfs_leaf]
 mov rcx, qword [rel test_vfs_leaf_len]
 mov dl, KERNEL_VFS_FILE_TYPE_regular_file
 call kernel_vfs_file_touch
 jc .fail_unlock
 test rdi, rdi
 jz .fail_unlock
 mov qword [rel test_vfs_knot], rdi

 ; creating the same file again reports exists
 mov rdi, qword [rel test_vfs_parent]
 mov rsi, qword [rel test_vfs_leaf]
 mov rcx, qword [rel test_vfs_leaf_len]
 mov dl, KERNEL_VFS_FILE_TYPE_regular_file
 call kernel_vfs_file_touch
 jnc .fail_unlock
 cmp rax, KERNEL_VFS_ERROR_FILE_exists
 jne .fail_unlock

 ; write the initial small payload
 mov rcx, test_vfs_initial_data_end - test_vfs_initial_data
 lea rsi, [rel test_vfs_initial_data]
 mov rdi, qword [rel test_vfs_knot]
 call kernel_vfs_file_write
 jc .fail_unlock

 mov rax, qword [rel test_vfs_knot]
 test byte [rax + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_regular_file
 jz .fail_unlock
 mov rcx, test_vfs_initial_data_end - test_vfs_initial_data
 cmp qword [rax + KERNEL_VFS_STRUCTURE_KNOT.size], rcx
 jne .fail_unlock

 ; append enough data to span a second block
 mov rcx, test_vfs_append_data_end - test_vfs_append_data
 lea rsi, [rel test_vfs_append_data]
 mov rdi, qword [rel test_vfs_knot]
 call kernel_vfs_file_append
 jc .fail_unlock

 mov rax, qword [rel test_vfs_knot]
 mov rcx, test_vfs_initial_data_end - test_vfs_initial_data
 add rcx, test_vfs_append_data_end - test_vfs_append_data
 cmp qword [rax + KERNEL_VFS_STRUCTURE_KNOT.size], rcx
 jne .fail_unlock

 ; find returns the same knot
 mov rdi, qword [rel test_vfs_parent]
 mov rsi, qword [rel test_vfs_leaf]
 mov rcx, qword [rel test_vfs_leaf_len]
 call kernel_vfs_file_find
 jc .fail_unlock
 cmp rdi, qword [rel test_vfs_knot]
 jne .fail_unlock

 ; read the whole multi-block file back
 mov rsi, rdi
 lea rdi, [rel test_vfs_read_buf]
 call kernel_vfs_file_read
 mov rax, test_vfs_initial_data_end - test_vfs_initial_data
 add rax, test_vfs_append_data_end - test_vfs_append_data
 cmp rcx, rax
 jne .fail_unlock

 cld
 lea rsi, [rel test_vfs_initial_data]
 lea rdi, [rel test_vfs_read_buf]
 mov rcx, test_vfs_initial_data_end - test_vfs_initial_data
 repe cmpsb
 jne .fail_unlock

 cld
 lea rsi, [rel test_vfs_append_data]
 lea rdi, [rel test_vfs_read_buf]
 add rdi, test_vfs_initial_data_end - test_vfs_initial_data
 mov rcx, test_vfs_append_data_end - test_vfs_append_data
 repe cmpsb
 jne .fail_unlock

 ; zero-length write truncates and releases data blocks
 xor ecx, ecx
 lea rsi, [rel test_vfs_initial_data]
 mov rdi, qword [rel test_vfs_knot]
 call kernel_vfs_file_write
 jc .fail_unlock
 mov rax, qword [rel test_vfs_knot]
 cmp qword [rax + KERNEL_VFS_STRUCTURE_KNOT.size], 0
 jne .fail_unlock
 cmp qword [rax + KERNEL_VFS_STRUCTURE_KNOT.data], 0
 jne .fail_unlock

 ; remove the file
 mov rdi, qword [rel test_vfs_parent]
 mov rsi, qword [rel test_vfs_leaf]
 mov rcx, qword [rel test_vfs_leaf_len]
 mov dl, KERNEL_VFS_REMOVE_MODE_file
 call kernel_vfs_file_remove
 jc .fail_unlock

 mov rdi, qword [rel test_vfs_parent]
 mov rsi, qword [rel test_vfs_leaf]
 mov rcx, qword [rel test_vfs_leaf_len]
 call kernel_vfs_file_find
 jnc .fail_unlock
 cmp rax, KERNEL_ERROR_vfs_file_not_found
 jne .fail_unlock

 ; create a directory and a file inside it
 mov rcx, test_vfs_dir_path_end - test_vfs_dir_path
 lea rsi, [rel test_vfs_dir_path]
 call kernel_vfs_path_resolve
 jc .fail_unlock
 mov qword [rel test_vfs_dir_parent], rdi
 mov qword [rel test_vfs_dir_leaf], rsi
 mov qword [rel test_vfs_dir_leaf_len], rcx

 mov rdi, qword [rel test_vfs_dir_parent]
 mov rsi, qword [rel test_vfs_dir_leaf]
 mov rcx, qword [rel test_vfs_dir_leaf_len]
 mov dl, KERNEL_VFS_FILE_TYPE_directory
 call kernel_vfs_file_touch
 jc .fail_unlock
 mov qword [rel test_vfs_dir_knot], rdi
 test byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_directory
 jz .fail_unlock
 cmp qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data], 0
 je .fail_unlock

 mov rcx, test_vfs_inner_path_end - test_vfs_inner_path
 lea rsi, [rel test_vfs_inner_path]
 call kernel_vfs_path_resolve
 jc .fail_unlock
 cmp rdi, qword [rel test_vfs_dir_knot]
 jne .fail_unlock
 mov qword [rel test_vfs_inner_parent], rdi
 mov qword [rel test_vfs_inner_leaf], rsi
 mov qword [rel test_vfs_inner_leaf_len], rcx

 mov rdi, qword [rel test_vfs_inner_parent]
 mov rsi, qword [rel test_vfs_inner_leaf]
 mov rcx, qword [rel test_vfs_inner_leaf_len]
 mov dl, KERNEL_VFS_FILE_TYPE_regular_file
 call kernel_vfs_file_touch
 jc .fail_unlock
 mov qword [rel test_vfs_knot], rdi

 mov rcx, test_vfs_initial_data_end - test_vfs_initial_data
 lea rsi, [rel test_vfs_initial_data]
 mov rdi, qword [rel test_vfs_knot]
 call kernel_vfs_file_write
 jc .fail_unlock

 ; remove inner file
 mov rdi, qword [rel test_vfs_inner_parent]
 mov rsi, qword [rel test_vfs_inner_leaf]
 mov rcx, qword [rel test_vfs_inner_leaf_len]
 mov dl, KERNEL_VFS_REMOVE_MODE_file
 call kernel_vfs_file_remove
 jc .fail_unlock

 ; remove now-empty directory
 mov rdi, qword [rel test_vfs_dir_parent]
 mov rsi, qword [rel test_vfs_dir_leaf]
 mov rcx, qword [rel test_vfs_dir_leaf_len]
 mov dl, KERNEL_VFS_REMOVE_MODE_empty_directory
 call kernel_vfs_file_remove
 jc .fail_unlock

 mov rdi, qword [rel test_vfs_dir_parent]
 mov rsi, qword [rel test_vfs_dir_leaf]
 mov rcx, qword [rel test_vfs_dir_leaf_len]
 call kernel_vfs_file_find
 jnc .fail_unlock

 macro_unlock kernel_vfs_semaphore, 0
 sti
 xor eax, eax
 ret
.fail_unlock:
 macro_unlock kernel_vfs_semaphore, 0
 sti
 mov eax, 1
 ret

; IPC ordering, owned payload pages, inline template, and expiry cleanup
test_ipc_order_ownership_expiry:
 cld
 ; make sure the RTC uptime is usable for expiry comparisons
.wait_tick:
 cmp qword [rel driver_rtc_microtime], 1
 jae .tick_ready
 sti
 jmp .wait_tick
.tick_ready:
 cli

 call kernel_task_active_pid
 mov qword [rel test_ipc_pid], rax

 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_ipc_free_before], rax
 mov rax, qword [rel kernel_ipc_entry_count]
 mov qword [rel test_ipc_entry_before], rax

 ; reject a payload larger than one page without leaking
 mov rbx, qword [rel test_ipc_pid]
 mov rcx, STATIC_PAGE_SIZE_byte + 1
 lea rsi, [rel test_ipc_payload_a]
 call kernel_ipc_insert
 jnc .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_ipc_free_before]
 jne .fail
 mov rax, qword [rel kernel_ipc_entry_count]
 cmp rax, qword [rel test_ipc_entry_before]
 jne .fail

 ; inline template message
 mov byte [rel test_ipc_inline + KERNEL_IPC_STRUCTURE.type], KERNEL_IPC_TYPE_INTERNAL
 mov rax, 0x1122334455667788
 mov qword [rel test_ipc_inline + KERNEL_IPC_STRUCTURE.data], rax
 mov rax, 0x99AABBCCDDEEFF00
 mov qword [rel test_ipc_inline + KERNEL_IPC_STRUCTURE.data + STATIC_QWORD_SIZE_byte], rax

 mov rbx, qword [rel test_ipc_pid]
 xor ecx, ecx
 lea rsi, [rel test_ipc_inline]
 call kernel_ipc_insert
 jc .fail

 lea rdi, [rel test_ipc_recv]
 call kernel_ipc_receive
 jc .fail

 cmp byte [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.type], KERNEL_IPC_TYPE_INTERNAL
 jne .fail
 cmp byte [rel test_ipc_recv + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_clear
 jne .fail
 ; inline data overlaps the size/pointer words, so only flag_owned marks ownership
 mov rax, qword [rel test_ipc_inline + KERNEL_IPC_STRUCTURE.data]
 cmp qword [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.data], rax
 jne .fail
 mov rax, qword [rel test_ipc_inline + KERNEL_IPC_STRUCTURE.data + STATIC_QWORD_SIZE_byte]
 cmp qword [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.data + STATIC_QWORD_SIZE_byte], rax
 jne .fail
 mov rax, qword [rel test_ipc_pid]
 cmp qword [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.pid_source], rax
 jne .fail
 cmp qword [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.pid_destination], rax
 jne .fail

 ; two owned payload messages queued before either is received
 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_ipc_free_before], rax

 mov rbx, qword [rel test_ipc_pid]
 mov rcx, 8
 lea rsi, [rel test_ipc_payload_a]
 call kernel_ipc_insert
 jc .fail

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_ipc_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 mov rbx, qword [rel test_ipc_pid]
 mov rcx, 8
 lea rsi, [rel test_ipc_payload_b]
 call kernel_ipc_insert
 jc .fail

 ; first receive returns message A
 lea rdi, [rel test_ipc_recv]
 call kernel_ipc_receive
 jc .fail
 cmp qword [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.size], 8
 jne .fail
 cmp byte [rel test_ipc_recv + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_set
 jne .fail
 mov rsi, qword [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.pointer]
 test rsi, rsi
 jz .fail
 test rsi, STATIC_PAGE_SIZE_byte - 1
 jnz .fail
 mov rax, qword [rel test_ipc_payload_a]
 cmp qword [rsi], rax
 jne .fail
 mov rdi, rsi
 call kernel_memory_release_page
 jc .fail

 ; second receive returns message B
 lea rdi, [rel test_ipc_recv]
 call kernel_ipc_receive
 jc .fail
 cmp qword [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.size], 8
 jne .fail
 cmp byte [rel test_ipc_recv + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_set
 jne .fail
 mov rsi, qword [rel test_ipc_recv + KERNEL_IPC_STRUCTURE.pointer]
 test rsi, rsi
 jz .fail
 test rsi, STATIC_PAGE_SIZE_byte - 1
 jnz .fail
 mov rax, qword [rel test_ipc_payload_b]
 cmp qword [rsi], rax
 jne .fail
 mov rdi, rsi
 call kernel_memory_release_page
 jc .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_ipc_free_before]
 jne .fail
 mov rax, qword [rel kernel_ipc_entry_count]
 cmp rax, qword [rel test_ipc_entry_before]
 jne .fail

 ; expired owned message is dropped and its page returned
 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_ipc_free_before], rax

 mov rbx, qword [rel test_ipc_pid]
 mov rcx, 16
 lea rsi, [rel test_ipc_payload_c]
 call kernel_ipc_insert
 jc .fail

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_ipc_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 ; locate our queued entry and force it past its TTL
 mov r8, qword [rel test_ipc_pid]
 xor r9d, r9d
 macro_lock kernel_ipc_semaphore, 0
 mov rdi, qword [rel kernel_ipc_base_address]
 mov rcx, KERNEL_IPC_ENTRY_limit
.search:
 cmp byte [rdi + KERNEL_IPC_STRUCTURE_flag_occupied], KERNEL_IPC_FLAG_clear
 je .next
 cmp qword [rdi + KERNEL_IPC_STRUCTURE.pid_source], r8
 jne .next
 cmp qword [rdi + KERNEL_IPC_STRUCTURE.pid_destination], r8
 jne .next
 cmp byte [rdi + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_set
 jne .next
 mov qword [rdi + KERNEL_IPC_STRUCTURE.ttl], 0
 mov r9d, 1
 jmp .scan_done
.next:
 add rdi, KERNEL_IPC_STRUCTURE.SIZE
 dec rcx
 jnz .search
.scan_done:
 macro_unlock kernel_ipc_semaphore, 0
 test r9d, r9d
 jz .fail

 lea rdi, [rel test_ipc_recv]
 call kernel_ipc_receive
 jnc .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_ipc_free_before]
 jne .fail
 mov rax, qword [rel kernel_ipc_entry_count]
 cmp rax, qword [rel test_ipc_entry_before]
 jne .fail

 ; no message remains for this service
 lea rdi, [rel test_ipc_recv]
 call kernel_ipc_receive
 jnc .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; stream FIFO, wraparound, metadata flag, and ownership accounting
test_stream_circular_fifo:
 cli

 mov rax, qword [rel kernel_page_free_count]
 mov qword [rel test_free_before], rax

 call kernel_stream
 jc .fail
 test rsi, rsi
 jz .fail
 mov qword [rel test_stream_id], rsi

 test byte [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.flags], KERNEL_STREAM_FLAG_active
 jz .fail
 cmp qword [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.lock], 1
 jne .fail
 cmp word [rsi + KERNEL_STREAM_STRUCTURE_ENTRY.free], KERNEL_STREAM_SIZE_byte
 jne .fail

 mov rax, qword [rel kernel_page_free_count]
 mov rdx, qword [rel test_free_before]
 dec rdx
 cmp rax, rdx
 jne .fail

 ; fill source buffer with a repeating byte pattern
 lea rdi, [rel test_stream_write_buf]
 mov rcx, KERNEL_STREAM_SIZE_byte
 xor eax, eax
.fill:
 mov byte [rdi], al
 inc rdi
 inc al
 dec rcx
 jnz .fill

 ; mark metadata dirty so insert clears the flag
 mov rbx, qword [rel test_stream_id]
 or byte [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.flags], KERNEL_STREAM_FLAG_meta

 mov rcx, 3000
 lea rsi, [rel test_stream_write_buf]
 call kernel_stream_insert
 jc .fail

 mov rbx, qword [rel test_stream_id]
 test byte [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.flags], KERNEL_STREAM_FLAG_meta
 jnz .fail
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free], KERNEL_STREAM_SIZE_byte - 3000
 jne .fail
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.end], 3000
 jne .fail

 ; one byte too many is rejected without partial insertion
 mov rcx, KERNEL_STREAM_SIZE_byte - 3000 + 1
 lea rsi, [rel test_stream_write_buf]
 call kernel_stream_insert
 jnc .fail
 mov rbx, qword [rel test_stream_id]
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free], KERNEL_STREAM_SIZE_byte - 3000
 jne .fail
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.end], 3000
 jne .fail

 ; receive the first 2000 bytes
 mov rbx, qword [rel test_stream_id]
 mov rcx, 2000
 lea rdi, [rel test_stream_read_buf]
 call kernel_stream_receive
 cmp rcx, 2000
 jne .fail

 cld
 lea rsi, [rel test_stream_write_buf]
 lea rdi, [rel test_stream_read_buf]
 mov rcx, 2000
 repe cmpsb
 jne .fail

 mov rbx, qword [rel test_stream_id]
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.start], 2000
 jne .fail
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free], KERNEL_STREAM_SIZE_byte - 1000
 jne .fail

 ; insert 2500 bytes so the write pointer wraps around the buffer
 mov rcx, 2500
 lea rsi, [rel test_stream_write_buf]
 call kernel_stream_insert
 jc .fail

 mov rbx, qword [rel test_stream_id]
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.end], 1404
 jne .fail
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free], KERNEL_STREAM_SIZE_byte - 3500
 jne .fail

 ; receive all 3500 bytes across the wrap
 mov rbx, qword [rel test_stream_id]
 mov rcx, 3500
 lea rdi, [rel test_stream_read_buf]
 call kernel_stream_receive
 cmp rcx, 3500
 jne .fail

 cld
 lea rsi, [rel test_stream_write_buf + 2000]
 lea rdi, [rel test_stream_read_buf]
 mov rcx, 1000
 repe cmpsb
 jne .fail

 cld
 lea rsi, [rel test_stream_write_buf]
 lea rdi, [rel test_stream_read_buf + 1000]
 mov rcx, 2500
 repe cmpsb
 jne .fail

 mov rbx, qword [rel test_stream_id]
 cmp word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.free], KERNEL_STREAM_SIZE_byte
 jne .fail
 mov ax, word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.start]
 cmp ax, word [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.end]
 jne .fail

 ; invalid stream cannot be pinned
 xor ebx, ebx
 call kernel_stream_pin
 jnc .fail

 ; dropping the only reference releases the stream
 mov rdi, qword [rel test_stream_id]
 call kernel_stream_drop

 mov rbx, qword [rel test_stream_id]
 test byte [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.flags], KERNEL_STREAM_FLAG_active
 jnz .fail
 cmp qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.address], 0
 jne .fail
 cmp qword [rbx + KERNEL_STREAM_STRUCTURE_ENTRY.lock], 0
 jne .fail

 mov rax, qword [rel kernel_page_free_count]
 cmp rax, qword [rel test_free_before]
 jne .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; task queue/service state and kill protection
test_task_service_state:
 cli

 mov rax, qword [rel kernel_task_count]
 test rax, rax
 jz .fail
 mov rax, qword [rel kernel_task_free]
 test rax, rax
 jz .fail
 cmp qword [rel kernel_task_address], 0
 je .fail
 cmp qword [rel kernel_task_active_list], 0
 je .fail

 call kernel_task_active
 jz .fail
 test rdi, rdi
 jz .fail
 mov rax, qword [rdi + KERNEL_TASK_STRUCTURE.flags]
 test rax, KERNEL_TASK_FLAG_active
 jz .fail
 test rax, KERNEL_TASK_FLAG_service
 jz .fail

 mov rbx, qword [rdi + KERNEL_TASK_STRUCTURE.pid]
 call kernel_task_active_pid
 cmp rax, rbx
 jne .fail

 mov rcx, rbx
 call kernel_task_pid_check
 jc .fail

 mov rcx, 0x7FFFFFFF
 call kernel_task_pid_check
 jnc .fail

 ; services cannot be killed through the PID interface
 mov rcx, rbx
 call kernel_task_pid_kill
 jnc .fail

 ; and are still present afterwards
 mov rcx, rbx
 call kernel_task_pid_check
 jc .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; RTC tick progression and scheduler sleep round-trip
test_rtc_tick_sleep:
 sti

 mov rax, qword [rel driver_rtc_microtime]
 mov qword [rel test_rtc_start], rax

 ; wait for five 1024 Hz ticks with a bounded loop
 mov rcx, 0x00200000
.poll:
 mov rax, qword [rel driver_rtc_microtime]
 sub rax, qword [rel test_rtc_start]
 cmp rax, 5
 jae .advanced
 dec rcx
 jnz .poll
 jmp .fail

.advanced:
 mov rax, qword [rel driver_rtc_microtime]
 mov qword [rel test_rtc_before_sleep], rax

 ; yield through the APIC timer and come back
 sti
 call kernel_sleep

 mov rax, qword [rel driver_rtc_microtime]
 cmp rax, qword [rel test_rtc_before_sleep]
 jb .fail

 ; RTC date/time registers decode into valid ranges
 call driver_rtc_get_date_and_time
 cmp byte [rel driver_rtc_date_and_time + DRIVER_RTC_STRUCTURE.second], 60
 jae .fail
 cmp byte [rel driver_rtc_date_and_time + DRIVER_RTC_STRUCTURE.minute], 60
 jae .fail
 cmp byte [rel driver_rtc_date_and_time + DRIVER_RTC_STRUCTURE.hour], 24
 jae .fail

 xor eax, eax
 ret
.fail:
 mov eax, 1
 ret

; ISA DMA ownership and request guards
test_dma_guard_selftest:
 cli

 cmp qword [rel driver_dma_selftest_result], 0
 jne .fail

 ; reserved and invalid channels cannot be acquired
 xor al, al
 call driver_dma_acquire
 jnc .fail
 mov al, 4
 call driver_dma_acquire
 jnc .fail
 mov al, 8
 call driver_dma_acquire
 jnc .fail

 ; channel 1 can be acquired once
 mov al, 1
 call driver_dma_acquire
 jc .fail
 mov al, 1
 call driver_dma_acquire
 jnc .fail_release

 ; zero length
 mov al, 1
 mov rsi, KERNEL_BASE_address
 xor ecx, ecx
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jnc .fail_release

 ; below kernel base
 mov al, 1
 mov rsi, KERNEL_BASE_address - STATIC_PAGE_SIZE_byte
 mov ecx, 16
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jnc .fail_release

 ; crossing a 64 KiB boundary
 mov al, 1
 mov rsi, 0x0010FFF0
 mov ecx, 0x00000020
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jnc .fail_release

 ; crossing the 16 MiB limit
 mov al, 1
 mov rsi, 0x00FFFF00
 mov ecx, 0x00000200
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jnc .fail_release

 ; invalid direction
 mov al, 1
 mov rsi, KERNEL_BASE_address
 mov ecx, 16
 xor edx, edx
 call driver_dma_prepare
 jnc .fail_release

 ; valid transfer in a real kernel page
 xor ebp, ebp
 call kernel_memory_alloc_page
 jc .fail_release
 mov qword [rel test_area], rdi

 mov al, 1
 mov rsi, rdi
 mov ecx, 16
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jc .fail_free_release

 mov al, 1
 call driver_dma_start
 jc .fail_free_release
 mov al, 1
 call driver_dma_stop
 jc .fail_free_release

 mov al, 1
 mov rsi, qword [rel test_area]
 mov ecx, 16
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory | DRIVER_DMA_MODE_auto_init
 call driver_dma_prepare
 jc .fail_free_release

 mov rdi, qword [rel test_area]
 call kernel_memory_release_page
 jc .fail_release

 mov al, 1
 call driver_dma_release
 jc .fail

 ; releasing an unowned channel fails
 mov al, 1
 call driver_dma_release
 jnc .fail

 test qword [rel driver_dma_owner_mask], 1 << 1
 jnz .fail

 sti
 xor eax, eax
 ret
.fail_free_release:
 mov rdi, qword [rel test_area]
 call kernel_memory_release_page
.fail_release:
 mov al, 1
 call driver_dma_release
.fail:
 sti
 mov eax, 1
 ret

; SB16 optional card and DMA playback state
test_sb16_optional_state:
 sti

 cmp byte [rel driver_sb16_present], STATIC_EMPTY
 je .absent

 ; present card passed the boot selftest and is idle
 cmp qword [rel driver_sb16_selftest_result], 0
 jne .fail
 cmp byte [rel driver_sb16_active], STATIC_EMPTY
 jne .fail

 xor ebp, ebp
 call kernel_memory_alloc_page
 jc .fail
 mov qword [rel test_area], rdi

 mov rcx, STATIC_PAGE_SIZE_byte
 mov al, 0x80
 rep stosb

 mov rsi, qword [rel test_area]
 mov rcx, 256
 call driver_sb16_play
 jc .fail_release

 cmp byte [rel driver_sb16_active], STATIC_EMPTY
 jne .fail_release
 cmp qword [rel driver_sb16_irq_count], 0
 je .fail_release
 test qword [rel driver_dma_owner_mask], 1 << 1
 jnz .fail_release

 mov rdi, qword [rel test_area]
 call kernel_memory_release_page
 jc .fail
 xor eax, eax
 ret

.absent:
 cmp byte [rel driver_sb16_active], STATIC_EMPTY
 jne .fail

 xor ebp, ebp
 call kernel_memory_alloc_page
 jc .fail
 mov qword [rel test_area], rdi

 mov rsi, rdi
 mov rcx, 256
 call driver_sb16_play
 jnc .fail_release

 cmp byte [rel driver_sb16_active], STATIC_EMPTY
 jne .fail_release
 test qword [rel driver_dma_owner_mask], 1 << 1
 jnz .fail_release

 mov rdi, qword [rel test_area]
 call kernel_memory_release_page
 jc .fail
 xor eax, eax
 ret

.fail_release:
 mov rdi, qword [rel test_area]
 call kernel_memory_release_page
.fail:
 mov eax, 1
 ret

; IDE block device registered by the storage init
test_storage_device_state:
 cli
 macro_lock kernel_vfs_semaphore, 0

 mov rcx, test_storage_path_end - test_storage_path
 lea rsi, [rel test_storage_path]
 call kernel_vfs_path_resolve
 jc .fail_unlock

 call kernel_vfs_file_find
 jc .fail_unlock

 test byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_block_device
 jz .fail_unlock
 cmp qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.size], 512
 jb .fail_unlock

 macro_unlock kernel_vfs_semaphore, 0
 sti
 xor eax, eax
 ret
.fail_unlock:
 macro_unlock kernel_vfs_semaphore, 0
 sti
 mov eax, 1
 ret

; network stack allocations mirror NIC presence
test_network_stack_state:
 cli

 mov rax, qword [rel service_network_stack_address]
 mov rdx, qword [rel service_network_port_table]

 test rax, rax
 jz .absent

 test rdx, rdx
 jz .fail
 test rax, STATIC_PAGE_SIZE_byte - 1
 jnz .fail
 test rdx, STATIC_PAGE_SIZE_byte - 1
 jnz .fail
 jmp .done

.absent:
 test rdx, rdx
 jnz .fail

.done:
 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; GDT and IDT table descriptors
test_gdt_idt_descriptors:
 cli

 cmp word [rel kernel_gdt_header + KERNEL_STRUCTURE_GDT_HEADER.limit], STATIC_PAGE_SIZE_byte
 jne .fail
 cmp word [rel kernel_idt_header + KERNEL_STRUCTURE_IDT_HEADER.limit], STATIC_PAGE_SIZE_byte
 jne .fail

 mov rbx, qword [rel kernel_gdt_header + KERNEL_STRUCTURE_GDT_HEADER.address]
 test rbx, rbx
 jz .fail
 test rbx, STATIC_PAGE_SIZE_byte - 1
 jnz .fail

 mov rdx, qword [rel kernel_idt_header + KERNEL_STRUCTURE_IDT_HEADER.address]
 test rdx, rdx
 jz .fail
 test rdx, STATIC_PAGE_SIZE_byte - 1
 jnz .fail

 ; null descriptor remains empty
 cmp qword [rbx + KERNEL_STRUCTURE_GDT.null], 0
 jne .fail

 ; ring0/ring3 code and data descriptor access bytes, ignoring the CPU accessed bit
 mov al, byte [rbx + KERNEL_STRUCTURE_GDT.cs_ring0 + 5]
 and al, 0xFE
 cmp al, 0x98
 jne .fail
 mov al, byte [rbx + KERNEL_STRUCTURE_GDT.ds_ring0 + 5]
 and al, 0xFE
 cmp al, 0x92
 jne .fail
 mov al, byte [rbx + KERNEL_STRUCTURE_GDT.cs_ring3 + 5]
 and al, 0xFE
 cmp al, 0xF8
 jne .fail
 mov al, byte [rbx + KERNEL_STRUCTURE_GDT.ds_ring3 + 5]
 and al, 0xFE
 cmp al, 0xF2
 jne .fail
 test byte [rbx + KERNEL_STRUCTURE_GDT.cs_ring0 + 6], 0x20
 jz .fail
 test byte [rbx + KERNEL_STRUCTURE_GDT.cs_ring3 + 6], 0x20
 jz .fail

 ; every IDT record has a ring0 selector, present bit, handler and zero reserved dword
 xor ecx, ecx
.idt_loop:
 mov rdi, rdx
 mov rax, rcx
 shl rax, STATIC_MULTIPLE_BY_16_shift
 add rdi, rax

 cmp word [rdi + 2], KERNEL_STRUCTURE_GDT.cs_ring0
 jne .fail
 test byte [rdi + 5], 0x80
 jz .fail
 cmp dword [rdi + 12], 0
 jne .fail

 movzx r8, word [rdi]
 movzx r9, word [rdi + 6]
 or r8, r9
 mov r9d, dword [rdi + 8]
 or r8, r9
 jz .fail

 inc ecx
 cmp ecx, 0x100
 jb .idt_loop

 ; default exception handler, kernel service and spurious vectors
 mov rdi, rdx
 cmp byte [rdi + 5], 0x8E
 jne .fail

 lea rdi, [rdx + 0x40 * 16]
 cmp byte [rdi + 5], 0xEF
 jne .fail
 movzx rax, word [rdi]
 movzx r8, word [rdi + 6]
 shl r8, 16
 or rax, r8
 mov r8d, dword [rdi + 8]
 shl r8, 32
 or rax, r8
 lea r9, [rel kernel_service]
 cmp rax, r9
 jne .fail

 lea rdi, [rdx + 0xFF * 16]
 cmp byte [rdi + 5], 0x8F
 jne .fail

 ; general protection fault handler
 lea rdi, [rdx + 0x0D * 16]
 cmp byte [rdi + 5], 0x8E
 jne .fail
 movzx rax, word [rdi]
 movzx r8, word [rdi + 6]
 shl r8, 16
 or rax, r8
 mov r8d, dword [rdi + 8]
 shl r8, 32
 or rax, r8
 lea r9, [rel kernel_idt_exception_general_protection_fault]
 cmp rax, r9
 jne .fail

 ; page fault handler
 lea rdi, [rdx + 0x0E * 16]
 cmp byte [rdi + 5], 0x8E
 jne .fail
 movzx rax, word [rdi]
 movzx r8, word [rdi + 6]
 shl r8, 16
 or rax, r8
 mov r8d, dword [rdi + 8]
 shl r8, 32
 or rax, r8
 lea r9, [rel kernel_idt_exception_page_fault]
 cmp rax, r9
 jne .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; stage 2 boot passed through 16-bit real mode
test_real_mode_boot:
 mov rax, qword [rel test_boot_mode_mask]
 test al, 1
 jz .fail
 xor eax, eax
 ret
.fail:
 mov eax, 1
 ret

; stage 2 boot passed through 32-bit protected mode
test_protected_mode_boot:
 mov rax, qword [rel test_boot_mode_mask]
 test al, 2
 jz .fail
 xor eax, eax
 ret
.fail:
 mov eax, 1
 ret

; kernel executes in 64-bit long mode
test_long_mode_state:
 cli

 test byte [rel test_boot_mode_mask], 4
 jz .fail

 mov rax, cr0
 bt rax, 0
 jnc .fail
 bt rax, 31
 jnc .fail

 mov rax, cr4
 bt rax, 5
 jnc .fail

 mov ecx, 0xC0000080
 rdmsr
 and eax, 0x500
 cmp eax, 0x500
 jne .fail

 mov ax, cs
 cmp ax, KERNEL_STRUCTURE_GDT.cs_ring0
 jne .fail
 and al, 3
 jnz .fail

 mov rbx, qword [rel kernel_gdt_header + KERNEL_STRUCTURE_GDT_HEADER.address]
 test rbx, rbx
 jz .fail
 test rbx, STATIC_PAGE_SIZE_byte - 1
 jnz .fail
 mov al, byte [rbx + KERNEL_STRUCTURE_GDT.cs_ring0 + 5]
 and al, 0xFE
 cmp al, 0x98
 jne .fail
 mov al, byte [rbx + KERNEL_STRUCTURE_GDT.cs_ring0 + 6]
 and al, 0x60
 cmp al, 0x20
 jne .fail

 mov ax, ds
 cmp ax, KERNEL_STRUCTURE_GDT.ds_ring0
 jne .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; execute 32-bit code under long mode using a temporary compatibility GDT
test_compatibility_mode_execution:
 cli

 mov qword [rel test_compat_result], 0
 lgdt [rel test_compat_gdt_header]
 jmp far [rel test_compat_enter_far]

test_compat_return64:
 lgdt [rel kernel_gdt_header]
 mov ax, KERNEL_STRUCTURE_GDT.ds_ring0
 mov ds, ax
 mov es, ax
 mov ss, ax
 jmp far [rel test_compat_reload_far]

test_compat_reloaded64:
 cmp qword [rel test_compat_result], 0x600D32B1
 jne .fail
 mov ax, cs
 cmp ax, KERNEL_STRUCTURE_GDT.cs_ring0
 jne .fail
 mov ax, ds
 cmp ax, KERNEL_STRUCTURE_GDT.ds_ring0
 jne .fail
 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

 [bits 32]
test_compat_entry32:
 mov ax, 0x18
 mov ds, ax
 mov es, ax
 mov ss, ax

 mov ax, cs
 cmp ax, 0x10
 jne .fail32
 and al, 3
 jnz .fail32

 mov al, byte [test_compat_gdt + 0x10 + 5]
 and al, 0xFE
 cmp al, 0x9A
 jne .fail32
 mov al, byte [test_compat_gdt + 0x10 + 6]
 and al, 0x60
 cmp al, 0x40
 jne .fail32

 mov eax, cr0
 and eax, 0x80000001
 cmp eax, 0x80000001
 jne .fail32
 mov eax, cr4
 test eax, 1 << 5
 jz .fail32

 mov ecx, 0xC0000080
 rdmsr
 and eax, 0x500
 cmp eax, 0x500
 jne .fail32

 ; default push operand size is 32-bit in compatibility mode
 mov eax, esp
 mov ebx, 0x13579BDF
 push ebx
 mov ecx, esp
 sub eax, ecx
 cmp eax, 4
 jne .fail32
 pop ebx
 cmp ebx, 0x13579BDF
 jne .fail32

 mov dword [test_compat_result], 0x600D32B1
 jmp 0x08:test_compat_return64
.fail32:
 mov dword [test_compat_result], 0xBAD32B1
 jmp 0x08:test_compat_return64
 [bits 64]

; embedded files are present and readable through the VFS
test_vfs_builtin_files:
 cli
 cld
 macro_lock kernel_vfs_semaphore, 0

 ; /etc/hostname content
 mov rcx, test_hostname_path_end - test_hostname_path
 lea rsi, [rel test_hostname_path]
 call kernel_vfs_path_resolve
 jc .fail_unlock
 call kernel_vfs_file_find
 jc .fail_unlock
 test byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_regular_file
 jz .fail_unlock

 mov rsi, rdi
 lea rdi, [rel test_vfs_read_buf]
 call kernel_vfs_file_read
 mov rax, test_hostname_expected_end - test_hostname_expected
 cmp rcx, rax
 jne .fail_unlock
 lea rsi, [rel test_hostname_expected]
 lea rdi, [rel test_vfs_read_buf]
 mov rcx, rax
 repe cmpsb
 jne .fail_unlock

 ; /var/welcome.txt size and content match the source file
 mov rcx, test_welcome_path_end - test_welcome_path
 lea rsi, [rel test_welcome_path]
 call kernel_vfs_path_resolve
 jc .fail_unlock
 call kernel_vfs_file_find
 jc .fail_unlock
 test byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_regular_file
 jz .fail_unlock

 mov rax, test_welcome_expected_end - test_welcome_expected
 cmp qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.size], rax
 jne .fail_unlock
 mov rsi, rdi
 lea rdi, [rel test_vfs_read_buf]
 call kernel_vfs_file_read
 mov rax, test_welcome_expected_end - test_welcome_expected
 cmp rcx, rax
 jne .fail_unlock
 lea rsi, [rel test_welcome_expected]
 lea rdi, [rel test_vfs_read_buf]
 mov rcx, rax
 repe cmpsb
 jne .fail_unlock

 ; /bin is a populated directory
 mov rcx, test_bin_path_end - test_bin_path
 lea rsi, [rel test_bin_path]
 call kernel_vfs_path_resolve
 jc .fail_unlock
 call kernel_vfs_file_find
 jc .fail_unlock
 test byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_directory
 jz .fail_unlock
 cmp qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data], 0
 je .fail_unlock

 macro_unlock kernel_vfs_semaphore, 0
 sti
 xor eax, eax
 ret
.fail_unlock:
 macro_unlock kernel_vfs_semaphore, 0
 sti
 mov eax, 1
 ret

; PS/2 keyboard ring FIFO ordering and full-ring guard
test_ps2_keyboard_ring_fifo:
 cli

 mov rax, qword [rel driver_ps2_keyboard_ring_head]
 mov qword [rel test_ps2_head], rax
 mov rax, qword [rel driver_ps2_keyboard_ring_tail]
 mov qword [rel test_ps2_tail], rax

 mov qword [rel driver_ps2_keyboard_ring_head], 0
 mov qword [rel driver_ps2_keyboard_ring_tail], 0

 mov ax, 0x1E
 mov ebx, 0x0000A503
 call driver_ps2_keyboard_push

 mov ax, 0x30
 mov ebx, 0x00005A01
 call driver_ps2_keyboard_push

 mov rax, qword [rel driver_ps2_keyboard_ring_tail]
 sub rax, qword [rel driver_ps2_keyboard_ring_head]
 cmp rax, 2
 jne .fail_restore

 call driver_ps2_keyboard_read
 jz .fail_restore
 cmp ax, 0x1E
 jne .fail_restore
 cmp bl, 0x03
 jne .fail_restore
 cmp bh, 0xA5
 jne .fail_restore

 call driver_ps2_keyboard_read
 jz .fail_restore
 cmp ax, 0x30
 jne .fail_restore
 cmp bl, 0x01
 jne .fail_restore
 cmp bh, 0x5A
 jne .fail_restore

 call driver_ps2_keyboard_read
 jnz .fail_restore
 test ax, ax
 jnz .fail_restore
 test bx, bx
 jnz .fail_restore

 ; fill every slot, then verify the 33rd event is dropped
 mov qword [rel driver_ps2_keyboard_ring_head], 0
 mov qword [rel driver_ps2_keyboard_ring_tail], 0
 xor r8d, r8d
.fill:
 mov ax, r8w
 add ax, 0x1000
 mov ebx, r8d
 or ebx, 0x4000
 call driver_ps2_keyboard_push
 inc r8d
 cmp r8d, DRIVER_PS2_KEYBOARD_RING_SIZE
 jb .fill

 mov ax, 0xDEAD
 mov ebx, 0x0000CC33
 call driver_ps2_keyboard_push

 mov rax, qword [rel driver_ps2_keyboard_ring_tail]
 sub rax, qword [rel driver_ps2_keyboard_ring_head]
 cmp rax, DRIVER_PS2_KEYBOARD_RING_SIZE
 jne .fail_restore

 call driver_ps2_keyboard_read
 jz .fail_restore
 cmp ax, 0x1000
 jne .fail_restore
 cmp bl, 0x00
 jne .fail_restore
 cmp bh, 0x40
 jne .fail_restore

 mov rax, qword [rel test_ps2_head]
 mov qword [rel driver_ps2_keyboard_ring_head], rax
 mov rax, qword [rel test_ps2_tail]
 mov qword [rel driver_ps2_keyboard_ring_tail], rax
 sti
 xor eax, eax
 ret
.fail_restore:
 mov rax, qword [rel test_ps2_head]
 mov qword [rel driver_ps2_keyboard_ring_head], rax
 mov rax, qword [rel test_ps2_tail]
 mov qword [rel driver_ps2_keyboard_ring_tail], rax
 sti
 mov eax, 1
 ret

; PCI class scan and vendor/device scan agree on the IDE controller
test_pci_enumeration_state:
 cli

 mov ax, DRIVER_PCI_CLASS_SUBCLASS_ide
 call driver_pci_find_class_and_subclass
 jc .fail
 cmp ecx, 0x20
 jae .fail
 cmp edx, 0x08
 jae .fail

 mov r8d, ebx
 mov r9d, ecx
 mov r10d, edx

 mov eax, DRIVER_PCI_REGISTER_class_and_subclass
 mov ebx, r8d
 mov ecx, r9d
 mov edx, r10d
 call driver_pci_read
 shr eax, STATIC_MOVE_HIGH_TO_AX_shift
 cmp ax, DRIVER_PCI_CLASS_SUBCLASS_ide
 jne .fail

 mov eax, DRIVER_PCI_REGISTER_vendor_and_device
 mov ebx, r8d
 mov ecx, r9d
 mov edx, r10d
 call driver_pci_read
 cmp ax, 0xFFFF
 je .fail
 mov r11d, eax

 mov eax, r11d
 call driver_pci_find_vendor_and_device
 jc .fail
 cmp ebx, r8d
 jne .fail
 cmp ecx, r9d
 jne .fail
 cmp edx, r10d
 jne .fail

 sti
 xor eax, eax
 ret
.fail:
 sti
 mov eax, 1
 ret

; test data and buffers
test_number_buffer db "00", 0
test_msg_begin db "LUNA_TEST_BEGIN", 10, 0
test_msg_pass db "LUNA_TEST_PASS ", 0
test_msg_fail db "LUNA_TEST_FAIL ", 0
test_msg_newline db 10, 0
test_msg_done_passed db "LUNA_TEST_DONE passed=", 0
test_msg_done_failed db " failed=", 0

test_name_memory_alloc_release db "memory_alloc_release", 0
test_name_heap_alloc_free db "heap_alloc_free", 0
test_name_page_reserve_release db "page_reserve_release", 0
test_name_page_map_purge db "page_map_purge", 0
test_name_page_user_validate db "page_user_validate", 0
test_name_vfs_file_roundtrip db "vfs_file_roundtrip", 0
test_name_ipc_order_ownership_expiry db "ipc_order_ownership_expiry", 0
test_name_stream_circular_fifo db "stream_circular_fifo", 0
test_name_task_service_state db "task_service_state", 0
test_name_rtc_tick_sleep db "rtc_tick_sleep", 0
test_name_dma_guard_selftest db "dma_guard_selftest", 0
test_name_sb16_optional_state db "sb16_optional_state", 0
test_name_storage_device_state db "storage_device_state", 0
test_name_network_stack_state db "network_stack_state", 0
test_name_gdt_idt_descriptors db "gdt_idt_descriptors", 0
test_name_real_mode_boot db "real_mode_boot", 0
test_name_protected_mode_boot db "protected_mode_boot", 0
test_name_long_mode_state db "long_mode_state", 0
test_name_compatibility_mode_execution db "compatibility_mode_execution", 0
test_name_vfs_builtin_files db "vfs_builtin_files", 0
test_name_ps2_keyboard_ring_fifo db "ps2_keyboard_ring_fifo", 0
test_name_pci_enumeration_state db "pci_enumeration_state", 0

test_vfs_file_path db "/var/lunatest_file"
test_vfs_file_path_end:
test_vfs_dir_path db "/var/lunatest_dir"
test_vfs_dir_path_end:
test_vfs_inner_path db "/var/lunatest_dir/inner"
test_vfs_inner_path_end:
test_storage_path db "/dev/hda"
test_storage_path_end:
test_hostname_path db "/etc/hostname"
test_hostname_path_end:
test_hostname_expected db "vhost0", 10
test_hostname_expected_end:
test_welcome_path db "/var/welcome.txt"
test_welcome_path_end:
test_welcome_expected:
 incbin "fs/var/welcome.txt"
test_welcome_expected_end:
test_bin_path db "/bin"
test_bin_path_end:

test_vfs_initial_data db "LUNATEST"
test_vfs_initial_data_end:
test_vfs_append_data:
 times 4100 db 0x5A
test_vfs_append_data_end:
test_vfs_read_buf:
 times 5000 db 0

test_stream_write_buf:
 times 4096 db 0
test_stream_read_buf:
 times 4096 db 0

test_ipc_payload_a:
 db 0xAA, 0xBB, 0xCC, 0xDD, 0x11, 0x22, 0x33, 0x44
 times (KERNEL_IPC_STRUCTURE.type - 8) db 0
 db KERNEL_IPC_TYPE_INTERNAL
 times 64 db 0
test_ipc_payload_b:
 db 0x10, 0x20, 0x30, 0x40, 0x50, 0x60, 0x70, 0x80
 times (KERNEL_IPC_STRUCTURE.type - 8) db 0
 db KERNEL_IPC_TYPE_INTERNAL
 times 64 db 0
test_ipc_payload_c:
 db 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08
 db 0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10
 times (KERNEL_IPC_STRUCTURE.type - 16) db 0
 db KERNEL_IPC_TYPE_INTERNAL
 times 64 db 0
test_ipc_inline:
 times KERNEL_IPC_STRUCTURE.SIZE db 0
test_ipc_recv:
 times KERNEL_IPC_STRUCTURE.SIZE db 0

 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
test_free_before dq 0
test_smp_ready dq 0
test_smp_start dq 0
test_smp_running dq 0
test_smp_stop dq 0
test_smp_done dq 0
test_smp_fail dq 0
test_smp_abort dq 0
test_smp_worker_count dq 0
test_smp_range dq 0
test_smp_bsp_ready dq 0
test_smp_worker_ready dq 0
test_smp_worker_done dq 0
test_smp_worker_cf dq 0
test_smp_finish dq 0
test_reserved_before dq 0
test_paged_before dq 0
test_area dq 0
test_heap_a dq 0
test_heap_b dq 0
test_heap_c dq 0
test_heap_chunk dq 0
test_heap_saved dq 0
test_page_table dq 0
test_saved_cr3 dq 0
test_task_pointer dq 0
test_saved_flags dq 0
test_vfs_parent dq 0
test_vfs_leaf dq 0
test_vfs_leaf_len dq 0
test_vfs_knot dq 0
test_vfs_dir_parent dq 0
test_vfs_dir_leaf dq 0
test_vfs_dir_leaf_len dq 0
test_vfs_dir_knot dq 0
test_vfs_inner_parent dq 0
test_vfs_inner_leaf dq 0
test_vfs_inner_leaf_len dq 0
test_stream_id dq 0
test_ipc_pid dq 0
test_ipc_free_before dq 0
test_ipc_entry_before dq 0
test_rtc_start dq 0
test_rtc_before_sleep dq 0
test_ps2_head dq 0
test_ps2_tail dq 0
test_boot_mode_mask dq 0
test_compat_result dq 0
test_passed_count dq 0
test_failed_count dq 0

 align 16, db STATIC_NOTHING
test_compat_gdt:
 dq 0x0000000000000000
 dq 0x00AF9A000000FFFF
 dq 0x00CF9A000000FFFF
 dq 0x00CF92000000FFFF
test_compat_gdt_end:
test_compat_gdt_header:
 dw test_compat_gdt_end - test_compat_gdt - 1
 dq test_compat_gdt

 align 8, db STATIC_NOTHING
test_compat_enter_far:
 dq test_compat_entry32
 dw 0x10
test_compat_reload_far:
 dq test_compat_reloaded64
 dw KERNEL_STRUCTURE_GDT.cs_ring0
