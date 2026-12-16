; ===========================================================================
; STARFALL - shared game core
; Assembles unchanged for Oric Atmos, BBC Micro Model B, Commodore 64 and Atari 800XL.
; ===========================================================================

.segment "START"
start:
        ldx #$FF
        txs
        jsr plat_init           ; video, sound, platform state
        jsr game_boot           ; variables, title screen
main_loop:
        jsr plat_wait_frame     ; one tick, 50 Hz on PAL machines
        jsr plat_read_input     ; fills input_now
        jsr game_update         ; state machine and game rules
        jsr plat_sound_tick     ; envelopes and short tunes
        jmp main_loop

; ---------------------------------------------------------------------------
; Macros
; ---------------------------------------------------------------------------
.macro DRAW_STR row, col, label
        lda #row
        sta text_row
        lda #col
        sta text_col
        lda #<label
        sta ptr
        lda #>label
        sta ptr+1
        jsr draw_text
.endmacro

.macro DRAW_NUM row, col
        lda #row
        sta text_row
        lda #col
        sta text_col
        lda #<digit_buf
        sta ptr
        lda #>digit_buf
        sta ptr+1
        jsr draw_text
.endmacro

.segment "CODE"

; ---------------------------------------------------------------------------
; Boot: clear all game variables, then show the title screen.
; ---------------------------------------------------------------------------
game_boot:
        lda #0
        sta frame_lo
        sta frame_hi
        sta input_now
        sta input_prev
        sta input_new
        sta msg_timer
        sta prev_count
        sta dyn_count
        sta kills
        sta boom_count
        lda #$5A                ; fixed non-zero LFSR seed
        sta rng_state
        lda #0
        sta score
        sta score+1
        sta hi_score
        sta hi_score+1
        jsr plat_load_hiscore   ; optional platform hook (default: keep zero)
        lda #ST_TITLE
        sta game_state
        lda #3
        sta lives
        lda #1
        sta level
        lda #19
        sta player_x
        lda #0
        sta player_dir
        jsr build_title
        rts

; Default high-score loader: no persistent storage in the base game.
plat_load_hiscore:
        rts

; ---------------------------------------------------------------------------
; Per-frame state machine
; ---------------------------------------------------------------------------
game_update:
        inc frame_lo
        bne @no_hi_frame
        inc frame_hi
@no_hi_frame:
        ; input_new = input_now AND NOT input_prev  (fire edge)
        lda input_prev
        eor #$FF
        and input_now
        sta input_new
        lda input_now
        sta input_prev

        lda game_state
        beq update_title
        cmp #ST_PLAY
        bne @not_play
        jmp update_play
@not_play:
        cmp #ST_DYING
        bne @not_dying
        jmp update_dying
@not_dying:
        jmp update_gameover

; ---------------------------------------------------------------------------
; Title screen: twinkling stars, SPACE starts a game.
; ---------------------------------------------------------------------------
update_title:
.ifdef DEBUG_INPUT
        jsr debug_input
.endif
        lda frame_lo
        and #$07
        bne @no_twinkle
        jsr twinkle_stars
@no_twinkle:
        lda input_new
        and #IN_FIRE
        beq @done
        jmp start_new_game
@done:
        rts

.ifdef DEBUG_INPUT
debug_input:
        lda #'0'
        sta digit_buf
        lda input_now
        and #$01
        beq @b0
        lda #'1'
        sta digit_buf
@b0:
        lda #'0'
        sta digit_buf+1
        lda input_now
        and #$02
        beq @b1
        lda #'1'
        sta digit_buf+1
@b1:
        lda #'0'
        sta digit_buf+2
        lda input_now
        and #$04
        beq @b2
        lda #'1'
        sta digit_buf+2
@b2:
        lda #0
        sta digit_buf+3
        DRAW_NUM 0, 10
        rts
.endif

start_new_game:
        lda #0
        sta score
        sta score+1
        sta kills
        sta bullet_on
        sta fire_cd
        sta player_dir
        sta msg_timer
        sta prev_count
        sta dyn_count
        lda #3
        sta lives
        lda #1
        sta level
        lda #10
        sta kills_need
        lda #19
        sta player_x
        lda #ST_PLAY
        sta game_state
        jsr setup_level_params
        jsr clear_rocks
        jsr clear_booms
        lda #24
        sta spawn_timer
        jsr build_play_bg
        jsr update_hud
        jsr plat_sfx_start
        rts

; Difficulty settings for the current level.
setup_level_params:
        ; rock_period = max(3, 9 - level)
        lda #9
        sec
        sbc level
        bcs @per_ok
        lda #0
@per_ok:
        cmp #3
        bcs @per_store
        lda #3
@per_store:
        sta rock_period
        ; spawn_gap = max(14, 45 - 4*level)
        lda level
        asl a
        asl a
        sta tmp1
        lda #45
        sec
        sbc tmp1
        bcs @gap_ok
        lda #0
@gap_ok:
        cmp #14
        bcs @gap_store
        lda #14
@gap_store:
        sta spawn_gap
        rts

; ---------------------------------------------------------------------------
; Play state
; ---------------------------------------------------------------------------
update_play:
        ; countdown for messages on the help line
        lda msg_timer
        beq @no_msg
        dec msg_timer
        bne @no_msg
        jsr draw_help_line
@no_msg:
        lda fire_cd
        beq @no_cd
        dec fire_cd
@no_cd:
        ; Remove the previous frame's dynamic cells before moving anything.
        jsr erase_prev_cells

        ; ---- player movement ----
        lda input_now
        and #IN_LEFT
        beq @try_right
        lda player_x
        beq @no_move
        dec player_x
        lda #1
        sta player_dir
        jmp @moved
@try_right:
        lda input_now
        and #IN_RIGHT
        beq @no_move
        lda player_x
        cmp #SCREEN_W-1
        bcs @no_move
        inc player_x
        lda #2
        sta player_dir
        jmp @moved
@no_move:
        lda #0
        sta player_dir
@moved:

        ; ---- firing ----
        lda fire_cd
        bne @no_fire
        lda input_now
        and #IN_FIRE
        beq @no_fire
        lda bullet_on
        bne @no_fire
        lda #1
        sta bullet_on
        lda player_x
        sta bullet_x
        lda #PLAYER_ROW-1
        sta bullet_y
        lda #9
        sta fire_cd
        jsr plat_sfx_shoot
@no_fire:

        ; ---- bullet moves up one row per frame ----
        lda bullet_on
        beq @no_bullet
        dec bullet_y
        lda bullet_y
        cmp #TOP_ROW           ; remove at row 1, below the HUD rows 0..1
        bcs @no_bullet
        lda #0
        sta bullet_on
@no_bullet:

        jsr update_booms
        jsr maybe_spawn_rock
        jsr move_rocks
        jsr check_collisions

        lda game_state
        cmp #ST_PLAY
        bne @leaving_play
        jsr draw_entities
@leaving_play:
        jsr update_hud
        rts

; ---------------------------------------------------------------------------
; Rocks
; ---------------------------------------------------------------------------
clear_rocks:
        ldy #0
        lda #0
@loop:
        sta rocks+R_Y,y
        iny
        iny
        iny
        iny
        cpy #MAX_ROCKS*ROCK_SIZE
        bne @loop
        rts

clear_booms:
        ldy #0
        lda #0
@loop:
        sta booms+2,y
        iny
        iny
        iny
        cpy #MAX_BOOMS*3
        bne @loop
        rts

; Count active rocks, result in A (clobbers loop_i).
count_rocks:
        lda #0
        sta loop_j
        lda #0
        sta loop_i
@loop:
        ldx loop_i
        lda rocks+R_Y,x
        beq @inactive
        inc loop_j
@inactive:
        lda loop_i
        clc
        adc #ROCK_SIZE
        sta loop_i
        cmp #MAX_ROCKS*ROCK_SIZE
        bne @loop
        lda loop_j
        rts

; Spawn one rock when the timer expires and the level limit allows it.
maybe_spawn_rock:
        lda spawn_timer
        beq @try_spawn
        dec spawn_timer
        rts
@try_spawn:
        jsr count_rocks
        sta tmp1                ; active count
        lda level
        clc
        adc #2
        cmp #MAX_ROCKS+1
        bcc @limit_ok
        lda #MAX_ROCKS
@limit_ok:
        cmp tmp1
        bcc @full
        beq @full
        ; find an inactive slot
        lda #0
        sta loop_i
@find:
        ldx loop_i
        lda rocks+R_Y,x
        beq @found
        lda loop_i
        clc
        adc #ROCK_SIZE
        sta loop_i
        cmp #MAX_ROCKS*ROCK_SIZE
        bne @find
        jmp @full
@found:
        ; choose x = rand mod 39
@pick_x:
        jsr rand8
        cmp #234                ; 6 * 39
        bcs @pick_x
@mod39:
        cmp #SCREEN_W
        bcc @x_ready
        sec
        sbc #SCREEN_W
        jmp @mod39
@x_ready:
        sta tmp2                ; x
        jsr rand8
        and #$03
        sta tmp3                ; rock animation
        jsr rand8
        and #$07
        clc
        adc #1
        sta tmp4                ; initial fall timer
        ldx loop_i
        lda tmp2
        sta rocks+R_X,x
        lda #TOP_ROW
        sta rocks+R_Y,x
        lda tmp4
        sta rocks+R_TIMER,x
        lda tmp3
        sta rocks+R_ANIM,x
        ; spawn_gap + random 0..15
        jsr rand8
        and #$0F
        clc
        adc spawn_gap
        sta spawn_timer
        rts
@full:
        lda #8
        sta spawn_timer
        rts

move_rocks:
        lda #0
        sta loop_i
@loop:
        ldx loop_i
        lda rocks+R_Y,x
        beq @next
        dec rocks+R_TIMER,x
        bne @next
        lda rock_period
        sta rocks+R_TIMER,x
        inc rocks+R_Y,x
        inc rocks+R_ANIM,x
        lda rocks+R_ANIM,x
        and #$03
        sta rocks+R_ANIM,x
@next:
        lda loop_i
        clc
        adc #ROCK_SIZE
        sta loop_i
        cmp #MAX_ROCKS*ROCK_SIZE
        bne @loop
        rts

; ---------------------------------------------------------------------------
; Booms (short explosions)
; ---------------------------------------------------------------------------
update_booms:
        ldx #0
@loop:
        lda booms+2,x
        beq @next
        dec booms+2,x
@next:
        inx
        inx
        inx
        cpx #MAX_BOOMS*3
        bne @loop
        rts

; Create a boom at (tmp5=x, tmp6=y). Reuses slot 0 if all are busy.
spawn_boom:
        ldy #0
@find:
        lda booms+2,y
        beq @use
        iny
        iny
        iny
        cpy #MAX_BOOMS*3
        bne @find
        ldy #0
@use:
        lda tmp5
        sta booms,y
        lda tmp6
        sta booms+1,y
        lda #9
        sta booms+2,y
        rts

; ---------------------------------------------------------------------------
; Collisions: bullet against rock, rock against the defence line.
; ---------------------------------------------------------------------------
check_collisions:
        lda #0
        sta loop_i
@loop:
        ldx loop_i
        lda rocks+R_Y,x
        beq @next
        ; bullet at same cell?
        lda bullet_on
        beq @check_line
        lda rocks+R_X,x
        cmp bullet_x
        bne @check_line
        lda rocks+R_Y,x
        cmp bullet_y
        bne @check_line
        jsr rock_hit
        lda game_state
        cmp #ST_PLAY
        bne @done
        jmp @next
@check_line:
        ldx loop_i
        lda rocks+R_Y,x
        cmp #PLAYER_ROW
        bcc @next
        jsr player_hit
        rts
@next:
        lda loop_i
        clc
        adc #ROCK_SIZE
        sta loop_i
        cmp #MAX_ROCKS*ROCK_SIZE
        bne @loop
@done:
        rts

; Bullet destroys rock at offset loop_i.
rock_hit:
        ldx loop_i
        lda rocks+R_X,x
        sta tmp5
        lda rocks+R_Y,x
        sta tmp6
        lda #0
        sta rocks+R_Y,x
        sta bullet_on
        jsr spawn_boom
        jsr plat_sfx_explode

        ; score += level * 10
        lda level
        asl a
        sta tmp1
        asl a
        asl a
        clc
        adc tmp1
        sta tmp2
        lda #0
        sta tmp3
        lda score
        clc
        adc tmp2
        sta score
        lda score+1
        adc tmp3
        sta score+1

        ; keep the high score current
        lda hi_score
        cmp score
        lda hi_score+1
        sbc score+1
        bcs @hi_ok
        lda score
        sta hi_score
        lda score+1
        sta hi_score+1
@hi_ok:
        inc kills
        lda kills
        cmp kills_need
        bcc @no_level
        jsr level_up
@no_level:
        rts

level_up:
        lda #0
        sta kills
        inc level
        lda level
        cmp #100
        bcc @level_ok
        lda #99
        sta level
@level_ok:
        jsr setup_level_params
        ; bonus ship at each new level, up to five
        lda lives
        cmp #5
        bcs @no_bonus
        inc lives
@no_bonus:
        lda #60
        sta msg_timer
        jsr draw_level_message
        jsr plat_sfx_levelup
        rts

; A meteor reached the player's row: lose a life.
player_hit:
        lda #0
        sta bullet_on
        sta player_dir
        jsr clear_rocks
        jsr clear_booms
        dec lives
        lda #ST_DYING
        sta game_state
        lda #24
        sta state_timer
        ; put the big explosion in slot 0 at the player's cell
        lda player_x
        sta booms+0
        lda #PLAYER_ROW
        sta booms+1
        lda #9
        sta booms+2
        jsr plat_sfx_hit
        rts

; ---------------------------------------------------------------------------
; Dying state: play the explosion, then respawn or end the game.
; ---------------------------------------------------------------------------
update_dying:
        jsr erase_prev_cells
        lda #0
        sta dyn_count
        lda #PLAYER_ROW
        sta draw_row
        lda player_x
        sta draw_col
        lda state_timer
        cmp #17
        bcs @boom1
        cmp #9
        bcs @boom2
        lda #T_BOOM3
        jmp @draw
@boom1:
        lda #T_BOOM1
        jmp @draw
@boom2:
        lda #T_BOOM2
@draw:
        jsr draw_dyn
        jsr commit_dyn
        dec state_timer
        bne @done
        ; timer expired: respawn if any lives remain
        lda lives
        beq @gameover
        lda #0
        sta bullet_on
        sta player_dir
        sta fire_cd
        lda #19
        sta player_x
        lda #26
        sta spawn_timer
        jsr clear_rocks
        jsr clear_booms
        lda #ST_PLAY
        sta game_state
        rts
@gameover:
        lda #ST_GAMEOVER
        sta game_state
        lda #36
        sta state_timer
        jsr build_gameover
        jsr plat_sfx_gameover
@done:
        rts

; ---------------------------------------------------------------------------
; Game over: show scores, wait for SPACE, return to the title.
; ---------------------------------------------------------------------------
update_gameover:
        lda state_timer
        beq @ready
        dec state_timer
        rts
@ready:
        lda input_new
        and #IN_FIRE
        beq @done
        lda #ST_TITLE
        sta game_state
        jsr build_title
@done:
        rts

; ---------------------------------------------------------------------------
; Drawing helpers
; ---------------------------------------------------------------------------
; Put A at logical (tmp1=row, tmp2=col), drawing it only if it changed.
; Platform draw may clobber cellp, srcp, tmp1..tmp8, A, X, Y.
put_tile:
        sta tmp3
        ldy tmp1
        lda row_lo_table,y
        clc
        adc tmp2
        sta cellp
        lda row_hi_table,y
        adc #0
        clc
        adc #>tile_buf
        sta cellp+1
        ldy #0
        lda (cellp),y
        cmp tmp3
        beq @done
        lda tmp3
        sta (cellp),y
        jmp plat_draw_cell
@done:
        rts

; Read tile at (tmp1=row, tmp2=col) from tile_buf into A.
get_tile:
        ldy tmp1
        lda row_lo_table,y
        clc
        adc tmp2
        sta cellp
        lda row_hi_table,y
        adc #0
        clc
        adc #>tile_buf
        sta cellp+1
        ldy #0
        lda (cellp),y
        rts

; Read tile at (tmp1=row, tmp2=col) from bg_buf into A.
get_bg_tile:
        ldy tmp1
        lda row_lo_table,y
        clc
        adc tmp2
        sta cellp
        lda row_hi_table,y
        adc #0
        clc
        adc #>bg_buf
        sta cellp+1
        ldy #0
        lda (cellp),y
        rts

; Draw a dynamic cell: A=tile, draw_row/draw_col hold the cell.
; Records the cell in curr_cells for the next frame's erase pass.
draw_dyn:
        sta draw_dyn_tile
        lda draw_row
        sta tmp1
        lda draw_col
        sta tmp2
        lda draw_dyn_tile
        jsr put_tile
        ldy dyn_count
        tya
        asl a
        tay
        lda draw_row
        sta curr_cells,y
        lda draw_col
        sta curr_cells+1,y
        inc dyn_count
        rts

; Copy curr_cells to prev_cells.
commit_dyn:
        lda #0
        sta prev_count
        lda dyn_count
        beq @done
        asl a
        sta tmp1
        ldy #0
@loop:
        lda curr_cells,y
        sta prev_cells,y
        iny
        cpy tmp1
        bne @loop
        lda dyn_count
        sta prev_count
@done:
        rts

; Restore background cells drawn on the previous frame.
erase_prev_cells:
        lda prev_count
        beq @done
        lda #0
        sta loop_i
@loop:
        ldy loop_i
        lda prev_cells,y
        sta tmp1
        lda prev_cells+1,y
        sta tmp2
        jsr get_bg_tile
        jsr put_tile
        lda loop_i
        clc
        adc #2
        sta loop_i
        lda prev_count
        asl a
        cmp loop_i
        bne @loop
@done:
        lda #0
        sta prev_count
        rts

; Draw the player, bullet, rocks and booms, then commit the dynamic list.
draw_entities:
        lda #0
        sta dyn_count
        ; player ship (banking left/right)
        lda #PLAYER_ROW
        sta draw_row
        lda player_x
        sta draw_col
        ldx player_dir
        lda ship_tiles,x
        jsr draw_dyn
        ; bullet
        lda bullet_on
        beq @no_bullet
        lda bullet_y
        sta draw_row
        lda bullet_x
        sta draw_col
        lda #T_BULLET
        jsr draw_dyn
@no_bullet:
        ; rocks
        lda #0
        sta loop_i
@rock_loop:
        ldx loop_i
        lda rocks+R_Y,x
        beq @rock_next
        sta draw_row
        lda rocks+R_X,x
        sta draw_col
        lda rocks+R_ANIM,x
        and #$03
        clc
        adc #T_ROCK1
        jsr draw_dyn
@rock_next:
        lda loop_i
        clc
        adc #ROCK_SIZE
        sta loop_i
        cmp #MAX_ROCKS*ROCK_SIZE
        bne @rock_loop
        ; booms
        lda #0
        sta loop_i
@boom_loop:
        ldx loop_i
        lda booms+2,x
        beq @boom_next
        sta tmp7                ; timer 1..9
        cmp #7
        bcs @b1
        cmp #4
        bcs @b2
        lda #T_BOOM3
        jmp @bdraw
@b1:    lda #T_BOOM1
        jmp @bdraw
@b2:    lda #T_BOOM2
@bdraw:
        sta tmp8
        lda booms+1,x
        sta draw_row
        lda booms,x
        sta draw_col
        lda tmp8
        jsr draw_dyn
@boom_next:
        lda loop_i
        clc
        adc #3
        sta loop_i
        cmp #MAX_BOOMS*3
        bne @boom_loop
        jsr commit_dyn
        rts

; Draw text: ptr -> NUL-terminated ASCII string, text_col, text_row.
draw_text:
        lda #0
        sta loop_i
@loop:
        ldy loop_i
        lda (ptr),y
        beq @done
        pha
        lda text_row
        sta tmp1
        lda text_col
        clc
        adc loop_i
        sta tmp2
        pla
        jsr put_tile
        inc loop_i
        bne @loop
@done:
        rts

; Fill tile_buf with spaces only (hardware is cleared separately).
fill_spaces:
        ldy #0
        lda #32
@loop:
        sta tile_buf,y
        sta tile_buf+256,y
        sta tile_buf+512,y
        iny
        bne @loop
        ldy #0
@tail:
        cpy #TILE_COUNT-768     ; 168
        bcs @done
        sta tile_buf+768,y
        iny
        bne @tail
@done:
        rts

; Clear both hardware screen and tile_buf.
clear_screen:
        jsr plat_clear_screen
        jsr fill_spaces
        lda #0
        sta prev_count
        sta dyn_count
        rts

copy_tile_to_bg:
        ldy #0
@loop:
        lda tile_buf,y
        sta bg_buf,y
        lda tile_buf+256,y
        sta bg_buf+256,y
        lda tile_buf+512,y
        sta bg_buf+512,y
        iny
        bne @loop
        ldy #0
@tail:
        cpy #TILE_COUNT-768
        bcs @done
        lda tile_buf+768,y
        sta bg_buf+768,y
        iny
        bne @tail
@done:
        rts

; ---------------------------------------------------------------------------
; Random numbers: 8-bit Galois LFSR, period 255.
; ---------------------------------------------------------------------------
rand8:
        lda rng_state
        asl a
        bcc @no_xor
        eor #$1D
@no_xor:
        bne @store
        lda #$5A
@store:
        sta rng_state
        rts

; ---------------------------------------------------------------------------
; Starfield in tile_buf for rows 2..22 (HUD rows stay empty).
; ---------------------------------------------------------------------------
build_starfield:
        lda #TOP_ROW
        sta loop_i
@row:
        lda #0
        sta loop_j
@col:
        jsr rand8
        cmp #27                 ; about 10 percent of cells are stars
        bcs @empty
        and #$03
        tax
        lda star_choice,x
        jmp @draw
@empty:
        lda #32
@draw:
        pha
        lda loop_i
        sta tmp1
        lda loop_j
        sta tmp2
        pla
        jsr put_tile
        inc loop_j
        lda loop_j
        cmp #SCREEN_W
        bne @col
        inc loop_i
        lda loop_i
        cmp #BOTTOM_ROW+1
        bne @row
        rts

; Twinkle: advance the star tile in every star cell.
twinkle_stars:
        lda #TOP_ROW
        sta loop_i
@row:
        lda #0
        sta loop_j
@col:
        lda loop_i
        sta tmp1
        lda loop_j
        sta tmp2
        jsr get_tile
        cmp #T_STAR1
        bcc @next
        cmp #T_STAR3+1
        bcs @next
        cmp #T_STAR3
        bne @up
        lda #T_STAR1
        jmp @put
@up:
        clc
        adc #1
@put:
        pha
        lda loop_i
        sta tmp1
        lda loop_j
        sta tmp2
        pla
        jsr put_tile
@next:
        inc loop_j
        lda loop_j
        cmp #SCREEN_W
        bne @col
        inc loop_i
        lda loop_i
        cmp #BOTTOM_ROW+1
        bne @row
        rts

; ---------------------------------------------------------------------------
; HUD
; ---------------------------------------------------------------------------
draw_hud_static:
        ; labels already blank (HUD rows are empty in the background)
        DRAW_STR 0, 1, str_hud_score
        DRAW_STR 0, 15, str_hud_hi
        DRAW_STR 0, 26, str_hud_lives
        DRAW_STR 1, 1, str_hud_level
        DRAW_STR 1, 11, str_hud_dashes
        rts

update_hud:
        ; score, six digits (one leading zero plus five decimal digits)
        lda score
        sta dec_lo
        lda score+1
        sta dec_hi
        jsr format_dec16
        DRAW_NUM 0, 7
        ; high score
        lda hi_score
        sta dec_lo
        lda hi_score+1
        sta dec_hi
        jsr format_dec16
        DRAW_NUM 0, 18
        ; lives (single digit 0..5)
        lda lives
        clc
        adc #'0'
        sta digit_buf
        lda #0
        sta digit_buf+1
        DRAW_NUM 0, 32
        ; level (two digits)
        lda level
        jsr format_byte2
        DRAW_NUM 1, 7
        rts

; Convert dec_lo/dec_hi to six characters in digit_buf (000000..065535).
; Algorithm: repeated subtraction of 10000, 1000, 100, 10 and 1.
format_dec16:
        lda #'0'
        sta digit_buf
        lda #0
        sta loop_i                ; power index 0..4
@power:
        lda #'0'
        sta loop_j                ; digit accumulator
@try:
        lda loop_i
        asl a
        tay
        lda dec_lo
        cmp pow_table,y
        lda dec_hi
        sbc pow_table+1,y
        bcc @less
        lda dec_lo
        sec
        sbc pow_table,y
        sta dec_lo
        lda dec_hi
        sbc pow_table+1,y
        sta dec_hi
        inc loop_j
        jmp @try
@less:
        ldy loop_i
        lda loop_j
        sta digit_buf+1,y
        inc loop_i
        lda loop_i
        cmp #5
        bne @power
        lda #0
        sta digit_buf+6
        rts

; Convert A (0..99) to two ASCII digits in digit_buf, NUL-terminated.
format_byte2:
        ldx #'0'
@tens:
        cmp #10
        bcc @units
        sec
        sbc #10
        inx
        jmp @tens
@units:
        clc
        adc #'0'               ; convert units value 0..9 to ASCII
        sta digit_buf+1
        stx digit_buf          ; tens digit was already ASCII
        lda #0
        sta digit_buf+2
        rts

draw_help_line:
        jsr clear_help_row
        DRAW_STR 23, 8, str_help
        rts

draw_level_message:
        jsr clear_help_row
        DRAW_STR 23, 6, str_level
        lda level
        jsr format_byte2
        DRAW_NUM 23, 12
        DRAW_STR 23, 14, str_speedup
        rts

clear_help_row:
        lda #0
        sta loop_j
@loop:
        lda #23
        sta tmp1
        lda loop_j
        sta tmp2
        lda #32
        jsr put_tile
        inc loop_j
        lda loop_j
        cmp #SCREEN_W
        bne @loop
        rts

; ---------------------------------------------------------------------------
; Screen builders
; ---------------------------------------------------------------------------
build_title:
        jsr clear_screen
        jsr build_starfield
        ; hero lettering
        DRAW_STR 5, 12, str_title
        DRAW_STR 8, 8, str_subtitle
        DRAW_STR 10, 9, str_move1
        DRAW_STR 11, 14, str_fire
        DRAW_STR 13, 9, str_start
        ; high score line
        DRAW_STR 15, 12, str_hiscore
        lda hi_score
        sta dec_lo
        lda hi_score+1
        sta dec_hi
        jsr format_dec16
        DRAW_NUM 15, 21
        ; platform tag and strapline
.if PLATFORM = PLAT_ORIC
        DRAW_STR 17, 11, str_tag_oric
.elseif PLATFORM = PLAT_C64
        DRAW_STR 17, 13, str_tag_c64
.elseif PLATFORM = PLAT_BBC
        DRAW_STR 17, 10, str_tag_bbc
.else
        DRAW_STR 17, 12, str_tag_atari
.endif
        DRAW_STR 19, 3, str_tagline
        ; decorative objects
        lda #6
        sta draw_row
        lda #5
        sta draw_col
        lda #T_PLANET
        jsr draw_dyn
        lda #4
        sta draw_row
        lda #31
        sta draw_col
        lda #T_ROCK2
        jsr draw_dyn
        lda #20
        sta draw_row
        lda #5
        sta draw_col
        lda #T_ROCK4
        jsr draw_dyn
        lda #22
        sta draw_row
        lda #19
        sta draw_col
        lda #T_SHIP_C
        jsr draw_dyn
        jsr commit_dyn
        lda #0
        sta prev_count
        jsr copy_tile_to_bg
        rts

build_play_bg:
        jsr clear_screen
        jsr build_starfield
        jsr copy_tile_to_bg
        jsr draw_hud_static
        jsr draw_help_line
        lda #0
        sta prev_count
        sta dyn_count
        rts

build_gameover:
        jsr clear_screen
        jsr build_starfield
        DRAW_STR 6, 15, str_gameover
        DRAW_STR 8, 9, str_final
        lda score
        sta dec_lo
        lda score+1
        sta dec_hi
        jsr format_dec16
        DRAW_NUM 8, 21
        DRAW_STR 10, 10, str_high
        lda hi_score
        sta dec_lo
        lda hi_score+1
        sta dec_hi
        jsr format_dec16
        DRAW_NUM 10, 21
        DRAW_STR 13, 9, str_press_title
        DRAW_STR 16, 15, str_starfall
        DRAW_STR 19, 10, str_thanks
        lda #20
        sta draw_row
        lda #19
        sta draw_col
        lda #T_SHIP_C
        jsr draw_dyn
        jsr commit_dyn
        lda #0
        sta prev_count
        jsr copy_tile_to_bg
        rts

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
.segment "RODATA"

ship_tiles:
        .byte T_SHIP_C, T_SHIP_L, T_SHIP_R
star_choice:
        .byte T_STAR1, T_STAR1, T_STAR2, T_STAR3
pow_table:
        .word 10000, 1000, 100, 10, 1

str_title:      .byte "S T A R F A L L", 0
str_subtitle:   .byte "THE METEOR DEFENCE GAME", 0
str_move1:      .byte "MOVE: A / D OR ARROWS", 0
str_fire:       .byte "FIRE: SPACE", 0
str_start:      .byte "PRESS SPACE TO START", 0
str_hiscore:    .byte "HI SCORE ", 0
str_tag_oric:   .byte "ORIC ATMOS 48K", 0
str_tag_c64:    .byte "COMMODORE 64", 0
str_tag_bbc:    .byte "BBC MICRO MODEL B", 0
str_tag_atari:  .byte "ATARI 800XL 64K", 0
str_tagline:    .byte "6502 ASSEMBLY FROM THE GROUND UP", 0
str_hud_score:  .byte "SCORE", 0
str_hud_hi:     .byte "HI", 0
str_hud_lives:  .byte "LIVES", 0
str_hud_level:  .byte "LEVEL", 0
str_hud_dashes: .byte "----------------------------", 0
str_gameover:   .byte "GAME OVER", 0
str_final:      .byte "FINAL SCORE ", 0
str_high:       .byte "HIGH SCORE ", 0
str_press_title:.byte "PRESS SPACE FOR TITLE", 0
str_starfall:   .byte "STARFALL", 0
str_thanks:     .byte "THANKS FOR PLAYING", 0
str_help:       .byte "A/D: MOVE   SPACE: FIRE", 0
str_level:      .byte "LEVEL ", 0
str_speedup:    .byte " - SPEED UP", 0
