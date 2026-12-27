
zero_protected_mode:
 ; disable interrupts if the boot program is in 16-bit mode
 ; they will be restored afterwards
 cli

 ; load the global descriptor table for 32-bit mode
 lgdt [zero_protected_mode_header_gdt_32bit]

 ; switch the processor to protected mode
 mov eax, cr0
 bts eax, 0 ; set the first bit of CR0
 mov cr0, eax

 ; jump to the 32-bit code
 jmp long 0x0008:zero_protected_mode_entry

; we keep all tables at a full address
 align 0x10
zero_protected_mode_table_gdt_32bit:
 ; null descriptor
 dq 0x0000000000000000
 ; code descriptor
 dq 0000000011001111100110000000000000000000000000001111111111111111b
 ; data descriptor
 dq 0000000011001111100100100000000000000000000000001111111111111111b
zero_protected_mode_table_gdt_32bit_end:

zero_protected_mode_header_gdt_32bit:
 dw zero_protected_mode_table_gdt_32bit_end - zero_protected_mode_table_gdt_32bit - 0x01
 dd zero_protected_mode_table_gdt_32bit

; 32-bit boot program code
 [bits 32]

zero_protected_mode_entry:
 ; point the data, extra and stack descriptors at the data space
 mov ax, 0x10
 mov ds, ax ; data segment
 mov es, ax ; extra segment
 mov ss, ax ; stack segment

%ifdef LUNA_TEST
 ; confirm legacy 32-bit protected mode: PE set, PG clear, 32-bit D segments
 mov eax, cr0
 test eax, 1
 jz .protected_mode_failed
 test eax, 0x80000000
 jnz .protected_mode_failed
 mov ax, cs
 cmp ax, 0x08
 jne .protected_mode_failed
 mov al, byte [zero_protected_mode_table_gdt_32bit + 8 + 5]
 and al, 0xFE
 cmp al, 0x98
 jne .protected_mode_failed
 mov al, byte [zero_protected_mode_table_gdt_32bit + 8 + 6]
 and al, 0xF0
 cmp al, 0xC0
 jne .protected_mode_failed
 mov al, byte [zero_protected_mode_table_gdt_32bit + 16 + 5]
 and al, 0xFE
 cmp al, 0x92
 jne .protected_mode_failed
 mov al, byte [zero_protected_mode_table_gdt_32bit + 16 + 6]
 and al, 0xF0
 cmp al, 0xC0
 jne .protected_mode_failed
 or byte [zero_boot_mode_mask], 2
.protected_mode_failed:
%endif
