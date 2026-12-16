; ===========================================================================
; Chapter 2 example: registers and flags
; Demonstrates immediate loads, transfers, ADC/SBC, carry propagation and
; storing results in a small result table.
; ===========================================================================
        .segment "CODE"

start:
        lda #$3C            ; A = 60
        ldx #$14            ; X = 20
        ldy #$05            ; Y = 5

        clc                 ; clear carry before addition
        adc #$24            ; A = $3C + $24 = $60 (96)
        sta sum1

        txa                 ; A = X
        sec                 ; set carry for subtraction
        sbc #$05            ; A = 20 - 5 = 15
        sta difference

        tya                 ; A = Y
        asl a               ; A = 10
        asl a               ; A = 20
        sta doubled

        lda #$FF            ; 255
        clc
        adc #$01            ; 255 + 1 = 256: result $00, carry set
        sta low_byte
        php                 ; push processor status
        pla                 ; pull it back into A
        and #$01            ; isolate the carry flag
        sta carry_bit

done:
        jmp done

        .segment "BSS"
sum1:        .res 1
difference: .byte 0
doubled:    .res 1
low_byte:   .res 1
carry_bit:  .res 1
