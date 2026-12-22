/* Runs X86MV's real playfile for a .MP4 on a DOS drive against a fake X86 Multimedia cartridge and prints the commands sent.
   gcc -O2 -w -I. -o play play.c z80.c ; ./play <vsc> <caps> <playfile> <fname> <br_host> <br_on> <br_again> <br_note> <vcpres> <vsc_addr> <mloop> <ov_ok>  (hex) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "z80.h"
static uint8_t mem[65536]; static uint8_t cmd, st; static int np, rp, verbose=1;
static uint8_t rd(void *u, uint16_t a){ return mem[a]; }
static void wr(void *u, uint16_t a, uint8_t v){ mem[a]=v; }
static uint8_t in(void *u, uint16_t port){ uint8_t p=port;
  if(p==0x24) return st; if(p==0x25){ rp++; return cmd==0x08 ? (rp==1?0x10:rp==2?0x01:0) : 0; } if(p==0xA9) return 0xFF; if(p==0x99) return 0; return 0; }
static void end_cmd(void){ if(cmd && verbose) printf("\n"); }
static void out(void *u, uint16_t port, uint8_t v){ uint8_t p=port;
  if(p==0x24){ end_cmd(); cmd=v; np=rp=0; if(v==0x03) st=32; if(v==0x05) st=0; if(verbose) printf("  cmd %02X:",v); }
  else if(p==0x26){ if(verbose && np<16) printf(" %02X",v); np++; } }
int main(int c,char**v){
  #define H(i) ((int)strtol(v[i],0,16))
  int vs=H(1), caps=H(2), pf=H(3), fn=H(4), host=H(5), bron=H(6), again=H(7), note=H(8), pres=H(9), vsca=H(10), ml=H(11);
  FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,0xF000,f); fclose(f);
  f=fopen("vc.bin","rb"); fread(mem+0xB560,1,0xAA0,f); fclose(f); f=fopen("vk.bin","rb"); fread(mem+0x7600,1,0x780,f); fclose(f);
  strcpy((char*)mem+0x9000,"______~1.MP4"); mem[fn]=0x00; mem[fn+1]=0x90; mem[host]=0; mem[bron]=1; mem[pres]=1; mem[vsca]=vs; mem[0x718E]=caps; mem[note]=mem[note+1]=0;
  Z80 z; z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=in; z.io_write=out; z80_reset(&z); z.sp.w=0xD000; mem[0xD000]=0; mem[0xD001]=0; z.pc=pf;
  long n=0, loops=0; int calls; setvbuf(stdout,0,_IONBF,0);
  while(n<20000000){
    if(z.pc==5){ int fnc=z.bc.b.l; if(fnc==0x59){ strcpy((char*)mem+z.de.w,"MP4"); } z.af.b.h=0; z.pc=mem[z.sp.w]|mem[(uint16_t)(z.sp.w+1)]<<8; z.sp.w+=2; continue; }
    if(z.pc==0x1C||z.pc==0x30||z.pc==0x24||z.pc==0x38){ z.pc=mem[z.sp.w]|mem[(uint16_t)(z.sp.w+1)]<<8; z.sp.w+=2; z.iff1=z.iff2=1; continue; }
    if(z.pc==again){ end_cmd(); int m=mem[note]|mem[note+1]<<8; printf("\n  => BACK TO THE LIST (br_again), note: \"%s\", mloop passes %ld\n", m?(char*)mem+m:"(none)", loops); return 0; }
    if(z.pc==0){ end_cmd(); printf("\n  => jumped to 0 (program end / crash)\n"); return 0; }
    if(z.pc==ml){ if(++loops==1){ end_cmd(); cmd=0; printf("  [reached mloop: playing]\n"); verbose=1; } if(loops==3) verbose=0; if(loops>=2000){ printf("\n  => still playing after %ld passes\n",loops); return 0; } }
    if(z.halted){ z.halted=0; mem[0xFC9E]++; }
    z80_step(&z); if(++n%20000==0) mem[0xFC9E]++;
  }
  end_cmd(); printf("\n  => stopped at step limit, pc=%04X, mloop passes %ld\n", z.pc, loops); return 0; }
