
kernel_init_string_name db KERNEL_name
kernel_init_string_name_end:

kernel_init_string_error_memory db "Error: Memory map damaged.", STATIC_SCANCODE_TERMINATOR
kernel_init_string_error_memory_low db "Error: Not enough memory.", STATIC_SCANCODE_TERMINATOR
kernel_init_string_error_dma db "Error: ISA DMA selftest failed.", STATIC_SCANCODE_TERMINATOR
kernel_init_string_error_sb16 db "Error: SB16 DMA selftest failed.", STATIC_SCANCODE_TERMINATOR
kernel_init_string_error_acpi_header db "Error: RSDP/XSDP not found.", STATIC_SCANCODE_TERMINATOR
kernel_init_string_error_acpi db "Error: RSDT/XSDT not recognized.", STATIC_SCANCODE_TERMINATOR
kernel_init_string_error_apic db "Error: APIC not found.", STATIC_SCANCODE_TERMINATOR
kernel_init_string_error_ioapic db "Error: I/O APIC not found.", STATIC_SCANCODE_TERMINATOR
kernel_init_string_error_ps2 db "Error: PS/2 controller initialisation failed.", STATIC_SCANCODE_TERMINATOR

kernel_init_string_storage_ide_hd_path db "/dev/hd"
kernel_init_string_storage_ide_hd_letter db "a"
kernel_init_string_storage_ide_hd_end:

kernel_init_apic_semaphore db STATIC_FALSE
kernel_init_ioapic_semaphore db STATIC_FALSE
kernel_init_smp_semaphore db STATIC_FALSE
kernel_init_ap_semaphore db STATIC_FALSE
kernel_init_ap_count dw STATIC_EMPTY

kernel_init_apic_id_highest db STATIC_EMPTY

kernel_init_services_list:
%ifdef LUNA_TEST
 dq kernel_test
 dq kernel_test_end - kernel_test
 db 4
 db "test"
%endif
 dq kernel_gc
 dq kernel_gc_end - kernel_gc
 db 17
 db "garbage collector"
 dq kernel_wm
 dq kernel_wm_end - kernel_wm
 db 14
 db "window manager"
 dq kernel_gui
 dq kernel_gui_end - kernel_gui
 db 24
 db "graphical user interface"
 dq service_tx
 dq service_tx_end - service_tx
 db 16
 db "network transmit"
 dq service_network
 dq service_network_end - service_network
 db 15
 db "network service"
 dq service_http
 dq service_http_end - service_http
 db 12
 db "http service"

 ; end of services
 dq STATIC_EMPTY

kernel_init_vfs_directory_structure:
 db 0x04
 db "/bin"
 db 0x04
 db "/etc"
 db 0x04
 db "/dev"
 db 0x04
 db "/var"

 ; end of the directory structure
 db STATIC_EMPTY

kernel_init_vfs_files:
 dq kernel_init_vfs_file_shell
 dq kernel_init_vfs_file_shell_end - kernel_init_vfs_file_shell
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 10
 db "/bin/shell"

 dq kernel_init_vfs_file_hello
 dq kernel_init_vfs_file_hello_end - kernel_init_vfs_file_hello
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 10
 db "/bin/hello"

 dq kernel_init_vfs_file_tm
 dq kernel_init_vfs_file_tm_end - kernel_init_vfs_file_tm
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 7
 db "/bin/tm"

 dq kernel_init_vfs_file_console
 dq kernel_init_vfs_file_console_end - kernel_init_vfs_file_console
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 12
 db "/bin/console"

 dq kernel_init_vfs_file_ls
 dq kernel_init_vfs_file_ls_end - kernel_init_vfs_file_ls
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 7
 db "/bin/ls"

 dq kernel_init_vfs_file_cat
 dq kernel_init_vfs_file_cat_end - kernel_init_vfs_file_cat
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 8
 db "/bin/cat"

 dq kernel_init_vfs_file_lulu
 dq kernel_init_vfs_file_lulu_end - kernel_init_vfs_file_lulu
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 9
 db "/bin/lulu"

 dq kernel_init_vfs_file_redia
 dq kernel_init_vfs_file_redia_end - kernel_init_vfs_file_redia
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 10
 db "/bin/redia"

 dq kernel_init_vfs_file_calculator
 dq kernel_init_vfs_file_calculator_end - kernel_init_vfs_file_calculator
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 15
 db "/bin/calculator"

 dq kernel_init_vfs_file_tetris
 dq kernel_init_vfs_file_tetris_end - kernel_init_vfs_file_tetris
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 11
 db "/bin/tetris"

 dq kernel_init_vfs_file_fetch
 dq kernel_init_vfs_file_fetch_end - kernel_init_vfs_file_fetch
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 10
 db "/bin/fetch"

 dq kernel_init_vfs_file_beep
 dq kernel_init_vfs_file_beep_end - kernel_init_vfs_file_beep
 dw KERNEL_VFS_FILE_MODE_USER_full_control | KERNEL_VFS_FILE_MODE_GROUP_execute_or_traverse | KERNEL_VFS_FILE_MODE_OTHER_execute_or_traverse
 db 9
 db "/bin/beep"

 dq kernel_init_vfs_file_hostname
 dq kernel_init_vfs_file_hostname_end - kernel_init_vfs_file_hostname
 dw KERNEL_VFS_FILE_MODE_USER_read | KERNEL_VFS_FILE_MODE_USER_read | KERNEL_VFS_FILE_MODE_USER_read | KERNEL_VFS_FILE_MODE_OTHER_read
 db 13
 db "/etc/hostname"

 dq kernel_init_vfs_file_welcome
 dq kernel_init_vfs_file_welcome_end - kernel_init_vfs_file_welcome
 dw KERNEL_VFS_FILE_MODE_USER_read | KERNEL_VFS_FILE_MODE_USER_read | KERNEL_VFS_FILE_MODE_USER_read | KERNEL_VFS_FILE_MODE_OTHER_read
 db 16
 db "/var/welcome.txt"


 ; end of the file list
 dq STATIC_EMPTY

kernel_init_vfs_file_shell incbin "build/shell"
kernel_init_vfs_file_shell_end:
kernel_init_vfs_file_hello incbin "build/hello"
kernel_init_vfs_file_hello_end:
kernel_init_vfs_file_tm incbin "build/tm"
kernel_init_vfs_file_tm_end:
kernel_init_vfs_file_console incbin "build/console"
kernel_init_vfs_file_console_end:
kernel_init_vfs_file_ls incbin "build/ls"
kernel_init_vfs_file_ls_end:
kernel_init_vfs_file_cat incbin "build/cat"
kernel_init_vfs_file_cat_end:
kernel_init_vfs_file_lulu incbin "build/lulu"
kernel_init_vfs_file_lulu_end:
kernel_init_vfs_file_redia incbin "build/redia"
kernel_init_vfs_file_redia_end:
kernel_init_vfs_file_calculator incbin "build/calculator"
kernel_init_vfs_file_calculator_end:
kernel_init_vfs_file_tetris incbin "build/tetris"
kernel_init_vfs_file_tetris_end:
kernel_init_vfs_file_fetch incbin "build/fetch"
kernel_init_vfs_file_fetch_end:
kernel_init_vfs_file_beep incbin "build/beep"
kernel_init_vfs_file_beep_end:

kernel_init_vfs_file_hostname incbin "fs/etc/hostname"
kernel_init_vfs_file_hostname_end:

kernel_init_vfs_file_welcome incbin "fs/var/welcome.txt"
kernel_init_vfs_file_welcome_end:

kernel_init_boot_file:
 incbin "build/boot"
kernel_init_boot_file_end:

 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
kernel_init_library_file incbin "build/library"
kernel_init_library_file_end:
