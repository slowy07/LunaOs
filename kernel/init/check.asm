
; input:
;	rsi - pointer to the NUL-terminated check name
kernel_init_check_pass:
 push rax
 push rsi
 push rdx

 cld
 call driver_serial_send
 lea rsi, [rel kernel_init_check_string_pass]
 call driver_serial_send

 pop rdx
 pop rsi
 pop rax
 ret

; input:
;	rsi - pointer to the NUL-terminated check name
;	rdx - pointer to the NUL-terminated failure reason
kernel_init_check_fail_fatal:
 cld
 call driver_serial_send
 lea rsi, [rel kernel_init_check_string_fail]
 call driver_serial_send
 mov rsi, rdx
 call kernel_panic

; input:
;	rsi - pointer to the NUL-terminated check name
;	rdx - pointer to the NUL-terminated failure reason
kernel_init_check_fail_nonfatal:
 push rbx
 push rax
 push rsi
 push rdx

 cld
 call driver_serial_send
 lea rsi, [rel kernel_init_check_string_fail]
 call driver_serial_send

 lea rsi, [rel kernel_init_check_string_reason]
 call driver_serial_send
 mov rsi, qword [rsp]
 call driver_serial_send
 lea rsi, [rel kernel_init_check_string_newline]
 call driver_serial_send

 lea rsi, [rel kernel_init_check_string_prompt]
 call driver_serial_send

 sti
.wait:
 call driver_ps2_keyboard_read
 jz .wait
 cmp bh, KERNEL_IPC_KEYBOARD_EVENT_press
 jne .wait

 lea rsi, [rel kernel_init_check_string_newline]
 call driver_serial_send

 pop rdx
 pop rsi
 pop rax
 pop rbx
 ret

kernel_init_check_string_pass db " .... [pass]", 10, 0
kernel_init_check_string_fail db " .... [fail]", 10, 0
kernel_init_check_string_reason db "  reason: ", 0
kernel_init_check_string_prompt db "press any to continue", 0
kernel_init_check_string_newline db 10, 0

kernel_init_check_name_core db "core fundamental", 0
kernel_init_check_name_dma db "dma", 0
kernel_init_check_name_stream db "stream", 0
kernel_init_check_name_acpi db "acpi", 0
kernel_init_check_name_page db "page", 0
kernel_init_check_name_library db "library", 0
kernel_init_check_name_gdt db "gdt", 0
kernel_init_check_name_idt db "idt", 0
kernel_init_check_name_rtc db "rtc", 0
kernel_init_check_name_ps2 db "ps2", 0
kernel_init_check_name_sb16 db "sb16", 0
kernel_init_check_name_ipc db "ipc", 0
kernel_init_check_name_vfs db "vfs", 0
kernel_init_check_name_storage db "storage", 0
kernel_init_check_name_network db "network", 0
kernel_init_check_name_task db "task", 0
kernel_init_check_name_services db "services", 0
kernel_init_check_name_smp db "smp", 0

kernel_init_check_reason_sb16 db "SB16 DMA selftest failed; audio disabled.", 0
kernel_init_check_reason_sb16_forced db "simulated SB16 DMA selftest failure; audio disabled.", 0
kernel_init_check_reason_storage db "no IDE drives detected; block storage unavailable.", 0
kernel_init_check_reason_network db "network controller tables incomplete; network unavailable.", 0
