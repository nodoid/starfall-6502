; ===========================================================================
; Chapter 4 example: drawing on the Oric HIRES screen
; Draws a rectangular border of 1 bits inside an otherwise empty bitmap.
; Every HIRES byte holds six pixels: bit 5 is the leftmost.
; ===========================================================================
        .segment "CODE"

SCREEN  = $A000         ; 40 bytes per scanline, 200 scanlines
WIDTH   = 40
ROWS    = 200

start:
        lda #$BF            ; VIA port A output handshake
        jsr $EC33           ; Oric Atmos: enter HIRES mode
        ; clear the screen with background bytes $40 (six zero pixels)
        ldx #0
        lda #$40
clear_lo:
        sta SCREEN,x
        sta SCREEN+256,x
        sta SCREEN+512,x
        sta SCREEN+768,x
        inx
        bne clear_lo

        ; top edge: row 8, bytes 4..34 set to $7F (six lit pixels)
        ldx #4
        lda #$7F
top:
        sta SCREEN+8*40,x
        inx
        cpx #35
        bne top

        ; bottom edge: row 191
        ldx #4
bottom:
        sta SCREEN+191*40,x
        inx
        cpx #35
        bne bottom

        ; left and right edges: one pixel on each line
        ldy #9
sides:
        lda #$40
        ora #$20            ; leftmost pixel = bit 5
        sta SCREEN,y
        lda #$40
        ora #$01            ; rightmost pixel = bit 0
        sta SCREEN+39,y
        iny
        cpy #191
        bne sides

done:
        jmp done
