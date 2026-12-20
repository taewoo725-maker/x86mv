/* V1.11.36 설정의 MP4 SCREEN 목록 시험: 기계별 사용 가능 표시(vk_mach)와 선택 목록(sp_scr).  빌드: gcc -O2 -I<에뮬>/src -o scrlist scrlist.c <에뮬>/src/z80.c
   실행: X86MV.COM x86mv.sym 이 있는 폴더에서 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536]; static Z80 z; static int vram128;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; if((p&0xFF)==0x98) return vram128 ? 0x55 : 0xAA; return 0xFF; }
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; (void)p; (void)x; }
static int sym1(const char *fn, const char *name){ FILE *f=fopen(fn,"r"); char l[256], n[64], e[16], x[32]; while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); return -1; }
static int sym(const char *name){ int v=sym1("x86mv.sym",name); if(v<0) v=sym1("vk.sym",name); if(v<0){ fprintf(stderr,"no sym %s\n",name); exit(1);} return v; }
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; long n=0; while(z.pc!=0xFFF0){ z80_step(&z); if(++n>5000000L){fprintf(stderr,"run-away pc=%04X\n",z.pc); exit(1);} } }
static void boot(void){ memset(mem,0,sizeof mem); FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,60000,f); fclose(f); f=fopen("vk.bin","rb"); fread(mem+0x7600,1,0x780,f); fclose(f); z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z); }
static int bad;
#define CHECK(c,...) do{ if(!(c)){ printf("실패: " __VA_ARGS__); printf("\n"); bad++; } }while(0)
int main(void){
    int vmask=sym("vmask"), vsc=sym("vsc"), caps=0x718E;
    struct { const char *nm; int lv, v128, mask, best; } M[] = { {"V9938 64KB",1,0,0x01,0}, {"V9938 128KB",1,1,0x03,1}, {"V9958",2,0,0x07,2} };
    for (int i=0;i<3;i++){ boot(); vram128=M[i].v128; z.af.b.h=(uint8_t)M[i].lv; call(sym("vk_mach"));
        printf("%-12s vmask=%02X vsc=%d\n",M[i].nm,mem[vmask],mem[vsc]); CHECK(mem[vmask]==M[i].mask && mem[vsc]==M[i].best,"%s",M[i].nm); }
    /* 선택 목록 sp_scr: 이름 10바이트 단위 / DP_N = 개수 */
    int dpn=sym("DP_N"), dpid=sym("DP_ID"), dpnm=sym("DP_NM"), sel=sym("DP_SEL");
    struct { int mask, caps; int n; const char *names[5]; } L[] = {
        {0x07,0x40,5,{"SCREEN 5","SCREEN 8","SCREEN 12","V9 FAST","V9 SHARP"}}, {0x07,0,3,{"SCREEN 5","SCREEN 8","SCREEN 12"}},
        {0x03,0x40,4,{"SCREEN 5","SCREEN 8","V9 FAST","V9 SHARP"}}, {0x01,0,1,{"SCREEN 5"}} };
    for (int i=0;i<4;i++){ boot(); mem[vmask]=(uint8_t)L[i].mask; mem[caps]=(uint8_t)L[i].caps; mem[vsc]=(uint8_t)(L[i].n>1?1:0); z.af.b.h=0; call(sym("sp_scr"));
        int ok = mem[dpn]==L[i].n; for (int k=0;ok&&k<L[i].n;k++) ok = !strcmp((char*)mem+dpnm+24*k, L[i].names[k]);
        printf("목록 mask=%02X caps=%02X -> %d개 %s\n",L[i].mask,L[i].caps,mem[dpn],ok?"통과":"실패"); CHECK(ok,"목록 %d",i); (void)dpid; (void)sel; }
    puts(bad?"scrlist: 실패 있음":"scrlist: all passed"); return bad;
}
