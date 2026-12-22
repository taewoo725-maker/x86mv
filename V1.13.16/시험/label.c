/* V1.13.16: the settings label names the chip (vk_ini 7621h, sc_cyc -> vk_set 7624h).
   gcc -O2 -w -I. -o label label.c z80.c ; ./label <sc_cyc> <vsc> <vdplv> <sl0>   (hex, from x86mv.sym), where X86MV.COM vk.bin are */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "z80.h"
static uint8_t mem[65536]; static int bad;
static uint8_t rd(void *u, uint16_t a){ return mem[a]; }
static void wr(void *u, uint16_t a, uint8_t v){ mem[a]=v; }
static uint8_t in(void *u, uint16_t p){ return 0xFF; }
static void out(void *u, uint16_t p, uint8_t v){}
static void call(int pc, int b){ Z80 z; z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=in; z.io_write=out; z80_reset(&z);
  mem[0]=0x76; z.sp.w=0xF000; mem[0xF000]=0; mem[0xF001]=0; z.bc.b.h=b; z.pc=pc; for(int i=0;i<4000&&!z.halted;i++) z80_step(&z); if(!z.halted) bad=1; }
int main(int c,char**v){
  int sc=strtol(v[1],0,16), vsc=strtol(v[2],0,16), lv=strtol(v[3],0,16), sl=strtol(v[4],0,16);
  FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,0xF000,f); fclose(f);
  f=fopen("vk.bin","rb"); fread(mem+0x7600,1,0x780,f); fclose(f);
  struct { int caps, vdplv, vsc0, vscw; const char *lab; } t[]={
    {0x1B,1,1,1,"MP4 V9938"},{0x1B,2,2,2,"MP4 V9958"},{0x9B,2,2,2,"MP4 V9968"},{0x5B,2,2,3,"MP4 V9990"},{0xDB,2,2,3,"MP4 V9990"}};
  for(int i=0;i<5;i++){ mem[0x718E]=t[i].caps; mem[lv]=t[i].vdplv; mem[vsc]=t[i].vsc0; call(0x7621,0);
    int ok=mem[vsc]==t[i].vscw && !strcmp((char*)mem+sl,t[i].lab); if(!ok) bad=1; printf("boot  caps %02X vdp %d: vsc %d \"%s\" %s\n",t[i].caps,t[i].vdplv,mem[vsc],mem+sl,ok?"ok":"FAIL"); }
  mem[0x718E]=0xDB; mem[lv]=2; mem[vsc]=2; mem[vsc+1]=7; call(0x7621,0); mem[vsc]=2;
  const char *want[]={"MP4 V9990","MP4 V9990","MP4 V9968","MP4 V9968","MP4 V9968","MP4 V9990"}; int wv[]={3,4,0,1,2,3};
  for(int k=0;k<6;k++){ call(sc,1); int ok=mem[vsc]==wv[k] && !strcmp((char*)mem+sl,want[k]); if(!ok) bad=1; printf("cycle: vsc %d \"%s\" %s\n",mem[vsc],mem+sl,ok?"ok":"FAIL"); }
  printf("label: %s\n", bad?"FAILED":"all passed"); return bad; }
