/* 4단계 시험(Z80 쪽): X86MVM.OVL 의 b6_pick 을 무작위 팔레트 300개로 돌려 pick.bin 에 (팔레트 32바이트 + 결과 4바이트) x 300 으로 쓴다.
   빌드: gcc -O2 -I<에뮬레이터>/src -o pickh pickh.c <에뮬레이터>/src/z80.c   실행: 폴더(X86MVM.OVL, mM.sym 있는 곳)에서 ./pickh */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536]; static Z80 z;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; (void)p; return 0xFF; }
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; (void)p; (void)x; }
static int sym(const char *name){ FILE *f=fopen("mM.sym","r"); char l[256], n[64], e[16], x[32]; if(!f){perror("mM.sym");exit(1);} while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fprintf(stderr,"no symbol %s\n",name); exit(1); }
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; long n=0; while(z.pc!=0xFFF0){ z80_step(&z); if(++n>5000000L){fprintf(stderr,"runaway\n");exit(1);} } }
int main(void){
    FILE *f=fopen("X86MVM.OVL","rb"); static uint8_t ov[8192]; size_t n=fread(ov,1,sizeof ov,f); fclose(f);
    memcpy(mem+0x5000,ov,4096); memcpy(mem+0xCC80,ov+4096,n-4096);
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    int pal=sym("m8_pal"), mp=sym("b6_mp"), ispal=sym("pf_ispal"), pick=sym("b6_pick");
    srand(12345); FILE *o=fopen("pick.bin","wb");
    for(int t=0;t<300;t++){
        uint8_t p[32]; for(int k=0;k<16;k++){ int r=rand()&7,g=rand()&7,b=rand()&7; if(t%3==0 && k>0 && k<4){ r=g=b=rand()&1; } p[2*k]=(uint8_t)(r*16+b); p[2*k+1]=(uint8_t)g; }
        memcpy(mem+pal,p,32); mem[ispal]=1; call(pick);
        fwrite(p,1,32,o); fwrite(mem+mp,1,4,o);
    }
    fclose(o); puts("pick.bin 300"); return 0;
}
