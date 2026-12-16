; ===========================================================================
; Chapter 6 example: subroutines, the stack and zero-page pointers
; printstr copies a NUL-terminated string from ROM to a destination buffer
; using an indirect,Y pointer. len returns A = number of characters copied.
; ===========================================================================
        .segment "CODE"

; printstr: ptr -> string, dst -> destination
ptr = $F0               ; string source pointer (F0-F1)
dst = $F2               ; destination pointer (F2-F3)

printstr:
        ldy #0              ; offset = 0
loop:
        lda (ptr),y         ; A = string[Y]
        beq end_string      ; zero terminator ends the string
        sta (dst),y         ; copy to destination
        iny
        bne loop            ; strings are shorter than 256 bytes here
end_string:
        lda #0
        sta (dst),y         ; write terminator too
        rts

; len: returns length of string at ptr in A, using Y as counter
len:
        ldy #0
len_loop:
        lda (ptr),y         ; read string[Y]
        beq len_done
        iny
        bne len_loop        ; strings are shorter than 256 bytes here
len_done:
        tya                 ; A = length
        rts

start:
        lda #<message
        sta ptr
        lda #>message
        sta ptr+1
        lda #<buffer
        sta dst
        lda #>buffer
        sta dst+1
        jsr printstr
done:
        jmp done

        .segment "RODATA"
message:.byte "HELLO FROM 6502", 0

        .segment "BSS"
buffer: .res 32
