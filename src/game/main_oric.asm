; STARFALL - Oric Atmos build wrapper
; Assemble from src/game: ca65 -o oric.o main_oric.asm
PLATFORM = 1
.include "defs.inc"
.include "platform_oric.asm"
.include "core.asm"
