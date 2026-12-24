; exit:
;	rbx - size of the whole string in bytes
;	rcx - size of the first "word" in bytes
;	rsi - pointer to the string
shell_input:
 cmp byte [rel shell_input_skip], STATIC_EMPTY
 jne .no_newline

 cmp word [rdi + CONSOLE_STRUCTURE_STREAM_META.x], STATIC_EMPTY
 je .no_newline

 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov ecx, shell_string_prompt_newline_end - shell_string_prompt_newline
 mov rsi, shell_string_prompt_newline
 int KERNEL_SERVICE

.no_newline:
 mov byte [rel shell_input_skip], STATIC_EMPTY
 call shell_prompt_render

.continue:
 ; start a fresh history navigation for this command entry
 mov qword [rel shell_history_position], STATIC_EMPTY
 mov qword [rel shell_history_draft_length], STATIC_EMPTY

 ; fetch the command from the user
 call shell_editor_run
 jc shell.restart ; the buffer is empty or the input was interrupted

 ; remove the white characters from the beginning and the end of the buffer
 macro_library LIBRARY_STRUCTURE_ENTRY.string_trim
 jc shell.restart ; the buffer contained only "white characters"

 ; move the buffer contents to its beginning (if there were "white characters" at its beginning)
 call shell_prompt_relocate

 ; store the command in history
 call shell_history_add

 ; fetch the size of the first "word" in the string
 mov al, STATIC_SCANCODE_SPACE ; separator
 macro_library LIBRARY_STRUCTURE_ENTRY.string_word_next

 jmp shell_exec

shell_prompt_render:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rdi
 push r8
 push r9
 push r10
 push r11

 ; print user
 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov ecx, shell_string_prompt_user_end - shell_string_prompt_user
 mov rsi, shell_string_prompt_user
 int KERNEL_SERVICE

 ; print @
 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov ecx, shell_string_prompt_at_end - shell_string_prompt_at
 mov rsi, shell_string_prompt_at
 int KERNEL_SERVICE

 ; print host
 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov ecx, shell_string_prompt_host_end - shell_string_prompt_host
 mov rsi, shell_string_prompt_host
 int KERNEL_SERVICE

 ; print :
 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov ecx, shell_string_prompt_colon_end - shell_string_prompt_colon
 mov rsi, shell_string_prompt_colon
 int KERNEL_SERVICE

 ; print cwd color
 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov ecx, shell_string_prompt_prefix_end - shell_string_prompt_prefix
 mov rsi, shell_string_prompt_prefix
 int KERNEL_SERVICE

 ; print cwd
 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov rcx, qword [rel shell_cwd_path_length]
 mov rsi, shell_cwd_path
 int KERNEL_SERVICE

 ; print prompt suffix
 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 mov ecx, shell_string_prompt_suffix_end - shell_string_prompt_suffix
 mov rsi, shell_string_prompt_suffix
 int KERNEL_SERVICE

 ; restore the original registers
 pop r11
 pop r10
 pop r9
 pop r8
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax

 ; return from the procedure
 ret

; input:
;	rsi - pointer to the output bytes
;	rcx - number of bytes
shell_editor_emit:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rdi
 push r8
 push r9
 push r10
 push r11

 mov ax, KERNEL_SERVICE_PROCESS_stream_out
 int KERNEL_SERVICE

 ; restore the original registers
 pop r11
 pop r10
 pop r9
 pop r8
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax

 ; return from the procedure
 ret

; input:
;	rcx - number of cursor moves
shell_editor_move_left:
 push rbx
 mov rbx, rcx

.loop:
 test rbx, rbx
 jz .done
 mov rsi, shell_string_editor_left
 mov rcx, shell_string_editor_left_end - shell_string_editor_left
 call shell_editor_emit
 dec rbx
 jmp .loop

.done:
 pop rbx
 ret

; input:
;	rcx - number of cursor moves
shell_editor_move_right:
 push rbx
 mov rbx, rcx

.loop:
 test rbx, rbx
 jz .done
 mov rsi, shell_string_editor_right
 mov rcx, shell_string_editor_right_end - shell_string_editor_right
 call shell_editor_emit
 dec rbx
 jmp .loop

.done:
 pop rbx
 ret

; input:
;	r8 - start position of the change
;	r9 - screen cursor position before the change
;	r10 - rendered length before the change
;	shell_editor_length, shell_editor_cursor - new line state
shell_editor_redraw:
 ; move the screen cursor left to the start of the change
 mov rcx, r9
 sub rcx, r8
 call shell_editor_move_left

 ; write the new suffix
 mov rsi, shell_cache
 add rsi, r8
 mov rcx, qword [rel shell_editor_length]
 sub rcx, r8
 call shell_editor_emit

 ; erase any tail left from a longer line
 mov rax, qword [rel shell_editor_length]
 cmp rax, r10
 jae .no_padding
 mov rcx, r10
 sub rcx, rax
 mov rsi, shell_string_editor_spaces
 call shell_editor_emit

.no_padding:
 ; move left to the logical cursor position
 mov rax, qword [rel shell_editor_length]
 cmp rax, r10
 jae .length_ready
 mov rax, r10

.length_ready:
 mov rcx, rax
 sub rcx, qword [rel shell_editor_cursor]
 call shell_editor_move_left

 ; remember the rendered length
 mov rax, qword [rel shell_editor_length]
 mov qword [rel shell_editor_rendered], rax

 ret

; input:
;	rsi - pointer to the line bytes
;	rcx - line length
shell_editor_show_line:
 ; preserve the original registers
 push rax
 push rdi
 push rsi
 push r8
 push r9
 push r10

 ; remember the old screen state
 mov r9, qword [rel shell_editor_cursor]
 mov r10, qword [rel shell_editor_rendered]

 ; copy the line into the editing buffer
 mov rax, rcx
 mov rdi, shell_cache
 rep movsb

 ; the cursor moves to the end of the new line
 mov qword [rel shell_editor_length], rax
 mov qword [rel shell_editor_cursor], rax

 ; redraw from the line start
 xor r8, r8
 call shell_editor_redraw

 ; restore the original registers
 pop r10
 pop r9
 pop r8
 pop rsi
 pop rdi
 pop rax

 ; return from the procedure
 ret

; input:
;	rax - history position, 1 is the newest entry
shell_history_show_position:
 ; resolve the history ring slot
 mov rdx, qword [rel shell_history_next]
 sub rdx, rax
 and rdx, SHELL_HISTORY_ENTRIES - 1

 ; fetch the entry length
 mov rsi, shell_history_lengths
 mov rcx, qword [rsi + rdx * STATIC_QWORD_SIZE_byte]

 ; fetch the entry line
 shl rdx, 7
 mov rsi, shell_history_lines
 add rsi, rdx
 call shell_editor_show_line
 ret

; input:
;	rcx - line length
;	rsi - pointer to the line
; preserves rcx and rsi
shell_history_add:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rsi
 push rdi

 ; never store an empty line
 test rcx, rcx
 jz .done

 mov rbx, rcx

 ; compare against the newest entry when history is not empty
 mov rax, qword [rel shell_history_count]
 test rax, rax
 jz .store

 mov rdx, qword [rel shell_history_next]
 dec rdx
 and rdx, SHELL_HISTORY_ENTRIES - 1

 mov rdi, shell_history_lengths
 cmp rbx, qword [rdi + rdx * STATIC_QWORD_SIZE_byte]
 jne .store

 shl rdx, 7
 mov rdi, shell_history_lines
 add rdi, rdx
 mov rsi, shell_cache
 mov rax, rbx

.compare:
 test rax, rax
 jz .done
 mov dl, byte [rdi]
 cmp dl, byte [rsi]
 jne .store
 inc rdi
 inc rsi
 dec rax
 jmp .compare

.store:
 mov rdx, qword [rel shell_history_next]
 mov rax, rdx
 shl rax, 7
 mov rdi, shell_history_lines
 add rdi, rax
 mov rsi, shell_cache
 mov rcx, rbx
 rep movsb

 mov rdx, qword [rel shell_history_next]
 mov rdi, shell_history_lengths
 mov qword [rdi + rdx * STATIC_QWORD_SIZE_byte], rbx

 inc rdx
 and rdx, SHELL_HISTORY_ENTRIES - 1
 mov qword [rel shell_history_next], rdx

 mov rax, qword [rel shell_history_count]
 cmp rax, SHELL_HISTORY_ENTRIES
 jae .done
 inc rax
 mov qword [rel shell_history_count], rax

.done:
 ; restore the original registers
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rbx
 pop rax
 ret

; output:
;	CF flag - the line was aborted or empty
;	rcx - number of characters in the accepted line
;	rsi - pointer to the line
shell_editor_run:
 ; start a new empty line
 xor eax, eax
 mov qword [rel shell_editor_length], rax
 mov qword [rel shell_editor_cursor], rax
 mov qword [rel shell_editor_rendered], rax

.loop:
 ; release the remaining processor time
 mov ax, KERNEL_SERVICE_PROCESS_release
 int KERNEL_SERVICE

 ; fetch the incoming message
 mov ax, KERNEL_SERVICE_PROCESS_ipc_receive
 mov rdi, shell_ipc_data
 int KERNEL_SERVICE
 jc .loop ; no message

 ; message of type: keyboard?
 cmp byte [rdi + KERNEL_IPC_STRUCTURE.type], KERNEL_IPC_TYPE_KEYBOARD
 je .keyboard ; yes

 ; pass other events to the shell handler
 mov rdi, shell_ipc_data
 call shell_event
 jmp .loop

.keyboard:
 ; ignore release events
 cmp byte [rdi + KERNEL_IPC_STRUCTURE.data + KERNEL_IPC_STRUCTURE_DATA_KEYBOARD.event], KERNEL_IPC_KEYBOARD_EVENT_press
 jne .loop ; no

 ; ignore all Alt combinations
 test byte [rdi + KERNEL_IPC_STRUCTURE.data + KERNEL_IPC_STRUCTURE_DATA_KEYBOARD.modifiers], KERNEL_IPC_KEYBOARD_MODIFIER_alt
 jnz .loop ; yes

 ; Ctrl shortcuts?
 test byte [rdi + KERNEL_IPC_STRUCTURE.data + KERNEL_IPC_STRUCTURE_DATA_KEYBOARD.modifiers], KERNEL_IPC_KEYBOARD_MODIFIER_ctrl
 jnz .ctrl ; yes

 ; fetch the key code
 mov ax, word [rdi + KERNEL_IPC_STRUCTURE.data + KERNEL_IPC_STRUCTURE_DATA_KEYBOARD.code]

 cmp ax, STATIC_SCANCODE_ESCAPE
 je .escape
 cmp ax, STATIC_SCANCODE_RETURN
 je .enter
 cmp ax, STATIC_SCANCODE_BACKSPACE
 je .backspace
 cmp ax, STATIC_SCANCODE_DELETE
 je .delete
 cmp ax, STATIC_SCANCODE_LEFT
 je .left
 cmp ax, STATIC_SCANCODE_RIGHT
 je .right
 cmp ax, STATIC_SCANCODE_HOME
 je .home
 cmp ax, STATIC_SCANCODE_END
 je .end_key
 cmp ax, STATIC_SCANCODE_UP
 je .history_up
 cmp ax, STATIC_SCANCODE_DOWN
 je .history_down

 ; printable characters only
 cmp ax, STATIC_SCANCODE_SPACE
 jb .loop
 cmp ax, STATIC_SCANCODE_TILDE
 ja .loop

 ; insert the character at the cursor
 mov rcx, qword [rel shell_editor_length]
 cmp rcx, SHELL_CACHE_SIZE_byte
 jae .loop ; the buffer is full

 mov r8, qword [rel shell_editor_cursor]
 mov r9, r8
 mov r10, qword [rel shell_editor_rendered]
 mov r11, shell_cache
 mov rdi, rcx

.insert_shift:
 cmp rdi, r8
 jbe .insert_shift_done
 mov bl, byte [r11 + rdi - 1]
 mov byte [r11 + rdi], bl
 dec rdi
 jmp .insert_shift

.insert_shift_done:
 mov byte [r11 + rdi], al
 inc qword [rel shell_editor_length]
 inc qword [rel shell_editor_cursor]
 call shell_editor_redraw
 jmp .loop

.ctrl:
 ; fetch the key code
 mov ax, word [rdi + KERNEL_IPC_STRUCTURE.data + KERNEL_IPC_STRUCTURE_DATA_KEYBOARD.code]

 cmp ax, "c"
 je .ctrl_c
 cmp ax, "C"
 je .ctrl_c
 cmp ax, "l"
 je .ctrl_l
 cmp ax, "L"
 je .ctrl_l
 cmp ax, "a"
 je .home
 cmp ax, "A"
 je .home
 cmp ax, "e"
 je .end_key
 cmp ax, "E"
 je .end_key
 cmp ax, "u"
 je .ctrl_u
 cmp ax, "U"
 je .ctrl_u
 jmp .loop ; ignore all other Ctrl combinations

.left:
 cmp qword [rel shell_editor_cursor], STATIC_EMPTY
 je .loop
 mov rcx, 1
 call shell_editor_move_left
 dec qword [rel shell_editor_cursor]
 jmp .loop

.right:
 mov rax, qword [rel shell_editor_cursor]
 cmp rax, qword [rel shell_editor_length]
 jae .loop
 mov rcx, 1
 call shell_editor_move_right
 inc qword [rel shell_editor_cursor]
 jmp .loop

.home:
 mov rcx, qword [rel shell_editor_cursor]
 call shell_editor_move_left
 mov qword [rel shell_editor_cursor], STATIC_EMPTY
 jmp .loop

.end_key:
 mov rcx, qword [rel shell_editor_length]
 sub rcx, qword [rel shell_editor_cursor]
 call shell_editor_move_right
 mov rax, qword [rel shell_editor_length]
 mov qword [rel shell_editor_cursor], rax
 jmp .loop

.backspace:
 mov r9, qword [rel shell_editor_cursor]
 test r9, r9
 jz .loop ; nothing before the cursor

 mov r10, qword [rel shell_editor_rendered]
 mov rcx, qword [rel shell_editor_length]
 sub rcx, r9
 jz .backspace_shift_done

 mov rsi, shell_cache
 add rsi, r9
 mov rdi, rsi
 dec rdi
 rep movsb

.backspace_shift_done:
 dec qword [rel shell_editor_length]
 dec qword [rel shell_editor_cursor]
 mov r8, r9
 dec r8
 call shell_editor_redraw
 jmp .loop

.delete:
 mov r9, qword [rel shell_editor_cursor]
 mov rcx, qword [rel shell_editor_length]
 cmp r9, rcx
 jae .loop ; nothing at the cursor

 mov r10, qword [rel shell_editor_rendered]
 dec rcx
 sub rcx, r9
 jz .delete_shift_done

 mov rsi, shell_cache
 add rsi, r9
 inc rsi
 mov rdi, rsi
 dec rdi
 rep movsb

.delete_shift_done:
 dec qword [rel shell_editor_length]
 mov r8, r9
 call shell_editor_redraw
 jmp .loop

.ctrl_u:
 mov r9, qword [rel shell_editor_cursor]
 test r9, r9
 jz .loop ; the prefix is empty

 mov r10, qword [rel shell_editor_rendered]
 mov rcx, qword [rel shell_editor_length]
 sub rcx, r9
 jz .ctrl_u_shift_done

 mov rsi, shell_cache
 add rsi, r9
 mov rdi, shell_cache
 rep movsb

.ctrl_u_shift_done:
 mov rax, qword [rel shell_editor_length]
 sub rax, r9
 mov qword [rel shell_editor_length], rax
 mov qword [rel shell_editor_cursor], STATIC_EMPTY
 xor r8, r8
 call shell_editor_redraw
 jmp .loop

.ctrl_l:
 ; clear the screen and redraw the prompt with the current line
 mov rsi, shell_string_sequence_clear
 mov rcx, shell_string_sequence_clear_end - shell_string_sequence_clear
 call shell_editor_emit
 call shell_prompt_render

 mov rsi, shell_cache
 mov rcx, qword [rel shell_editor_length]
 call shell_editor_emit

 mov rax, qword [rel shell_editor_length]
 mov qword [rel shell_editor_rendered], rax
 mov rcx, rax
 sub rcx, qword [rel shell_editor_cursor]
 call shell_editor_move_left
 jmp .loop

.ctrl_c:
 ; move the screen cursor to the line end, print ^C, skip the next leading newline
 mov rcx, qword [rel shell_editor_length]
 sub rcx, qword [rel shell_editor_cursor]
 call shell_editor_move_right
 mov rsi, shell_string_editor_ctrl_c
 mov rcx, shell_string_editor_ctrl_c_end - shell_string_editor_ctrl_c
 call shell_editor_emit
 mov byte [rel shell_input_skip], 0x01
 jmp .abort

.history_up:
 mov rax, qword [rel shell_history_position]
 cmp rax, qword [rel shell_history_count]
 jae .loop ; no older entry

 test rax, rax
 jnz .history_up_show
 ; remember the current draft on the first move
 mov rcx, qword [rel shell_editor_length]
 mov qword [rel shell_history_draft_length], rcx
 mov rsi, shell_cache
 mov rdi, shell_history_draft
 rep movsb
 xor eax, eax

.history_up_show:
 inc rax
 mov qword [rel shell_history_position], rax
 call shell_history_show_position
 jmp .loop

.history_down:
 mov rax, qword [rel shell_history_position]
 test rax, rax
 jz .loop ; the draft is already shown

 dec rax
 mov qword [rel shell_history_position], rax
 test rax, rax
 jz .history_down_draft
 call shell_history_show_position
 jmp .loop

.history_down_draft:
 mov rsi, shell_history_draft
 mov rcx, qword [rel shell_history_draft_length]
 call shell_editor_show_line
 jmp .loop

.enter:
 mov rcx, qword [rel shell_editor_length]
 test rcx, rcx
 jz .abort ; empty line

 sub rcx, qword [rel shell_editor_cursor]
 call shell_editor_move_right
 mov rcx, qword [rel shell_editor_length]
 mov rsi, shell_cache
 clc
 ret

.escape:
 mov rcx, qword [rel shell_editor_length]
 sub rcx, qword [rel shell_editor_cursor]
 call shell_editor_move_right

.abort:
 xor ecx, ecx
 stc
 ret
