# Mortal Kombat Advance: ROM Analysis

I did some work analyzing the GameBoy Advance ROM for MKAdv in order to add support to viewing
its assets in https://github.com/tinktinp/img-viewer

I'm including it here in the hopes that someone will want to continue where I left off.

Also see the code in ImgViewer: https://github.com/tinktinp/img-viewer/tree/main/packages/image-viewer/src/plugins/mk-advance

## Basic Info

### Important memory addresses / file offsets

The GBA loads ROMs at `0x0800_0000`. (I'm using the [Javascript digit separator](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Lexical_grammar#numeric_separators), `_`.)

To convert between file offsets and memory offsets, you just drop the two leading digits. (Or subtract `0x0800_0000`, or use a bitmask like `& 0x00FF_FFFF`, etc.)

| Start Address       | Section |
| -------------       | ------------- |
| `0x0800_0000`         | ROM header  |
| `0x0800_00c0`        | Entry point / Start of Code  |
| `0x0800_e0c8` | Code: animation|
| `0x0802_3d04` | Code: sound engine |
| `0x0802_6010` | Data: a bit of sound data (part of sound engine ) |
| `0x0802_634e` | Code: libgcc / compiler built-ins / C stdlib / software multiply / division, both integer and floating point |
| `0x0802_81f0` | Data: start of data section. **No code past this point** |
| `0x0802_ceb4` | Sound Data |
| `0x082c_c4e0` | GAX Sound Engine string |
| `0x082d_0153` | End of Sound Data |
| `0x082d_0354` | Main GFX Table: lists all sprites and palettes. Array of 1564 "pointers", but the pointers are relative to address `0x082d_0354` (the start of the table itself).  |
| `0x082d_1bc4` | MainTable[0] (start of the payload data of the Main GFX Table) |
| `0x087e_1706` | End of MainTable[1563] / End of GFX Data |
| `0x087e_2f30` | Backgrounds table | 
| `0x087e_3284` | Data referenced by Anitables |
| `0x087e_3494` | Anitable section |
| `0x087e_d274` | Character Info Table |
| `0x087e_d774` | Moves section |
| `0x087e_df68` | Moves table |
| `0x087f_2158` | Sound: GAX Song Table |
| `0x087f_2378` | More Anitables, for finishers |
| `0x087f_2cf0` | End of Finisher Anitables |
| `0x087f_2f1c` | Combo Anitables |
| `0x087f_36e4` | Table of Combo Anitables |
| `0x087f_3860` | Start of sound data section, tables that refer back to data at `0x0802_ceb4` |
| `0x087f_4150` | End of Data, all zeros past here |

### Sprite formats

All sprites and backgrounds seem to be listed in the `MainTable`.

You can figure out the length `MainTable[i]` for any but the last entry by doing `length = MainTable[i + 1] - MainTable[i]`.

Palettes are always 512 bytes long.

Anything else is some kind of image. First byte is the `type`.

Type `16` (`0x10`) is compressed. Twice.
- First you have to run `gba-lz77` on it (see [gbaLzss.ts](https://github.com/tinktinp/img-viewer/blob/main/packages/image-viewer/src/plugins/mk-advance/gbaLzss.ts))
  - This gives you 4 quarter sprites each compressed with a run-length-encoding, and some additional sprites compressed with a different RLE
- Next you uncompressed the first set of quarter sprites, see [uncompressRLEBlocks.ts](https://github.com/tinktinp/img-viewer/blob/main/packages/image-viewer/src/plugins/mk-advance/uncompress/uncompressRLEBlocks.ts)
- Finally you uncompressed the rest of the sprites
  - The rest are a series of compressed quarter images, sometimes as many of 7 whole frames (28 quarter sprites), each is compressed with a different RLE, see [spriteDecodingAlg2WithFourTwoEight](https://github.com/tinktinp/img-viewer/blob/main/packages/image-viewer/src/plugins/mk-advance/uncompress/spriteDecodingAlg2WithFourTwoEight.ts)
    - Each of these is not stand alone, it has to be uncompressed onto the previous frame!
      - There are both zeros (fully transparent pixels) and skips (areas where the previous frame should be seen instead)
      - That means you can't extract the 7th frame without extracting the previous six frames too
        - But they are animations, so in game, you would always extract them in order anyway

All the other types are just one image. Some are tiled and some are not. Some start with a tile map, and some start with the pixel data.

## Files in this repo

- [XML export of Ghidra project](./ghidra-xml-export/gba_mk_advance_us.gba.xml)
  - Includes many important symbols and data types
  - I found and created functions for most if not all the code
  - labelled: sprites, palettes, moves, animation, and sound / audio
  - Warning: everything is just a guess! That's the nature of this kind of thing. Some things are surely wrong. 
- [ImHex Patterns](./im-hex/mkadv.hexpat)
  - Use with the Hex Editor [ImHex](https://imhex.werwolv.net/)
  - ImHex will also offer to add a pattern for the GBA ROM header, feel free to allow that, I did, but I removed it before exporting since it's part of ImHex

## GBA

It's very helpful to know how the GBA works. Below I included some links from the
community.

In particular, you'll want to read about how tile mapping workings, and about how
the IO registers work.

### Tile Maps

See [sprites](https://gbadev.net/gbadoc/sprites.html).

This game mostly uses 16 color palettes. Sprites are made of 8x8 tiles (which might be 4x4 bytes),
and those tiles are themselves tiled or arranged into blocks to make up the "sprites". Usually they only make up a quarter of what a human would consider the sprite, so four of them have to be glued together.

### IO registers

The IO registers are memory addresses. When you read and write them, it tells
the GBA hardware to do stuff, almost like a syscall.

For example, you might see something like this:
```c
        DMA3SAD = sourcePaletteAddr;
        DMA3DAD = localPaletteBuf;
        DMA3MAXCNT = 0x80000100;
```

That actually is doing something like:
```c
        memcpy(localPaletteBuf, sourcePaletteAddr, 0x100 * 2);
```

## Sound
The ROM says:                           
> GAX Sound Engine v2.01b (Jun 22 2001) (C) Shin'en Multimedia. Code: B.Wodok

This is a format used for other GBA games too and so the community has reverse engineered it to some degree already. See links below.

## External resources

Here's the links I mentioned above..

- Community docs on the GBA:
  - https://gbadev.net/gbadoc/intro.html
    - In particular [sprites](https://gbadev.net/gbadoc/sprites.html) and [IO Registers](https://gbadev.net/gbadoc/registers.html)
  - https://gbadev.net/tonc/intro.html
- GBA Ghidra loader plugin
  - https://github.com/pudii/gba-ghidra-loader
- [gba-lz77](https://github.com/lunasorcery/gba-lz77/)
  - This is one compression algorithm supported by the GBA BIOS
  - I based my implementation (in Typescript) off of this one (in C++)
- GAX sound engine community docs: https://gist.github.com/loveemu/9b3063ffd9a76cb18e379324e43f3251
- [mGBA](https://github.com/mgba-emu/mgba): GBA emulator with gdb-remote support
  - You can use this by itself, but also with Ghidra
  - https://github.com/stuij/gba-llvm-devkit/blob/main/docs/Debugging.md#running-a-debugger-manually
  - https://github.com/aldelaro5/ghidra-ExportDwarfELFSymbols
    - I didn't have good luck with lldb picking up the symbols from this, but gdb-muliarch seemed to work
  - https://gist.github.com/aldelaro5/d532b21b5e2ec48d5f78e81846c1c1b7
  - https://ghidra.re/ghidra_docs/GhidraClass/Debugger/B1-RemoteTargets.html
- And of course my own project [ImgViewer](https://github.com/tinktinp/img-viewer/tree/main/packages/image-viewer/src/plugins/mk-advance)
