
DRIVER_PS2_KEYBOARD_IRQ_number equ 0x01 ; 1
DRIVER_PS2_KEYBOARD_IO_APIC_register equ KERNEL_IO_APIC_iowin + (DRIVER_PS2_KEYBOARD_IRQ_number * 0x02)

DRIVER_PS2_MOUSE_IRQ_number equ 0x0C ; 12
DRIVER_PS2_MOUSE_IO_APIC_register equ KERNEL_IO_APIC_iowin + (DRIVER_PS2_MOUSE_IRQ_number * 0x02)

DRIVER_PS2_PORT_DATA equ 0x60
DRIVER_PS2_PORT_COMMAND_OR_STATUS equ 0x64

DRIVER_PS2_DEVICE_ID_GET equ 0xF2
DRIVER_PS2_DEVICE_SET_SAMPLE_RATE equ 0xF3
DRIVER_PS2_DEVICE_PACKETS_ENABLE equ 0xF4
DRIVER_PS2_DEVICE_PACKETS_DISABLE equ 0xF5
DRIVER_PS2_DEVICE_SET_DEFAULT equ 0xF6
DRIVER_PS2_DEVICE_RESET equ 0xFF

DRIVER_PS2_DEVICE_MOUSE_TYPE_STANDARD equ 0x00
DRIVER_PS2_DEVICE_MOUSE_TYPE_WHEEL equ 0x03
DRIVER_PS2_DEVICE_MOUSE_TYPE_BUTTONS_ADDITIONAL equ 0x04
DRIVER_PS2_DEVICE_MOUSE_PACKET_LMB_bit equ 0
DRIVER_PS2_DEVICE_MOUSE_PACKET_RMB_bit equ 1
DRIVER_PS2_DEVICE_MOUSE_PACKET_MMB_bit equ 2
DRIVER_PS2_DEVICE_MOUSE_PACKET_ALWAYS_ONE_bit equ 3
DRIVER_PS2_DEVICE_MOUSE_PACKET_X_SIGNED_bit equ 4
DRIVER_PS2_DEVICE_MOUSE_PACKET_Y_SIGNED_bit equ 5
DRIVER_PS2_DEVICE_MOUSE_PACKET_OVERFLOW_x equ 6
DRIVER_PS2_DEVICE_MOUSE_PACKET_OVERFLOW_y equ 7
DRIVER_PS2_DEVICE_MOUSE_mask equ 0xFFFFFFFFFFFFFF00

DRIVER_PS2_STATUS_output equ 00000001b
DRIVER_PS2_STATUS_input equ 00000010b
DRIVER_PS2_STATUS_system_flag equ 00000100b
DRIVER_PS2_STATUS_command_data equ 00001000b
DRIVER_PS2_STATUS_output_second equ 00100000b
DRIVER_PS2_STATUS_timeout equ 01000000b
DRIVER_PS2_STATUS_parity equ 10000000b

DRIVER_PS2_COMMAND_CONFIGURATION_GET equ 0x20
DRIVER_PS2_COMMAND_CONFIGURATION_SET equ 0x60
DRIVER_PS2_COMMAND_DISABLE_SECOND_PORT equ 0xA7
DRIVER_PS2_COMMAND_ENABLE_SECOND_PORT equ 0xA8
DRIVER_PS2_COMMAND_TEST_PORT_SECOND equ 0xA9
DRIVER_PS2_COMMAND_TEST_CONTROLLER equ 0xAA
DRIVER_PS2_COMMAND_TEST_PORT_FIRST equ 0xAB
DRIVER_PS2_COMMAND_DISABLE_FIRST_PORT equ 0xAD
DRIVER_PS2_COMMAND_ENABLE_FIRST_PORT equ 0xAE
DRIVER_PS2_COMMAND_CONTROLLER_INPUT_READ equ 0xC0
DRIVER_PS2_COMMAND_CONTROLLER_OUTPUT_READ equ 0xD0
DRIVER_PS2_COMMAND_PORT_SECOND_BYTE_SEND equ 0xD4

DRIVER_PS2_ANSWER_SELF_TEST_SUCCESS equ 0xAA
DRIVER_PS2_ANSWER_COMMAND_ACKNOWLEDGED equ 0xFA
DRIVER_PS2_ANSWER_FAIL equ 0xFC
DRIVER_PS2_ANSWER_COMMAND_RESEND equ 0xFE

DRIVER_PS2_CONTROLLER_CONFIGURATION_BIT_FIRST_PORT_INTERRUPT equ 0
DRIVER_PS2_CONTROLLER_CONFIGURATION_BIT_SECOND_PORT_INTERRUPT equ 1
DRIVER_PS2_CONTROLLER_CONFIGURATION_BIT_SYSTEM_FLAG equ 2
DRIVER_PS2_CONTROLLER_CONFIGURATION_BIT_FIRST_PORT_CLOCK equ 4
DRIVER_PS2_CONTROLLER_CONFIGURATION_BIT_SECOND_PORT_CLOCK equ 5
DRIVER_PS2_CONTROLLER_CONFIGURATION_BIT_FIRST_PORT_TRANSLATION equ 6

DRIVER_PS2_KEYBOARD_sequence equ 0xE0
DRIVER_PS2_KEYBOARD_sequence_alternative equ 0xE1

DRIVER_PS2_KEYBOARD_key_release equ 0x0080

DRIVER_PS2_KEYBOARD_STATE_off equ 0
DRIVER_PS2_KEYBOARD_STATE_on equ 1

DRIVER_PS2_KEYBOARD_RING_SIZE equ 32
DRIVER_PS2_KEYBOARD_RING_MASK equ DRIVER_PS2_KEYBOARD_RING_SIZE - 1

 struc DRIVER_PS2_KEYBOARD_EVENT
.code resb 2
.modifiers resb 1
.event resb 1
.reserved resb 4
.SIZE:
 endstruc

DRIVER_PS2_KEYBOARD_PRESS_BACKSPACE equ 0x0008
DRIVER_PS2_KEYBOARD_PRESS_TAB equ 0x0009
DRIVER_PS2_KEYBOARD_PRESS_ENTER equ 0x000D
DRIVER_PS2_KEYBOARD_PRESS_ESC equ 0x001B
DRIVER_PS2_KEYBOARD_PRESS_CTRL_LEFT equ 0x001D
DRIVER_PS2_KEYBOARD_PRESS_SHIFT_LEFT equ 0xE02A
DRIVER_PS2_KEYBOARD_PRESS_SHIFT_RIGHT equ 0xE036
DRIVER_PS2_KEYBOARD_PRESS_ALT_LEFT equ 0xE038
DRIVER_PS2_KEYBOARD_PRESS_CAPSLOCK equ 0xE03A
DRIVER_PS2_KEYBOARD_PRESS_F1 equ 0xE03B
DRIVER_PS2_KEYBOARD_PRESS_F2 equ 0xE03C
DRIVER_PS2_KEYBOARD_PRESS_F3 equ 0xE03D
DRIVER_PS2_KEYBOARD_PRESS_F4 equ 0xE03E
DRIVER_PS2_KEYBOARD_PRESS_F5 equ 0xE03F
DRIVER_PS2_KEYBOARD_PRESS_F6 equ 0xE040
DRIVER_PS2_KEYBOARD_PRESS_F7 equ 0xE041
DRIVER_PS2_KEYBOARD_PRESS_F8 equ 0xE042
DRIVER_PS2_KEYBOARD_PRESS_F9 equ 0xE043
DRIVER_PS2_KEYBOARD_PRESS_F10 equ 0xE044
DRIVER_PS2_KEYBOARD_PRESS_NUMLOCK equ 0xE045
DRIVER_PS2_KEYBOARD_PRESS_NUMLOCK_5 equ 0xE04C
DRIVER_PS2_KEYBOARD_PRESS_F11 equ 0xE057
DRIVER_PS2_KEYBOARD_PRESS_F12 equ 0xE158
DRIVER_PS2_KEYBOARD_PRESS_CTRL_RIGHT equ 0xE01D
DRIVER_PS2_KEYBOARD_PRESS_ALT_RIGHT equ 0xE038
DRIVER_PS2_KEYBOARD_PRESS_HOME equ 0xE047
DRIVER_PS2_KEYBOARD_PRESS_ARROW_UP equ 0xE048
DRIVER_PS2_KEYBOARD_PRESS_PAGE_UP equ 0xE049
DRIVER_PS2_KEYBOARD_PRESS_ARROW_LEFT equ 0xE04B
DRIVER_PS2_KEYBOARD_PRESS_ARROW_RIGHT equ 0xE04D
DRIVER_PS2_KEYBOARD_PRESS_END equ 0xE04F
DRIVER_PS2_KEYBOARD_PRESS_ARROW_DOWN equ 0xE050
DRIVER_PS2_KEYBOARD_PRESS_PAGE_DOWN equ 0xE051
DRIVER_PS2_KEYBOARD_PRESS_INSERT equ 0xE052
DRIVER_PS2_KEYBOARD_PRESS_DELETE equ 0xE053

 align STATIC_QWORD_SIZE_byte, db STATIC_EMPTY
driver_ps2_mouse_position:
driver_ps2_mouse_x dw STATIC_EMPTY
driver_ps2_mouse_y dw STATIC_EMPTY
driver_ps2_mouse_type db STATIC_EMPTY
driver_ps2_mouse_packet db STATIC_EMPTY
driver_ps2_mouse_state dw STATIC_EMPTY

 align STATIC_QWORD_SIZE_byte, db STATIC_EMPTY
driver_ps2_mouse_snapshot dq STATIC_EMPTY

 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
driver_ps2_keyboard_ring_head dq STATIC_EMPTY
driver_ps2_keyboard_ring_tail dq STATIC_EMPTY

 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
driver_ps2_keyboard_ring:
 times DRIVER_PS2_KEYBOARD_RING_SIZE * DRIVER_PS2_KEYBOARD_EVENT.SIZE db STATIC_EMPTY

driver_ps2_keyboard_prefix db STATIC_EMPTY
driver_ps2_keyboard_pause db STATIC_EMPTY
driver_ps2_keyboard_shift_left db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_shift_right db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_ctrl_left db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_ctrl_right db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_alt_left db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_alt_right db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_capslock db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_numlock db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_capslock_down db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_numlock_down db DRIVER_PS2_KEYBOARD_STATE_off
driver_ps2_keyboard_modifiers db STATIC_EMPTY

 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
driver_ps2_keyboard_matrix_normal:
 dw STATIC_EMPTY ; 0x00
 dw DRIVER_PS2_KEYBOARD_PRESS_ESC ; 0x01 ESC
 dw 0x0031 ; 0x02 '1'
 dw 0x0032 ; 0x03 '2'
 dw 0x0033 ; 0x04 '3'
 dw 0x0034 ; 0x05 '4'
 dw 0x0035 ; 0x06 '5'
 dw 0x0036 ; 0x07 '6'
 dw 0x0037 ; 0x08 '7'
 dw 0x0038 ; 0x09 '8'
 dw 0x0039 ; 0x0A '9'
 dw 0x0030 ; 0x0B '0'
 dw 0x002D ; 0x0C '-'
 dw 0x003D ; 0x0D '='
 dw DRIVER_PS2_KEYBOARD_PRESS_BACKSPACE ; 0x0E BACKSPACE
 dw DRIVER_PS2_KEYBOARD_PRESS_TAB ; 0x0F TAB
 dw 0x0071 ; 0x10 'q'
 dw 0x0077 ; 0x11 'w'
 dw 0x0065 ; 0x12 'e'
 dw 0x0072 ; 0x13 'r'
 dw 0x0074 ; 0x14 't'
 dw 0x0079 ; 0x15 'y'
 dw 0x0075 ; 0x16 'u'
 dw 0x0069 ; 0x17 'i'
 dw 0x006F ; 0x18 'o'
 dw 0x0070 ; 0x19 'p'
 dw 0x005B ; 0x1A '['
 dw 0x005D ; 0x1B ']'
 dw DRIVER_PS2_KEYBOARD_PRESS_ENTER ; 0x1C ENTER
 dw DRIVER_PS2_KEYBOARD_PRESS_CTRL_LEFT ; 0x1D CTRL_LEFT
 dw 0x0061 ; 0x1E 'a'
 dw 0x0073 ; 0x1F 's'
 dw 0x0064 ; 0x20 'd'
 dw 0x0066 ; 0x21 'f'
 dw 0x0067 ; 0x22 'g'
 dw 0x0068 ; 0x23 'h'
 dw 0x006A ; 0x24 'j'
 dw 0x006B ; 0x25 'k'
 dw 0x006C ; 0x26 'l'
 dw 0x003B ; 0x27 ';'
 dw 0x0027 ; 0x28 "'"
 dw 0x0060 ; 0x29 '`'
 dw DRIVER_PS2_KEYBOARD_PRESS_SHIFT_LEFT ; 0x2A SHIFT_LEFT
 dw 0x005C ; 0x2B '\\'
 dw 0x007A ; 0x2C 'z'
 dw 0x0078 ; 0x2D 'x'
 dw 0x0063 ; 0x2E 'c'
 dw 0x0076 ; 0x2F 'v'
 dw 0x0062 ; 0x30 'b'
 dw 0x006E ; 0x31 'n'
 dw 0x006D ; 0x32 'm'
 dw 0x002C ; 0x33 ','
 dw 0x002E ; 0x34 '.'
 dw 0x002F ; 0x35 '/'
 dw DRIVER_PS2_KEYBOARD_PRESS_SHIFT_RIGHT ; 0x36 SHIFT_RIGHT
 dw 0x002A ; 0x37 '*' keypad multiply
 dw DRIVER_PS2_KEYBOARD_PRESS_ALT_LEFT ; 0x38 ALT_LEFT
 dw 0x0020 ; 0x39 space
 dw DRIVER_PS2_KEYBOARD_PRESS_CAPSLOCK ; 0x3A CAPSLOCK
 dw DRIVER_PS2_KEYBOARD_PRESS_F1 ; 0x3B F1
 dw DRIVER_PS2_KEYBOARD_PRESS_F2 ; 0x3C F2
 dw DRIVER_PS2_KEYBOARD_PRESS_F3 ; 0x3D F3
 dw DRIVER_PS2_KEYBOARD_PRESS_F4 ; 0x3E F4
 dw DRIVER_PS2_KEYBOARD_PRESS_F5 ; 0x3F F5
 dw DRIVER_PS2_KEYBOARD_PRESS_F6 ; 0x40 F6
 dw DRIVER_PS2_KEYBOARD_PRESS_F7 ; 0x41 F7
 dw DRIVER_PS2_KEYBOARD_PRESS_F8 ; 0x42 F8
 dw DRIVER_PS2_KEYBOARD_PRESS_F9 ; 0x43 F9
 dw DRIVER_PS2_KEYBOARD_PRESS_F10 ; 0x44 F10
 dw DRIVER_PS2_KEYBOARD_PRESS_NUMLOCK ; 0x45 NUMLOCK
 dw STATIC_EMPTY ; 0x46
 dw 0x0037 ; 0x47 '7'
 dw 0x0038 ; 0x48 '8'
 dw 0x0039 ; 0x49 '9'
 dw 0x002D ; 0x4A '-'
 dw 0x0034 ; 0x4B '4'
 dw 0x0035 ; 0x4C '5'
 dw 0x0036 ; 0x4D '6'
 dw 0x002B ; 0x4E '+'
 dw 0x0031 ; 0x4F '1'
 dw 0x0032 ; 0x50 '2'
 dw 0x0033 ; 0x51 '3'
 dw 0x0030 ; 0x52 '0'
 dw 0x002E ; 0x53 '.'
 dw STATIC_EMPTY ; 0x54
 dw STATIC_EMPTY ; 0x55
 dw STATIC_EMPTY ; 0x56
 dw DRIVER_PS2_KEYBOARD_PRESS_F11 ; 0x57 F11
 dw DRIVER_PS2_KEYBOARD_PRESS_F12 ; 0x58 F12
 dw STATIC_EMPTY ; 0x59
 dw STATIC_EMPTY ; 0x5A
 dw STATIC_EMPTY ; 0x5B
 dw STATIC_EMPTY ; 0x5C
 dw STATIC_EMPTY ; 0x5D
 dw STATIC_EMPTY ; 0x5E
 dw STATIC_EMPTY ; 0x5F
 dw STATIC_EMPTY ; 0x60
 dw STATIC_EMPTY ; 0x61
 dw STATIC_EMPTY ; 0x62
 dw STATIC_EMPTY ; 0x63
 dw STATIC_EMPTY ; 0x64
 dw STATIC_EMPTY ; 0x65
 dw STATIC_EMPTY ; 0x66
 dw STATIC_EMPTY ; 0x67
 dw STATIC_EMPTY ; 0x68
 dw STATIC_EMPTY ; 0x69
 dw STATIC_EMPTY ; 0x6A
 dw STATIC_EMPTY ; 0x6B
 dw STATIC_EMPTY ; 0x6C
 dw STATIC_EMPTY ; 0x6D
 dw STATIC_EMPTY ; 0x6E
 dw STATIC_EMPTY ; 0x6F
 dw STATIC_EMPTY ; 0x70
 dw STATIC_EMPTY ; 0x71
 dw STATIC_EMPTY ; 0x72
 dw STATIC_EMPTY ; 0x73
 dw STATIC_EMPTY ; 0x74
 dw STATIC_EMPTY ; 0x75
 dw STATIC_EMPTY ; 0x76
 dw STATIC_EMPTY ; 0x77
 dw STATIC_EMPTY ; 0x78
 dw STATIC_EMPTY ; 0x79
 dw STATIC_EMPTY ; 0x7A
 dw STATIC_EMPTY ; 0x7B
 dw STATIC_EMPTY ; 0x7C
 dw STATIC_EMPTY ; 0x7D
 dw STATIC_EMPTY ; 0x7E
 dw STATIC_EMPTY ; 0x7F

driver_ps2_keyboard_matrix_normal_shift:
 dw STATIC_EMPTY ; 0x00
 dw STATIC_EMPTY ; 0x01
 dw 0x0021 ; 0x02 '!'
 dw 0x0040 ; 0x03 '@'
 dw 0x0023 ; 0x04 '#'
 dw 0x0024 ; 0x05 '$'
 dw 0x0025 ; 0x06 '%'
 dw 0x005E ; 0x07 '^'
 dw 0x0026 ; 0x08 '&'
 dw 0x002A ; 0x09 '*'
 dw 0x0028 ; 0x0A '('
 dw 0x0029 ; 0x0B ')'
 dw 0x005F ; 0x0C '_'
 dw 0x002B ; 0x0D '+'
 dw STATIC_EMPTY ; 0x0E
 dw STATIC_EMPTY ; 0x0F
 dw 0x0051 ; 0x10 'Q'
 dw 0x0057 ; 0x11 'W'
 dw 0x0045 ; 0x12 'E'
 dw 0x0052 ; 0x13 'R'
 dw 0x0054 ; 0x14 'T'
 dw 0x0059 ; 0x15 'Y'
 dw 0x0055 ; 0x16 'U'
 dw 0x0049 ; 0x17 'I'
 dw 0x004F ; 0x18 'O'
 dw 0x0050 ; 0x19 'P'
 dw 0x007B ; 0x1A '{'
 dw 0x007D ; 0x1B '}'
 dw STATIC_EMPTY ; 0x1C
 dw STATIC_EMPTY ; 0x1D
 dw 0x0041 ; 0x1E 'A'
 dw 0x0053 ; 0x1F 'S'
 dw 0x0044 ; 0x20 'D'
 dw 0x0046 ; 0x21 'F'
 dw 0x0047 ; 0x22 'G'
 dw 0x0048 ; 0x23 'H'
 dw 0x004A ; 0x24 'J'
 dw 0x004B ; 0x25 'K'
 dw 0x004C ; 0x26 'L'
 dw 0x003A ; 0x27 ':'
 dw 0x0022 ; 0x28 '"'
 dw 0x007E ; 0x29 '~'
 dw STATIC_EMPTY ; 0x2A
 dw 0x007C ; 0x2B '|'
 dw 0x005A ; 0x2C 'Z'
 dw 0x0058 ; 0x2D 'X'
 dw 0x0043 ; 0x2E 'C'
 dw 0x0056 ; 0x2F 'V'
 dw 0x0042 ; 0x30 'B'
 dw 0x004E ; 0x31 'N'
 dw 0x004D ; 0x32 'M'
 dw 0x003C ; 0x33 '<'
 dw 0x003E ; 0x34 '>'
 dw 0x003F ; 0x35 '?'
 dw STATIC_EMPTY ; 0x36
 dw STATIC_EMPTY ; 0x37
 dw STATIC_EMPTY ; 0x38
 dw STATIC_EMPTY ; 0x39
 dw STATIC_EMPTY ; 0x3A
 dw STATIC_EMPTY ; 0x3B
 dw STATIC_EMPTY ; 0x3C
 dw STATIC_EMPTY ; 0x3D
 dw STATIC_EMPTY ; 0x3E
 dw STATIC_EMPTY ; 0x3F
 dw STATIC_EMPTY ; 0x40
 dw STATIC_EMPTY ; 0x41
 dw STATIC_EMPTY ; 0x42
 dw STATIC_EMPTY ; 0x43
 dw STATIC_EMPTY ; 0x44
 dw STATIC_EMPTY ; 0x45
 dw STATIC_EMPTY ; 0x46
 dw STATIC_EMPTY ; 0x47
 dw STATIC_EMPTY ; 0x48
 dw STATIC_EMPTY ; 0x49
 dw STATIC_EMPTY ; 0x4A
 dw STATIC_EMPTY ; 0x4B
 dw STATIC_EMPTY ; 0x4C
 dw STATIC_EMPTY ; 0x4D
 dw STATIC_EMPTY ; 0x4E
 dw STATIC_EMPTY ; 0x4F
 dw STATIC_EMPTY ; 0x50
 dw STATIC_EMPTY ; 0x51
 dw STATIC_EMPTY ; 0x52
 dw STATIC_EMPTY ; 0x53
 dw STATIC_EMPTY ; 0x54
 dw STATIC_EMPTY ; 0x55
 dw STATIC_EMPTY ; 0x56
 dw STATIC_EMPTY ; 0x57
 dw STATIC_EMPTY ; 0x58
 dw STATIC_EMPTY ; 0x59
 dw STATIC_EMPTY ; 0x5A
 dw STATIC_EMPTY ; 0x5B
 dw STATIC_EMPTY ; 0x5C
 dw STATIC_EMPTY ; 0x5D
 dw STATIC_EMPTY ; 0x5E
 dw STATIC_EMPTY ; 0x5F
 dw STATIC_EMPTY ; 0x60
 dw STATIC_EMPTY ; 0x61
 dw STATIC_EMPTY ; 0x62
 dw STATIC_EMPTY ; 0x63
 dw STATIC_EMPTY ; 0x64
 dw STATIC_EMPTY ; 0x65
 dw STATIC_EMPTY ; 0x66
 dw STATIC_EMPTY ; 0x67
 dw STATIC_EMPTY ; 0x68
 dw STATIC_EMPTY ; 0x69
 dw STATIC_EMPTY ; 0x6A
 dw STATIC_EMPTY ; 0x6B
 dw STATIC_EMPTY ; 0x6C
 dw STATIC_EMPTY ; 0x6D
 dw STATIC_EMPTY ; 0x6E
 dw STATIC_EMPTY ; 0x6F
 dw STATIC_EMPTY ; 0x70
 dw STATIC_EMPTY ; 0x71
 dw STATIC_EMPTY ; 0x72
 dw STATIC_EMPTY ; 0x73
 dw STATIC_EMPTY ; 0x74
 dw STATIC_EMPTY ; 0x75
 dw STATIC_EMPTY ; 0x76
 dw STATIC_EMPTY ; 0x77
 dw STATIC_EMPTY ; 0x78
 dw STATIC_EMPTY ; 0x79
 dw STATIC_EMPTY ; 0x7A
 dw STATIC_EMPTY ; 0x7B
 dw STATIC_EMPTY ; 0x7C
 dw STATIC_EMPTY ; 0x7D
 dw STATIC_EMPTY ; 0x7E
 dw STATIC_EMPTY ; 0x7F

driver_ps2_keyboard_matrix_extended:
 dw STATIC_EMPTY ; 0x00
 dw STATIC_EMPTY ; 0x01
 dw STATIC_EMPTY ; 0x02
 dw STATIC_EMPTY ; 0x03
 dw STATIC_EMPTY ; 0x04
 dw STATIC_EMPTY ; 0x05
 dw STATIC_EMPTY ; 0x06
 dw STATIC_EMPTY ; 0x07
 dw STATIC_EMPTY ; 0x08
 dw STATIC_EMPTY ; 0x09
 dw STATIC_EMPTY ; 0x0A
 dw STATIC_EMPTY ; 0x0B
 dw STATIC_EMPTY ; 0x0C
 dw STATIC_EMPTY ; 0x0D
 dw STATIC_EMPTY ; 0x0E
 dw STATIC_EMPTY ; 0x0F
 dw STATIC_EMPTY ; 0x10
 dw STATIC_EMPTY ; 0x11
 dw STATIC_EMPTY ; 0x12
 dw STATIC_EMPTY ; 0x13
 dw STATIC_EMPTY ; 0x14
 dw STATIC_EMPTY ; 0x15
 dw STATIC_EMPTY ; 0x16
 dw STATIC_EMPTY ; 0x17
 dw STATIC_EMPTY ; 0x18
 dw STATIC_EMPTY ; 0x19
 dw STATIC_EMPTY ; 0x1A
 dw STATIC_EMPTY ; 0x1B
 dw DRIVER_PS2_KEYBOARD_PRESS_ENTER ; 0x1C keypad Enter
 dw DRIVER_PS2_KEYBOARD_PRESS_CTRL_RIGHT ; 0x1D CTRL_RIGHT
 dw STATIC_EMPTY ; 0x1E
 dw STATIC_EMPTY ; 0x1F
 dw STATIC_EMPTY ; 0x20
 dw STATIC_EMPTY ; 0x21
 dw STATIC_EMPTY ; 0x22
 dw STATIC_EMPTY ; 0x23
 dw STATIC_EMPTY ; 0x24
 dw STATIC_EMPTY ; 0x25
 dw STATIC_EMPTY ; 0x26
 dw STATIC_EMPTY ; 0x27
 dw STATIC_EMPTY ; 0x28
 dw STATIC_EMPTY ; 0x29
 dw STATIC_EMPTY ; 0x2A
 dw STATIC_EMPTY ; 0x2B
 dw STATIC_EMPTY ; 0x2C
 dw STATIC_EMPTY ; 0x2D
 dw STATIC_EMPTY ; 0x2E
 dw STATIC_EMPTY ; 0x2F
 dw STATIC_EMPTY ; 0x30
 dw STATIC_EMPTY ; 0x31
 dw STATIC_EMPTY ; 0x32
 dw STATIC_EMPTY ; 0x33
 dw STATIC_EMPTY ; 0x34
 dw 0x002F ; 0x35 '/' keypad divide
 dw STATIC_EMPTY ; 0x36
 dw STATIC_EMPTY ; 0x37
 dw DRIVER_PS2_KEYBOARD_PRESS_ALT_RIGHT ; 0x38 ALT_RIGHT
 dw STATIC_EMPTY ; 0x39
 dw STATIC_EMPTY ; 0x3A
 dw STATIC_EMPTY ; 0x3B
 dw STATIC_EMPTY ; 0x3C
 dw STATIC_EMPTY ; 0x3D
 dw STATIC_EMPTY ; 0x3E
 dw STATIC_EMPTY ; 0x3F
 dw STATIC_EMPTY ; 0x40
 dw STATIC_EMPTY ; 0x41
 dw STATIC_EMPTY ; 0x42
 dw STATIC_EMPTY ; 0x43
 dw STATIC_EMPTY ; 0x44
 dw STATIC_EMPTY ; 0x45
 dw STATIC_EMPTY ; 0x46
 dw DRIVER_PS2_KEYBOARD_PRESS_HOME ; 0x47 HOME
 dw DRIVER_PS2_KEYBOARD_PRESS_ARROW_UP ; 0x48 ARROW_UP
 dw DRIVER_PS2_KEYBOARD_PRESS_PAGE_UP ; 0x49 PAGE_UP
 dw STATIC_EMPTY ; 0x4A
 dw DRIVER_PS2_KEYBOARD_PRESS_ARROW_LEFT ; 0x4B ARROW_LEFT
 dw STATIC_EMPTY ; 0x4C
 dw DRIVER_PS2_KEYBOARD_PRESS_ARROW_RIGHT ; 0x4D ARROW_RIGHT
 dw STATIC_EMPTY ; 0x4E
 dw DRIVER_PS2_KEYBOARD_PRESS_END ; 0x4F END
 dw DRIVER_PS2_KEYBOARD_PRESS_ARROW_DOWN ; 0x50 ARROW_DOWN
 dw DRIVER_PS2_KEYBOARD_PRESS_PAGE_DOWN ; 0x51 PAGE_DOWN
 dw DRIVER_PS2_KEYBOARD_PRESS_INSERT ; 0x52 INSERT
 dw DRIVER_PS2_KEYBOARD_PRESS_DELETE ; 0x53 DELETE
 dw STATIC_EMPTY ; 0x54
 dw STATIC_EMPTY ; 0x55
 dw STATIC_EMPTY ; 0x56
 dw STATIC_EMPTY ; 0x57
 dw STATIC_EMPTY ; 0x58
 dw STATIC_EMPTY ; 0x59
 dw STATIC_EMPTY ; 0x5A
 dw STATIC_EMPTY ; 0x5B
 dw STATIC_EMPTY ; 0x5C
 dw STATIC_EMPTY ; 0x5D
 dw STATIC_EMPTY ; 0x5E
 dw STATIC_EMPTY ; 0x5F
 dw STATIC_EMPTY ; 0x60
 dw STATIC_EMPTY ; 0x61
 dw STATIC_EMPTY ; 0x62
 dw STATIC_EMPTY ; 0x63
 dw STATIC_EMPTY ; 0x64
 dw STATIC_EMPTY ; 0x65
 dw STATIC_EMPTY ; 0x66
 dw STATIC_EMPTY ; 0x67
 dw STATIC_EMPTY ; 0x68
 dw STATIC_EMPTY ; 0x69
 dw STATIC_EMPTY ; 0x6A
 dw STATIC_EMPTY ; 0x6B
 dw STATIC_EMPTY ; 0x6C
 dw STATIC_EMPTY ; 0x6D
 dw STATIC_EMPTY ; 0x6E
 dw STATIC_EMPTY ; 0x6F
 dw STATIC_EMPTY ; 0x70
 dw STATIC_EMPTY ; 0x71
 dw STATIC_EMPTY ; 0x72
 dw STATIC_EMPTY ; 0x73
 dw STATIC_EMPTY ; 0x74
 dw STATIC_EMPTY ; 0x75
 dw STATIC_EMPTY ; 0x76
 dw STATIC_EMPTY ; 0x77
 dw STATIC_EMPTY ; 0x78
 dw STATIC_EMPTY ; 0x79
 dw STATIC_EMPTY ; 0x7A
 dw STATIC_EMPTY ; 0x7B
 dw STATIC_EMPTY ; 0x7C
 dw STATIC_EMPTY ; 0x7D
 dw STATIC_EMPTY ; 0x7E
 dw STATIC_EMPTY ; 0x7F

driver_ps2_keyboard_keypad_digits:
 dw 0x0037 ; 0x47 '7'
 dw 0x0038 ; 0x48 '8'
 dw 0x0039 ; 0x49 '9'
 dw 0x002D ; 0x4A '-'
 dw 0x0034 ; 0x4B '4'
 dw 0x0035 ; 0x4C '5'
 dw 0x0036 ; 0x4D '6'
 dw 0x002B ; 0x4E '+'
 dw 0x0031 ; 0x4F '1'
 dw 0x0032 ; 0x50 '2'
 dw 0x0033 ; 0x51 '3'
 dw 0x0030 ; 0x52 '0'
 dw 0x002E ; 0x53 '.'

driver_ps2_keyboard_keypad_navigation:
 dw DRIVER_PS2_KEYBOARD_PRESS_HOME ; 0x47
 dw DRIVER_PS2_KEYBOARD_PRESS_ARROW_UP ; 0x48
 dw DRIVER_PS2_KEYBOARD_PRESS_PAGE_UP ; 0x49
 dw 0x002D ; 0x4A '-'
 dw DRIVER_PS2_KEYBOARD_PRESS_ARROW_LEFT ; 0x4B
 dw DRIVER_PS2_KEYBOARD_PRESS_NUMLOCK_5 ; 0x4C
 dw DRIVER_PS2_KEYBOARD_PRESS_ARROW_RIGHT ; 0x4D
 dw 0x002B ; 0x4E '+'
 dw DRIVER_PS2_KEYBOARD_PRESS_END ; 0x4F
 dw DRIVER_PS2_KEYBOARD_PRESS_ARROW_DOWN ; 0x50
 dw DRIVER_PS2_KEYBOARD_PRESS_PAGE_DOWN ; 0x51
 dw DRIVER_PS2_KEYBOARD_PRESS_INSERT ; 0x52
 dw DRIVER_PS2_KEYBOARD_PRESS_DELETE ; 0x53

driver_ps2_mouse:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx

 ; check whether the data belongs to the pointing device (mouse)
 in al, DRIVER_PS2_PORT_COMMAND_OR_STATUS
 test al, DRIVER_PS2_STATUS_output_second
 jz .end ; no

 ; fetch a message from the PS2 controller
 xor eax, eax
 in al, DRIVER_PS2_PORT_DATA

 ; fetch the current position on the X and Y axes
 mov bx, word [rel driver_ps2_mouse_x]
 mov dx, word [rel driver_ps2_mouse_y]

 ; status?
 cmp byte [rel driver_ps2_mouse_packet], STATIC_TRUE
 jne .no_status ; no

 ; does the status packet carry the "always on" bit?
 bt ax, DRIVER_PS2_DEVICE_MOUSE_PACKET_ALWAYS_ONE_bit
 jnc .end ; error, drop the packet

 ; overflow on the X axis
 bt ax, DRIVER_PS2_DEVICE_MOUSE_PACKET_OVERFLOW_x
 jc .end ; yes, drop the packet

 ; overflow on the Y axis
 bt ax, DRIVER_PS2_DEVICE_MOUSE_PACKET_OVERFLOW_y
 jc .end ; yes, drop the packet

 ; keep the controller status
 mov byte [rel driver_ps2_mouse_state], al

 ; publish a coherent snapshot of the current position and button state
 movzx eax, word [rel driver_ps2_mouse_state]
 shl rax, STATIC_MOVE_EAX_TO_HIGH_shift
 movzx ecx, dx
 shl rcx, STATIC_MOVE_AX_TO_HIGH_shift
 or rax, rcx
 movzx ecx, bx
 or rax, rcx
 mov qword [rel driver_ps2_mouse_snapshot], rax

 ; the next packet is an X axis displacement
 inc byte [rel driver_ps2_mouse_packet]

 ; end of interrupt handling
 jmp .end

.no_status:

 ; X axis displacement?
 cmp byte [rel driver_ps2_mouse_packet], STATIC_FALSE
 jne .no_x ; no

 ; the next packet is a Y axis displacement
 inc byte [rel driver_ps2_mouse_packet]

 ; signed value?
 bt word [rel driver_ps2_mouse_state], DRIVER_PS2_DEVICE_MOUSE_PACKET_X_SIGNED_bit
 jnc .x_unsigned ; no

 ; correct the sign
 neg al

 ; move the pointer left
 sub bx, ax
 jns .ready ; end of packet handling

 ; correct the position on the X axis
 xor bx, bx

 ; end of packet handling
 jmp .ready

.x_unsigned:
 ; move the pointer right
 add bx, ax

 ; pointer off the screen on the X axis?
 cmp bx, word [rel kernel_video_width_pixel]
 jb .ready ; no, end of packet handling

 ; correct the position
 mov bx, word [rel kernel_video_width_pixel]
 dec bx

 ; end of packet handling
 jmp .ready

.no_x:

 ; the next packet is the status
 mov byte [rel driver_ps2_mouse_packet], STATIC_TRUE

 ; signed value?
 bt word [rel driver_ps2_mouse_state], DRIVER_PS2_DEVICE_MOUSE_PACKET_Y_SIGNED_bit
 jnc .y_unsigned ; no

 ; correct the sign
 neg al

 ; move the pointer up
 add dx, ax

 ; pointer off the screen on the Y axis?
 cmp dx, word [rel kernel_video_height_pixel]
 jb .ready ; no, end of packet handling

 ; correct the position
 mov dx, word [rel kernel_video_height_pixel]
 dec dx

 ; end of packet handling
 jmp .ready

.y_unsigned:
 ; move the pointer down
 sub dx, ax
 jns .ready ; end of packet handling

 ; correct the position on the Y axis
 xor dx, dx

.ready:
 ; keep the new pointer position
 mov word [rel driver_ps2_mouse_x], bx
 mov word [rel driver_ps2_mouse_y], dx

 ; publish a coherent snapshot of the position and button state
 movzx eax, word [rel driver_ps2_mouse_state]
 shl rax, STATIC_MOVE_EAX_TO_HIGH_shift
 movzx ecx, dx
 shl rcx, STATIC_MOVE_AX_TO_HIGH_shift
 or rax, rcx
 movzx ecx, bx
 or rax, rcx
 mov qword [rel driver_ps2_mouse_snapshot], rax

.end:
 ; tell the LAPIC that the hardware interrupt has been handled
 mov rax, qword [rel kernel_apic_base_address]
 mov dword [rax + KERNEL_APIC_EOI_register], STATIC_EMPTY

 ; restore the original registers
 pop rdx
 pop rcx
 pop rbx
 pop rax

 ; return from the hardware interrupt
 iretq

; clears the keyboard ring, decoder and modifier state
driver_ps2_keyboard_reset:
 mov qword [rel driver_ps2_keyboard_ring_head], STATIC_EMPTY
 mov qword [rel driver_ps2_keyboard_ring_tail], STATIC_EMPTY
 mov byte [rel driver_ps2_keyboard_prefix], STATIC_EMPTY
 mov byte [rel driver_ps2_keyboard_pause], STATIC_EMPTY
 mov byte [rel driver_ps2_keyboard_shift_left], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_shift_right], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_ctrl_left], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_ctrl_right], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_alt_left], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_alt_right], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_capslock], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_numlock], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_capslock_down], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_numlock_down], DRIVER_PS2_KEYBOARD_STATE_off
 mov byte [rel driver_ps2_keyboard_modifiers], STATIC_EMPTY
 ret

driver_ps2_keyboard:
 ; preserve the original registers
 push rax

.loop:
 ; fetch the controller status
 in al, DRIVER_PS2_PORT_COMMAND_OR_STATUS

 ; keyboard byte available?
 test al, DRIVER_PS2_STATUS_output
 jz .end

 ; leave second port bytes for the mouse handler
 test al, DRIVER_PS2_STATUS_output_second
 jnz .end

 ; read and decode one keyboard byte
 in al, DRIVER_PS2_PORT_DATA
 call driver_ps2_keyboard_process_byte
 jmp .loop

.end:
 ; tell the LAPIC that the hardware interrupt has been handled
 mov rax, qword [rel kernel_apic_base_address]
 mov dword [rax + KERNEL_APIC_EOI_register], STATIC_EMPTY

 ; restore the original registers
 pop rax

 ; return from the hardware interrupt
 iretq

; input:
; al - raw keyboard byte
driver_ps2_keyboard_process_byte:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rdi

 ; keep the raw byte for prefix handling
 mov bl, al
 mov al, byte [rel driver_ps2_keyboard_prefix]
 cmp al, DRIVER_PS2_KEYBOARD_sequence_alternative
 je .pause
 cmp al, DRIVER_PS2_KEYBOARD_sequence
 je .extended

 ; normal prefix
 cmp bl, DRIVER_PS2_KEYBOARD_sequence
 je .start_extended
 cmp bl, DRIVER_PS2_KEYBOARD_sequence_alternative
 je .start_pause
 mov al, bl
 xor ecx, ecx ; CL = 0, normal table
 jmp .decode

.start_extended:
 mov byte [rel driver_ps2_keyboard_prefix], DRIVER_PS2_KEYBOARD_sequence
 jmp .done

.start_pause:
 mov byte [rel driver_ps2_keyboard_prefix], DRIVER_PS2_KEYBOARD_sequence_alternative
 mov byte [rel driver_ps2_keyboard_pause], 0x05
 jmp .done

.extended:
 mov byte [rel driver_ps2_keyboard_prefix], STATIC_EMPTY
 mov al, bl
 mov cl, 0x01 ; CL = 1, extended table
 jmp .decode

.pause:
 dec byte [rel driver_ps2_keyboard_pause]
 jnz .done
 mov byte [rel driver_ps2_keyboard_prefix], STATIC_EMPTY
 jmp .done

.decode:
 ; release bit selects the event type
 mov bh, KERNEL_IPC_KEYBOARD_EVENT_press
 test al, STATIC_SCANCODE_RELEASE_mask
 jz .make
 mov bh, KERNEL_IPC_KEYBOARD_EVENT_release
.make:
 and al, 0x7F
 mov ch, al ; CH = scan code

 ; track modifiers and locks before building the event
 test cl, cl
 jnz .state_extended

 cmp ch, 0x2A ; left Shift
 je .left_shift
 cmp ch, 0x36 ; right Shift
 je .right_shift
 cmp ch, 0x1D ; left Ctrl
 je .left_ctrl
 cmp ch, 0x38 ; left Alt
 je .left_alt
 cmp ch, 0x3A ; Caps Lock
 je .capslock
 cmp ch, 0x45 ; Num Lock
 je .numlock
 jmp .state_done

.left_shift:
 mov rdi, driver_ps2_keyboard_shift_left
 call driver_ps2_keyboard_store_modifier
 jmp .state_done

.right_shift:
 mov rdi, driver_ps2_keyboard_shift_right
 call driver_ps2_keyboard_store_modifier
 jmp .state_done

.left_ctrl:
 mov rdi, driver_ps2_keyboard_ctrl_left
 call driver_ps2_keyboard_store_modifier
 jmp .state_done

.left_alt:
 mov rdi, driver_ps2_keyboard_alt_left
 call driver_ps2_keyboard_store_modifier
 jmp .state_done

.capslock:
 cmp bh, KERNEL_IPC_KEYBOARD_EVENT_release
 je .capslock_release
 cmp byte [rel driver_ps2_keyboard_capslock_down], DRIVER_PS2_KEYBOARD_STATE_on
 je .state_done
 mov byte [rel driver_ps2_keyboard_capslock_down], DRIVER_PS2_KEYBOARD_STATE_on
 xor byte [rel driver_ps2_keyboard_capslock], DRIVER_PS2_KEYBOARD_STATE_on
 jmp .state_done
.capslock_release:
 mov byte [rel driver_ps2_keyboard_capslock_down], DRIVER_PS2_KEYBOARD_STATE_off
 jmp .state_done

.numlock:
 cmp bh, KERNEL_IPC_KEYBOARD_EVENT_release
 je .numlock_release
 cmp byte [rel driver_ps2_keyboard_numlock_down], DRIVER_PS2_KEYBOARD_STATE_on
 je .state_done
 mov byte [rel driver_ps2_keyboard_numlock_down], DRIVER_PS2_KEYBOARD_STATE_on
 xor byte [rel driver_ps2_keyboard_numlock], DRIVER_PS2_KEYBOARD_STATE_on
 jmp .state_done
.numlock_release:
 mov byte [rel driver_ps2_keyboard_numlock_down], DRIVER_PS2_KEYBOARD_STATE_off
 jmp .state_done

.state_extended:
 cmp ch, 0x2A ; PrintScreen fake left Shift
 je .done
 cmp ch, 0x36 ; PrintScreen fake right Shift
 je .done
 cmp ch, 0x1D ; right Ctrl
 je .right_ctrl
 cmp ch, 0x38 ; right Alt
 je .right_alt
 jmp .state_done

.right_ctrl:
 mov rdi, driver_ps2_keyboard_ctrl_right
 call driver_ps2_keyboard_store_modifier
 jmp .state_done

.right_alt:
 mov rdi, driver_ps2_keyboard_alt_right
 call driver_ps2_keyboard_store_modifier
 jmp .state_done

.state_done:
 call driver_ps2_keyboard_update_modifiers

 test cl, cl
 jnz .extended_code

 ; normal keypad digit cluster?
 cmp ch, 0x47
 jb .normal_code
 cmp ch, 0x53
 ja .normal_code

 ; effective Num Lock is Num Lock XOR Shift
 mov al, byte [rel driver_ps2_keyboard_numlock]
 mov dl, byte [rel driver_ps2_keyboard_shift_left]
 or dl, byte [rel driver_ps2_keyboard_shift_right]
 xor al, dl
 movzx edx, ch
 sub edx, 0x47
 mov rsi, driver_ps2_keyboard_keypad_navigation
 test al, al
 jz .keypad_lookup
 mov rsi, driver_ps2_keyboard_keypad_digits
.keypad_lookup:
 mov ax, word [rsi + rdx * STATIC_WORD_SIZE_byte]
 jmp .emit

.normal_code:
 movzx edx, ch
 mov rsi, driver_ps2_keyboard_matrix_normal
 mov ax, word [rsi + rdx * STATIC_WORD_SIZE_byte]
 test ax, ax
 jz .done

 ; use the shifted table when Shift is held
 mov dl, byte [rel driver_ps2_keyboard_shift_left]
 or dl, byte [rel driver_ps2_keyboard_shift_right]
 test dl, dl
 jz .caps_check
 mov rsi, driver_ps2_keyboard_matrix_normal_shift
 movzx edx, ch
 mov cx, word [rsi + rdx * STATIC_WORD_SIZE_byte]
 test cx, cx
 jz .caps_check
 mov ax, cx

.caps_check:
 ; Caps Lock affects letters only
 cmp byte [rel driver_ps2_keyboard_capslock], DRIVER_PS2_KEYBOARD_STATE_on
 jne .emit
 cmp ax, 0x0061 ; 'a'
 jb .caps_upper
 cmp ax, 0x007A ; 'z'
 ja .emit
 sub ax, 0x0020
 jmp .emit

.caps_upper:
 cmp ax, 0x0041 ; 'A'
 jb .emit
 cmp ax, 0x005A ; 'Z'
 ja .emit
 add ax, 0x0020
 jmp .emit

.extended_code:
 movzx edx, ch
 mov rsi, driver_ps2_keyboard_matrix_extended
 mov ax, word [rsi + rdx * STATIC_WORD_SIZE_byte]
 test ax, ax
 jz .done
 jmp .emit

.emit:
 ; encode release by setting bit 7 of the low byte
 cmp bh, KERNEL_IPC_KEYBOARD_EVENT_release
 jne .release_done
 or al, STATIC_SCANCODE_RELEASE_mask
.release_done:
 mov bl, byte [rel driver_ps2_keyboard_modifiers]
 call driver_ps2_keyboard_push
 jmp .done

.done:
 ; restore the original registers
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax
 ret

; input:
; rdi - pointer to the modifier state byte
; bh - event type
driver_ps2_keyboard_store_modifier:
 mov al, DRIVER_PS2_KEYBOARD_STATE_on
 cmp bh, KERNEL_IPC_KEYBOARD_EVENT_release
 jne .store
 mov al, DRIVER_PS2_KEYBOARD_STATE_off
.store:
 mov byte [rdi], al
 ret

; refreshes the combined modifier mask from the held keys and locks
driver_ps2_keyboard_update_modifiers:
 push rax
 push rdx
 xor eax, eax
 cmp byte [rel driver_ps2_keyboard_shift_left], DRIVER_PS2_KEYBOARD_STATE_on
 je .shift
 cmp byte [rel driver_ps2_keyboard_shift_right], DRIVER_PS2_KEYBOARD_STATE_on
 jne .shift_done
.shift:
 or al, KERNEL_IPC_KEYBOARD_MODIFIER_shift
.shift_done:
 cmp byte [rel driver_ps2_keyboard_ctrl_left], DRIVER_PS2_KEYBOARD_STATE_on
 je .ctrl
 cmp byte [rel driver_ps2_keyboard_ctrl_right], DRIVER_PS2_KEYBOARD_STATE_on
 jne .ctrl_done
.ctrl:
 or al, KERNEL_IPC_KEYBOARD_MODIFIER_ctrl
.ctrl_done:
 cmp byte [rel driver_ps2_keyboard_alt_left], DRIVER_PS2_KEYBOARD_STATE_on
 je .alt
 cmp byte [rel driver_ps2_keyboard_alt_right], DRIVER_PS2_KEYBOARD_STATE_on
 jne .alt_done
.alt:
 or al, KERNEL_IPC_KEYBOARD_MODIFIER_alt
.alt_done:
 cmp byte [rel driver_ps2_keyboard_capslock], DRIVER_PS2_KEYBOARD_STATE_on
 jne .capslock_done
 or al, KERNEL_IPC_KEYBOARD_MODIFIER_capslock
.capslock_done:
 cmp byte [rel driver_ps2_keyboard_numlock], DRIVER_PS2_KEYBOARD_STATE_on
 jne .numlock_done
 or al, KERNEL_IPC_KEYBOARD_MODIFIER_numlock
.numlock_done:
 mov byte [rel driver_ps2_keyboard_modifiers], al
 pop rdx
 pop rax
 ret

; input:
; ax - key code
; bl - modifier mask
; bh - event type
driver_ps2_keyboard_push:
 push rcx
 push rdx
 push rsi
 push rdi
 mov rsi, qword [rel driver_ps2_keyboard_ring_tail]
 mov rcx, qword [rel driver_ps2_keyboard_ring_head]
 mov rdx, rsi
 sub rdx, rcx
 cmp rdx, DRIVER_PS2_KEYBOARD_RING_SIZE
 jae .full ; drop the newest event when the ring is full
 mov rdx, rsi
 and edx, DRIVER_PS2_KEYBOARD_RING_MASK
 imul rdx, rdx, DRIVER_PS2_KEYBOARD_EVENT.SIZE
 mov rdi, driver_ps2_keyboard_ring
 add rdx, rdi
 mov word [rdx + DRIVER_PS2_KEYBOARD_EVENT.code], ax
 mov byte [rdx + DRIVER_PS2_KEYBOARD_EVENT.modifiers], bl
 mov byte [rdx + DRIVER_PS2_KEYBOARD_EVENT.event], bh
 mov dword [rdx + DRIVER_PS2_KEYBOARD_EVENT.reserved], STATIC_EMPTY
 lock inc qword [rel driver_ps2_keyboard_ring_tail]
.full:
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 ret

; output:
; ZF flag - set if there is no key
; ax - key code
; bl - modifier mask
; bh - event type
driver_ps2_keyboard_read:
 push rdx
 push rsi
 mov rsi, qword [rel driver_ps2_keyboard_ring_head]
 cmp rsi, qword [rel driver_ps2_keyboard_ring_tail]
 je .empty
 pushfq
 mov rdx, rsi
 and edx, DRIVER_PS2_KEYBOARD_RING_MASK
 imul rdx, rdx, DRIVER_PS2_KEYBOARD_EVENT.SIZE
 mov rax, driver_ps2_keyboard_ring
 add rax, rdx
 mov bl, byte [rax + DRIVER_PS2_KEYBOARD_EVENT.modifiers]
 mov bh, byte [rax + DRIVER_PS2_KEYBOARD_EVENT.event]
 mov ax, word [rax + DRIVER_PS2_KEYBOARD_EVENT.code]
 lock inc qword [rel driver_ps2_keyboard_ring_head]
 popfq
 pop rsi
 pop rdx
 ret
.empty:
 xor eax, eax
 xor ebx, ebx
 pop rsi
 pop rdx
 ret
driver_ps2_check_dummy_answer_or_dump:
 ; preserve the original registers
 push rax

.again:
 ; fetch the controller status
 in al, DRIVER_PS2_PORT_COMMAND_OR_STATUS
 test al, DRIVER_PS2_STATUS_output
 jz .nothing

 ; fetch the unknown response from the controller buffer
 in al, DRIVER_PS2_PORT_DATA
 jmp .again

.nothing:
 ; restore the original registers
 pop rax

 ; return from the procedure
 ret

driver_ps2_send_command_receive_answer:
 ; wait until a command can be sent
 call driver_ps2_check_write

 ; send the command
 out DRIVER_PS2_PORT_COMMAND_OR_STATUS, al

 ; receive the response
 call driver_ps2_receive_answer

 ; return from the procedure
 ret

driver_ps2_check_write:
 ; preserve the original registers
 push rax

.loop:
 ; fetch the controller status
 in al, DRIVER_PS2_PORT_COMMAND_OR_STATUS
 test al, 2 ; check whether the second bit equals zero
 jnz .loop ; if not, repeat the operation

 ; restore the original registers
 pop rax

 ; return from the procedure
 ret

; output:
;	al - response from the controller
driver_ps2_receive_answer:
 ; wait until a response can be received
 call driver_ps2_check_read

 ; receive the response
 in al, DRIVER_PS2_PORT_DATA

 ; return from the procedure
 ret

driver_ps2_check_read:
 ; preserve the original registers
 push rax

.loop:
 ; fetch the controller status
 in al, DRIVER_PS2_PORT_COMMAND_OR_STATUS
 test al, 1 ; check whether the first bit equals zero
 jz .loop ; if not, repeat the operation

 ; restore the original registers
 pop rax

 ; return from the procedure
 ret

driver_ps2_send_command:
 ; wait until a command can be sent
 call driver_ps2_check_write

 ; send the command
 out DRIVER_PS2_PORT_COMMAND_OR_STATUS, al

 ; return from the procedure
 ret

; input:
;	al - query to the controller
driver_ps2_send_answer_or_ask_device:
 ; wait until a command can be sent
 call driver_ps2_check_write

 ; send the command
 out DRIVER_PS2_PORT_DATA, al

 ; return from the procedure
 ret
