
kernel_init_sb16:
 ; detect and reset an ISA Sound Blaster 16
 call driver_sb16_init
 jc .absent ; no card present

 ; mount the DMA completion interrupt handler on IRQ 5
 mov eax, KERNEL_IDT_IRQ_offset + DRIVER_SB16_IRQ_number
 mov bx, KERNEL_IDT_TYPE_irq
 mov rdi, driver_sb16
 call kernel_idt_mount

 ; program the IRQ 5 vector into the I/O APIC
 mov eax, KERNEL_IDT_IRQ_offset + DRIVER_SB16_IRQ_number
 mov ebx, DRIVER_SB16_IO_APIC_register
 call kernel_io_apic_connect

 ; verify an 8-bit DMA transfer through channel 1 with silent samples
 call driver_sb16_selftest
 jc .failed

%ifdef LUNA_TEST_BOOTCHECK_FAIL
 ; test-only forced nonfatal failure to exercise the boot prompt
 mov byte [rel driver_sb16_present], STATIC_EMPTY
 lea rsi, [rel kernel_init_check_name_sb16]
 lea rdx, [rel kernel_init_check_reason_sb16_forced]
 call kernel_init_check_fail_nonfatal
 jmp .done
%endif

 lea rsi, [rel kernel_init_check_name_sb16]
 call kernel_init_check_pass
 jmp .done

.failed:
 ; disable the failed card and keep booting after the prompt
 mov byte [rel driver_sb16_present], STATIC_EMPTY
 lea rsi, [rel kernel_init_check_name_sb16]
 lea rdx, [rel kernel_init_check_reason_sb16]
 call kernel_init_check_fail_nonfatal
 jmp .done

.absent:
 lea rsi, [rel kernel_init_check_name_sb16]
 call kernel_init_check_pass

.done:
