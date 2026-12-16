; ===========================================================================
; STARFALL - Atari 800XL platform layer (ANTIC mode F 320x192, POKEY sound)
; ===========================================================================
; Memory: program at $2000, BSS at $6000, display list at $3C00 (1K aligned),
; bitmap screen at $4010-$5E0F (24 rows x 8 scanlines x 40 bytes).
; Runs with IRQs and NMIs disabled and drives ANTIC, GTIA, POKEY directly.
; Keyboard: POKEY hardware scanner, polled through SKSTAT bit 2 and KBCODE.
; Key codes: A=$3F, D=$3A, SPACE=$21.
; ---------------------------------------------------------------------------
SKSTAT = $D20F
KBCODE = $D209

.segment "BSS"

atari_snd_state: .res 1
atari_snd_timer: .res 1
atari_snd_pos:   .res 1

.segment "CODE"

; ---------------------------------------------------------------------------
; Init: screen, colours, display list, POKEY keyboard scan, sound silence.
; ---------------------------------------------------------------------------
plat_init:
        sei
        cld
        lda #0
        sta $D40E               ; NMIEN: disable ANTIC NMIs
        sta $D400               ; DMACTL: display DMA off while setting up
        sta $D01D               ; GRACTL: no players/missiles
        sta $D208               ; AUDCTL: 64 kHz clocks, no joins
        sta $D20E               ; IRQEN: POKEY interrupts off
        jsr plat_clear_screen
        jsr atari_sound_init
        ; colours for mode F: black background, white foreground luminance
        lda #$00
        sta $D016               ; COLPF0
        sta $D018               ; COLPF2 (background in mode F)
        sta $D019               ; COLPF3
        sta $D01A               ; COLBK
        lda #$0E
        sta $D017               ; COLPF1 (foreground luminance)
        ; display list address
        lda #<dlist
        sta $D402               ; DLISTL
        lda #>dlist
        sta $D403               ; DLISTH
        lda #$22                ; normal playfield width + playfield DMA
        sta $D400               ; DMACTL
        rts

; Wait for scanline 240 (VCOUNT counts lines/2, so 120 = line 240).
; 240 is reachable on both NTSC (max VCOUNT 130) and PAL (max 155), and is
; below the active display list, so updates happen outside the visible area.
plat_wait_frame:
@wait:
        lda $D40B               ; VCOUNT
        cmp #120
        bne @wait
        rts

; Clear the screen area (32 pages from $4000 covers $4010-$5E0F).
plat_clear_screen:
        lda #$00
        sta cellp
        lda #$40
        sta cellp+1
        ldx #32                 ; 32 pages = 8192 bytes
        ldy #0
        lda #0
@pages:
        sta (cellp),y
        iny
        bne @pages
        inc cellp+1
        dex
        bne @pages
        rts

; ---------------------------------------------------------------------------
; Keyboard: POKEY scans the matrix in hardware. SKSTAT bit 2 is 0 while the
; latched key is held; KBCODE holds the 6-bit key code of that key.
; ---------------------------------------------------------------------------
plat_read_input:
        lda #0
        sta input_now
        lda SKSTAT
        and #$04                ; 1 = no key held
        bne @done
        lda KBCODE
        and #$3F
        cmp #$3F                ; A
        bne @chk_d
        lda input_now
        ora #IN_LEFT
        sta input_now
@chk_d:
        lda KBCODE
        and #$3F
        cmp #$3A                ; D
        bne @chk_space
        lda input_now
        ora #IN_RIGHT
        sta input_now
@chk_space:
        lda KBCODE
        and #$3F
        cmp #$21                ; SPACE
        bne @done
        lda input_now
        ora #IN_FIRE
        sta input_now
@done:
        rts

; ---------------------------------------------------------------------------
; Drawing: A=tile, tmp1=row, tmp2=col.  ANTIC mode F is 1 bit per pixel,
; 40 bytes per scanline, bit 7 = leftmost.  Screen base is $4010.
; ---------------------------------------------------------------------------
plat_draw_cell:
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
        sta tmp3                ; tile index 0..79
        lda #0
        sta tmp4
        asl tmp3                ; 16-bit index * 8
        rol tmp4
        asl tmp3
        rol tmp4
        asl tmp3
        rol tmp4
        lda #<tile_bitmaps
        clc
        adc tmp3
        sta srcp
        lda #>tile_bitmaps
        adc tmp4
        sta srcp+1
        ldy tmp1
        lda atari_row_lo,y
        clc
        adc tmp2
        adc #$10                ; screen base $4010 (offset 16 mod 40)
        sta cellp
        lda atari_row_hi,y
        adc #$40
        sta cellp+1
        ldy #0
        ldx #8
@line:
        lda (srcp),y
        sta (cellp),y
        inc srcp
        bne @no_src_hi
        inc srcp+1
@no_src_hi:
        lda cellp
        clc
        adc #40
        sta cellp
        bcc @no_dst_hi
        inc cellp+1
@no_dst_hi:
        dex
        bne @line
        rts

; ---------------------------------------------------------------------------
; POKEY sound, channel 1.  AUDC1 bits 7-5 select noise, bits 3-0 volume.
; Pure tone = $A0 | volume; 17-bit noise = $80 | volume.
; ---------------------------------------------------------------------------
atari_sound_init:
        lda #0
        sta atari_snd_state
        sta atari_snd_timer
        sta $D200               ; AUDF1
        sta $D201               ; AUDC1 silent
        sta $D202
        sta $D203
        sta $D204
        sta $D205
        sta $D206
        sta $D207
        lda #$03                ; SKCTL: keyboard scan + debounce on
        sta $D20F
        rts

atari_tone:
        ; A = divider, X = AUDC value
        sta $D200
        stx $D201
        rts

atari_silence:
        lda #0
        sta atari_snd_state
        sta atari_snd_timer
        sta $D201
        rts

plat_sfx_shoot:
        lda #1
        sta atari_snd_state
        lda #6
        sta atari_snd_timer
        lda #110
        sta $D200
        lda #$AF                ; pure tone, volume 15
        sta $D201
        rts

plat_sfx_explode:
        lda #2
        sta atari_snd_state
        lda #8
        sta atari_snd_timer
        lda #40
        sta $D200
        lda #$8F                ; 17-bit noise, volume 15
        sta $D201
        rts

plat_sfx_hit:
        lda #3
        sta atari_snd_state
        lda #14
        sta atari_snd_timer
        lda #180
        sta $D200
        lda #$8F
        sta $D201
        rts

plat_sfx_levelup:
        lda #<tune_levelup
        sta srcp
        lda #>tune_levelup
        sta srcp+1
        jmp atari_start_tune

plat_sfx_start:
        lda #<tune_start
        sta srcp
        lda #>tune_start
        sta srcp+1
        jmp atari_start_tune

plat_sfx_gameover:
        lda #<tune_gameover
        sta srcp
        lda #>tune_gameover
        sta srcp+1
        jmp atari_start_tune

; Tune format: divider byte, duration byte; a zero duration ends the tune.
atari_start_tune:
        lda #4
        sta atari_snd_state
        lda #0
        sta atari_snd_pos
        ldy #0
        lda (srcp),y
        sta $D200
        iny
        lda (srcp),y
        sta atari_snd_timer
        bne @play_note
        jmp atari_silence
@play_note:
        lda #$AC                ; pure tone, volume 12
        sta $D201
        rts

plat_sound_tick:
        lda atari_snd_state
        bne @active
        rts
@active:
        dec atari_snd_timer
        beq @ending
        lda atari_snd_state
        cmp #1
        beq @shoot
        cmp #2
        beq @explode
        cmp #3
        beq @hit
        rts                     ; tune: hold note
@shoot:
        lda $D200
        cmp #18
        bcc @shoot_done
        sec
        sbc #14
        sta $D200
        lda atari_snd_timer
        asl a
        ora #$A0
        sta $D201
        rts
@shoot_done:
        jmp atari_silence
@explode:
        inc $D200
        lda $D200
        and #$3F
        sta $D200
        lda atari_snd_timer
        asl a
        ora #$80
        sta $D201
        rts
@hit:
        lda $D200
        sec
        sbc #8
        bcs @hit_ok
        lda #0
@hit_ok:
        sta $D200
        lda atari_snd_timer
        ora #$A0
        sta $D201
        rts
@ending:
        lda atari_snd_state
        cmp #4
        beq @next_note
        jmp atari_silence
@next_note:
        lda atari_snd_pos
        clc
        adc #2
        sta atari_snd_pos
        tay
        lda (srcp),y
        sta $D200
        iny
        lda (srcp),y
        sta atari_snd_timer
        bne @play_next
        jmp atari_silence
@play_next:
        lda #$AC
        sta $D201
        rts

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
.segment "RODATA"

atari_row_lo:
.repeat SCREEN_H, I
    .byte <(I * 320)
.endrepeat
atari_row_hi:
.repeat SCREEN_H, I
    .byte >(I * 320)
.endrepeat

; divider, duration pairs (frames), terminated by 0 duration.
tune_start:
        .byte 110, 4
        .byte 90,  4
        .byte 75,  4
        .byte 60,  8
        .byte 0,   0
tune_levelup:
        .byte 140, 3
        .byte 110, 3
        .byte 90,  2
        .byte 75,  4
        .byte 0,   0
tune_gameover:
        .byte 90,  6
        .byte 110, 6
        .byte 140, 8
        .byte 190, 12
        .byte 0,   0

.include "tiles_atari.inc"

; ---------------------------------------------------------------------------
; Display list: 24 blank scanlines + 192 mode-F scanlines + jump to start.
; Placed at $3C00 (1K aligned) by the linker.  ANTIC's playfield address
; counter wraps every 4K, so the screen starts at $4010 (offset 16 mod 40):
; scanline 102 begins exactly at $5000, where a second LMS reloads the base.
; ---------------------------------------------------------------------------
.segment "DLIST"
dlist:
        .byte $70, $70, $70     ; three 8-line blank regions = 24 lines
        .byte $4F               ; mode F (320x192 1bpp) with load memory scan
        .word $4010             ; screen base, 16 bytes into a 4K page
.repeat 101
        .byte $0F               ; scanlines 1..101 (through $4FFF)
.endrepeat
        .byte $4F               ; scanline 102 starts at $5000: reload after wrap
        .word $5000
.repeat 89
        .byte $0F               ; scanlines 103..191 ($5000-$5E0F)
.endrepeat
        .byte $41               ; JVB: jump and wait for vertical blank
        .word dlist
