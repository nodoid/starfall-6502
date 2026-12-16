; STARFALL - Atari 800XL build wrapper
; Assemble from src/game: ca65 -o atari.o main_atari.asm
PLATFORM = 4
.include "defs.inc"
.include "platform_atari.asm"
.include "core.asm"
