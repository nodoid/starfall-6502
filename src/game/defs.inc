; ---------------------------------------------------------------------------
; STARFALL - shared definitions
; Included once by main_oric.asm, main_c64.asm and main_bbc.asm.
; ---------------------------------------------------------------------------
.setcpu "6502"

PLAT_ORIC  = 1
PLAT_C64   = 2
PLAT_BBC   = 3
PLAT_ATARI = 4

; Logical screen: 39 columns x 24 rows.  Oric uses column 0 of each
; scanline for the serial ink colour, so the game uses 39 columns everywhere.
SCREEN_W   = 39
SCREEN_H   = 24
TILE_COUNT = SCREEN_W * SCREEN_H       ; 936
PLAYER_ROW = 21
TOP_ROW    = 2
BOTTOM_ROW = 22
MAX_ROCKS  = 7
MAX_BOOMS  = 3
MAX_DYN    = 16

; Generated tile numbers.  ASCII 32..95 are literal screen characters.
T_STAR1  = 128
T_STAR2  = 129
T_STAR3  = 130
T_SHIP_C = 131
T_SHIP_L = 132
T_SHIP_R = 133
T_ROCK1  = 134
T_ROCK2  = 135
T_ROCK3  = 136
T_ROCK4  = 137
T_BULLET = 138
T_BOOM1  = 139
T_BOOM2  = 140
T_BOOM3  = 141
T_LIFE   = 142
T_PLANET = 143

; Game states
ST_TITLE    = 0
ST_PLAY     = 1
ST_DYING    = 2
ST_GAMEOVER = 3

; Input bits (set by plat_read_input)
IN_LEFT  = %00000001
IN_RIGHT = %00000010
IN_FIRE  = %00000100

; Rock entry layout (4 bytes each)
ROCK_SIZE = 4
R_X    = 0
R_Y    = 1
R_TIMER = 2
R_ANIM = 3

; ---------------------------------------------------------------------------
; Zero page.  The game keeps almost all state in BSS, so only 16 bytes of
; zero page are needed.  BBC uses $90-$9F; Oric and C64 use $F0-$FF because
; the game runs with interrupts disabled on those machines.
; ---------------------------------------------------------------------------
.if PLATFORM = PLAT_BBC
ZP_BASE = $90
.else
ZP_BASE = $F0
.endif

ptr   = ZP_BASE + 0      ; general pointer (2)
srcp  = ZP_BASE + 2      ; source pointer (2)
cellp = ZP_BASE + 4      ; screen-cell pointer (2)
tmp1  = ZP_BASE + 6      ; row for put_tile / plat_draw_cell
tmp2  = ZP_BASE + 7      ; col for put_tile / plat_draw_cell
tmp3  = ZP_BASE + 8
tmp4  = ZP_BASE + 9
tmp5  = ZP_BASE + 10
tmp6  = ZP_BASE + 11
tmp7  = ZP_BASE + 12
tmp8  = ZP_BASE + 13
fl_row = ZP_BASE + 14     ; unused scratch, keeps layout at 16 bytes
fl_col = ZP_BASE + 15

; Row*39 tables for the 39-column logical screen (936 bytes max).
row_lo_table:
.repeat SCREEN_H, I
    .byte <(I * SCREEN_W)
.endrepeat
row_hi_table:
.repeat SCREEN_H, I
    .byte >(I * SCREEN_W)
.endrepeat

; ---------------------------------------------------------------------------
; BSS - placed by the linker at a platform-specific address and not loaded.
; The game initialises every variable it uses before reading it.
; ---------------------------------------------------------------------------
.segment "BSS"

tile_buf:    .res TILE_COUNT
drawn_buf:   .res TILE_COUNT      ; reserved for chapter experiments; final game draws directly
bg_buf:      .res TILE_COUNT      ; background under moving objects

frame_lo:    .res 1
frame_hi:    .res 1
rng_state:   .res 1
input_now:   .res 1
input_prev:  .res 1
input_new:   .res 1
game_state:  .res 1
state_timer: .res 1
msg_timer:   .res 1
score:       .res 2
hi_score:    .res 2
lives:       .res 1
level:       .res 1
kills:       .res 1
kills_need:  .res 1
player_x:    .res 1
player_dir:  .res 1
fire_cd:     .res 1
spawn_timer: .res 1
rock_period: .res 1
spawn_gap:   .res 1

bullet_on:   .res 1
bullet_x:    .res 1
bullet_y:    .res 1

rocks:       .res MAX_ROCKS * ROCK_SIZE
booms:       .res MAX_BOOMS * 3
boom_count:  .res 1

prev_count:  .res 1
dyn_count:   .res 1
draw_row:    .res 1
draw_col:    .res 1
draw_dyn_tile: .res 1
prev_cells:  .res MAX_DYN * 2
curr_cells:  .res MAX_DYN * 2

text_col:    .res 1
text_row:    .res 1
digit_buf:   .res 8
dec_lo:      .res 1
dec_hi:      .res 1
loop_i:      .res 1
loop_j:      .res 1
snd_a:       .res 1
snd_b:       .res 1

; Platform variables are appended by each platform_*.asm file.
