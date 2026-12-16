; ===========================================================================
; STARFALL - Oric Atmos platform layer (HIRES 240x200, AY-3-8912)
; ===========================================================================
; Memory: program loads at $1000, BSS at $8800, HIRES at $A000-$BF3F.
; The game uses hardware column 0 on each scanline for the Oric's serial
; ink attribute, so 39 logical columns are drawn into columns 1..39.
; ---------------------------------------------------------------------------
.segment "BSS"

oric_row:       .res 1
oric_mask:      .res 1
oric_snd_state: .res 1
oric_snd_timer: .res 1
oric_snd_lo:    .res 1
oric_snd_hi:    .res 1
oric_snd_pos:   .res 1

.segment "CODE"

; ---------------------------------------------------------------------------
; Init
; ---------------------------------------------------------------------------
plat_init:
        jsr $EC33               ; Oric Atmos BASIC 1.1: enter HIRES mode
        sei
        ; VIA: port A = AY data bus output, port B rows out + PB3 key in
        lda #$FF
        sta $0303               ; DDRA
        lda #$F7
        sta $0302               ; DDRB
        lda #$00
        sta $030E               ; IER: disable all VIA interrupts
        ; Timer 1 free-running, 20,000 cycles = 50 Hz frame tick
        lda #$40
        sta $030B               ; ACR
        lda #$1F                ; 19999 = $4E1F
        sta $0304               ; T1LL
        lda #$4E
        sta $0305               ; T1CH (starts timer)
        lda $0304               ; clear T1 interrupt flag
        jsr plat_sound_init
        jsr plat_clear_screen
        ; blank the three TEXT lines below the HIRES window
        ldy #0
        lda #32
@blank_text:
        sta $BF68,y
        iny
        cpy #119
        bne @blank_text
        rts

; Wait for the next 50 Hz Timer 1 event.
plat_wait_frame:
@wait:
        lda $030D               ; VIA IFR
        and #$40                ; T1 timeout flag
        beq @wait
        lda $0304               ; reading T1CL clears the flag
        rts

; Clear the 8000-byte HIRES bitmap (bytes $40 = six background pixels).
plat_clear_screen:
        lda #$00
        sta cellp
        lda #$A0
        sta cellp+1
        ldx #31                 ; 31 pages = 7936 bytes
        ldy #0
        lda #$40
@pages:
        sta (cellp),y
        iny
        bne @pages
        inc cellp+1
        dex
        bne @pages
        ldx #64                 ; remaining 64 bytes at $BF00-$BF3F
@tail:
        sta (cellp),y
        iny
        dex
        bne @tail
        rts

; ---------------------------------------------------------------------------
; AY-3-8912 access: A = register number, X = value.
; Uses the documented Oric VIA/AY handshake sequence.
; ---------------------------------------------------------------------------
ay_write:
        sta $030F               ; register number on port A
        tay
        txa
        cpy #7
        bne @not_mixer
        ora #$40                ; register 7 bit 6: port A is an output
@not_mixer:
        pha
        lda $030C               ; PCR
        ora #$EE                ; CA2=1, CB2=1: latch register number
        sta $030C
        and #$11
        ora #$CC                ; CA2=0, CB2=0: inactive
        sta $030C
        tax
        pla
        sta $030F               ; value on port A
        txa
        ora #$EC                ; CA2=0, CB2=1: write data
        sta $030C
        and #$11
        ora #$CC                ; inactive again
        sta $030C
        rts

; ---------------------------------------------------------------------------
; Keyboard: A = row 0..7, X = active-low column mask. A=$08 if pressed.
; ---------------------------------------------------------------------------
key_pressed:
        sta oric_row
        stx oric_mask
        lda #$0E                ; AY register 14 = keyboard column latch
        ldx oric_mask
        jsr ay_write
        lda $0300               ; keep upper port B bits, set row on PB0..2
        and #$F8
        ora oric_row
        sta $0300
        nop
        nop
        nop
        nop
        lda $0300
        and #$08                ; PB3 = key sense (1 = pressed)
        rts

plat_read_input:
        lda #0
        sta input_now
        ; A: row 6, column 5 (mask $DF)
        lda #6
        ldx #$DF
        jsr key_pressed
        beq @no_a
        lda input_now
        ora #IN_LEFT
        sta input_now
@no_a:
        ; D: row 1, column 7 (mask $7F)
        lda #1
        ldx #$7F
        jsr key_pressed
        beq @no_d
        lda input_now
        ora #IN_RIGHT
        sta input_now
@no_d:
        ; SPACE: row 4, column 0 (mask $FE)
        lda #4
        ldx #$FE
        jsr key_pressed
        beq @no_space
        lda input_now
        ora #IN_FIRE
        sta input_now
@no_space:
        ; LEFT arrow: row 4, column 5
        lda #4
        ldx #$DF
        jsr key_pressed
        beq @no_left
        lda input_now
        ora #IN_LEFT
        sta input_now
@no_left:
        ; RIGHT arrow: row 4, column 7
        lda #4
        ldx #$7F
        jsr key_pressed
        beq @no_right
        lda input_now
        ora #IN_RIGHT
        sta input_now
@no_right:
        rts

; ---------------------------------------------------------------------------
; Drawing: A=tile, tmp1=row, tmp2=col.  Writes one 6x8 tile directly into
; the HIRES bitmap.  Column 0 of every scanline receives the ink attribute.
; ---------------------------------------------------------------------------
plat_draw_cell:
        ; Convert tile number to bitmap index: ASCII -> tile-32, custom -> tile-64.
        tax
        bmi @custom
        sec
        sbc #32
        jmp @index
@custom:
        txa
        sec
        sbc #64
@index:
        asl a
        asl a
        asl a                   ; index * 8, carry = page bit
        sta tmp3                ; low byte of index*8
        lda #>tile_bitmaps
        adc #0                  ; add the carry out of the third ASL
        sta srcp+1
        lda #<tile_bitmaps
        clc
        adc tmp3
        sta srcp
        bcc @no_ptr_carry
        inc srcp+1
@no_ptr_carry:

        ; Row base = $A000 + row*320.  tmp7/tmp8 = attribute pointer (col 0).
        ldy tmp1
        lda oric_row_lo,y
        sta tmp7
        lda oric_row_hi,y
        clc
        adc #$A0
        sta tmp8
        ; cellp = tmp7/tmp8 + col + 1
        lda tmp7
        clc
        adc tmp2
        adc #1
        sta cellp
        lda tmp8
        adc #0
        sta cellp+1

        ldy tmp1
        lda row_ink_oric,y
        sta tmp5                ; ink colour 1..7
        ldx #8                  ; eight scanlines per tile row
@line:
        ldy #0
        lda tmp5
        sta (tmp7),y            ; serial ink attribute at column 0
        lda (srcp),y            ; six pixel bits
        ora #$40                ; bit 6 set = bitmap byte, not attribute
        sta (cellp),y
        ; source bitmap++
        inc srcp
        bne @no_src_hi
        inc srcp+1
@no_src_hi:
        ; bitmapped row += 40 bytes
        lda cellp
        clc
        adc #40
        sta cellp
        bcc @no_dst_hi
        inc cellp+1
@no_dst_hi:
        lda tmp7
        clc
        adc #40
        sta tmp7
        bcc @no_attr_hi
        inc tmp8
@no_attr_hi:
        dex
        bne @line
        rts

; ---------------------------------------------------------------------------
; Sound effects and jingles (AY-3-8912 channel A)
; ---------------------------------------------------------------------------
plat_sound_init:
        lda #0
        sta oric_snd_state
        sta oric_snd_timer
        lda #$07
        ldx #$78                ; tones on, noise off, port A output
        jsr ay_write
        lda #$00
        ldx #$00
        sta oric_snd_lo
        lda #$08
        ldx #$00                ; channel A volume 0
        jsr ay_write
        lda #$09
        ldx #$00                ; channel B volume 0
        jsr ay_write
        lda #$0A
        ldx #$00                ; channel C volume 0
        jsr ay_write
        rts

; Start a tone on channel A: lo/hi = 12-bit period, A = volume.
oric_ay_tone:
        sta tmp5
        lda #$07
        ldx #$78
        jsr ay_write
        lda #$00
        ldx oric_snd_lo
        jsr ay_write
        lda #$01
        ldx oric_snd_hi
        jsr ay_write
        lda #$08
        ldx tmp5
        jmp ay_write

plat_sfx_shoot:
        lda #1
        sta oric_snd_state
        lda #6
        sta oric_snd_timer
        lda #110
        sta oric_snd_lo
        lda #0
        sta oric_snd_hi
        lda #12
        jmp oric_ay_tone

plat_sfx_explode:
        lda #2
        sta oric_snd_state
        lda #7
        sta oric_snd_timer
        lda #10
        sta oric_snd_lo
        lda #$07
        ldx #$77                ; noise A on, tones off
        jsr ay_write
        lda #$06
        ldx oric_snd_lo         ; noise period
        jsr ay_write
        lda #$08
        ldx #14
        jmp ay_write

plat_sfx_hit:
        lda #3
        sta oric_snd_state
        lda #16
        sta oric_snd_timer
        lda #$F4
        sta oric_snd_lo
        lda #$01
        sta oric_snd_hi
        lda #15
        jmp oric_ay_tone

plat_sfx_levelup:
        lda #<tune_levelup
        sta srcp
        lda #>tune_levelup
        sta srcp+1
        jmp oric_start_tune

plat_sfx_start:
        lda #<tune_start
        sta srcp
        lda #>tune_start
        sta srcp+1
        jmp oric_start_tune

plat_sfx_gameover:
        lda #<tune_gameover
        sta srcp
        lda #>tune_gameover
        sta srcp+1
        jmp oric_start_tune

; Tune format: three bytes per note (period low, period high, duration in
; frames); a zero duration ends the tune.
oric_start_tune:
        lda #4
        sta oric_snd_state
        lda #0
        sta oric_snd_pos
        ldy #0
        lda (srcp),y
        sta oric_snd_lo
        iny
        lda (srcp),y
        sta oric_snd_hi
        iny
        lda (srcp),y
        sta oric_snd_timer
        beq oric_silence
        lda #$07
        ldx #$78
        jsr ay_write
        lda #$00
        ldx oric_snd_lo
        jsr ay_write
        lda #$01
        ldx oric_snd_hi
        jsr ay_write
        lda #$08
        ldx #13
        jmp ay_write

oric_silence:
        lda #0
        sta oric_snd_state
        sta oric_snd_timer
        lda #$08
        ldx #0
        jmp ay_write

; Called once per frame by the core.
plat_sound_tick:
        lda oric_snd_state
        bne @active
        rts
@active:
        dec oric_snd_timer
        beq @ending
        lda oric_snd_state
        cmp #1
        beq @shoot
        cmp #2
        beq @explode
        cmp #3
        beq @hit
        rts                     ; tune: hold the current note
@shoot:
        ; rising period (falling pitch) and falling volume
        lda oric_snd_lo
        clc
        adc #32
        sta oric_snd_lo
        bcc @shoot_hi_ok
        inc oric_snd_hi
@shoot_hi_ok:
        lda #$00
        ldx oric_snd_lo
        jsr ay_write
        lda #$01
        ldx oric_snd_hi
        jsr ay_write
        ldx oric_snd_timer
        txa
        asl a
        tax
        lda #$08
        jmp ay_write
@explode:
        lda oric_snd_lo
        clc
        adc #3
        and #$1F
        sta oric_snd_lo
        lda #$06
        ldx oric_snd_lo
        jsr ay_write
        ldx oric_snd_timer
        txa
        asl a
        tax
        lda #$08
        jmp ay_write
@hit:
        lda oric_snd_lo
        clc
        adc #48
        sta oric_snd_lo
        bcc @hit_hi_ok
        inc oric_snd_hi
@hit_hi_ok:
        lda #$00
        ldx oric_snd_lo
        jsr ay_write
        lda #$01
        ldx oric_snd_hi
        jsr ay_write
        lda #$08
        ldx oric_snd_timer
        jmp ay_write
@ending:
        lda oric_snd_state
        cmp #4
        beq @next_note
        jmp oric_silence
@next_note:
        jsr oric_next_note
        lda oric_snd_timer
        bne @hold_note
        jmp oric_silence
@hold_note:
        rts

; Advance the source pointer by one 3-byte note and start it.
oric_next_note:
        lda oric_snd_pos
        clc
        adc #3
        sta oric_snd_pos
        tay
        lda (srcp),y
        sta oric_snd_lo
        iny
        lda (srcp),y
        sta oric_snd_hi
        iny
        lda (srcp),y
        sta oric_snd_timer
        beq @end
        lda #$00
        ldx oric_snd_lo
        jsr ay_write
        lda #$01
        ldx oric_snd_hi
        jsr ay_write
        lda #$08
        ldx #13
        jmp ay_write
@end:
        rts

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
.segment "RODATA"

oric_row_lo:
.repeat SCREEN_H, I
    .byte <(I * 320)
.endrepeat
oric_row_hi:
.repeat SCREEN_H, I
    .byte >(I * 320)
.endrepeat

; notes: low period, high period, duration in frames
tune_start:
        .byte 120, 0, 4
        .byte 96,  0, 4
        .byte 80,  0, 4
        .byte 60,  0, 8
        .byte 0,   0, 0
tune_levelup:
        .byte 80,  0, 3
        .byte 96,  0, 3
        .byte 120, 0, 2
        .byte 160, 0, 2
        .byte 0,   0, 0
tune_gameover:
        .byte 120, 0, 6
        .byte 160, 0, 6
        .byte 200, 0, 8
        .byte 44,  1, 12
        .byte 0,   0, 0

.include "tiles_oric.inc"
