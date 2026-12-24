
KERNEL_VFS_FILE_FLAGS_reserved equ 00000001b

KERNEL_VFS_ERROR_FILE_exists equ 0x01
KERNEL_VFS_ERROR_DIRECTORY_full equ 0x02
KERNEL_VFS_ERROR_FILE_name_long equ 0x04
KERNEL_VFS_ERROR_FILE_name_short equ 0x05
KERNEL_VFS_ERROR_FILE_low_memory equ 0x06
KERNEL_VFS_ERROR_FILE_overflow equ 0x07 ; e.g. a forbidden character sent to the character device

 struc KERNEL_VFS_STRUCTURE_META_CHARACTER_DEVICE
.width resb 8
.height resb 8
.start resb 8
.end resb 8
.SIZE:
 endstruc

kernel_vfs_semaphore db STATIC_FALSE

; bring the spool position to a full address
 align STATIC_QWORD_SIZE_byte, db STATIC_NOTHING
kernel_vfs_magicknot:
 dq STATIC_EMPTY ; data
 dq STATIC_EMPTY ; size
 db KERNEL_VFS_FILE_TYPE_directory ; type
 db 0x01 ; length
 dw STATIC_EMPTY ; mode
 dw STATIC_EMPTY ; flags
 dq STATIC_EMPTY ; time_modified
 db "/" ; name
 times (KERNEL_VFS_STRUCTURE_KNOT.SIZE - KERNEL_VFS_STRUCTURE_KNOT.name - 0x01) db STATIC_EMPTY

kernel_vfs_string_directory_local_or_overriding db ".", "."

; input:
;\trsi - pointer to the metadata
kernel_vfs_metadata_update:
 ; return from the procedure
 ret

 macro_debug "kernel_vfs_metadata_update"

; input:
;\trsi - pointer to the spool of the parent directory
;\trdi - pointer to the spool of the processed directory
kernel_vfs_dir_symlinks:
 ; preserve the original registers
 push rax
 push rcx
 push rdx
 push rsi
 push rdi

 ; create a symbolic link to itself "."
 mov ecx, 0x01 ; number of the characters in the file name
 mov dl, KERNEL_VFS_FILE_TYPE_symbolic_link
 mov rsi, kernel_vfs_string_directory_local_or_overriding
 call kernel_vfs_file_touch

 ; destination pointer of the symbolic link
 mov rax, qword [rsp]
 mov qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data], rax

 ; create a symbolic link to the parent directory ".."
 mov ecx, 0x02 ; number of the characters in the file name
 mov rdi, rax ; create it in the processed directory
 call kernel_vfs_file_touch

 ; destination pointer of the symbolic link
 mov rax, qword [rsp + STATIC_QWORD_SIZE_byte]
 mov qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data], rax

.end:
 ; restore the original registers
 pop rdi
 pop rsi
 pop rdx
 pop rcx
 pop rax

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_vfs_dir_symlinks"

; input:
;\trcx - size of the path in characters
;\trsi - pointer to the path
; output:
;\tCF flag - if an error
;\trax - error code
;\trcx - number of the characters in the last file of the path
;\trsi - pointer to the last file in the path
;\trdi - identifier of the last directory in the path
kernel_vfs_path_resolve:
 ; preserve the original registers
 push rax
 push rbx
 push rdx
 push rsi
 push rcx

 ; create a local variable
 push STATIC_EMPTY

 ; size of the processed string
 xor ebx, ebx

 ; the path empty?
 test rcx, rcx
 jz .empty ; yes

 ; start from the root directory by default
 mov rdi, kernel_vfs_magicknot

 ; does the path begin with the character "/"?
 cmp byte [rsi], STATIC_SCANCODE_SLASH
 je .prefix ; yes

 ; set the pointer to the task position of the logical processor
 call kernel_task_active

 ; fetch the identifier/node of the working directory of the parent
 mov rdi, qword [rdi + KERNEL_TASK_STRUCTURE.knot]

 ; continue
 jmp .suffix

.prefix:
 ; remove the character "/" from the beginning of the path
 dec rcx
 inc rsi

 ; end of the path?
 test rcx, rcx
 jz .root ; yes

 ; the beginning of the path has the character "/" again
 cmp byte [rsi], STATIC_SCANCODE_SLASH
 je .prefix ; yes

.suffix:
 ; the path ends with the character "/"?
 cmp byte [rsi + rcx - 0x01], STATIC_SCANCODE_SLASH
 jne .cut ; no

 ; shorten the path by the character "/"
 dec rcx

 ; end of the path?
 test rcx, rcx
 jnz .suffix ; no

.cut:
 ; look for the character "/" from the end of the path
 cmp byte [rsi + rcx - STATIC_BYTE_SIZE_byte], STATIC_SCANCODE_SLASH
 je .loop

 ; shorten the path by the last file
 inc rbx
 dec rcx

 ; end of the path?
 test rcx, rcx
 jnz .cut

 ; the path contains only a "file"

 ; continue
 jmp .ready

.doubled:
 ; the "/" or "//" found in the path, skip
 dec rcx
 inc rsi

.loop:
 ; the path processed?
 test rcx, rcx
 jz .ready ; yes

 ; save the size of the path
 mov qword [rsp], rcx

 ; fetch the name of the directory
 mov al, STATIC_SCANCODE_SLASH ; the file separator in the path
 macro_library LIBRARY_STRUCTURE_ENTRY.string_cut
 jc .ready ; the path has been processed

 ; an empty string returned?
 test rcx, rcx
 jz .leave ; yes

 ; error code, the file was not found
 mov eax, KERNEL_ERROR_vfs_file_not_found

 ; does the file exist?
 call kernel_vfs_file_find
 jc .error ; no

 ; the file is a symbolic link?
 test byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_symbolic_link
 jz .no_link ; no

 ; reload the pointer
 mov rdi, qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data]

.no_link:
 ; error code, this is not a directory
 mov eax, KERNEL_ERROR_vfs_file_not_directory

 ; the file is a directory?
 test byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_directory
 jz .error ; no

 ; correct the path
 sub qword [rsp], rcx
 add rsi, rcx

.leave:
 ; restore the size of the remaining path
 mov rcx, qword [rsp]

 ; keep processing
 jmp .doubled

.ready:
 ; correct the information about the number of the characters left in the path
 mov rcx, rbx

.prepared:
 ; return
 mov qword [rsp + STATIC_QWORD_SIZE_byte], rcx
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x02], rsi

 ; flag, success
 clc

 ; end
 jmp .end

.root:
 ; set the pointer to the directory file of the current directory
 mov rcx, 0x01
 mov rsi, kernel_vfs_string_directory_local_or_overriding

 ; continue
 jmp .prepared

.empty:
 ; error code, path error
 mov eax, KERNEL_ERROR_vfs_file_not_found

.error:
 ; return the error code
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x05], rax

 ; flag, error
 stc

.end:
 ; release the local variable
 lea rsp, [rsp + STATIC_QWORD_SIZE_byte]

 ; restore the original registers
 pop rcx
 pop rsi
 pop rdx
 pop rbx
 pop rax

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_vfs_path_resolve"

; input:
;\trcx - number of characters in the file name
;\tdl - type of the file
;\trsi - pointer to the file name
;\trdi - spool/identifier of the directory in which to create the new file
; output:
;\tCF flag, if an error
;\trdi - spool/identifier of the created file
kernel_vfs_file_touch:
 ; preserve the original registers
 push rcx
 push rsi
 push rdi
 push rax

 ; error code: the file name is too long
 mov eax, KERNEL_VFS_ERROR_FILE_name_long

 ; check the supported length of the file name
 cmp rcx, KERNEL_VFS_STRUCTURE_KNOT.SIZE - KERNEL_VFS_STRUCTURE_KNOT.name
 ja .error

 ; error code: the file name is too short
 mov eax, KERNEL_VFS_ERROR_FILE_name_short

 ; check whether any name was given
 cmp rcx, STATIC_EMPTY
 je .error

 ; error code: the file exists
 mov eax, KERNEL_VFS_ERROR_FILE_exists

 ; check whether a file with the given name exists
 call kernel_vfs_file_find
 jnc .error ; a file with the given name exists

 ; error code: no space
 mov rax, KERNEL_VFS_ERROR_DIRECTORY_full

 ; look for a free record in the root directory
 call kernel_vfs_knot_prepare
 jc .end ; no free record

 ; update the spool entry

 ; the file is a directory?
 cmp dl, KERNEL_VFS_FILE_TYPE_directory
 jne .no_directory ; no

 ; save the spool pointer
 mov rax, rdi

 ; prepare the data block for the new directory
 call kernel_memory_alloc_page
 jnc .assigned ; allocated

 ; release the entry in the directory
 mov word [rdi + KERNEL_VFS_STRUCTURE_KNOT.flags], STATIC_EMPTY

 ; undo the directory entry counter increment
 mov rdx, qword [rsp + STATIC_QWORD_SIZE_byte]
 dec qword [rdx + KERNEL_VFS_STRUCTURE_KNOT.size]

 ; end of the handling
 jmp .error

.assigned:
 ; clear the data block of the directory
 call kernel_page_drain
 mov qword [rax + KERNEL_VFS_STRUCTURE_KNOT.data], rdi

 ; restore the spool pointer
 mov rdi, rax

 ; save the pointer to the directory name
 push rsi

 ; create the basic symbolic links
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 0x02] ; the spool pointer of the parent directory
 call kernel_vfs_dir_symlinks

 ; restore the pointer to the directory name
 pop rsi

.no_directory:
 ; number of the characters in the file name
 mov byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.length], cl

 ; save the type of the file
 mov byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], dl

 ; save the spool pointer
 push rdi

 ; the name of the file
 add rdi, KERNEL_VFS_STRUCTURE_KNOT.name
 rep movsb

 ; restore the spool pointer
 pop rdi
 mov qword [rsp + STATIC_QWORD_SIZE_byte], rdi ; return

 ; flag, success
 clc

 ; end of the procedure
 jmp .end

.error:
 ; return the error code
 mov qword [rsp], rax

 ; flag, error
 stc

.end:
 ; restore the original registers
 pop rax
 pop rdi
 pop rsi
 pop rcx

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_vfs_file_touch"

; input:
;\trcx - number of characters in the file name
;\trsi - pointer to the file name
;\trdi - spool/identifier of the searched directory
; output
;\tCF flag - if an error
;\trax - error code
;\trdi - pointer to the spool describing the file
kernel_vfs_file_find:
 ; preserve the original registers
 push rax
 push rcx
 push rsi
 push rdi

 ; remember the number of the characters in the file name
 mov rax, rcx

 ; set the pointer to the first data block of the directory
 mov rdi, qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data]

.prepare:
 ; number of the spools in a block
 mov rcx, STATIC_STRUCTURE_BLOCK.link / KERNEL_VFS_STRUCTURE_KNOT.SIZE

.loop:
 ; do the number of the characters in the name match?
 cmp byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.length], al
 jne .next ; no

 ; move the pointer to the string of the file name
 add rdi, KERNEL_VFS_STRUCTURE_KNOT.name

 ; set the number of the characters in the file name
 xchg rcx, rax

 ; compare the file names
 macro_library LIBRARY_STRUCTURE_ENTRY.string_compare

 ; restore the counter
 xchg rcx, rax

 ; the file found?
 jnc .found

 ; move the pointer back to the beginning of the spool
 sub rdi, KERNEL_VFS_STRUCTURE_KNOT.name

.next:
 ; move the pointer to the next spool
 add rdi, KERNEL_VFS_STRUCTURE_KNOT.SIZE

 ; check the next spools
 dec rcx
 jnz .loop

 ; the records from the given block have run out, fetch the address of the next data block of the root directory
 and di, STATIC_PAGE_mask
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]
 test rdi, rdi ; end of the data blocks?
 jnz .prepare ; search the next data block of the directory

 ; the wanted file not found, return the error code
 mov qword [rsp + STATIC_QWORD_SIZE_byte * 0x03], KERNEL_ERROR_vfs_file_not_found

 ; flag, error
 stc

 ; end of the procedure handling
 jmp .end

.found:
 ; move the pointer back to the entry
 sub rdi, KERNEL_VFS_STRUCTURE_KNOT.name

.unload:
 ; the file is a symbolic link?
 test byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_symbolic_link
 jz .return ; no

 ; load the address of the spool pointed to by the symbolic link
 mov rdi, qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data]

 ; check once more
 jmp .unload

.return:
 ; return the address of the spool describing the found file
 mov qword [rsp], rdi

.end:
 ; restore the original registers
 pop rdi
 pop rsi
 pop rcx
 pop rax

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_vfs_file_find"

; input:
;\tdl - type of the file
;\trdi - spool/identifier of the directory
; output:
;\tCF flag, if no free space was found
kernel_vfs_knot_prepare:
 ; preserve the original registers
 push rcx
 push rdi

 ; block the access to the file system
 macro_lock kernel_vfs_semaphore, 0

 ; set the pointer to the first data block of the directory
 mov rdi, qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data]

.prepare:
 ; number of the spools in a block
 mov ecx, STATIC_STRUCTURE_BLOCK.link / KERNEL_VFS_STRUCTURE_KNOT.SIZE

.loop:
 ; the spool is free?
 cmp word [rdi + KERNEL_VFS_STRUCTURE_KNOT.flags], STATIC_EMPTY
 je .ready ; yes

 ; move the pointer to the next spool
 add rdi, KERNEL_VFS_STRUCTURE_KNOT.SIZE

 ; continue with the next records
 loop .loop

 ; the records from the given block have run out, fetch the address of the next data block of the root directory
 and di, STATIC_PAGE_mask
 mov rcx, rdi ; remember the current data block
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]
 test rdi, rdi ; end of the data blocks?
 jnz .prepare ; search the next data block of the directory

 ; no free spools in the current data block of the directory
 ; prepare the space for the next data block of the directory
 call kernel_memory_alloc_page
 jnc .ok ; no space in the memory area

 ; error, no space
 jmp .error

.ok:
 ; clear the new data block of the root directory
 call kernel_page_drain

 ; attach the new data block to the root directory
 mov qword [rcx + STATIC_STRUCTURE_BLOCK.link], rdi

.ready:
 ; block the access to the spool
 mov word [rdi + KERNEL_VFS_STRUCTURE_KNOT.flags], KERNEL_VFS_FILE_FLAGS_reserved

 ; increase the counter of the spools in the current directory
 mov rcx, qword [rsp + STATIC_QWORD_SIZE_byte]
 inc qword [rcx + KERNEL_VFS_STRUCTURE_KNOT.size]

 ; return the pointer to the spool
 mov qword [rsp + STATIC_QWORD_SIZE_byte], rdi

 ; success
 macro_unlock kernel_vfs_semaphore, 0
 clc
 jmp .end

.error:
 ; release the access to the file system
 macro_unlock kernel_vfs_semaphore, 0
 stc

.end:
 ; restore the original registers
 pop rdi
 pop rcx

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_vfs_knot_prepare"

; input:
;\trcx - number of the data in Bytes
;\trsi - pointer to the data of the file
;\trdi - spool/identifier of the file to overwrite
; output:
;\tCF flag, if an error
kernel_vfs_file_write:
 ; preserve the original registers
 push rax
 push rbx
 push rdx
 push rsi
 push rdi
 push r8
 push r9
 push rcx

 ; save the identifier/pointer to the spool of the file
 mov rbx, rdi

 ; remaining number of bytes to store
 mov r8, rcx

 ; empty file?
 test r8, r8
 jnz .ensure_block ; no

 ; release all data blocks of the file
 mov rdi, qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data]
 mov qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data], STATIC_EMPTY
.empty_loop:
 test rdi, rdi
 jz .done ; no more data blocks

 ; fetch the next data block of the file
 mov rdx, qword [rdi + STATIC_STRUCTURE_BLOCK.link]

 ; release the data block
 call kernel_memory_release_page

 ; continue with the next data block
 mov rdi, rdx
 jmp .empty_loop

.ensure_block:
 ; the file holds any data block?
 cmp qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data], STATIC_EMPTY
 jne .exist ; yes

 ; prepare the area for the first data block
 call kernel_memory_alloc_page
 jc .end ; no free space in the memory area

 ; clear the data block of the file
 call kernel_page_drain

 ; attach the data block to the file
 mov qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data], rdi

.exist:
 ; fetch the first data block of the file
 mov rdi, qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data]
 mov r9, rdi

.loop:
 ; number of bytes to store into the current data block
 mov rdx, r8
 cmp rdx, STATIC_STRUCTURE_BLOCK.link
 jbe .copy
 mov edx, STATIC_STRUCTURE_BLOCK.link

.copy:
 ; copy the data into the data block of the file
 mov rcx, rdx
 rep movsb

 ; remain any data to store?
 sub r8, rdx
 test r8, r8
 jz .finish ; no

 ; fetch the next data block of the file
 mov rdi, qword [r9 + STATIC_STRUCTURE_BLOCK.link]
 test rdi, rdi
 jnz .next_block ; yes

 ; prepare the area for the next data block
 call kernel_memory_alloc_page
 jc .end ; no free space in the memory area

 ; clear the new data block of the file
 call kernel_page_drain

 ; attach the new data block to the file
 mov qword [r9 + STATIC_STRUCTURE_BLOCK.link], rdi

.next_block:
 ; continue with the next data block
 mov r9, rdi
 jmp .loop

.finish:
 ; release the remaining data blocks of the file
 mov rdi, qword [r9 + STATIC_STRUCTURE_BLOCK.link]
 mov qword [r9 + STATIC_STRUCTURE_BLOCK.link], STATIC_EMPTY

.remove:
 test rdi, rdi
 jz .done ; no more data blocks

 ; fetch the next data block of the file
 mov rdx, qword [rdi + STATIC_STRUCTURE_BLOCK.link]

 ; release the data block
 call kernel_memory_release_page

 ; continue with the next data block
 mov rdi, rdx
 jmp .remove

.done:
 ; update the information about the new size of the file
 mov rax, qword [rsp]
 mov qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.size], rax

 ; update the information about the modification time of the file
 mov rax, qword [rel driver_rtc_microtime]
 mov qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.time_modified], rax

 ; flag, success
 clc

.end:
 ; restore the original registers
 pop rcx
 pop r9
 pop r8
 pop rdi
 pop rsi
 pop rdx
 pop rbx
 pop rax

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_vfs_file_write"

; input:
;\trcx - number of the data in Bytes
;\trsi - pointer to the data of the file
;\trdi - spool/identifier of the file to modify
; output:
;\tCF flag, if an error
;\teax - error code
kernel_vfs_file_append:
 ; preserve the original registers
 push rax
 push rbx
 push rcx
 push rdx
 push rdi

 ; local variable
 push rcx

 ; save the identifier/pointer to the spool of the file
 mov rbx, rdi

 ; the file holds any data block?
 cmp qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data], STATIC_EMPTY
 jne .exist ; yes

 ; error code, no free space
 mov eax, KERNEL_VFS_ERROR_FILE_low_memory

 ; prepare the area for the data block
 call kernel_memory_alloc_page
 jc .end ; no free space in the memory area

 ; clear the data block of the file
 call kernel_page_drain

 ; attach the data block to the file
 mov qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data], rdi

.exist:
 ; fetch the last data block of the file
 mov rdi, qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data]

.last_one:
 ; is it the last data block of the file?
 cmp qword [rdi + STATIC_STRUCTURE_BLOCK.link], STATIC_EMPTY
 je .found ; yes

 ; fetch the next data block of the file
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]

 ; keep searching
 jmp .last_one

.found:
 ; compute the amount of the data held in the last data block of the file
 mov rax, qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.size]
 mov rcx, STATIC_STRUCTURE_BLOCK.link
 xor edx, edx
 div rcx

 ; compute the offset at the end of the data in the last block
 mov rax, rdx
 test rax, rax
 jnz .offset_ready
 cmp qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.size], STATIC_EMPTY
 je .offset_ready
 mov eax, STATIC_STRUCTURE_BLOCK.link
.offset_ready:
 ; move the pointer in the last block to the end of the data
 add rdi, rax

 ; compute the amount of the free space in the last data block
 mov rcx, STATIC_STRUCTURE_BLOCK.link
 sub rcx, rax

 ; will all the data fit into the last data block of the file?
 cmp rcx, qword [rsp]
 jbe .more ; no

.less:
 ; fetch the remaining amount of the data to process
 xor ecx, ecx

 ; zero the amount of the data to process
 xchg rcx, qword [rsp]

 ; continue
 jmp .write

.more:
 ; decrease the amount of the data to process
 sub qword [rsp], rcx

.write:
 ; copy the data into the data block of the file
 rep movsb

 ; end of the data of the file?
 cmp qword [rsp], STATIC_EMPTY
 je .ready ; yes

 ; save the end pointer of the current data block
 mov rdx, rdi

 ; error code, no free space
 mov eax, KERNEL_VFS_ERROR_FILE_low_memory

 ; prepare the area for the data block
 call kernel_memory_alloc_page
 jc .end ; no free space in the memory area

 ; clear the data block of the file
 call kernel_page_drain

 ; attach the new data block to the file
 mov qword [rdx], rdi

 ; amount of the free space in the new data block
 mov ecx, STATIC_STRUCTURE_BLOCK.link

 ; will everything fit into the current data block?
 cmp qword [rsp], rcx
 jbe .less ; yes
 ja .more ; no

.ready:
 ; update the information about the size of the file
 mov rcx, qword [rsp + STATIC_QWORD_SIZE_byte * 0x03]
 add qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.size], rcx

 ; update the information about the modification time of the file
 mov rcx, qword [rel driver_rtc_microtime]
 mov qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.time_modified], rcx

 ; flag, success
 clc

.end:
 ; release the local variable
 lea rsp, [rsp + STATIC_QWORD_SIZE_byte]

 ; restore the original registers
 pop rdi
 pop rdx
 pop rcx
 pop rbx
 pop rax

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_vfs_file_append"

; input:
;\trsi - direct pointer to the spool of the file
;\trdi - destination address of the data of the file
; output:
;\tCF flag, if an error
;\trcx - size of the loaded data
kernel_vfs_file_read:
 ; preserve the original registers
 push rax
 push rdx
 push rsi
 push rdi

.symbolic_link:
 ; the file is a symbolic link?
 test word [rsi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_symbolic_link
 jz .file ; no

 ; fetch the correct spool of the file
 mov rsi, qword [rsi + KERNEL_VFS_STRUCTURE_KNOT.data]

 ; check once more
 jmp .symbolic_link

.file:
 ; size of the file in Bytes
 mov rax, qword [rsi + KERNEL_VFS_STRUCTURE_KNOT.size]

 ; the file is a directory?
 test byte [rsi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_directory
 jz .regular_file ; no

 ; amount of the space used for the data blocks in Bytes
 xor eax, eax

 ; fetch the pointer to the first data block
 mov rcx, qword [rsi + KERNEL_VFS_STRUCTURE_KNOT.data]

.block:
 ; increase the size of the directory in Bytes
 add rax, STATIC_STRUCTURE_BLOCK.link

 ; fetch the pointer to the next data block
 mov rcx, qword [rcx + STATIC_STRUCTURE_BLOCK.link]

 ; end of the data blocks?
 test rcx, rcx
 jnz .block ; no

.regular_file:
 ; save the size of the loaded data
 push rax

 ; fetch the first data block of the file
 mov rsi, qword [rsi + KERNEL_VFS_STRUCTURE_KNOT.data]

.loop:
 ; default size of the read block
 mov rcx, STATIC_STRUCTURE_BLOCK.link

 ; does the next part of the file fit in a single data block?
 cmp rax, rcx
 ja .next_block ; no

 ; yes
 mov rcx, rax

.next_block:
 ; the remaining amount of the data to load
 sub rax, rcx

 ; copy into the area of the process
 rep movsb

 ; end of the data of the file?
 test rax, rax
 jz .loaded ; yes

 ; fetch the next data block of the file
 and si, STATIC_PAGE_mask
 mov rsi, qword [rsi + STATIC_STRUCTURE_BLOCK.link]

 ; continue
 jmp .loop

.loaded:
 ; return the size of the loaded data
 pop rcx

 ; restore the original registers
 pop rdi
 pop rsi
 pop rdx
 pop rax

 ; return from the procedure
 ret

 ; information for Bochs
 macro_debug "kernel_vfs_file_read"

; input:
;	rdi - directory KNOT to check
; output:
;	CF flag - 1 if the directory is the active cwd or an ancestor of it
; preserves all general registers
kernel_vfs_directory_cwd_check:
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

 mov rbx, rdi
 call kernel_task_active
 test rdi, rdi
 jz .allowed

 mov r8, qword [rdi + KERNEL_TASK_STRUCTURE.knot]
 test r8, r8
 jz .allowed

.walk:
 cmp r8, rbx
 je .blocked

 lea rax, [rel kernel_vfs_magicknot]
 cmp r8, rax
 je .allowed

 mov r8, qword [r8 + KERNEL_VFS_STRUCTURE_KNOT.data]
 test r8, r8
 jz .allowed
 add r8, KERNEL_VFS_STRUCTURE_KNOT.SIZE
 mov r8, qword [r8 + KERNEL_VFS_STRUCTURE_KNOT.data]
 test r8, r8
 jz .allowed
 jmp .walk

.blocked:
 stc
 jmp .end

.allowed:
 clc

.end:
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
 ret

 macro_debug "kernel_vfs_directory_cwd_check"

; input:
;	rdi - KNOT entry to remove
;	rsi - parent directory KNOT
;	dl - KERNEL_VFS_REMOVE_MODE_*
; output:
;	CF flag - if the entry cannot be removed
; preserves all general registers
kernel_vfs_knot_remove:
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

 cmp byte [rsp + STATIC_QWORD_SIZE_byte * 6], KERNEL_VFS_REMOVE_MODE_recursive
 ja .error

 mov al, byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type]
 cmp al, KERNEL_VFS_FILE_TYPE_directory
 je .directory
 cmp al, KERNEL_VFS_FILE_TYPE_regular_file
 je .non_directory
 cmp al, KERNEL_VFS_FILE_TYPE_symbolic_link
 jne .error

.non_directory:
 cmp byte [rsp + STATIC_QWORD_SIZE_byte * 6], KERNEL_VFS_REMOVE_MODE_empty_directory
 je .error
 jmp .clear

.directory:
 cmp byte [rsp + STATIC_QWORD_SIZE_byte * 6], KERNEL_VFS_REMOVE_MODE_file
 je .error

 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte * 4]
 call kernel_vfs_directory_cwd_check
 jc .error

 cmp byte [rsp + STATIC_QWORD_SIZE_byte * 6], KERNEL_VFS_REMOVE_MODE_empty_directory
 jne .recurse

 cmp qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.size], 0x02
 jne .error
 jmp .clear

.recurse:
 call kernel_vfs_remove_children
 jc .error

.clear:
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte * 4]
 cmp byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], KERNEL_VFS_FILE_TYPE_symbolic_link
 je .wipe

 mov rbx, qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data]

.free:
 test rbx, rbx
 jz .wipe
 push qword [rbx + STATIC_STRUCTURE_BLOCK.link]
 mov rdi, rbx
 call kernel_memory_release_page
 pop rbx
 jmp .free

.wipe:
 mov rdi, qword [rsp + STATIC_QWORD_SIZE_byte * 4]
 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 5]
 mov word [rdi + KERNEL_VFS_STRUCTURE_KNOT.flags], STATIC_EMPTY
 mov qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data], STATIC_EMPTY
 mov qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.size], STATIC_EMPTY
 mov word [rdi + KERNEL_VFS_STRUCTURE_KNOT.mode], STATIC_EMPTY
 mov qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.time_modified], STATIC_EMPTY
 mov byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.type], STATIC_EMPTY
 mov byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.length], STATIC_EMPTY
 dec qword [rsi + KERNEL_VFS_STRUCTURE_KNOT.size]
 clc
 jmp .end

.error:
 stc

.end:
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
 ret

 macro_debug "kernel_vfs_knot_remove"

; input:
;	rdi - directory KNOT to empty
; output:
;	CF flag - if a child entry cannot be removed
; preserves all general registers
; requires kernel_vfs_semaphore to be held
kernel_vfs_remove_children:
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

 mov rbx, rdi
 mov rsi, qword [rbx + KERNEL_VFS_STRUCTURE_KNOT.data]

.page:
 test rsi, rsi
 jz .done
 mov r8, qword [rsi + STATIC_STRUCTURE_BLOCK.link]
 mov r9, STATIC_STRUCTURE_BLOCK.link / KERNEL_VFS_STRUCTURE_KNOT.SIZE
 mov r10, rsi

.slot:
 test word [r10 + KERNEL_VFS_STRUCTURE_KNOT.flags], KERNEL_VFS_FILE_FLAGS_reserved
 jz .next

 cmp byte [r10 + KERNEL_VFS_STRUCTURE_KNOT.length], 0x01
 jne .not_dot
 cmp byte [r10 + KERNEL_VFS_STRUCTURE_KNOT.name], STATIC_SCANCODE_DOT
 je .next
 jmp .remove

.not_dot:
 cmp byte [r10 + KERNEL_VFS_STRUCTURE_KNOT.length], 0x02
 jne .remove
 cmp word [r10 + KERNEL_VFS_STRUCTURE_KNOT.name], 0x2E2E
 je .next

.remove:
 mov rdi, r10
 mov rsi, rbx
 mov dl, KERNEL_VFS_REMOVE_MODE_recursive
 call kernel_vfs_knot_remove
 jc .error

.next:
 add r10, KERNEL_VFS_STRUCTURE_KNOT.SIZE
 dec r9
 jnz .slot
 mov rsi, r8
 jmp .page

.done:
 clc
 jmp .end

.error:
 stc

.end:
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
 ret

 macro_debug "kernel_vfs_remove_children"

; input:
;	rdi - parent directory KNOT
;	rsi - leaf name, rcx - name length
;	dl - KERNEL_VFS_REMOVE_MODE_*
; output:
;	CF flag - if an error
kernel_vfs_file_remove:
 push rbx
 push rdi
 push rsi
 push rcx
 push rdx

 cmp rcx, 1
 je .guard_dot
 cmp rcx, 2
 je .guard_dotdot
 jmp .enter

.guard_dot:
 cmp byte [rsi], STATIC_SCANCODE_DOT
 je .error
 jmp .enter

.guard_dotdot:
 cmp word [rsi], 0x2E2E
 je .error

.enter:
 mov rdi, qword [rdi + KERNEL_VFS_STRUCTURE_KNOT.data]
 test rdi, rdi
 jz .error

.block:
 mov rbx, STATIC_STRUCTURE_BLOCK.link / KERNEL_VFS_STRUCTURE_KNOT.SIZE

.loop:
 test word [rdi + KERNEL_VFS_STRUCTURE_KNOT.flags], KERNEL_VFS_FILE_FLAGS_reserved
 jz .next

 cmp byte [rdi + KERNEL_VFS_STRUCTURE_KNOT.length], cl
 jne .next

 push rcx
 push rsi
 push rdi

 add rdi, KERNEL_VFS_STRUCTURE_KNOT.name
 macro_library LIBRARY_STRUCTURE_ENTRY.string_compare

 pop rdi
 pop rsi
 pop rcx

 jc .next

 jmp .found

.next:
 add rdi, KERNEL_VFS_STRUCTURE_KNOT.SIZE
 dec rbx
 jnz .loop

 and di, STATIC_PAGE_mask
 mov rdi, qword [rdi + STATIC_STRUCTURE_BLOCK.link]
 test rdi, rdi
 jnz .block

.error:
 stc
 jmp .end

.found:
 macro_lock kernel_vfs_semaphore, 0

 mov rsi, qword [rsp + STATIC_QWORD_SIZE_byte * 4]
 mov dl, byte [rsp + STATIC_QWORD_SIZE_byte]
 call kernel_vfs_knot_remove
 jc .unlock_error

 macro_unlock kernel_vfs_semaphore, 0
 clc
 jmp .end

.unlock_error:
 macro_unlock kernel_vfs_semaphore, 0
 stc

.end:
 pop rdx
 pop rcx
 pop rsi
 pop rdi
 pop rbx

 ret

 macro_debug "kernel_vfs_file_remove"
