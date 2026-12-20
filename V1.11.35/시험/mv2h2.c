/* MV2 화면 시험 장치: 진짜 X86MV.COM 의 ui_draw 를 Z80 코어에서 돌려 BUF(패턴 6144 + 색 6144)를 파일로 */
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
static int sym(const char *file, const char *name){ FILE *f=fopen(file,"r"); char l[256], n[64], e[16], x[32]; if(!f){perror(file);exit(1);} while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); fprintf(stderr,"no symbol %s\n",name); exit(1); }
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; long n=0; uint64_t c0=z.cycles; while(z.pc!=0xFFF0){ z80_step(&z); if(++n>200000000L){fprintf(stderr,"runaway %04X\n",z.pc);exit(1);} } fprintf(stderr,"%.1f ms\n",(z.cycles-c0)/3579.545); }
int main(int argc,char**argv){
    /* usage: mv2h frame.bin out.bin cur nframes paused vol_lv */
    FILE *f=fopen("/home/claude/mv32/X86MV.COM","rb"); if(!f||fread(mem+0x100,1,60000,f)<1) return 9; fclose(f);
    f=fopen("/home/claude/mv32/vk.bin","rb"); if(fread(mem+0x7600,1,0x780,f)<1) return 9; fclose(f);
    memcpy(mem+0xB200,mem+sym("/home/claude/mv32/x86mv.sym","fontsrc"),864);
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    uint8_t pal[30]; f=fopen(argv[1],"rb"); if(fread(mem+0x8000,1,12288,f)<12288) return 9; if(fread(pal,1,30,f)<30) return 9; fclose(f); memcpy(mem+0xB000,pal,30);
    { FILE *g=fopen("/home/claude/mv32/X86MVM.OVL","rb"); static uint8_t ov[8192]; size_t n=fread(ov,1,sizeof ov,g); fclose(g); memcpy(mem+0x5000,ov,4096); memcpy(mem+0xCC80,ov+4096,n-4096); }
    int cur=atoi(argv[3]), nf=atoi(argv[4]);
    #define W16(s,v) do{ int a_=sym("/home/claude/mv32/x86mv.sym",s); mem[a_]=(v)&255; mem[a_+1]=((v)>>8)&255; }while(0)
    #define W8(s,v) mem[sym("/home/claude/mv32/x86mv.sym",s)]=(uint8_t)(v)
    W16("cur",cur); W16("nframes",nf); W8("paused",atoi(argv[5])); W8("vol_lv",atoi(argv[6])); W8("ui_vis",1); W8("ov_ok",1); W8("m2_ok",1); W8("ov_on",0); W8("vmode",0); W8("show_fps",0);
    memcpy(mem+0x7F00,"X:\\DEMO\\LIVE.MV2",17); W16("fname",0x7F00);
    memcpy(mem+0xB200,mem+sym("/home/claude/mv32/x86mv.sym","fontsrc"),864);
    call(sym("/home/claude/mv32/x86mv.sym","ui_draw")); if(argc>7){ W16("cur",cur+atoi(argv[7])); call(sym("/home/claude/mv32/x86mv.sym","ui_draw")); }
    f=fopen(argv[2],"wb"); fwrite(mem+0x8000,1,12288,f); fclose(f);
    fprintf(stderr,"ov_on=%d\n",mem[sym("/home/claude/mv32/x86mv.sym","ov_on")]);
    return 0;
}
