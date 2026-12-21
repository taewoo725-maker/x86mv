/* V1.13.10: the MV2 playback bar on the virtual Z80: the real X86MV.COM ui_draw + the M module, SCREEN 2 picture -> PPM.
   usage: mv2bar out.ppm cur nframes paused vol_lv */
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
static int sym(const char *name){ FILE *f=fopen("x86mv.sym","r"); char l[256], n[64], e[16], x[32]; if(!f){perror("sym");exit(1);} while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); fprintf(stderr,"no symbol %s\n",name); exit(1); }
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; long n=0; while(z.pc!=0xFFF0){ z80_step(&z); if(++n>200000000L){fprintf(stderr,"runaway %04X\n",z.pc);exit(1);} } }
static const int P[16][3]={{0,0,0},{0,0,0},{1,4,1},{3,5,3},{0,0,7},{3,3,7},{5,1,1},{0,7,7},{7,1,1},{7,3,3},{6,6,1},{7,7,3},{1,4,1},{6,1,5},{5,5,5},{7,7,7}};
#define W16(s,v) do{ int a_=sym(s); mem[a_]=(v)&255; mem[a_+1]=((v)>>8)&255; }while(0)
#define W8(s,v) mem[sym(s)]=(uint8_t)(v)
int main(int argc,char**argv){
    FILE *f=fopen("X86MV.COM","rb"); if(!f||fread(mem+0x100,1,60000,f)<1) return 9; fclose(f);
    f=fopen("vk.bin","rb"); if(!f||fread(mem+0x7600,1,0x780,f)<1) return 9; fclose(f);
    memcpy(mem+0xB200,mem+sym("fontsrc"),864);
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    /* a picture: stripes in the colours 8, 10, 12, 4, 7 */
    int cols[5]={8,10,12,5,9};
    for(int bank=0;bank<3;bank++) for(int t=0;t<256;t++) for(int r=0;r<8;r++){ int o=bank*2048+t*8+r; mem[0x8000+o]=(t%3==0)?0xF0:0x3C; int c=cols[(t/32+bank)%5]; mem[0x8000+6144+o]=(uint8_t)((c<<4)|((t>>5)%2?1:6)); }
    uint8_t pal[30]; for(int i=1;i<16;i++){ pal[(i-1)*2]=(uint8_t)((P[i][0]<<4)|P[i][2]); pal[(i-1)*2+1]=(uint8_t)P[i][1]; }
    memcpy(mem+0xB000,pal,30);
    { f=fopen("X86MV.OVL","rb"); static uint8_t ov[20480]; size_t n=fread(ov,1,sizeof ov,f); fclose(f); (void)n; memcpy(mem+0x5000,ov+0x2000,4096); memcpy(mem+0xCC80,ov+0x3000,4096); }
    W16("cur",atoi(argv[2])); W16("nframes",atoi(argv[3])); W8("paused",atoi(argv[4])); W8("vol_lv",atoi(argv[5])); W8("ui_vis",1); W8("ov_ok",1); W8("m2_ok",1); W8("ov_on",0); W8("vmode",0); W8("show_fps",0);
    memcpy(mem+0x7F00,"X:\\DEMO\\LIVE.MV2",17); W16("fname",0x7F00);
    memcpy(mem+0xB200,mem+sym("fontsrc"),864);
    call(sym("ui_draw"));
    f=fopen(argv[1],"wb"); fprintf(f,"P6\n256 192\n255\n");
    for(int y=0;y<192;y++) for(int x=0;x<256;x++){ int bank=y>>6; int tile=((y>>3)&7)*32+(x>>3); int o=bank*2048+tile*8+(y&7); int pat=mem[0x8000+o], col=mem[0x8000+6144+o]; int bit=(pat>>(7-(x&7)))&1; int c=bit?(col>>4):(col&15); uint8_t rgb[3]={(uint8_t)(P[c][0]*255/7),(uint8_t)(P[c][1]*255/7),(uint8_t)(P[c][2]*255/7)}; fwrite(rgb,1,3,f); }
    fclose(f); return 0;
}