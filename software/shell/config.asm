
 ; constants, variables, globals, structures, objects, macros
 %include "software/header.asm"
 %include "software/console/header.asm"

 %define PROGRAM_NAME "shell"
 %define PROGRAM_VERSION "0.63"

SHELL_CACHE_SIZE_byte equ 128
SHELL_HISTORY_ENTRIES equ 16
SHELL_HISTORY_LINE_SIZE equ SHELL_CACHE_SIZE_byte
