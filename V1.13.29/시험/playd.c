/* V1.13.29: vc_playd builds SETPATH (drive + path) for the command line forms. usage: ./playd vc.bin vp_nu vc_playd fname_addr (hex) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "z80.h"
static Z80 z; static uint8_t mem[65536]; static char sent[200]; static int ns, drv, on, cur=2, gb;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; (void)p; return 0; }
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; p&=0xFF;
    if(p==0x24){ on=(x==0x2A); ns=0; return; }
    if(p==0x26 && on){ if(ns==0) drv=x; else if(ns<199) sent[ns-1]=(char)x; ns++; return; }
    if(p!=0xFE) return;
    int fn=z.bc.b.l; z.af.b.h=0;
    if(fn==0x19) z.af.b.h=(uint8_t)cur;
    if(fn==0x59){ gb=z.bc.b.h; int d=gb?gb-1:cur; strcpy((char*)mem+z.de.w, d==2?"VIDEO\\SUB":(d==0?"MOVIE":"")); }
    z.bc.w=0x5555; z.hl.w=0x5555; }
int main(int argc,char**argv){
    FILE*f=fopen(argv[1],"rb"); if(!f) return 1; static uint8_t bin[0x2000]; size_t n=fread(bin,1,sizeof bin,f); fclose(f);
    int stop=(int)strtol(argv[2],0,16), entry=(int)strtol(argv[3],0,16), fnp=(int)strtol(argv[4],0,16), bad=0;
    static const struct{ const char*in; int d; const char*p; } T[]={
      {"X.MP4",2,"\\VIDEO\\SUB\\X.MP4"},{"A:\\MOVIE\\______~1.MP4",0,"\\MOVIE\\______~1.MP4"},{"a:\\X.MP4",0,"\\X.MP4"},
      {"A:X.MP4",0,"\\MOVIE\\X.MP4"},{"B:X.MP4",1,"\\X.MP4"},{"\\CLIPS\\X.MP4",2,"\\CLIPS\\X.MP4"},{"DIR\\X.MP4",2,"\\VIDEO\\SUB\\DIR\\X.MP4"}};
    for(int i=0;i<7;i++){ memset(mem,0,sizeof mem); memcpy(mem+0xB560,bin,n); mem[5]=0xC3; mem[6]=0; mem[7]=0xDF; mem[0xDF00]=0xD3; mem[0xDF01]=0xFE; mem[0xDF02]=0xC9;
      strcpy((char*)mem+0x6000,T[i].in); mem[fnp]=0x00; mem[fnp+1]=0x60; memset(sent,0,sizeof sent); ns=0; drv=-1; on=0;
      z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z80_reset(&z); z.sp.w=0xDEF0; z.pc=(uint16_t)entry;
      for(long k=0;k<200000 && z.pc!=stop;k++) z80_step(&z);
      int ok=z.pc==stop && drv==T[i].d && !strcmp(sent,T[i].p); bad+=!ok; printf("%-24s -> drive %d %-28s %s\n",T[i].in,drv,sent,ok?"통과":"실패"); }
    printf("playd: %s\n",bad?"실패 있음":"all passed"); return bad?1:0; }
