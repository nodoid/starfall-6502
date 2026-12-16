; STARFALL - BBC Micro Model B build wrapper
; Assemble from src/game: ca65 -o bbc.o main_bbc.asm
PLATFORM = 3
.include "defs.inc"
.include "platform_bbc.asm"
.include "core.asm"
