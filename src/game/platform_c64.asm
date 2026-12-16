; ===========================================================================
; STARFALL - Commodore 64 platform layer (40x25 text, custom charset, SID)
; ===========================================================================
; Memory: BASIC stub at $0801 (SYS 4096), code at $1000, custom 2K charset
; at $3800, screen RAM at $0400, colour RAM at $D800, BSS at $4000.
; Logical 39 columns are mapped to screen columns 0..38; column 39 stays blank.
; ---------------------------------------------------------------------------
.segment "BSS"

sid_state:      .res 1
sid_timer:      .res 1
sid_pos:        .res 1
sid_lo:         .res 1
sid_hi:         .res 1
sid_step_lo:    .res 1
sid_step_hi:    .res 1

.segment "CODE"

; ---------------------------------------------------------------------------
; Init: interrupts off, VIC text mode, black background, custom charset.
; ---------------------------------------------------------------------------
plat_init:
        sei
        lda #$7F
        sta $DC0D               ; disable CIA1 timer/keyboard IRQs
        sta $DD0D               ; disable CIA2 IRQs
        lda $DC0D
        lda $DD0D
        lda #$00
        sta $D020               ; border black
        sta $D021               ; background black
        lda #$1E                ; screen $0400, charset $3800
        sta $D018
        lda #$1B                ; 25 rows, text mode, screen on
        sta $D011
        lda #$FF                ; CIA1 port A = keyboard columns (outputs)
        sta $DC02
        lda #$00                ; CIA1 port B = keyboard rows (inputs)
        sta $DC03
        jsr sid_init
        jsr plat_clear_screen
        rts

; Wait for raster line 250 (one PAL frame, 50 Hz).
plat_wait_frame:
@wait:
        lda $D012
        cmp #250
        bne @wait
        rts

; Fill the 24 used screen rows with spaces and white colour RAM.
plat_clear_screen:
        ldx #0
        lda #32
@loop:
        sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $0700,x
        lda #1
        sta $D800,x
        sta $D900,x
        sta $DA00,x
        sta $DB00,x
        lda #32
        inx
        bne @loop
        rts

; ---------------------------------------------------------------------------
; Keyboard matrix via CIA1 ($DC00 columns, $DC01 rows; 0 = pressed).
; A = column PA1 ($FD), row PB2 (bit 2, $04) -> A
; D = column PA2 ($FB), row PB2 (bit 2, $04) -> D
; SPACE = column PA7 ($7F), row PB4 (bit 4, $10) -> SPACE
; ---------------------------------------------------------------------------
plat_read_input:
        lda #0
        sta input_now
        ; A key
        lda #$FD
        sta $DC00
        lda $DC01
        and #$04
        bne @no_a
        lda input_now
        ora #IN_LEFT
        sta input_now
@no_a:
        ; D key
        lda #$FB
        sta $DC00
        lda $DC01
        and #$04
        bne @no_d
        lda input_now
        ora #IN_RIGHT
        sta input_now
@no_d:
        ; SPACE key
        lda #$7F
        sta $DC00
        lda $DC01
        and #$10
        bne @no_space
        lda input_now
        ora #IN_FIRE
        sta input_now
@no_space:
        rts

; ---------------------------------------------------------------------------
; Drawing: A=tile, tmp1=row, tmp2=col.  Writes one screen code and colour.
; Screen codes: 32..63 = ASCII 32..63, 0..31 = ASCII 64..95, 64..79 = custom.
; ---------------------------------------------------------------------------
plat_draw_cell:
        cmp #128
        bcs @custom
        tax
        cmp #64
        bcc @ascii_low
        txa
        sec
        sbc #64
        tax
@ascii_low:
        stx tmp6                ; screen code
        ldy tmp1
        lda c64_row_ink,y
        sta tmp5                ; colour
        jmp @place
@custom:
        sec
        sbc #128
        tax
        lda tile_colors_c64,x
        sta tmp5
        txa
        clc
        adc #64
        sta tmp6
@place:
        ldy tmp1
        lda c64_row_lo,y
        clc
        adc tmp2
        sta cellp
        lda c64_row_hi,y
        adc #$04                ; screen RAM $0400
        sta cellp+1
        ldy #0
        lda tmp6
        sta (cellp),y
        ; colour RAM = screen address + $D400 (same low byte, high byte + $D4).
        ; Keep ptr untouched: the core's draw_text uses ptr for its string.
        lda cellp+1
        clc
        adc #$D4
        sta cellp+1
        lda tmp5
        sta (cellp),y
        rts

; ---------------------------------------------------------------------------
; SID sound: voice 1, simple envelope and note queue.
; ---------------------------------------------------------------------------
sid_init:
        lda #0
        sta sid_state
        sta sid_timer
        lda #$0F
        sta $D418               ; master volume 15, filter off
        lda #$00
        sta $D400
        sta $D401
        sta $D404               ; gate off
        lda #$00                ; attack 0, decay 0
        sta $D405
        lda #$F6                ; sustain 15, release 6
        sta $D406
        rts

sid_note:
        ; A = wave (with gate bit set), tmp3/tmp4 = frequency low/high
        sta $D404
        lda tmp3
        sta $D400
        lda tmp4
        sta $D401
        rts

sid_silence:
        lda #0
        sta sid_state
        sta sid_timer
        sta $D404
        rts

plat_sfx_shoot:
        lda #1
        sta sid_state
        lda #6
        sta sid_timer
        lda #$00
        sta sid_lo
        lda #$28
        sta sid_hi
        lda #$00
        sta sid_step_lo
        lda #$03                ; slide down $0300 per frame
        sta sid_step_hi
        lda #$21                ; sawtooth + gate
        jsr sid_play_fx
        rts

plat_sfx_explode:
        lda #2
        sta sid_state
        lda #8
        sta sid_timer
        lda #$00
        sta sid_lo
        lda #$12
        sta sid_hi
        lda #$80
        sta sid_step_lo
        lda #$00
        sta sid_step_hi
        lda #$81                ; noise + gate
        jsr sid_play_fx
        rts

plat_sfx_hit:
        lda #3
        sta sid_state
        lda #14
        sta sid_timer
        lda #$40
        sta sid_lo
        lda #$08
        sta sid_hi
        lda #$40
        sta sid_step_lo
        lda #$00
        sta sid_step_hi
        lda #$21
        jsr sid_play_fx
        rts

sid_play_fx:
        sta $D404
        lda sid_lo
        sta $D400
        lda sid_hi
        sta $D401
        rts

plat_sfx_levelup:
        lda #<tune_levelup
        sta srcp
        lda #>tune_levelup
        sta srcp+1
        jmp sid_start_tune

plat_sfx_start:
        lda #<tune_start
        sta srcp
        lda #>tune_start
        sta srcp+1
        jmp sid_start_tune

plat_sfx_gameover:
        lda #<tune_gameover
        sta srcp
        lda #>tune_gameover
        sta srcp+1
        jmp sid_start_tune

sid_start_tune:
        lda #4
        sta sid_state
        lda #0
        sta sid_pos
        ldy #0
        lda (srcp),y
        sta tmp3
        iny
        lda (srcp),y
        sta tmp4
        iny
        lda (srcp),y
        sta sid_timer
        bne @note_ok
        jmp sid_silence
@note_ok:
        lda #$11                ; triangle + gate
        jmp sid_note

plat_sound_tick:
        lda sid_state
        bne @active
        rts
@active:
        dec sid_timer
        beq @ending
        lda sid_state
        cmp #4
        beq @hold               ; tunes hold their note
        ; slide frequency down by step
        lda sid_lo
        sec
        sbc sid_step_lo
        sta sid_lo
        lda sid_hi
        sbc sid_step_hi
        sta sid_hi
        lda sid_lo
        sta $D400
        lda sid_hi
        sta $D401
        rts
@hold:
        rts
@ending:
        lda sid_state
        cmp #4
        beq @next_note
        jmp sid_silence
@next_note:
        lda sid_pos
        clc
        adc #3
        sta sid_pos
        tay
        lda (srcp),y
        sta tmp3
        iny
        lda (srcp),y
        sta tmp4
        iny
        lda (srcp),y
        sta sid_timer
        bne @note_ok2
        jmp sid_silence
@note_ok2:
        lda #$11
        jmp sid_note

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
.segment "RODATA"

c64_row_lo:
.repeat SCREEN_H, I
    .byte <(I * 40)
.endrepeat
c64_row_hi:
.repeat SCREEN_H, I
    .byte >(I * 40)
.endrepeat
c64_row_ink:
    .byte 1, 3, 7, 7, 7, 7, 7, 3, 1, 1, 7, 7, 1, 1, 7, 1, 3, 3, 1, 1, 3, 3, 7, 1

; Tunes: frequency low, frequency high, duration in frames, $00 = end.
tune_start:
        .byte $44, $1D, 4
        .byte $CD, $22, 4
        .byte $D7, $2B, 4
        .byte $88, $3A, 8
        .byte 0, 0, 0
tune_levelup:
        .byte $6D, $11, 3
        .byte $F3, $15, 3
        .byte $15, $1A, 2
        .byte $CD, $22, 4
        .byte 0, 0, 0
tune_gameover:
        .byte $44, $1D, 6
        .byte $15, $1A, 6
        .byte $F3, $15, 8
        .byte $6D, $11, 12
        .byte 0, 0, 0

.include "tiles_c64.inc"

.segment "CHARSET"
charset_c64:
.incbin "charset_c64.bin"
