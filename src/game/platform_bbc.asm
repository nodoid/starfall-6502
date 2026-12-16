; ===========================================================================
; STARFALL - BBC Micro Model B platform layer (MODE 4 320x256, SN76489 via MOS)
; ===========================================================================
; Memory: program loads and executes at $1900, BSS at $4800, MODE 4 screen
; at $5800-$7FFF.  The game uses OSBYTE/OSWORD calls and leaves interrupts
; enabled so that the MOS can scan the keyboard and drive the sound chip.
; ---------------------------------------------------------------------------
OSWRCH = $FFEE
OSBYTE = $FFF4
OSWORD = $FFF1

.segment "BSS"

bbc_snd_block:  .res 8

.segment "CODE"

; ---------------------------------------------------------------------------
; Init: select MODE 4, hide the text cursor, clear the bitmap.
; ---------------------------------------------------------------------------
plat_init:
        lda #22                 ; VDU 22,4 = MODE 4
        jsr OSWRCH
        lda #4
        jsr OSWRCH
        lda #23                 ; VDU 23,1,0,0,0,0,0,0,0,0 = cursor off
        jsr OSWRCH
        lda #1
        jsr OSWRCH
        ldx #8
        lda #0
@cursor:
        jsr OSWRCH
        dex
        bne @cursor
        jsr plat_clear_screen
        rts

; Wait for the next 50 Hz vertical sync (OSBYTE 19).
plat_wait_frame:
        lda #19
        jmp OSBYTE

; Clear all 10,240 bytes of MODE 4 screen memory ($5800-$7FFF).
plat_clear_screen:
        lda #$00
        sta cellp
        lda #$58
        sta cellp+1
        ldx #40                 ; 40 pages = 10,240 bytes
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
; Keyboard: OSBYTE 121 scans one key.
; Entry: A = internal key number. Exit: Z=1 if released, Z=0 if pressed.
; Key numbers: A=65, D=50, SPACE=98, LEFT CURSOR=25, RIGHT CURSOR=121.
; ---------------------------------------------------------------------------
bbc_key:
        eor #$80                ; X = key number EOR &80 selects one key
        tax
        ldy #0
        lda #121
        jsr OSBYTE
        txa                     ; on exit X bit 7 set if the key is pressed
        and #$80
        rts

plat_read_input:
        lda #0
        sta input_now
        lda #65                 ; A
        jsr bbc_key
        beq @no_a
        lda input_now
        ora #IN_LEFT
        sta input_now
@no_a:
        lda #50                 ; D
        jsr bbc_key
        beq @no_d
        lda input_now
        ora #IN_RIGHT
        sta input_now
@no_d:
        lda #98                 ; SPACE
        jsr bbc_key
        beq @no_space
        lda input_now
        ora #IN_FIRE
        sta input_now
@no_space:
        lda #25                 ; LEFT CURSOR
        jsr bbc_key
        beq @no_left
        lda input_now
        ora #IN_LEFT
        sta input_now
@no_left:
        lda #121                ; RIGHT CURSOR
        jsr bbc_key
        beq @no_right
        lda input_now
        ora #IN_RIGHT
        sta input_now
@no_right:
        rts

; ---------------------------------------------------------------------------
; Drawing: A=tile, tmp1=row, tmp2=col.  One 8x8 1bpp tile into MODE 4.
; Bit 7 of each bitmap byte is the leftmost pixel.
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
        ; Compute index * 8 as a 16-bit value so custom tiles (64..79)
        ; and wide columns do not overflow.
        sta tmp3
        lda #0
        sta tmp4
        asl tmp3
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
        ; MODE 4 stores each 8x8 cell as 8 consecutive bytes:
        ; address = $5800 + row*320 + col*8 + scanline.
        ldy tmp1
        lda bbc_row_lo,y
        sta cellp
        lda bbc_row_hi,y
        sta cellp+1
        lda tmp2
        sta tmp3
        lda #0
        sta tmp4
        asl tmp3
        rol tmp4
        asl tmp3
        rol tmp4
        asl tmp3
        rol tmp4
        lda cellp
        clc
        adc tmp3
        sta cellp
        lda cellp+1
        adc tmp4
        clc
        adc #$58                ; screen base $5800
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
        inc cellp
        bne @no_dst_hi
        inc cellp+1
@no_dst_hi:
        dex
        bne @line
        rts

; ---------------------------------------------------------------------------
; Sound: MOS OSWORD 7 with a 16-bit little-endian SOUND parameter block.
; A = channel (17 = flush channel 1 tone, 16 = flush noise, 2 = queue tone 2),
; X = pitch 0..255, Y = duration in 20 ms units.
; ---------------------------------------------------------------------------
bbc_play_note:
        sta bbc_snd_block+0
        lda #0
        sta bbc_snd_block+1
        lda #$F1                ; amplitude -15 = loudest
        sta bbc_snd_block+2
        lda #$FF
        sta bbc_snd_block+3
        stx bbc_snd_block+4
        lda #0
        sta bbc_snd_block+5
        tya
        sta bbc_snd_block+6
        lda #0
        sta bbc_snd_block+7
        lda #7
        ldx #<bbc_snd_block
        ldy #>bbc_snd_block
        jmp OSWORD

plat_sfx_shoot:
        lda #17                 ; flush, channel 1 (tone)
        ldx #180
        ldy #2
        jmp bbc_play_note

plat_sfx_explode:
        lda #16                 ; flush, channel 0 (noise)
        ldx #100
        ldy #6
        jmp bbc_play_note

plat_sfx_hit:
        lda #17
        ldx #60
        ldy #12
        jmp bbc_play_note

; Queue a tune from a table of pitch, duration pairs terminated by 0.
bbc_queue_tune:
        ; srcp points at the table; uses tmp5 as index
        lda #0
        sta tmp5
@next:
        ldy tmp5
        lda (srcp),y
        beq @done
        sta tmp3                ; pitch
        iny
        lda (srcp),y
        sta tmp4                ; duration
        iny
        sty tmp5
        lda #2                  ; channel 2 (tone, queue)
        ldx tmp3
        ldy tmp4
        jsr bbc_play_note
        jmp @next
@done:
        rts

plat_sfx_levelup:
        lda #<tune_levelup
        sta srcp
        lda #>tune_levelup
        sta srcp+1
        jmp bbc_queue_tune

plat_sfx_start:
        lda #<tune_start
        sta srcp
        lda #>tune_start
        sta srcp+1
        jmp bbc_queue_tune

plat_sfx_gameover:
        lda #<tune_gameover
        sta srcp
        lda #>tune_gameover
        sta srcp+1
        jmp bbc_queue_tune

; MOS queues notes asynchronously; nothing to tick.
plat_sound_tick:
        rts

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
.segment "RODATA"

bbc_row_lo:
.repeat SCREEN_H, I
    .byte <(I * 320)
.endrepeat
bbc_row_hi:
.repeat SCREEN_H, I
    .byte >(I * 320)
.endrepeat

; pitch, duration pairs (duration in 20 ms units), terminated by 0.
tune_start:
        .byte 180, 4
        .byte 200, 4
        .byte 220, 4
        .byte 240, 8
        .byte 0
tune_levelup:
        .byte 150, 3
        .byte 180, 3
        .byte 210, 3
        .byte 240, 4
        .byte 0
tune_gameover:
        .byte 180, 6
        .byte 150, 6
        .byte 120, 8
        .byte 90, 12
        .byte 0

.include "tiles_bbc.inc"
