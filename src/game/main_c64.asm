; STARFALL - Commodore 64 build wrapper
; Assemble from src/game: ca65 -o c64.o main_c64.asm
PLATFORM = 2
.include "defs.inc"
.include "platform_c64.asm"
.include "core.asm"

; BASIC stub at $0801: 10 SYS 4096, followed by an end-of-program marker.
.segment "BASIC"
        .byte $0B, $08          ; pointer to next line ($080B)
        .byte $0A, $00          ; line number 10
        .byte $9E               ; SYS token
        .byte "4096", $00
        .byte $00, $00          ; end of BASIC program
