; ===========================================================================
; Chapter 5 example: branches and loops
; Counts down from 20 to 1, stores each value in a table and totals them.
; ===========================================================================
        .segment "CODE"

start:
        lda #20
        sta value
        lda #0
        sta sum             ; running total = 0
        ldx #0              ; table index = 0
loop:
        lda value
        beq finished        ; branch if A == 0
        sta sequence,x      ; store current value
        clc
        adc sum             ; sum = sum + value
        sta sum
        dec value           ; value = value - 1
        inx
        cpx #20             ; safety limit for the table
        bne loop
finished:
        lda sum
        sta result
done:
        jmp done

        .segment "BSS"
value:   .res 1
sum:     .res 1
result:  .res 1
sequence:.res 24
