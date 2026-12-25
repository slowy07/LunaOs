
KERNEL_IPC_TYPE_SYSTEM equ 0x00 ; message carries data: system
KERNEL_IPC_TYPE_KEYBOARD equ 0x01 ; message carries data: keyboard
KERNEL_IPC_TYPE_MOUSE equ 0x02 ; message carries data: mouse
KERNEL_IPC_TYPE_GRAPHICS equ 0x03 ; message carries data: screen
KERNEL_IPC_TYPE_INTERNAL equ 0x04 ; message carries data: parent <> child/thread

KERNEL_IPC_MOUSE_EVENT_left_press equ 0
KERNEL_IPC_MOUSE_EVENT_left_release equ 1
KERNEL_IPC_MOUSE_EVENT_right_press equ 2
KERNEL_IPC_MOUSE_EVENT_right_release equ 3

KERNEL_IPC_KEYBOARD_MODIFIER_shift equ 1 << 0
KERNEL_IPC_KEYBOARD_MODIFIER_ctrl equ 1 << 1
KERNEL_IPC_KEYBOARD_MODIFIER_alt equ 1 << 2
KERNEL_IPC_KEYBOARD_MODIFIER_capslock equ 1 << 3
KERNEL_IPC_KEYBOARD_MODIFIER_numlock equ 1 << 4

KERNEL_IPC_KEYBOARD_EVENT_press equ 0
KERNEL_IPC_KEYBOARD_EVENT_release equ 1

 struc KERNEL_IPC_STRUCTURE
.ttl resb 8
.pid_source resb 8
.pid_destination resb 8
.type resb 1
.reserved resb 7
.data:
.size resb 8
.pointer resb 8
.other resb 32
.SIZE:
 endstruc

KERNEL_IPC_STRUCTURE_sequence equ KERNEL_IPC_STRUCTURE.reserved
KERNEL_IPC_STRUCTURE_flag_owned equ KERNEL_IPC_STRUCTURE.reserved + 4
KERNEL_IPC_STRUCTURE_flag_occupied equ KERNEL_IPC_STRUCTURE.reserved + 5

 struc KERNEL_IPC_STRUCTURE_DATA_MOUSE
.x resb 2
.y resb 2
.object_id resb 8
.event resb 1
.reserved resb 7
 endstruc

 struc KERNEL_IPC_STRUCTURE_DATA_KEYBOARD
.code resb 2
.modifiers resb 1
.event resb 1
.reserved resb 4
 endstruc
