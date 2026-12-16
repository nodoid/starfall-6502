; ===========================================================================
; Chapter 10 example: rocks and bullets as small structs
; A rock is 4 bytes: x, y, timer, animation frame.
; ===========================================================================
        .segment "CODE"

MAX_ROCKS = 4
ROCK_SIZE = 4
R_X = 0
R_Y = 1
R_TIMER = 2
R_ANIM = 3

start:
        lda #0
        sta rock_count
        lda #3
        sta rock_count          ; three active rocks
        ; initialise three rocks
        ldx #0
init_loop:
        txa
        asl a
        asl a
        asl a
        adc #6
        sta rocks+R_X,x
        lda #2
        sta rocks+R_Y,x
        lda #14
        sta rocks+R_TIMER,x
        lda #0
        sta rocks+R_ANIM,x
        inx
        inx
        inx
        inx
        cpx #3*ROCK_SIZE
        bne init_loop

loop:
        ; move each active rock down when its timer expires
        ldx #0
rock_loop:
        lda rocks+R_TIMER,x
        bne rock_wait
        lda #14
        sta rocks+R_TIMER,x
        inc rocks+R_Y,x
        inc rocks+R_ANIM,x
        lda rocks+R_ANIM,x
        and #3
        sta rocks+R_ANIM,x
        lda rocks+R_Y,x
        cmp #22
        bcc rock_next
        ; rock reached the bottom: remove it
        lda #22
        sta rocks+R_Y,x
        lda #0
        sta rocks+R_X,x
rock_next:
rock_wait:
        dec rocks+R_TIMER,x
        inx
        inx
        inx
        inx
        cpx #3*ROCK_SIZE
        bne rock_loop
        jmp loop

        .segment "BSS"
rock_count: .res 1
rocks:      .res MAX_ROCKS*ROCK_SIZE
