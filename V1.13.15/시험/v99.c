/* V1.13.15: vk_v99 (VKBASE+30) finds the V9990 by writing R#15 and reading it back.
   gcc -O2 -w -I. -o v99 v99.c z80.c ; run where vk.bin is */
#include <stdio.h>
#include <string.h>
#include "z80.h"
static uint8_t mem[65536], regs[64], sel; static int have, bad;
static uint8_t rd(void *u, uint16_t a){ return mem[a]; }
static void wr(void *u, uint16_t a, uint8_t v){ mem[a]=v; }
static uint8_t in(void *u, uint16_t port){ uint8_t p=(uint8_t)port; return (have && p==0x63) ? regs[sel&63] : 0xFF; }
static void out(void *u, uint16_t port, uint8_t v){ uint8_t p=(uint8_t)port; if(!have) return; if(p==0x64) sel=v; else if(p==0x63) regs[sel&63]=v&0x3F; }
static void one(int h, int caps, int want, const char *name){
  Z80 z; z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=in; z.io_write=out; z80_reset(&z);
  have=h; regs[15]=0x07; mem[0x718E]=0; mem[0]=0x76; z.sp.w=0xF000; mem[0xF000]=0; mem[0xF001]=0; z.af.b.h=caps; z.pc=0x761E;
  for(long i=0;i<1000 && !z.halted;i++) z80_step(&z);
  int ok = z.halted && mem[0x718E]==want && regs[15]==0x07; if(!ok) bad=1;
  printf("%-44s %s  caps=%02X R15=%02X\n", name, ok?"ok":"FAIL", mem[0x718E], regs[15]);
}
int main(void){
  FILE *f=fopen("vk.bin","rb"); if(!f) return 1; fread(mem+0x7600,1,0x780,f); fclose(f);
  one(1,0x9B,0xDB,"V9990 present, cartridge says no");
  one(1,0xDB,0xDB,"V9990 present, cartridge says yes");
  one(0,0xDB,0x9B,"no V9990, cartridge says yes");
  one(0,0x1B,0x1B,"no V9990, cartridge says no");
  printf("v99: %s\n", bad?"FAILED":"all passed"); return bad;
}
