
; ISA DMA controller (8237A compatible) driver

DRIVER_DMA_PORT0_status_command equ 0x0008
DRIVER_DMA_PORT0_mask equ 0x000A
DRIVER_DMA_PORT0_mode equ 0x000B
DRIVER_DMA_PORT0_flipflop equ 0x000C
DRIVER_DMA_PORT0_master_clear equ 0x000D

DRIVER_DMA_PORT1_status_command equ 0x00D0
DRIVER_DMA_PORT1_mask equ 0x00D4
DRIVER_DMA_PORT1_mode equ 0x00D6
DRIVER_DMA_PORT1_flipflop equ 0x00D8
DRIVER_DMA_PORT1_master_clear equ 0x00DA

DRIVER_DMA_MAX_address equ 0x01000000
DRIVER_DMA_MAX_length_8 equ 0x00010000
DRIVER_DMA_MAX_length_16 equ 0x00020000

DRIVER_DMA_DIRECTION_device_to_memory equ 0x04
DRIVER_DMA_DIRECTION_memory_to_device equ 0x08

DRIVER_DMA_MODE_single equ 0x40
DRIVER_DMA_MODE_auto_init equ 0x10

DRIVER_DMA_CHANNEL_FLAG_valid equ 1
DRIVER_DMA_CHANNEL_FLAG_word equ 2

 struc DRIVER_DMA_STRUCTURE_CHANNEL
.address resw 1
.count resw 1
.page resw 1
.mask resw 1
.mode resw 1
.flipflop resw 1
.flags resb 1
.reserved resb 3
.SIZE:
 endstruc

 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
driver_dma_channels:
 ; channel 0 (reserved)
 dw 0x0000, 0x0001, 0x0087, 0x000A, 0x000B, 0x000C
 db STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY
 ; channel 1 (8-bit)
 dw 0x0002, 0x0003, 0x0083, 0x000A, 0x000B, 0x000C
 db DRIVER_DMA_CHANNEL_FLAG_valid, STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY
 ; channel 2 (8-bit)
 dw 0x0004, 0x0005, 0x0081, 0x000A, 0x000B, 0x000C
 db DRIVER_DMA_CHANNEL_FLAG_valid, STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY
 ; channel 3 (8-bit)
 dw 0x0006, 0x0007, 0x0082, 0x000A, 0x000B, 0x000C
 db DRIVER_DMA_CHANNEL_FLAG_valid, STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY
 ; channel 4 (cascade, reserved)
 dw 0x00C0, 0x00C2, 0x008F, 0x00D4, 0x00D6, 0x00D8
 db STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY
 ; channel 5 (16-bit)
 dw 0x00C4, 0x00C6, 0x008B, 0x00D4, 0x00D6, 0x00D8
 db DRIVER_DMA_CHANNEL_FLAG_valid | DRIVER_DMA_CHANNEL_FLAG_word, STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY
 ; channel 6 (16-bit)
 dw 0x00C8, 0x00CA, 0x0089, 0x00D4, 0x00D6, 0x00D8
 db DRIVER_DMA_CHANNEL_FLAG_valid | DRIVER_DMA_CHANNEL_FLAG_word, STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY
 ; channel 7 (16-bit)
 dw 0x00CC, 0x00CE, 0x008A, 0x00D4, 0x00D6, 0x00D8
 db DRIVER_DMA_CHANNEL_FLAG_valid | DRIVER_DMA_CHANNEL_FLAG_word, STATIC_EMPTY, STATIC_EMPTY, STATIC_EMPTY

 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
driver_dma_semaphore db STATIC_FALSE
driver_dma_owner_mask dq STATIC_EMPTY
driver_dma_selftest_result dq STATIC_MAX_unsigned

; input:
;	al - channel number
; output:
;	CF flag, set if the channel number is invalid
;	rax - zero-extended channel number
;	rdi - channel record
driver_dma_channel_entry:
 ; preserve the original registers
 push rdx

 ; validate the channel number
 movzx rax, al
 cmp rax, 0x08
 jae .invalid

 ; point at the channel record
 mov rdi, rax
 shl rdi, STATIC_MULTIPLE_BY_16_shift
 lea rdx, [rel driver_dma_channels]
 add rdi, rdx
 clc
 pop rdx
 ret

.invalid:
 stc
 pop rdx
 ret

driver_dma_init:
 ; preserve the original registers
 push rax
 push rdx
 push rdi

 ; serialize controller initialisation
 macro_lock driver_dma_semaphore, 0

 ; master clear both controllers
 xor al, al
 mov dx, DRIVER_DMA_PORT0_master_clear
 out dx, al
 mov dx, DRIVER_DMA_PORT1_master_clear
 out dx, al

 ; no channel owned by a device driver yet
 mov qword [rel driver_dma_owner_mask], STATIC_EMPTY

 ; put the cascade channel 4 in cascade mode and unmask it
 mov al, 0xC0
 mov dx, DRIVER_DMA_PORT1_mode
 out dx, al
 xor al, al
 mov dx, DRIVER_DMA_PORT1_mask
 out dx, al

 ; release controller access
 macro_unlock driver_dma_semaphore, 0

 ; restore the original registers
 pop rdi
 pop rdx
 pop rax

 clc
 ret

; input:
;	al - channel number
; output:
;	CF flag, set if the channel is invalid or already owned
driver_dma_acquire:
 ; preserve the original registers
 push rax
 push rcx
 push rdx
 push rdi

 ; locate and validate the channel record
 call driver_dma_channel_entry
 jc .error
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_valid
 jz .error

 ; build the ownership bit
 mov rcx, rax
 mov rdx, 1
 shl rdx, cl

 ; serialize ownership changes
 macro_lock driver_dma_semaphore, 0
 test qword [rel driver_dma_owner_mask], rdx
 jnz .owned
 or qword [rel driver_dma_owner_mask], rdx
 macro_unlock driver_dma_semaphore, 0
 clc
 jmp .restore

.owned:
 macro_unlock driver_dma_semaphore, 0

.error:
 stc

.restore:
 ; restore the original registers
 pop rdi
 pop rdx
 pop rcx
 pop rax
 ret

; input:
;	al - channel number
; output:
;	CF flag, set if the channel is invalid or not owned
driver_dma_release:
 ; preserve the original registers
 push rax
 push rcx
 push rdx
 push rdi
 push r8

 ; locate and validate the channel record
 call driver_dma_channel_entry
 jc .error
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_valid
 jz .error

 ; build the ownership bit
 mov rcx, rax
 mov r8, 1
 shl r8, cl

 ; serialize ownership changes
 macro_lock driver_dma_semaphore, 0
 test qword [rel driver_dma_owner_mask], r8
 jz .not_owned

 ; mask the channel before releasing ownership
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.mask]
 mov eax, ecx
 and eax, 0x03
 or al, 0x04
 out dx, al

 ; clear the ownership bit
 lock btr qword [rel driver_dma_owner_mask], rcx
 macro_unlock driver_dma_semaphore, 0
 clc
 jmp .restore

.not_owned:
 macro_unlock driver_dma_semaphore, 0

.error:
 stc

.restore:
 ; restore the original registers
 pop r8
 pop rdi
 pop rdx
 pop rcx
 pop rax
 ret

; input:
;	al - channel number
;	rsi - physical buffer address (kernel identity-mapped)
;	rcx - transfer length in bytes
;	dl - direction: device_to_memory or memory_to_device,
;	     optionally ORed with DRIVER_DMA_MODE_auto_init
; output:
;	CF flag, set if the request is invalid or the channel is not owned
driver_dma_prepare:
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

 movzx r8d, al
 mov r9, rsi
 mov r10, rcx
 movzx r11d, dl

 ; locate and validate the channel record
 call driver_dma_channel_entry
 jc .error
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_valid
 jz .error

 ; validate the transfer direction and optional auto-init flag
 cmp r11b, DRIVER_DMA_DIRECTION_device_to_memory
 je .direction_ok
 cmp r11b, DRIVER_DMA_DIRECTION_memory_to_device
 je .direction_ok
 cmp r11b, DRIVER_DMA_DIRECTION_device_to_memory | DRIVER_DMA_MODE_auto_init
 je .direction_ok
 cmp r11b, DRIVER_DMA_DIRECTION_memory_to_device | DRIVER_DMA_MODE_auto_init
 jne .error

.direction_ok:
 ; validate the buffer range
 test r10, r10
 jz .error
 cmp r9, KERNEL_BASE_address
 jb .error
 mov rax, r9
 add rax, r10
 jc .error
 cmp rax, DRIVER_DMA_MAX_address
 ja .error

 ; apply the channel transfer width constraints
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_word
 jnz .word_channel

 ; 8-bit channel: up to 64 KiB without crossing a 64 KiB boundary
 cmp r10, DRIVER_DMA_MAX_length_8
 ja .error
 mov rbx, r9
 shr rbx, 16
 mov rax, r9
 add rax, r10
 dec rax
 shr rax, 16
 cmp rax, rbx
 jne .error
 jmp .validated

.word_channel:
 ; 16-bit channel: even address and length, up to 128 KiB, within a 128 KiB boundary
 cmp r10, DRIVER_DMA_MAX_length_16
 ja .error
 test r10, 0x01
 jnz .error
 test r9, 0x01
 jnz .error
 mov rbx, r9
 shr rbx, 17
 mov rax, r9
 add rax, r10
 dec rax
 shr rax, 17
 cmp rax, rbx
 jne .error

.validated:
 ; serialize controller programming
 mov rcx, r8
 mov rdx, 1
 shl rdx, cl
 macro_lock driver_dma_semaphore, 0
 test qword [rel driver_dma_owner_mask], rdx
 jz .not_owned

 ; make sure the channel is masked during programming
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.mask]
 mov eax, r8d
 and eax, 0x03
 or al, 0x04
 out dx, al

 ; write the page register
 mov rbx, r9
 shr rbx, 16
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_word
 jz .write_page
 and bl, 0xFE
.write_page:
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.page]
 mov al, bl
 out dx, al

 ; reset the byte pointer flip-flop and write the start address
 xor al, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flipflop]
 out dx, al
 mov rbx, r9
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_word
 jz .write_address
 shr rbx, 1
.write_address:
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.address]
 mov al, bl
 out dx, al
 mov al, bh
 out dx, al

 ; reset the byte pointer flip-flop and write the count register
 xor al, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flipflop]
 out dx, al
 mov rbx, r10
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_word
 jz .write_count
 shr rbx, 1
.write_count:
 dec rbx
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.count]
 mov al, bl
 out dx, al
 mov al, bh
 out dx, al

 ; write the mode register: single mode, address increment, optional auto-init
 mov eax, r8d
 and eax, 0x03
 or al, DRIVER_DMA_MODE_single
 or al, r11b
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.mode]
 out dx, al

 macro_unlock driver_dma_semaphore, 0
 clc
 jmp .restore

.not_owned:
 macro_unlock driver_dma_semaphore, 0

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

; input:
;	al - channel number
; output:
;	CF flag, set if the channel is invalid or not owned
driver_dma_start:
 ; preserve the original registers
 push rax
 push rcx
 push rdx
 push rdi
 push r8

 ; locate and validate the channel record
 call driver_dma_channel_entry
 jc .error
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_valid
 jz .error

 ; build the ownership bit
 mov rcx, rax
 mov r8, 1
 shl r8, cl

 ; serialize controller access
 macro_lock driver_dma_semaphore, 0
 test qword [rel driver_dma_owner_mask], r8
 jz .not_owned

 ; unmask only the target channel
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.mask]
 mov eax, ecx
 and eax, 0x03
 out dx, al

 macro_unlock driver_dma_semaphore, 0
 clc
 jmp .restore

.not_owned:
 macro_unlock driver_dma_semaphore, 0

.error:
 stc

.restore:
 ; restore the original registers
 pop r8
 pop rdi
 pop rdx
 pop rcx
 pop rax
 ret

; input:
;	al - channel number
; output:
;	CF flag, set if the channel is invalid or not owned
driver_dma_stop:
 ; preserve the original registers
 push rax
 push rcx
 push rdx
 push rdi
 push r8

 ; locate and validate the channel record
 call driver_dma_channel_entry
 jc .error
 test byte [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flags], DRIVER_DMA_CHANNEL_FLAG_valid
 jz .error

 ; build the ownership bit
 mov rcx, rax
 mov r8, 1
 shl r8, cl

 ; serialize controller access
 macro_lock driver_dma_semaphore, 0
 test qword [rel driver_dma_owner_mask], r8
 jz .not_owned

 ; mask only the target channel
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.mask]
 mov eax, ecx
 and eax, 0x03
 or al, 0x04
 out dx, al

 macro_unlock driver_dma_semaphore, 0
 clc
 jmp .restore

.not_owned:
 macro_unlock driver_dma_semaphore, 0

.error:
 stc

.restore:
 ; restore the original registers
 pop r8
 pop rdi
 pop rdx
 pop rcx
 pop rax
 ret

; output:
;	CF flag, set if the register readback check failed
;	driver_dma_selftest_result - 0 on success, failure step otherwise
driver_dma_selftest:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rdi

 mov qword [rel driver_dma_selftest_result], STATIC_MAX_unsigned

 ; reserved and invalid channels cannot be acquired
 xor al, al
 call driver_dma_acquire
 jnc .fail1
 mov al, 0x04
 call driver_dma_acquire
 jnc .fail2
 mov al, 0x08
 call driver_dma_acquire
 jnc .fail3

 ; acquire channel 1 and reject a second acquire
 mov al, 0x01
 call driver_dma_acquire
 jc .fail4
 mov al, 0x01
 call driver_dma_acquire
 jnc .fail5

 ; invalid prepare requests on the owned 8-bit channel
 mov al, 0x01
 mov rsi, 0x00100000
 xor ecx, ecx
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jnc .fail6

 mov al, 0x01
 mov rsi, 0x00FFFF00
 mov ecx, 0x00000200
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jnc .fail7

 mov al, 0x01
 mov rsi, 0x0010FFF0
 mov ecx, 0x00000020
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jnc .fail8

 mov al, 0x01
 mov rsi, 0x00100000
 mov ecx, 0x00000010
 xor edx, edx
 call driver_dma_prepare
 jnc .fail9

 ; valid 8-bit prepare and register readback
 mov al, 0x01
 mov rsi, 0x00201234
 mov ecx, 0x00000100
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory
 call driver_dma_prepare
 jc .fail10

 mov al, 0x01
 call driver_dma_channel_entry
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.page]
 in al, dx
 cmp al, 0x20
 jne .fail11

 xor al, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flipflop]
 out dx, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.address]
 in al, dx
 mov bl, al
 in al, dx
 mov bh, al
 cmp bx, 0x1234
 jne .fail12

 xor al, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flipflop]
 out dx, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.count]
 in al, dx
 mov bl, al
 in al, dx
 mov bh, al
 cmp bx, 0x00FF
 jne .fail13

 mov al, 0x01
 call driver_dma_release
 jc .fail14

 ; auto-init mode is accepted on an owned 8-bit channel
 mov al, 0x01
 call driver_dma_acquire
 jc .fail24
 mov al, 0x01
 mov rsi, 0x00100000
 mov ecx, 0x00000010
 mov dl, DRIVER_DMA_DIRECTION_device_to_memory | DRIVER_DMA_MODE_auto_init
 call driver_dma_prepare
 jc .fail25
 mov al, 0x01
 call driver_dma_release
 jc .fail26

 ; 16-bit channel validation and register readback
 mov al, 0x05
 call driver_dma_acquire
 jc .fail15

 mov al, 0x05
 mov rsi, 0x00200001
 mov ecx, 0x00000004
 mov dl, DRIVER_DMA_DIRECTION_memory_to_device
 call driver_dma_prepare
 jnc .fail16

 mov al, 0x05
 mov rsi, 0x00200000
 mov ecx, 0x00000003
 mov dl, DRIVER_DMA_DIRECTION_memory_to_device
 call driver_dma_prepare
 jnc .fail17

 mov al, 0x05
 mov rsi, 0x0011FFFE
 mov ecx, 0x00000004
 mov dl, DRIVER_DMA_DIRECTION_memory_to_device
 call driver_dma_prepare
 jnc .fail18

 mov al, 0x05
 mov rsi, 0x00123456
 mov ecx, 0x00000102
 mov dl, DRIVER_DMA_DIRECTION_memory_to_device
 call driver_dma_prepare
 jc .fail19

 mov al, 0x05
 call driver_dma_channel_entry
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.page]
 in al, dx
 cmp al, 0x12
 jne .fail20

 xor al, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flipflop]
 out dx, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.address]
 in al, dx
 mov bl, al
 in al, dx
 mov bh, al
 cmp bx, 0x1A2B
 jne .fail21

 xor al, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.flipflop]
 out dx, al
 mov dx, word [rdi + DRIVER_DMA_STRUCTURE_CHANNEL.count]
 in al, dx
 mov bl, al
 in al, dx
 mov bh, al
 cmp bx, 0x0080
 jne .fail22

 mov al, 0x05
 call driver_dma_release
 jc .fail23

 mov qword [rel driver_dma_selftest_result], STATIC_EMPTY
 clc
 jmp .restore

.fail1:
 mov eax, 1
 jmp .fail
.fail2:
 mov eax, 2
 jmp .fail
.fail3:
 mov eax, 3
 jmp .fail
.fail4:
 mov eax, 4
 jmp .fail
.fail5:
 mov eax, 5
 jmp .fail
.fail6:
 mov eax, 6
 jmp .fail
.fail7:
 mov eax, 7
 jmp .fail
.fail8:
 mov eax, 8
 jmp .fail
.fail9:
 mov eax, 9
 jmp .fail
.fail10:
 mov eax, 10
 jmp .fail
.fail11:
 mov eax, 11
 jmp .fail
.fail12:
 mov eax, 12
 jmp .fail
.fail13:
 mov eax, 13
 jmp .fail
.fail14:
 mov eax, 14
 jmp .fail
.fail15:
 mov eax, 15
 jmp .fail
.fail16:
 mov eax, 16
 jmp .fail
.fail17:
 mov eax, 17
 jmp .fail
.fail18:
 mov eax, 18
 jmp .fail
.fail19:
 mov eax, 19
 jmp .fail
.fail20:
 mov eax, 20
 jmp .fail
.fail21:
 mov eax, 21
 jmp .fail
.fail22:
 mov eax, 22
 jmp .fail
.fail23:
 mov eax, 23
 jmp .fail
.fail24:
 mov eax, 24
 jmp .fail
.fail25:
 mov eax, 25
 jmp .fail
.fail26:
 mov eax, 26
 jmp .fail

.fail:
 mov qword [rel driver_dma_selftest_result], rax
 stc

.restore:
 ; restore the original registers
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax
 ret
