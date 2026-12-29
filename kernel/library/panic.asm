LIBRARY_PANIC_BUFFER_SIZE equ 1024
LIBRARY_PANIC_MESSAGE_SIZE equ 256
LIBRARY_PANIC_STACK_DEPTH equ 8

 struc LIBRARY_PANIC_STRUCTURE
.message resq 1
.rax resq 1
.rbx resq 1
.rcx resq 1
.rdx resq 1
.rsi resq 1
.rdi resq 1
.rbp resq 1
.rsp resq 1
.r8 resq 1
.r9 resq 1
.r10 resq 1
.r11 resq 1
.r12 resq 1
.r13 resq 1
.r14 resq 1
.r15 resq 1
.rip resq 1
.rflags resq 1
.stack resq LIBRARY_PANIC_STACK_DEPTH
.SIZE:
 endstruc

%macro panic_format_register 2
 lea rsi, [rel %1]
 call library_panic_format_append_string
 mov rax, qword [r13 + %2]
 call library_panic_format_append_hex
%endmacro

%macro panic_format_separator 1
 lea rsi, [rel %1]
 call library_panic_format_append_string
%endmacro

; input:
;	rdi - pointer to the panic state
;	rsi - pointer to the destination buffer (at least LIBRARY_PANIC_BUFFER_SIZE bytes)
; output:
;	rax - number of characters written, without the terminating zero
library_panic_format:
 ; preserve the original registers
 push rbx
 push rbp
 push r12
 push r13
 push r14
 push r15

 ; prepare the context and output pointers
 cld
 mov r13, rdi
 mov rdi, rsi
 mov r14, rsi
 lea r12, [rsi + LIBRARY_PANIC_BUFFER_SIZE - 1] ; leave room for the terminator

 ; banner
 lea rsi, [rel library_panic_string_header]
 call library_panic_format_append_string

 ; error message
 lea rsi, [rel library_panic_string_message]
 call library_panic_format_append_string
 mov rsi, qword [r13 + LIBRARY_PANIC_STRUCTURE.message]
 test rsi, rsi
 jnz .message_ready
 lea rsi, [rel library_panic_string_missing]
.message_ready:
 call library_panic_format_append_message
 panic_format_separator library_panic_string_newline

 ; general purpose registers
 panic_format_register library_panic_string_rax, LIBRARY_PANIC_STRUCTURE.rax
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_rbx, LIBRARY_PANIC_STRUCTURE.rbx
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_rcx, LIBRARY_PANIC_STRUCTURE.rcx
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_rdx, LIBRARY_PANIC_STRUCTURE.rdx
 panic_format_separator library_panic_string_newline

 panic_format_register library_panic_string_rsi, LIBRARY_PANIC_STRUCTURE.rsi
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_rdi, LIBRARY_PANIC_STRUCTURE.rdi
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_rbp, LIBRARY_PANIC_STRUCTURE.rbp
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_rsp, LIBRARY_PANIC_STRUCTURE.rsp
 panic_format_separator library_panic_string_newline

 panic_format_register library_panic_string_r8, LIBRARY_PANIC_STRUCTURE.r8
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_r9, LIBRARY_PANIC_STRUCTURE.r9
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_r10, LIBRARY_PANIC_STRUCTURE.r10
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_r11, LIBRARY_PANIC_STRUCTURE.r11
 panic_format_separator library_panic_string_newline

 panic_format_register library_panic_string_r12, LIBRARY_PANIC_STRUCTURE.r12
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_r13, LIBRARY_PANIC_STRUCTURE.r13
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_r14, LIBRARY_PANIC_STRUCTURE.r14
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_r15, LIBRARY_PANIC_STRUCTURE.r15
 panic_format_separator library_panic_string_newline

 ; instruction pointer and flags
 panic_format_register library_panic_string_rip, LIBRARY_PANIC_STRUCTURE.rip
 panic_format_separator library_panic_string_space
 panic_format_register library_panic_string_rflags, LIBRARY_PANIC_STRUCTURE.rflags
 panic_format_separator library_panic_string_newline

 ; stack snapshot
 panic_format_separator library_panic_string_stack
%assign panic_stack_index 0
%rep LIBRARY_PANIC_STACK_DEPTH
 %if panic_stack_index > 0
  panic_format_separator library_panic_string_space
 %endif
 mov rax, qword [r13 + LIBRARY_PANIC_STRUCTURE.stack + panic_stack_index * STATIC_QWORD_SIZE_byte]
 call library_panic_format_append_hex
 %assign panic_stack_index panic_stack_index + 1
%endrep
 panic_format_separator library_panic_string_footer

 ; finish the string
 mov byte [rdi], 0
 mov rax, rdi
 sub rax, r14

 ; restore the original registers
 pop r15
 pop r14
 pop r13
 pop r12
 pop rbp
 pop rbx

 ; return from the procedure
 ret

library_panic_format_append_message:
 ; copy at most LIBRARY_PANIC_MESSAGE_SIZE characters of the source string
 mov ecx, LIBRARY_PANIC_MESSAGE_SIZE

.loop:
 lodsb
 test al, al
 jz .done
 test ecx, ecx
 jz .done
 cmp rdi, r12
 jae .done
 stosb
 dec ecx
 jmp .loop

.done:
 ret

library_panic_format_append_string:
 ; copy the source string to the output buffer
.loop:
 lodsb
 test al, al
 jz .done
 cmp rdi, r12
 jae .done
 stosb
 jmp .loop

.done:
 ret

library_panic_format_append_hex:
 ; format all 16 hexadecimal digits
 mov rbx, rax
 mov ecx, 16

.loop:
 cmp rdi, r12
 jae .done
 rol rbx, 4
 mov al, bl
 and al, 0x0F
 cmp al, 10
 jb .digit
 add al, 'A' - 10
 jmp .store

.digit:
 add al, '0'

.store:
 stosb
 loop .loop

.done:
 ; return from the procedure
 ret

library_panic_string_header db "*** KERNEL PANIC ***", 10, 0
library_panic_string_message db "message: ", 0
library_panic_string_missing db "(no message)", 0
library_panic_string_space db " ", 0
library_panic_string_newline db 10, 0
library_panic_string_stack db "stack: ", 0
library_panic_string_rax db "rax=", 0
library_panic_string_rbx db "rbx=", 0
library_panic_string_rcx db "rcx=", 0
library_panic_string_rdx db "rdx=", 0
library_panic_string_rsi db "rsi=", 0
library_panic_string_rdi db "rdi=", 0
library_panic_string_rbp db "rbp=", 0
library_panic_string_rsp db "rsp=", 0
library_panic_string_r8 db "r8 =", 0
library_panic_string_r9 db "r9 =", 0
library_panic_string_r10 db "r10=", 0
library_panic_string_r11 db "r11=", 0
library_panic_string_r12 db "r12=", 0
library_panic_string_r13 db "r13=", 0
library_panic_string_r14 db "r14=", 0
library_panic_string_r15 db "r15=", 0
library_panic_string_rip db "rip=", 0
library_panic_string_rflags db "rflags=", 0
library_panic_string_footer db 10, "system halted", 10, 0
