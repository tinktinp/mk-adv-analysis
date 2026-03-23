import std.string;
import std.mem;
import std.sys;
import std.core;
import hex.type.instruction;


using Palette;

struct ImageHeader {
    u8 type;
    u8 unk;
    u16 width;
    u16 height;
    u16 blockCnt;
    u16 startOffset;
    u32 __byteLen = blockCnt * 0x20 [[export]];
    u16 flags;
    u16 h3;
    u16 unk2;
    if (type == 0x17 || type == 0xb || type == 0xc) {
        u16 tiles[blockCnt];
        u8 pixel_data[startOffset * 0x20];
    } 
};

u32 mainTableAddr = 0x2d'0354;
struct entry {
  u32 offset;
  u32 pointee @ offset +  0x2d0354;
  
  u32 _nextOffset @ $ [[hidden]];
  u32 arrayIndex = std::core::array_index();
  if (arrayIndex < 1563) {
      u32 len = _nextOffset - offset;
      if (len == 512) {
          Palette palette @ mainTableAddr + offset;
      } else {
          ImageHeader header @ mainTableAddr + offset;
          u8 data[len - 16] @ mainTableAddr + offset + 16;
      }
  } else {
    ImageHeader header @ mainTableAddr + offset;
    u8 data[3736 - 16] @ mainTableAddr + offset + 16; // just a guess
  }
};

entry mainTable[1564] @ 0x2d0354;



struct CharInfo {
  u32 mainPaletteIdx;
  u32 altPaletteIdx;
  u32 aniPtr1;
  u32 aniPtr2;
  
  u8 mainPalette[256] @ addressof(mainTable[mainPaletteIdx].pointee);
  u8 altPalette[256] @ addressof(mainTable[altPaletteIdx].pointee);
  
  u32 aniIdx1 @ aniPtr1 - 0x0800'0000;
  u32 aniIdx2 @ aniPtr2 - 0x0800'0000;
  
  u32 sprite1 @ addressof(mainTable[aniIdx1].pointee);
  u32 sprite2 @ addressof(mainTable[aniIdx2].pointee);
};

CharInfo charInfoTable[26] @ 0x7ed274;


struct CharMoves {
  u32 f1[8];
  u32 f2[8];
  
  $ = addressof(this) + 0x58;
  u32 finishing_moves_len;
  
  $ = addressof(this) + 0x40;
  u32 finishing_move_move_lens[finishing_moves_len];
} [[fixed_size(0x274)]];
CharMoves characterMoveTable[0x19] @ 0x07edf68;

  
struct BackgroundEntry {
    u32    layer0 ;
    u32    layer1 ; 
    u32    layer2 ; 
    u32 paletteIdx ; 
    u32 unk0 ;   
    u32 unk1;    
    u32 unk2;   
    u32 width   ;
    u32 height  ;
    u32 src_pixels;
    u32 func; // pointer to function
    u32 unk3;
    s32 unk4;
} [[fixed_size(0x34)]];
// 8 items, each 0x34 bytes
BackgroundEntry backgroundTable[8] @ 0x7e2f30;

struct Palette {
  u16 data[256];
};

struct SamplePoolEntry {
    u32 addr;
    u32 size;
};
 
SamplePoolEntry samplePoolTable[12] @ 0x2cc4e4;

s8 sound_samples[0x3186] @ 0x2c6eac;
