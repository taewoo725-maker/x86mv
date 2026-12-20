/* 가짜 DOS 로 진짜 m2_load / mod_load 경로를 시험: 모듈 정상, 다른 버전(도장 불일치), 파일 없음, 메모리 모자람(ov_ok=0).
   빌드: gcc -O2 -I<에뮬레이터>/src -o m2load m2load.c <에뮬레이터>/src/z80.c   실행: X86MV.COM x86mv.sym X86MVM.OVL 이 있는 폴더에서 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536]; static Z80 z; static uint8_t ovl[8192]; static size_t ovln; static int have_file;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; (void)p; return 0xFF; }
static size_t rdpos;
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; (void)x;
    if((p&0xFF)!=0xFE) return;
    int fn=z.bc.b.l; z.af.b.h=0;
    if(fn==0x6B){ const char *s="H:\\X86MV\\X86MV.COM"; memcpy(mem+z.de.w,s,strlen(s)+1); }
    else if(fn==0x43){ char nm[80]; int i=0; while(mem[z.de.w+i]&&i<79){nm[i]=mem[z.de.w+i];i++;} nm[i]=0; if(strcmp(nm,"H:\\X86MV\\X86MVM.OVL")||!have_file){ z.af.b.h=0xD7; } else { z.bc.b.h=5; rdpos=0; } }
    else if(fn==0x48){ size_t want=z.hl.w, left=ovln-rdpos, n=want<left?want:left; memcpy(mem+z.de.w,ovl+rdpos,n); rdpos+=n; z.hl.w=(uint16_t)n; if(n<want) z.af.b.h=0xC7; }
    else if(fn==0x45){ }
    else { fprintf(stderr,"BDOS %02X ?\n",fn); exit(1); }
}
static int sym(const char *name){ FILE *f=fopen("x86mv.sym","r"); char l[256], n[64], e[16], x[32]; while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fprintf(stderr,"no symbol %s\n",name); exit(1); }
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; long n=0; while(z.pc!=0xFFF0){ z80_step(&z); if(++n>50000000L){fprintf(stderr,"runaway %04X\n",z.pc);exit(1);} } }
static int run(const char *what, int ovok, int file, int flipstamp, int expect_ok){
    memset(mem,0,sizeof mem);
    FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,60000,f); fclose(f);
    f=fopen("X86MVM.OVL","rb"); ovln=fread(ovl,1,sizeof ovl,f); fclose(f);
    if(flipstamp) ovl[0xFFE]^=0x55;
    have_file=file;
    mem[5]=0xC3; mem[6]=0x00; mem[7]=0xFF; mem[0xFF00]=0xD3; mem[0xFF01]=0xFE; mem[0xFF02]=0xC9;
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    mem[sym("ov_ok")]=(uint8_t)ovok; mem[sym("ui_ok")]=1; mem[sym("m2_ok")]=0xAA;
    call(sym("m2_load"));
    int ok=mem[sym("m2_ok")], uiok=mem[sym("ui_ok")], mbx=mem[sym("mb_x")];
    int same1= ok && !memcmp(mem+0x5000,ovl,4096) && !memcmp(mem+0xCC80,ovl+4096,ovln-4096);
    int pass = (ok==expect_ok) && (mbx==0) && (!expect_ok || same1);
    printf("%-34s m2_ok=%d ui_ok=%d mb_x=%d 내용일치=%d  %s\n",what,ok,uiok,mbx,same1,pass?"통과":"실패");
    return pass?0:1;
}
int main(void){
    int bad=0;
    bad+=run("정상 모듈",1,1,0,1);
    bad+=run("다른 버전(도장 불일치)",1,1,1,0);
    bad+=run("모듈 파일 없음",1,0,0,0);
    bad+=run("메모리 모자람(ov_ok=0)",0,1,0,0);
    puts(bad?"m2load: 실패 있음":"m2load: all passed"); return bad;
}
