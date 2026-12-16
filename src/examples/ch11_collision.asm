; ===========================================================================
; Chapter 11 example: collision, lives and score
; A bullet checks one rock per frame using simple position comparisons.
; ===========================================================================
        .segment "CODE"

start:
        lda #3
        sta lives
        lda #0
        sta score_lo
        sta score_hi
        lda #10
        sta bullet_x
        lda #18
        sta bullet_y
        lda #1
        sta bullet_on
        lda #10
        sta rock_x
        lda #17
        sta rock_y

frame:
        lda bullet_on
        beq no_bullet
        dec bullet_y
        lda bullet_y
        bne no_bullet
        lda #0
        sta bullet_on
no_bullet:
        lda bullet_on
        beq done
        lda bullet_x
        cmp rock_x
        bne done            ; exact column match in this small example
        lda bullet_y
        sec
        sbc rock_y
        cmp #2
        bcs done            ; distance >= 2 rows: no hit
        ; hit!
        lda #0
        sta bullet_on
        lda #100
        clc
        adc score_lo
        sta score_lo
        bcc @no_carry
        inc score_hi
@no_carry:
        lda rock_y
        cmp #22
        bne done
        dec lives
done:
        jmp frame

        .segment "BSS"
lives:     .res 1
score_lo:  .res 1
score_hi:  .res 1
bullet_x:  .res 1
bullet_y:  .res 1
bullet_on: .res 1
rock_x:    .res 1
rock_y:    .res 1
