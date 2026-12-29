 %include "kernel/library/panic.asm"

kernel_panic_memory:
 ; error message
 mov rsi, kernel_init_string_error_memory_low

; input:
;	rsi - pointer to the null-terminated error message
kernel_panic:
 ; disable interrupts and capture the failing context
 cli
 sub rsp, LIBRARY_PANIC_STRUCTURE.SIZE
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.message], rsi
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rax], rax
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rbx], rbx
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rcx], rcx
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rdx], rdx
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rsi], rsi
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rdi], rdi
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rbp], rbp
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.r8], r8
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.r9], r9
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.r10], r10
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.r11], r11
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.r12], r12
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.r13], r13
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.r14], r14
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.r15], r15

 ; flags, stack pointer and return address at the call site
 pushfq
 pop rax
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rflags], rax
 lea rax, [rsp + LIBRARY_PANIC_STRUCTURE.SIZE]
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rsp], rax
 mov rdx, qword [rax]
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rip], rdx

 ; stack snapshot from the call site
%assign panic_stack_index 0
%rep LIBRARY_PANIC_STACK_DEPTH
 mov rdx, qword [rax + panic_stack_index * STATIC_QWORD_SIZE_byte]
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.stack + panic_stack_index * STATIC_QWORD_SIZE_byte], rdx
 %assign panic_stack_index panic_stack_index + 1
%endrep

kernel_panic_emit:
 ; format the diagnostic and write it on the COM1 port
 sub rsp, LIBRARY_PANIC_BUFFER_SIZE
 mov rsi, rsp
 lea rdi, [rsp + LIBRARY_PANIC_BUFFER_SIZE]
 cld
 call library_panic_format ; format the report
 mov rsi, rsp
 call driver_serial_send ; output the report

 ; stop any further code execution
.halt:
 cli
 hlt
 jmp .halt

 macro_debug "kernel_panic"

%macro panic_capture_register 2
 mov rax, qword [rsp + LIBRARY_PANIC_STRUCTURE.SIZE + %1]
 mov qword [rsp + %2], rax
%endmacro

; input:
;	rsi - pointer to the null-terminated error message
;	the stack holds the saved GPRs pushed by the exception entry
;	(RAX closest to RSP, then RBX, ..., R15) followed by the CPU frame
kernel_idt_exception_panic:
 ; disable interrupts and build a panic state from the exception context
 cli
 sub rsp, LIBRARY_PANIC_STRUCTURE.SIZE

 ; error message
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.message], rsi

 ; faulting general purpose registers
 panic_capture_register 0, LIBRARY_PANIC_STRUCTURE.rax
 panic_capture_register 8, LIBRARY_PANIC_STRUCTURE.rbx
 panic_capture_register 16, LIBRARY_PANIC_STRUCTURE.rcx
 panic_capture_register 24, LIBRARY_PANIC_STRUCTURE.rdx
 panic_capture_register 32, LIBRARY_PANIC_STRUCTURE.rsi
 panic_capture_register 40, LIBRARY_PANIC_STRUCTURE.rdi
 panic_capture_register 48, LIBRARY_PANIC_STRUCTURE.rbp
 panic_capture_register 56, LIBRARY_PANIC_STRUCTURE.r8
 panic_capture_register 64, LIBRARY_PANIC_STRUCTURE.r9
 panic_capture_register 72, LIBRARY_PANIC_STRUCTURE.r10
 panic_capture_register 80, LIBRARY_PANIC_STRUCTURE.r11
 panic_capture_register 88, LIBRARY_PANIC_STRUCTURE.r12
 panic_capture_register 96, LIBRARY_PANIC_STRUCTURE.r13
 panic_capture_register 104, LIBRARY_PANIC_STRUCTURE.r14
 panic_capture_register 112, LIBRARY_PANIC_STRUCTURE.r15

 ; locate the CPU-pushed exception frame (an error code may precede it)
 lea rbx, [rsp + LIBRARY_PANIC_STRUCTURE.SIZE + (15 * STATIC_QWORD_SIZE_byte)]
 xor ecx, ecx
 mov rax, qword [rbx + KERNEL_TASK_STRUCTURE_IRETQ.cs]
 cmp rax, KERNEL_STRUCTURE_GDT.cs_ring0
 je .frame_ready
 cmp rax, KERNEL_STRUCTURE_GDT.cs_ring3
 je .frame_ready
 add rbx, STATIC_QWORD_SIZE_byte
 mov ecx, STATIC_QWORD_SIZE_byte
.frame_ready:

 ; stack snapshot from the exception frame
 lea rdx, [rsp + LIBRARY_PANIC_STRUCTURE.SIZE + (15 * STATIC_QWORD_SIZE_byte)]
%assign panic_stack_index 0
%rep LIBRARY_PANIC_STACK_DEPTH
 mov rax, qword [rdx + panic_stack_index * STATIC_QWORD_SIZE_byte]
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.stack + panic_stack_index * STATIC_QWORD_SIZE_byte], rax
 %assign panic_stack_index panic_stack_index + 1
%endrep

 ; instruction pointer and flags of the faulting context
 mov rax, qword [rbx + KERNEL_TASK_STRUCTURE_IRETQ.rip]
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rip], rax
 mov rax, qword [rbx + KERNEL_TASK_STRUCTURE_IRETQ.eflags]
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rflags], rax

 ; stack pointer of the faulting context
 cmp qword [rbx + KERNEL_TASK_STRUCTURE_IRETQ.cs], KERNEL_STRUCTURE_GDT.cs_ring3
 je .ring3
 lea rax, [rbx + KERNEL_TASK_STRUCTURE_IRETQ.rsp]
 jmp .rsp_ready
.ring3:
 mov rax, qword [rbx + KERNEL_TASK_STRUCTURE_IRETQ.rsp]
.rsp_ready:
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rsp], rax

 jmp kernel_panic_emit

kernel_panic_string_exception_default db "Error: unhandled CPU exception.", 0
kernel_panic_string_exception_general_protection_fault db "Error: general protection fault.", 0
kernel_panic_string_exception_page_fault db "Error: page fault.", 0
