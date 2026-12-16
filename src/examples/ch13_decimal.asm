; ===========================================================================
; Chapter 13 example: 16-bit decimal digits and high-score comparison
; Converts the 16-bit value in dec_lo/dec_hi to six ASCII digits.
; ===========================================================================
        .segment "CODE"

start:
        lda #$E8
        sta dec_lo          ; dec = $03E8 = 1000
        lda #$03
        sta dec_hi
        jsr format_dec16
        ; compare score against high score: score >= hi_score?
        lda score_lo
        cmp hi_lo
        lda score_hi
        sbc hi_hi
        bcc keep_high       ; borrow: score < high score
        lda score_lo
        sta hi_lo
        lda score_hi
        sta hi_hi
keep_high:
done:
        jmp done

; format_dec16: fills digit_buf with six ASCII digits, then NUL.
tmp_lo = $F0            ; scratch byte for subtraction

format_dec16:
        lda #0
        sta digit_idx
        ldx #0              ; power index 0 = 100000
@digit:
        lda #'0'
        sta digit_buf,x
@try_sub:
        lda dec_lo
        sec
        sbc pow_lo,x
        sta tmp_lo
        lda dec_hi
        sbc pow_hi,x
        bcc @next_digit
        sta dec_hi
        lda tmp_lo
        sta dec_lo
        inc digit_buf,x
        jmp @try_sub
@next_digit:
        inx
        cpx #6
        bne @digit
        lda #0
        sta digit_buf+6
        rts

        .segment "BSS"
digit_idx: .res 1
dec_lo:    .res 1
dec_hi:    .res 1
score_lo:  .res 1
score_hi:  .res 1
hi_lo:     .res 1
hi_hi:     .res 1
digit_buf: .res 8

        .segment "RODATA"
pow_lo:   .byte $A0, $10, $E8, $64, $0A, $01 ; 100000,10000,1000,100,10,1 low
pow_hi:   .byte $86, $27, $03, $00, $00, $00 ; corresponding high bytes
