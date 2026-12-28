
 %macro macro_debug 1
 %ifdef DEBUG
 jmp %%skip

 db " [", %1, "] "

 %%skip:
 %endif
 %endmacro

; call kernel_panic_memory when CF is set
 %macro macro_panic_memory_if_carry 0
 jnc %%ok
 call kernel_panic_memory
%%ok:
 %endmacro
