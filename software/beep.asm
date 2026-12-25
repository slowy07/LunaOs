 %include "software/beep/config.asm"

beep:
 ; allocate one page for the square-wave samples
 mov ax, KERNEL_SERVICE_PROCESS_memory_alloc
 mov ecx, STATIC_PAGE_SIZE_byte
 int KERNEL_SERVICE
 jc .end
 mov qword [rel beep_buffer_address], rdi

 ; fill the page with an 800 Hz square wave at 8000 Hz:
 ; 5 samples high and 5 samples low, unsigned 8-bit mono PCM
 mov ecx, STATIC_PAGE_SIZE_byte
 mov al, 0xC0
 mov bl, 0x05

.fill:
 mov byte [rdi], al
 inc rdi
 dec ecx
 jz .filled
 dec bl
 jnz .fill
 mov bl, 0x05
 xor al, 0x80
 jmp .fill

.filled:
 ; play the page through the SB16 audio syscall
 mov ax, KERNEL_SERVICE_AUDIO_play
 mov ecx, STATIC_PAGE_SIZE_byte
 mov rsi, qword [rel beep_buffer_address]
 int KERNEL_SERVICE
 jc .failed

 ; release the sample page
 mov ax, KERNEL_SERVICE_PROCESS_memory_release
 mov ecx, STATIC_PAGE_SIZE_byte
 mov rdi, qword [rel beep_buffer_address]
 int KERNEL_SERVICE
 jmp .end

.failed:
 ; release the sample page
 mov ax, KERNEL_SERVICE_PROCESS_memory_release
 mov ecx, STATIC_PAGE_SIZE_byte
 mov rdi, qword [rel beep_buffer_address]
 int KERNEL_SERVICE

 ; report the failure on the output stream
 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov ecx, beep_string_error_end - beep_string_error
 mov rsi, beep_string_error
 int KERNEL_SERVICE

.end:
 ; terminate the program
 xor ax, ax
 int KERNEL_SERVICE

 macro_debug "software: beep"

 %include "software/beep/data.asm"
