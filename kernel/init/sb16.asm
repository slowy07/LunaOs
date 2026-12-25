
kernel_init_sb16:
 ; detect and reset an ISA Sound Blaster 16
 call driver_sb16_init
 jc .done ; no card present

 ; mount the DMA completion interrupt handler on IRQ 5
 mov eax, KERNEL_IDT_IRQ_offset + DRIVER_SB16_IRQ_number
 mov bx, KERNEL_IDT_TYPE_irq
 mov rdi, driver_sb16
 call kernel_idt_mount

 ; program the IRQ 5 vector into the I/O APIC
 mov eax, KERNEL_IDT_IRQ_offset + DRIVER_SB16_IRQ_number
 mov ebx, DRIVER_SB16_IO_APIC_register
 call kernel_io_apic_connect

 ; verify a real 8-bit DMA transfer through channel 1
 call driver_sb16_selftest
 jnc .done

 ; abort when the attached card fails the DMA check
 mov rsi, kernel_init_string_error_sb16
 call kernel_panic

.done:
