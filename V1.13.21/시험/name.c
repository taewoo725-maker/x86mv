/* V1.13.20: 목록 보기의 긴 이름이 정해진 칸을 넘는지 본다. 진짜 X86MV.COM + UI 모듈 + L 모듈(9900h) 기계어를 Z80 코어로 돌리고,
   l_row / l_strip 을 긴 이름으로 불러 VRAM 에 점이 찍힌 곳을 검사한다.  인자: X86MV.OVL x86mv.sym s6/s6l.sym */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536], ovl[32768], vram[131072], vreg[64]; static Z80 z; static int vst, vlow, vaddr, ar;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static int writes; static uint8_t touched[131072];
static void vreg_w(int r,int v){ vreg[r&63]=(uint8_t)v; }          /* 사각형 채우기(VDP 명령)는 그리지 않음: CPU 가 쓴 글자 점만 본다 */
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; p&=0xFF;
    if(p==0x98){ touched[vaddr&0x1FFFF]=1; vram[vaddr&0x1FFFF]=x; vaddr=(vaddr+1)&0x1FFFF; writes++; return; }
    if(p==0x99){ if(!vst){ vlow=x; vst=1; } else { vst=0; if(x&0x80){ int r=x&0x3F; if(r==17) ar=vlow&0x3F; vreg_w(r,vlow); } else vaddr=((vreg[14]&7)<<14)|((x&0x3F)<<8)|vlow; } return; }
    if(p==0x9B){ vreg_w(ar,x); ar=(ar+1)&0x3F; } }
static uint8_t ior(void *c, uint16_t p){ (void)c; p&=0xFF; if(p==0x99) return 0; return 0xFF; }
static int sym1(const char *fn, const char *name){ FILE *f=fopen(fn,"r"); if(!f){ fprintf(stderr,"no file %s\n",fn); exit(1);} char l[256], n[64], e[16], x[32]; while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); return -1; }
static const char *s1,*s2;
static int sym(const char *n){ int v=sym1(s1,n); if(v<0) v=sym1(s2,n); if(v<0){ fprintf(stderr,"no symbol %s\n",n); exit(1);} return v; }
static void call(int addr, int a, int hl){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; z.af.b.h=(uint8_t)a; z.hl.w=(uint16_t)hl; long n=0;
    while(z.pc!=0xFFF0){ z80_step(&z); if(++n>5000000){ fprintf(stderr,"runaway pc=%04X\n",z.pc); exit(2);} } }
static int bad;
/* 줄 y0..y1 에서 점이 찍힌 x 의 최소·최대 */
static void check(const char *what, int y0, int y1, int xmin, int xmax){ int lo=999, hi=-1; for(int y=y0;y<=y1;y++) for(int b=0;b<256;b++) if(touched[y*256+b]){ if(b*2<lo) lo=b*2; if(b*2+1>hi) hi=b*2+1; }
    int ok = hi>=0 && lo>=xmin && hi<=xmax; printf("%-22s 점 x %d..%d (허용 %d..%d)  %s\n",what,lo,hi,xmin,xmax,ok?"통과":"실패"); if(!ok) bad++; }
int main(int argc,char **argv){
    s1=argv[2]; s2=argv[3];
    FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,60000,f); fclose(f);
    f=fopen(argv[1],"rb"); fread(ovl,1,sizeof ovl,f); fclose(f);
    memcpy(mem+0x5000,ovl,4096); memcpy(mem+0x9900,ovl+0x5400,0xD00);
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z); mem[0x0038]=0xC9;
    memcpy(mem+0xB200,mem+sym("fontsrc"),768); memcpy(mem+0xB500,mem+sym("fontwsrc"),96);
    mem[sym("br_cnt")]=1; mem[sym("br_fmt")]=0; mem[sym("br_host")]=0; mem[sym("t_ok")]=0; mem[sym("br_sel")]=0; mem[sym("br_top")]=0;
    call(sym("br_entaddr"),0,0); int e=z.hl.w;
    const char *nm="abcdefghijklmnopqrstuvwxyz_WWWWWWWWWWWWWWWWWWWW_long_name_1234567890_1234567890.mp4";
    mem[e]=2; strcpy((char*)mem+e+1,nm);
    /* l_row: 0번 줄(y LY0=16..29), 이름은 왼쪽 판(76..339) 안 */
    memset(touched,0,sizeof touched); call(sym("l_row"),0,0); check("목록 줄",16,29,76,339);
    /* l_strip: 아래 띠(y 184..196)는 76..507, 오른쪽 상세 패널 이름(y 99..108)은 344..507 */
    memset(touched,0,sizeof touched); call(sym("l_strip"),0,0);
    check("아래 이름 띠",185,197,76,507);
    check("상세 패널 이름",99,109,344,507);
    printf("name: %s\n", bad?"실패":"all passed"); return bad?1:0; }
