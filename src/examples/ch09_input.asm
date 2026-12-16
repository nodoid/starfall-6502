; ===========================================================================
; Chapter 9 example: edge detection, movement and firing
; Demonstrates a platform-neutral input byte, new-press edges, smooth
; horizontal movement with limits, and a fire cooldown counter.
; ===========================================================================
        .segment "CODE"

IN_LEFT  = %00000001
IN_RIGHT = %00000010
IN_FIRE  = %00000100

MIN_X = 2
MAX_X = 36

start:
        lda #0
        sta input_prev
        lda #19
        sta player_x
        lda #0
        sta fire_cd
loop:
        jsr plat_read_input     ; fills input_now (platform layer)
        lda input_now
        sta tmp1
        eor input_prev          ; bits that changed
        and input_now           ; only 0 -> 1 transitions
        sta input_new
        lda input_now
        sta input_prev

        lda input_now
        and #IN_LEFT
        beq @check_right
        dec player_x
@check_right:
        lda input_now
        and #IN_RIGHT
        beq @check_limits
        inc player_x
@check_limits:
        lda player_x
        cmp #MIN_X
        bcs @min_ok
        lda #MIN_X
        sta player_x
@min_ok:
        lda player_x
        cmp #MAX_X+1
        bcc @check_fire
        lda #MAX_X
        sta player_x
@check_fire:
        lda input_new
        and #IN_FIRE
        beq @cooldown
        lda fire_cd
        bne @cooldown
        lda #1
        sta bullet_on
        lda #10
        sta fire_cd
@cooldown:
        lda fire_cd
        beq @done
        dec fire_cd
@done:
        jmp loop

; Platform hook (replace with the code shown in the pop-out).
plat_read_input:
        lda #0
        sta input_now
        rts

        .segment "BSS"
input_now:  .res 1
input_prev: .res 1
input_new:  .res 1
player_x:   .res 1
fire_cd:    .res 1
bullet_on:  .res 1
tmp1:       .res 1
