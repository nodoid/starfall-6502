; ===========================================================================
; Chapter 1 example: first bytes
; Writes a simple pattern into memory, showing labels, directives and loops.
; Assemble: ca65 --cpu 6502 -o ch01.o ch01_first_bytes.asm
;          ld65 -C examples.cfg -o ch01.bin ch01.o
; On an Oric, the bytes land in screen memory when run from $1000; on the
; other machines, change SCREEN to their screen base (see pop-out below).
; ===========================================================================
        .segment "CODE"

SCREEN  = $A000         ; Oric Atmos HIRES screen base (pop-out lists others)
COUNT   = 16            ; number of bytes to write

start:
        ldx #0              ; X = index, starts at zero
loop:
        txa                 ; A = X (the index)
        eor #$40            ; flip bit 6: six-pixel background is $40
        sta SCREEN,x        ; store A at SCREEN + X
        inx                 ; next index
        cpx #COUNT          ; have we finished 16 bytes?
        bne loop            ; no: go round again
forever:
        jmp forever         ; stop here (press Reset / restart emulator)
