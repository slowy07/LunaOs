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
 mov rax, qword [rax]
 mov qword [rsp + LIBRARY_PANIC_STRUCTURE.rip], rax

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
