
 %macro macro_lock 2
 pushfq
 cli
 push rax

%%acquire: ; close access to %1
 mov al, STATIC_TRUE
 %ifidn %1, rbx
 xchg byte [%1 + %2], al
 %else
 xchg byte [rel %1 + %2], al
 %endif
 test al, al
 jz %%acquire ; try once more

 pop rax
 %endmacro

 %macro macro_unlock 2
 %ifidn %1, rbx
 mov byte [%1 + %2], STATIC_FALSE
 %else
 mov byte [rel %1 + %2], STATIC_FALSE
 %endif
 popfq
 %endmacro
