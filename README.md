# STARFALL

STARFALL is a complete 6502 assembly arcade game for four classic home computers: the Oric Atmos, BBC Micro Model B, Commodore 64 and Atari 800XL. It is the game built in the book *STARFALL: 6502 Assembly from the Ground Up* by Paul F. Johnson.

This repository contains the source code for the game and the thirteen chapter examples. The book text and the book-production tools are not included.

Repository: https://github.com/nodoid/starfall-6502

## Requirements

- [cc65](https://cc65.github.io/) (`ca65` and `ld65`)
- Emulators: Oricutron, MacBeeb, VICE `x64sc` and Atari800

## Source layout

| Path | Contents |
| --- | --- |
| `src/game/core.asm` | Shared STARFALL game core |
| `src/game/main_*.asm` | Wrapper for each platform |
| `src/game/platform_*.asm` | Screen, keyboard and sound layer for each machine |
| `src/game/defs.inc` | Constants, flags and variable layout |
| `src/game/*.cfg` | Linker configurations |
| `src/game/tiles_*.inc` | Generated tile bitmaps and colour tables |
| `src/game/charset_c64.bin` | C64 character set loaded at `$3800` |
| `src/examples/` | Standalone examples for chapters 1 to 13 |

## Build

Run these commands from the repository root.

```sh
mkdir -p build/bin

# All standalone examples
for f in src/examples/ch*.asm; do
  n=$(basename "$f" .asm)
  ca65 --cpu 6502 -o "build/bin/$n.o" "$f"
  ld65 -C src/examples/examples.cfg -o "build/bin/$n.bin" "build/bin/$n.o"
done

# Oric Atmos
ca65 --cpu 6502 -I src/game -o build/bin/oric.o src/game/main_oric.asm
ld65 -C src/game/oric.cfg -o build/bin/starfall_oric.bin build/bin/oric.o

# BBC Micro Model B
ca65 --cpu 6502 -I src/game -o build/bin/bbc.o src/game/main_bbc.asm
ld65 -C src/game/bbc.cfg -o build/bin/starfall_bbc.bin build/bin/bbc.o

# Commodore 64
ca65 --cpu 6502 -I src/game -o build/bin/c64.o src/game/main_c64.asm
ld65 -C src/game/c64.cfg -o build/bin/starfall_c64.bin build/bin/c64.o

# Atari 800XL
ca65 --cpu 6502 -I src/game -o build/bin/atari.o src/game/main_atari.asm
ld65 -C src/game/atari.cfg -o build/bin/starfall_atari.bin build/bin/atari.o
```

Chapter 13 of the book describes how to wrap the raw binaries as a `.tap` tape image, a `.ssd` disc image, a `.prg` file and a `.xex` executable.

## Controls

- **A** or **D**: move left or right. The arrow keys also work on machines that report them.
- **SPACE**: start a game, fire a bullet, or return to the title screen after game over.

## Licence

The source code is released under the MIT licence. See [LICENSE](LICENSE).

The book text is copyright © 2026 Paul F. Johnson. All rights reserved.
