
; Sound Blaster 16 ISA DMA client

DRIVER_SB16_PORT_base equ 0x0220
DRIVER_SB16_PORT_dsp_reset equ DRIVER_SB16_PORT_base + 0x06
DRIVER_SB16_PORT_dsp_read equ DRIVER_SB16_PORT_base + 0x0A
DRIVER_SB16_PORT_dsp_write equ DRIVER_SB16_PORT_base + 0x0C
DRIVER_SB16_PORT_dsp_write_status equ DRIVER_SB16_PORT_base + 0x0C
DRIVER_SB16_PORT_dsp_read_status equ DRIVER_SB16_PORT_base + 0x0E

DRIVER_SB16_IRQ_number equ 0x05
DRIVER_SB16_IO_APIC_register equ KERNEL_IO_APIC_iowin + (DRIVER_SB16_IRQ_number * 0x02)

DRIVER_SB16_DMA_channel equ 0x01
DRIVER_SB16_DMA_direction equ DRIVER_DMA_DIRECTION_memory_to_device

DRIVER_SB16_DSP_speaker_on equ 0xD1
DRIVER_SB16_DSP_stop_8bit equ 0xD0
DRIVER_SB16_DSP_set_rate equ 0x41
DRIVER_SB16_DSP_set_block_size equ 0x48
DRIVER_SB16_DSP_output_8bit_single equ 0x14
DRIVER_SB16_DSP_output_8bit_autoinit equ 0x1C
DRIVER_SB16_DSP_exit_autoinit_8bit equ 0xDA

DRIVER_SB16_PLAY_MODE_single equ 0x00
DRIVER_SB16_PLAY_MODE_autoinit equ 0x01

DRIVER_SB16_SAMPLE_RATE_Hz equ 8000
DRIVER_SB16_TIMEOUT_margin_ticks equ DRIVER_RTC_Hz * 4
DRIVER_SB16_WRITE_TIMEOUT_ticks equ DRIVER_RTC_Hz / 10
DRIVER_SB16_PRESENT_yes equ 0x01
DRIVER_SB16_ACTIVE_yes equ 0x01

driver_sb16_irq_count dq STATIC_EMPTY
driver_sb16_present db STATIC_EMPTY
driver_sb16_active db STATIC_EMPTY
 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
driver_sb16_selftest_result dq STATIC_MAX_unsigned

; hardware interrupt handler on IRQ 5
driver_sb16:
 ; preserve the original registers
 push rax
 push rdx

 ; acknowledge the 8-bit DMA completion interrupt
 mov dx, DRIVER_SB16_PORT_dsp_read_status
 in al, dx

 ; count only completions belonging to an armed playback
 cmp byte [rel driver_sb16_active], STATIC_EMPTY
 je .acknowledged
 lock inc qword [rel driver_sb16_irq_count]

.acknowledged:
 ; tell the LAPIC that the hardware interrupt has been handled
 mov rax, qword [rel kernel_apic_base_address]
 mov dword [rax + KERNEL_APIC_EOI_register], STATIC_EMPTY

 ; restore the original registers
 pop rdx
 pop rax

 ; return from the hardware interrupt
 iretq

; input:
;	al - byte to write to the DSP command/data port
; output:
;	CF flag, set if the DSP write status stayed busy past the timeout
; preserve rax, rcx, rdx
driver_sb16_write:
 ; preserve the original registers
 push rax
 push rcx
 push rdx

 ; hold the byte while polling the write status with a bounded wait
 mov ah, al
 mov dx, DRIVER_SB16_PORT_dsp_write_status
 mov rcx, qword [rel driver_rtc_microtime]
 add rcx, DRIVER_SB16_WRITE_TIMEOUT_ticks

.wait:
 ; wait while the DSP write buffer is busy (bit 7 set)
 in al, dx
 test al, 0x80
 jz .ready
 cmp qword [rel driver_rtc_microtime], rcx
 jae .timeout
 jmp .wait

.ready:
 ; send the byte to the DSP
 mov dx, DRIVER_SB16_PORT_dsp_write
 mov al, ah
 out dx, al
 clc
 jmp .restore

.timeout:
 stc

.restore:
 ; restore the original registers
 pop rdx
 pop rcx
 pop rax
 ret

; output:
;	CF flag, set if no Sound Blaster 16 answered the DSP reset
driver_sb16_init:
 ; preserve the original registers
 push rax
 push rcx
 push rdx

 ; assert and release the DSP reset
 mov al, 0x01
 mov dx, DRIVER_SB16_PORT_dsp_reset
 out dx, al

 ; wait at least 3 microseconds
 mov ecx, 0x00000004
.delay:
 in al, 0x80
 loop .delay

 xor al, al
 out dx, al

 ; wait for the reset response
 mov dx, DRIVER_SB16_PORT_dsp_read_status
 mov ecx, 0x00010000
.wait:
 in al, dx
 test al, 0x80
 jnz .answer
 loop .wait
 jmp .error

.answer:
 ; the DSP must report 0xAA after reset
 mov dx, DRIVER_SB16_PORT_dsp_read
 in al, dx
 cmp al, 0xAA
 jne .error

 mov byte [rel driver_sb16_present], DRIVER_SB16_PRESENT_yes
 clc
 jmp .restore

.error:
 mov byte [rel driver_sb16_present], STATIC_EMPTY
 stc

.restore:
 ; restore the original registers
 pop rdx
 pop rcx
 pop rax
 ret

; input:
;	rsi - physical buffer address for 8-bit unsigned mono samples
;	rcx - buffer length in bytes (1..65536)
; output:
;	CF flag, set if DMA setup, playback, or completion failed
driver_sb16_play:
 ; preserve the original registers modified by the wrapper
 push rdx
 push r8

 ; single-cycle playback waits for one completion interrupt
 mov dl, DRIVER_SB16_PLAY_MODE_single
 mov r8, 0x01
 call driver_sb16_play_mode

 ; restore the original registers
 pop r8
 pop rdx
 ret

; input:
;	rsi - physical buffer address for 8-bit unsigned mono samples
;	rcx - buffer length in bytes (1..65536)
;	r8 - number of auto-init DMA block completions to wait for
; output:
;	CF flag, set if the mode argument, DMA setup, playback, or completion failed
driver_sb16_play_autoinit:
 ; preserve the original register modified by the wrapper
 push rdx

 ; auto-init playback loops until r8 completion interrupts arrive
 mov dl, DRIVER_SB16_PLAY_MODE_autoinit
 call driver_sb16_play_mode

 ; restore the original register
 pop rdx
 ret

; internal playback helper
;	input:
;		rsi - physical buffer address
;		rcx - buffer length in bytes
;		dl - DRIVER_SB16_PLAY_MODE_single or _autoinit
;		r8 - number of completion interrupts to wait for
;	output:
;		CF flag, set on failure
driver_sb16_play_mode:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rdi
 push r8
 push r9
 push r10
 push r11

 ; validate the playback mode and target completion count
 mov bl, dl
 cmp bl, DRIVER_SB16_PLAY_MODE_single
 je .mode_ok
 cmp bl, DRIVER_SB16_PLAY_MODE_autoinit
 jne .error

.mode_ok:
 mov r11, r8
 test r11, r11
 jz .error

 ; refuse playback when no card passed the DSP reset
 cmp byte [rel driver_sb16_present], STATIC_EMPTY
 je .error

 mov r8, rsi
 mov r9, rcx

 ; compute the timeout from the requested blocks and block length
 mov rax, r9
 mul r11
 test rdx, rdx
 jnz .error
 mov rcx, DRIVER_SB16_SAMPLE_RATE_Hz
 div rcx
 mov rcx, DRIVER_RTC_Hz
 mul rcx
 test rdx, rdx
 jnz .error
 add rax, DRIVER_SB16_TIMEOUT_margin_ticks
 jc .error
 mov r10, rax

 ; claim the 8-bit DMA channel used by the Sound Blaster 16
 mov al, DRIVER_SB16_DMA_channel
 call driver_dma_acquire
 jc .error

 ; keep interrupts from counting while the channel is being set up
 mov byte [rel driver_sb16_active], STATIC_EMPTY

 ; program the DMA channel for memory-to-device transfer
 mov al, DRIVER_SB16_DMA_channel
 mov rsi, r8
 mov rcx, r9
 mov dl, DRIVER_SB16_DMA_direction
 cmp bl, DRIVER_SB16_PLAY_MODE_autoinit
 jne .prepare_dma
 or dl, DRIVER_DMA_MODE_auto_init

.prepare_dma:
 call driver_dma_prepare
 jc .release

 ; enable the speaker
 mov al, DRIVER_SB16_DSP_speaker_on
 call driver_sb16_write
 jc .abort

 ; program the output sample rate
 mov al, DRIVER_SB16_DSP_set_rate
 call driver_sb16_write
 jc .abort
 mov al, DRIVER_SB16_SAMPLE_RATE_Hz >> 8
 call driver_sb16_write
 jc .abort
 mov al, DRIVER_SB16_SAMPLE_RATE_Hz & 0xFF
 call driver_sb16_write
 jc .abort

 ; select single-cycle or auto-init output
 cmp bl, DRIVER_SB16_PLAY_MODE_autoinit
 je .program_autoinit

 ; start a single-cycle 8-bit DMA output block
 mov al, DRIVER_SB16_DSP_output_8bit_single
 call driver_sb16_write
 jc .abort
 jmp .program_length

.program_autoinit:
 ; set the auto-init block size before starting the command
 mov al, DRIVER_SB16_DSP_set_block_size
 call driver_sb16_write
 jc .abort
 mov rax, r9
 dec rax
 call driver_sb16_write
 jc .abort
 mov rax, r9
 dec rax
 shr rax, STATIC_MOVE_HIGH_TO_AL_shift
 call driver_sb16_write
 jc .abort
 mov al, DRIVER_SB16_DSP_output_8bit_autoinit
 call driver_sb16_write
 jc .abort
 jmp .start_dma

.program_length:
 mov rax, r9
 dec rax
 call driver_sb16_write
 jc .abort
 mov rax, r9
 dec rax
 shr rax, STATIC_MOVE_HIGH_TO_AL_shift
 call driver_sb16_write
 jc .abort

.start_dma:
 ; ack leftovers, reset the count and arm the gate just before unmasking
 pushfq
 cli
 mov dx, DRIVER_SB16_PORT_dsp_read_status
 in al, dx
 mov qword [rel driver_sb16_irq_count], STATIC_EMPTY
 mov byte [rel driver_sb16_active], DRIVER_SB16_ACTIVE_yes
 mov al, DRIVER_SB16_DMA_channel
 call driver_dma_start
 jc .start_failed
 popfq
 jmp .wait_start

.start_failed:
 popfq
 jmp .abort

.wait_start:
 ; wait for the requested DMA completion interrupts with the timeout
 mov rax, qword [rel driver_rtc_microtime]
 add rax, r10
 mov r10, rax

.wait:
 cmp qword [rel driver_sb16_irq_count], r11
 jae .complete
 cmp qword [rel driver_rtc_microtime], r10
 jae .abort
 jmp .wait

.complete:
 ; mask DMA, halt the DSP output, then release the channel
 mov byte [rel driver_sb16_active], STATIC_EMPTY
 xor edi, edi
 mov al, DRIVER_SB16_DMA_channel
 call driver_dma_stop
 jnc .complete_dsp
 mov dil, 1

.complete_dsp:
 cmp bl, DRIVER_SB16_PLAY_MODE_autoinit
 jne .complete_stop
 mov al, DRIVER_SB16_DSP_exit_autoinit_8bit
 call driver_sb16_write
 jnc .complete_stop
 mov dil, 1

.complete_stop:
 mov al, DRIVER_SB16_DSP_stop_8bit
 call driver_sb16_write
 jnc .complete_release
 mov dil, 1

.complete_release:
 mov al, DRIVER_SB16_DMA_channel
 call driver_dma_release
 jc .error
 test dil, dil
 jnz .error
 clc
 jmp .restore

.abort:
 ; mask DMA first, halt the DSP best-effort, then release the channel
 mov byte [rel driver_sb16_active], STATIC_EMPTY
 mov al, DRIVER_SB16_DMA_channel
 call driver_dma_stop
 cmp bl, DRIVER_SB16_PLAY_MODE_autoinit
 jne .abort_stop
 mov al, DRIVER_SB16_DSP_exit_autoinit_8bit
 call driver_sb16_write

.abort_stop:
 mov al, DRIVER_SB16_DSP_stop_8bit
 call driver_sb16_write
 mov al, DRIVER_SB16_DMA_channel
 call driver_dma_release
 jmp .error

.release:
 mov byte [rel driver_sb16_active], STATIC_EMPTY
 mov al, DRIVER_SB16_DMA_channel
 call driver_dma_release
 jmp .error

.error:
 stc

.restore:
 ; restore the original registers
 pop r11
 pop r10
 pop r9
 pop r8
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax
 ret

; output:
;	CF flag, set if the DMA playback check failed
;	driver_sb16_selftest_result - failing step, or 0 on success
driver_sb16_selftest:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rdi
 push r8
 push rbp
 push r12

 mov qword [rel driver_sb16_selftest_result], STATIC_MAX_unsigned

 ; allocate one page for the square-wave test signal
 push rbp
 xor ebp, ebp
 call kernel_memory_alloc_page
 pop rbp
 jc .fail_alloc

 mov r12, rdi

 ; fill one page with an approximately 440 Hz square wave at 8 kHz
 mov rdi, r12
 mov ecx, STATIC_PAGE_SIZE_byte
 mov bl, 0x09
 mov al, 0xC0

.fill:
 mov byte [rdi], al
 inc rdi
 dec bl
 jnz .next
 mov bl, 0x09
 xor al, 0x80

.next:
 dec rcx
 jnz .fill

 ; play the page through DMA channel 1 with a single-cycle transfer
 mov rsi, r12
 mov ecx, STATIC_PAGE_SIZE_byte
 call driver_sb16_play
 jc .fail_play

 ; verify auto-init reloads the buffer for two DMA blocks
 mov rsi, r12
 mov ecx, STATIC_PAGE_SIZE_byte
 mov r8, 0x02
 call driver_sb16_play_autoinit
 jc .fail_autoinit

 ; release the test page
 mov rdi, r12
 call kernel_memory_release_page
 jc .fail_release

 mov qword [rel driver_sb16_selftest_result], STATIC_EMPTY
 clc
 jmp .restore

.fail_alloc:
 mov eax, 1
 jmp .fail

.fail_play:
 mov rdi, r12
 call kernel_memory_release_page
 mov eax, 2
 jmp .fail

.fail_release:
 mov eax, 3
 jmp .fail

.fail_autoinit:
 mov rdi, r12
 call kernel_memory_release_page
 mov eax, 4
 jmp .fail

.fail:
 mov qword [rel driver_sb16_selftest_result], rax
 stc

.restore:
 ; restore the original registers
 pop r12
 pop rbp
 pop r8
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax
 ret
