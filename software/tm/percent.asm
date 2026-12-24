
; entry:
;	rax - value
;	rcx - total
tm_percent_cpu:
 ; save the registers used by the routine
 push rcx
 push rdx
 push r8
 push r9
 push r10
 push rax

 ; total value
 mov r9, rcx

 ; convert the value into a percentage without the remainder
 mov rax, qword [rsp]
 xor edx, edx
 mov rcx, 100
 mul rcx

 ; zero total value?
 test r9, r9
 jz .zero

 div r9
 jmp .store

.zero:
 xor eax, eax

.store:
 mov qword [rsp], rax

 ; restore the original registers
 pop rax
 pop r10
 pop r9
 pop r8
 pop rdx
 pop rcx

 ret

 macro_debug "software: tm_percent_cpu"

; entry:
;	rax - value
tm_percent_memory:
 ; save the registers used by the routine
 push rcx
 push rdx
 push r8
 push r9
 push r10
 push rax

 ; fetch the RAM space information
 mov ax, KERNEL_SERVICE_SYSTEM_memory
 int KERNEL_SERVICE

 ; total value
 mov r9, r8

 ; convert the value into a percentage without the remainder
 mov rax, qword [rsp]
 xor edx, edx
 mov rcx, 100
 mul rcx

 ; zero total value?
 test r9, r9
 jz .zero

 div r9
 jmp .store

.zero:
 xor eax, eax

.store:
 mov qword [rsp], rax

 ; restore the original registers
 pop rax
 pop r10
 pop r9
 pop r8
 pop rdx
 pop rcx

 ret

 macro_debug "software: tm_percent_memory"
