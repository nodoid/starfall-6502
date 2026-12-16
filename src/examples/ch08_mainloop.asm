; ===========================================================================
; Chapter 8 example: a tiny state machine with a jump table
; Uses a state variable to choose title, play or game-over handlers.
; ===========================================================================
        .segment "CODE"

ptr = $F0               ; indirect jump pointer

ST_TITLE = 0
ST_PLAY  = 1
ST_OVER  = 2

start:
        lda #ST_TITLE
        sta state
        lda #0
        sta frame
main_loop:
        jsr wait_frame      ; stand-in for the platform frame sync
        lda state
        asl a               ; state * 2 (addresses are two bytes)
        tax
        lda handlers,x
        sta ptr
        lda handlers+1,x
        sta ptr+1
        jsr call_ptr        ; call the handler indirectly
        inc frame
        jmp main_loop

call_ptr:
        jmp (ptr)           ; indirect jump to the handler

wait_frame:
        inc tick            ; a real platform layer waits for VBL here
        rts

title_handler:
        lda tick
        and #$07
        bne @done
        inc twinkle_counter ; pretend to twinkle stars
@done:
        rts

play_handler:
        inc score
        rts

over_handler:
        inc game_over_time
        rts

        .segment "BSS"
state:  .res 1
frame:  .res 1
tick:   .res 1
twinkle_counter: .res 1
score:  .res 1
game_over_time:  .res 1

        .segment "RODATA"
handlers:
        .word title_handler, play_handler, over_handler
