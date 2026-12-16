; ===========================================================================
; Chapter 7 example: a tile lookup and 8x8 blit
; draw_tile: A = tile number (0..15), tmp1 = row, tmp2 = col
; Copies 8 consecutive bitmap bytes to a byte-per-scanline screen buffer.
; ===========================================================================
        .segment "CODE"

SCREEN_BASE = $A000     ; change per platform (see pop-out)
SCREEN_W    = 40        ; bytes per scanline in this example

tmp1 = $F0
tmp2 = $F1
tmp3 = $F2
tmp4 = $F3
srcp = $F4
cellp = $F6

; plat_draw_cell: A = tile, tmp1 = row, tmp2 = col
plat_draw_cell:
        asl a
        asl a
        asl a               ; tile * 8; carry = page bit
        sta tmp3
        lda #>tiles
        adc #0
        sta srcp+1
        lda #<tiles
        clc
        adc tmp3
        sta srcp
        bcc @no_carry
        inc srcp+1
@no_carry:
        ; destination = SCREEN_BASE + row*SCREEN_W*8 + col
        lda tmp1
        asl a
        asl a
        asl a
        sta tmp4            ; row * 8 (page count)
        lda tmp2
        sta cellp
        lda #0
        sta cellp+1
        ldx tmp4
        beq @addr_ok
@add_row:
        lda cellp
        clc
        adc #<SCREEN_W
        sta cellp
        bcc @row_hi
        inc cellp+1
@row_hi:
        dex
        bne @add_row
@addr_ok:
        lda cellp
        clc
        adc #<SCREEN_BASE
        sta cellp
        lda cellp+1
        adc #>SCREEN_BASE
        sta cellp+1
        ldy #0
        ldx #8
@line:
        lda (srcp),y
        sta (cellp),y
        inc srcp
        bne @src_hi
        inc srcp+1
@src_hi:
        lda cellp
        clc
        adc #SCREEN_W
        sta cellp
        bcc @dst_hi
        inc cellp+1
@dst_hi:
        dex
        bne @line
        rts

start:
        lda #5              ; tile 5
        lda #12
        sta tmp1            ; row 12
        lda #10
        sta tmp2            ; column 10
        lda #5
        jsr plat_draw_cell
done:
        jmp done

        .segment "RODATA"
tiles:
        .byte $3C,$66,$66,$7E,$66,$66,$66,$00  ; tile 0 = A
        .byte $7C,$66,$66,$7C,$66,$66,$7C,$00  ; tile 1 = B
        .byte $3C,$66,$60,$60,$60,$66,$3C,$00  ; tile 2 = C
        .byte $7C,$66,$66,$66,$66,$66,$7C,$00  ; tile 3 = D
        .byte $7E,$60,$60,$7C,$60,$60,$7E,$00  ; tile 4 = E
        .byte $7E,$60,$60,$7C,$60,$60,$60,$00  ; tile 5 = F
        .byte $3C,$66,$60,$6E,$66,$66,$3C,$00  ; tile 6 = G
        .byte $66,$66,$66,$7E,$66,$66,$66,$00  ; tile 7 = H
        .byte $3C,$18,$18,$18,$18,$18,$3C,$00  ; tile 8 = I
        .byte $1E,$0C,$0C,$0C,$0C,$6C,$38,$00  ; tile 9 = J
        .byte $66,$6C,$78,$70,$78,$6C,$66,$00  ; tile 10 = K
        .byte $60,$60,$60,$60,$60,$60,$7E,$00  ; tile 11 = L
        .byte $63,$77,$7F,$6B,$63,$63,$63,$00  ; tile 12 = M
        .byte $66,$76,$7E,$7E,$6E,$66,$66,$00  ; tile 13 = N
        .byte $3C,$66,$66,$66,$66,$66,$3C,$00  ; tile 14 = O
        .byte $7C,$66,$66,$7C,$60,$60,$60,$00  ; tile 15 = P
