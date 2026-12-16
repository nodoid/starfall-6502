; ===========================================================================
; Chapter 3 example: addressing modes
; Uses immediate, absolute, absolute,X, absolute,Y, indirect and
; indexed-indirect addressing to copy and scan tables.
; ===========================================================================
        .segment "CODE"

ptr = $F0               ; zero-page pointer (two bytes: F0-F1)

start:
        ; 1. Immediate: load a constant
        lda #$2A

        ; 2. Absolute,X: fill 32 bytes at BUFFER with A
        ldx #0
fill:
        lda #$2A
        sta BUFFER,x
        inx
        cpx #32
        bne fill

        ; 3. Indexed read from a ROM-style table
        ldx #0
copy_loop:
        lda table,x
        sta result,x
        inx
        cpx #8
        bne copy_loop

        ; 4. Indirect through a zero-page pointer
        lda #<table
        sta ptr
        lda #>table
        sta ptr+1
        ldy #3
        lda (ptr),y         ; fetch table[3]
        sta indirect_byte

        ; 5. Indexed indirect: addr = (ptr + X)
        ldx #0
        lda (ptr,x)
        sta first_byte

done:
        jmp done

        .segment "RODATA"
table:  .byte $10, $20, $30, $40, $50, $60, $70, $80
message:.byte "6502", 0

        .segment "BSS"
result: .res 8
indirect_byte: .res 1
first_byte:    .res 1
BUFFER: .res 32
