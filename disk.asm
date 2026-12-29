
 ; first part of the boot program
%ifdef LUNA_TEST_PANIC
 incbin "build/test/panic/bootsector"
 incbin "build/test/panic/luna_stage2"
 incbin "build/test/panic/kernel"
%elifdef LUNA_TEST
 incbin "build/test/bootsector"

 ; main boot program file
 incbin "build/test/luna_stage2"

 ; kernel file
 incbin "build/test/kernel"
%else
 incbin "build/bootsector"

 ; main boot program file
 incbin "build/luna_stage2"

 ; kernel file
 incbin "build/kernel"
%endif

 ; VirtualBox requires an image of at least 1 MiB

; pad the disk image size to a full 1 MiB
 align 1048576
