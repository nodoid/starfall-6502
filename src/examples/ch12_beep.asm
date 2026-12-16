; ===========================================================================
; Chapter 12 example: four short sound routines
; Full platform sound players live in the STARFALL platform layers; this
; example shows the minimum needed to start and stop one tone on each chip.
; ===========================================================================
        .segment "CODE"

; ---------------------------------------------------------------------------
; Oric Atmos: AY-3-8912 through the VIA. Play a tone on channel A.
; ---------------------------------------------------------------------------
oric_beep:
        lda #$07
        ldx #$78            ; mixer: tone A on, ports A/B inputs, tones B/C off
        jsr ay_write
        lda #$00            ; period low = 0
        ldx #110
        jsr ay_write
        lda #$01            ; period high = 0
        ldx #0
        jsr ay_write
        lda #$08            ; channel A volume = 12
        ldx #12
        jmp ay_write
ay_write:
        sta $030F           ; register number
        txa
        sta $030F           ; value (simplified for the example)
        rts

; ---------------------------------------------------------------------------
; BBC Micro: OSWORD 7 sound. A 16-bit little-endian parameter block.
; ---------------------------------------------------------------------------
bbc_beep:
        ldx #<bbc_block
        ldy #>bbc_block
        lda #7              ; OSWORD 7 = SOUND
        jmp $FFF4           ; OSWORD vector
bbc_block:
        .byte 1             ; channel 0: tone
        .word 100           ; pitch (quarter semitones below A)
        .byte 2             ; duration (short)
        .word 0, 0          ; volume envelope, envelope (plain sound)

; ---------------------------------------------------------------------------
; Commodore 64: SID voice 1
; ---------------------------------------------------------------------------
c64_beep:
        lda #$00
        sta $D400           ; frequency low
        lda #$11
        sta $D401           ; frequency high
        lda #$08
        sta $D406           ; sustain = 8
        lda #$11            ; triangle + gate
        sta $D404
        rts
c64_stop:
        lda #$10            ; gate off
        sta $D404
        rts

; ---------------------------------------------------------------------------
; Atari 800XL: POKEY channel 1
; ---------------------------------------------------------------------------
atari_beep:
        lda #0
        sta $D208           ; AUDCTL
        lda #110
        sta $D200           ; AUDF1 period
        lda #$AF            ; pure tone, volume 15
        sta $D201           ; AUDC1
        rts
atari_stop:
        lda #0
        sta $D201
        rts

done:
        jmp done
