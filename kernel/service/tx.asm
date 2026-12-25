
service_tx_pid dq STATIC_EMPTY

service_tx_ipc_message:
 times KERNEL_IPC_STRUCTURE.SIZE db STATIC_EMPTY

service_tx:
 ; fetch own PID
 call kernel_task_active
 mov rax, qword [rdi + KERNEL_TASK_STRUCTURE.pid]

 ; share own PID with the other processes
 mov qword [rel service_tx_pid], rax

.loop:
 ; fetch a message
 mov rdi, service_tx_ipc_message
 call kernel_ipc_receive
 jc .loop ; none, check once again

 ; only a copied payload has an owned page
 cmp byte [rdi + KERNEL_IPC_STRUCTURE_flag_owned], KERNEL_IPC_FLAG_set
 jne .loop

 ; fetch the packet data size
 mov rcx, qword [rdi + KERNEL_IPC_STRUCTURE.size]

 ; no data?
 test rcx, rcx
 jz .loop ; yes, ignore

 ; the payload must have an IPC owned page
 mov rdi, qword [rdi + KERNEL_IPC_STRUCTURE.pointer]
 test rdi, rdi
 jz .loop

 ; send
 mov rax, rcx
 call driver_nic_i82540em_transfer

 ; release the IPC payload page
 call kernel_memory_release_page

 ; return to the main loop
 jmp .loop

 macro_debug "service_tx"

service_tx_end:
