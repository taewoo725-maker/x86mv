/* V1.13.30: cpu_r800 remembers the CPU, cpu_back sets it again.  usage: ./cpuback X86MV.COM cpu_r800 cpu_back cpu0 (hex) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "z80.h"
static Z80 z; static uint8_t mem[65536]; static int cpu, sets[8], nset;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; (void)p; return 0; }
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; (void)x; if((p&0xFF)!=0xFE) return;   /* CALSLT */
    if(z.ix.w==0x0183) z.af.b.h=(uint8_t)cpu; else if(z.ix.w==0x0180){ if(nset<8) sets[nset++]=z.af.b.h; cpu=z.af.b.h&3; } }
static void call(int a){ z.sp.w=0xDEF0; mem[0xDEF0]=0; mem[0xDEF1]=0xE0; z.pc=(uint16_t)a; for(int k=0;k<100000&&z.pc!=0xE000;k++) z80_step(&z); }
int main(int argc,char**argv){
    FILE*f=fopen(argv[1],"rb"); if(!f) return 1; static uint8_t com[60000]; size_t n=fread(com,1,sizeof com,f); fclose(f);
    int r800=(int)strtol(argv[2],0,16), back=(int)strtol(argv[3],0,16), c0=(int)strtol(argv[4],0,16), bad=0;
    static const char *nm[]={"Z80","R800 ROM","R800 DRAM"};
    for(int m=-1;m<3;m++){ memset(mem,0,sizeof mem); memcpy(mem+0x100,com,n); mem[0x1C]=0xD3; mem[0x1D]=0xFE; mem[0x1E]=0xC9; nset=0; cpu=m<0?0:m;
      z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z80_reset(&z);
      if(m>=0) call(r800); int during=cpu; call(back);
      int ok = m<0 ? (nset==0 && mem[c0]==0) : (during==1 && cpu==m && nset==2 && sets[1]==(0x80|m));
      bad+=!ok; printf("%-24s -> CHGCPU %d times, ends on %s %s\n", m<0?"not a turbo R":nm[m], nset, nm[cpu], ok?"통과":"실패"); }
    printf("cpuback: %s\n",bad?"실패 있음":"all passed"); return bad?1:0; }
