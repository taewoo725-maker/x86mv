/* X86MV V1.11.25 harness: the real SCREEN 6 module (X86MVUI.OVL) on the Z80 core + the emulator's VDP -> a dump of the page */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
#include "vdp.h"
static uint8_t mem[65536]; static VDP v; static Z80 z; static uint64_t last_cycles;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; p&=0xFF; if(p==0x98) return vdp_read_data(&v); if(p==0x99){ vdp_job_run(&v, 1<<20); return vdp_read_status(&v);} return 0xFF; }
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; p&=0xFF; if(p==0x98) vdp_write_data(&v,x); else if(p==0x99) vdp_write_ctrl(&v,x); else if(p==0x9A) vdp_write_palette(&v,x); else if(p==0x9B) vdp_write_indirect(&v,x); }
static int sym(const char *name){ FILE *f=fopen("/home/claude/mvsrc/x86mv.sym","r"); char l[256], n[64], e[16], x[32]; if(!f){perror("sym");exit(1);} while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); fprintf(stderr,"no symbol %s\n",name); exit(1); }
static int msym(const char *name){ FILE *f=fopen("/home/claude/mvsrc/s6/s6ui.sym","r"); char l[256], n[64], e[16], x[32]; if(!f){perror("msym");exit(1);} while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); return -1; }
static int vcsym(const char *name){ FILE *f=fopen("/home/claude/mvsrc/vc.sym","r"); char l[256], n[64], e[16], x[32]; if(!f){perror("vcsym");exit(1);} while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); fprintf(stderr,"no vc symbol %s\n",name); exit(1); }
static int VXC,VXP,VXR,VXS; static uint8_t vxp[256]; static int vxn, vxq, vxc; static uint8_t vxres[2048]; static int vxrn; static int cart_calls;
static void vx_compute(void){ int room=vxp[2], n=vxp[4], used=0, chars=0; const uint8_t *b=vxp+5; while(used<n){ int len=b[used]>=0xE0?3:b[used]>=0xC0?2:1; if((chars+1)*9>room) break; used+=len; chars++; } int w=chars*9, bpr=(w+7)/8; vxrn=0; vxres[vxrn++]=used; vxres[vxrn++]=chars; vxres[vxrn++]=w; vxres[vxrn++]=0; vxres[vxrn++]=9;
  for(int r=0;r<9;r++){ for(int k=0;k<bpr;k++){ uint8_t v=0; for(int bit=0;bit<8;bit++){ int x=k*8+bit; if(x>=w) continue; int cx=x%9; int on=(r>=1&&r<=7)&&(cx<=6)&&(((r==1||r==7)&&1)||cx==0||cx==6||(cx==3&&r==4)); if(on) v|=0x80>>bit; } vxres[vxrn++]=v; } } vxq=0; }
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; uint64_t c0=z.cycles; long n=0;
  while(z.pc!=0xFFF0){ z80_step(&z); if(z.pc==VXC||z.pc==VXP||z.pc==VXR||z.pc==VXS){ if(z.pc==VXC){ vxn=0; vxc=z.af.b.h; cart_calls++; } else if(z.pc==VXP){ vxp[vxn++]=z.af.b.h; } else if(z.pc==VXS){ vx_compute(); z.af.b.h=0; } else { z.af.b.h=vxres[vxq++]; } uint16_t ra=mem[z.sp.w]|mem[z.sp.w+1]<<8; z.sp.w+=2; z.pc=ra; continue; }
    if(z.pc==0x7618){ z.af.b.l|=1; uint16_t ra=mem[z.sp.w]|mem[z.sp.w+1]<<8; z.sp.w+=2; z.pc=ra; continue; }
    if(z.pc==5){ int cc=z.bc.b.l; if(cc==0x19) z.af.b.h=2; else if(cc==0x59){ strcpy((char*)mem+z.de.w,"SCREEN"); z.af.b.h=0; } else z.af.b.h=0; uint16_t ra=mem[z.sp.w]|mem[z.sp.w+1]<<8; z.sp.w+=2; z.pc=ra; } if(++n>400000000L){fprintf(stderr,"runaway %04X\n",z.pc);exit(1);} }
  last_cycles=z.cycles-c0; }
static void w8(const char*n,int val){ mem[sym(n)]=(uint8_t)val; }
static void w16(const char*n,int val){ int a=sym(n); mem[a]=val&255; mem[a+1]=val>>8; }
static void ent(int i,int type,const char*name,int sz){ uint8_t *p=mem+0x6000+i*16; memset(p,0,16); p[0]=type; strncpy((char*)p+1,name,12); p[14]=sz&255; p[15]=sz>>8; }
static void dpname(int i,const char*s){ memset(mem+0x7020+24*i,0,24); strncpy((char*)mem+0x7020+24*i,s,23); }
int main(int argc,char**argv){
    const char *page=argv[1]; const char *out=argc>2?argv[2]:"s6out"; int sel=argc>3?atoi(argv[3]):4; int top=argc>4?atoi(argv[4]):0; int caps=argc>5?atoi(argv[5]):0;
    VXC=vcsym("vx_cmd"); VXP=vcsym("vx_par"); VXR=vcsym("vx_rd"); VXS=vcsym("vx_st");
    FILE *f=fopen("/home/claude/mvsrc/X86MV.COM","rb"); if(!f||fread(mem+0x100,1,60000,f)<1) return 9; fclose(f);
    f=fopen((page[0]=='S'||page[0]=='P'||page[0]=='X')?"/home/claude/mvsrc/X86MVST.OVL":"/home/claude/mvsrc/X86MVUI.OVL","rb"); if(!f||fread(mem+0x5000,1,4096,f)<1) return 9; fclose(f);
    memcpy(mem+0xB200,mem+sym("fontsrc"),864);
    vdp_init(&v,2); vdp_reset(&v); v.vram_mask=0x1FFFF;
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    mem[0x718E]=(uint8_t)caps;
    static const char *nm[]={"..","DEMO","MUSIC","MV5","MV6","MV7","A1.MV2","B2.MP4","C3.MP4","D4.MV5","E5.MV6","F6.MV7","G7.MV8","H8.MVA","I9.MP4","J10.MV2","K11.MVB","L12.MVC","M13.MP4"};
    int N=19; for(int i=0;i<N;i++) ent(i,i==0?0:(i<3?1:2),nm[i],i<3?0:(i*37+3)%900);
    w16("br_cnt",N); w16("br_sel",sel); w16("br_top",top); w8("br_host",0); w8("br_all",0); w16("br_note",0);
    w8("vsc",2); w8("show_fps",0); w8("rep",1); w8("fitm",1); w8("set_sel",argc>6?atoi(argv[6]):0); w8("gen",2); w8("vdplv",2); w8("vmask",0x7F);
    /* drive / SCREEN popup */
    mem[0x7000]=4; mem[0x7001]=0; mem[0x7002]=2;
    int ids[4]={0,2,0x80,0x81}; for(int i=0;i<4;i++) mem[0x7010+i]=ids[i];
    dpname(0,"A:"); dpname(1,"C: Virtual drive"); dpname(2,"Drive 1 USB"); dpname(3,"Drive 2 SD");
    int entry=0x5000;
    if(page[0]=='U') entry=0x5003; else if(page[0]=='D'){ call(0x5000); entry=0x5006; }
    else if(page[0]=='S') entry=0x5009;
    else if(page[0]=='P'){ int it=argc>6?atoi(argv[6]):0; w8("set_sel",it); call(0x5009);
        static const char *sv[]={"SCREEN 5","SCREEN 6","SCREEN 7","SCREEN 8","SCREEN 10","SCREEN 11","SCREEN 12","V9 FAST","V9 SHARP"}; static const char *fit[]={"FILL (CROP)","KEEP RATIO","STRETCH"}; static const char *rp[]={"OFF","ONE","ALL"}; static const char *fp[]={"OFF","ON"};
        int n=it==0?9:it==1?3:it==2?3:2; const char **nm2=it==0?sv:it==1?fit:it==2?rp:fp; mem[0x7000]=n; mem[0x7001]=it==0?3:1; mem[0x7002]=0xFF; for(int i=0;i<n;i++){ mem[0x7010+i]=i|(i==(it==0?2:1)?0x40:0); dpname(i,nm2[i]); } entry=0x5006; }
    if(page[0]=='F'){ for(int it=0;it<4;it++){ w8("set_sel",it); w8("fitm",2); w8("rep",1); w8("show_fps",1); w8("vsc",7); mem[0x718E]=0x40; call(sym("sp_fill")); printf("item %d: n=%d sel=%d ids:",it,mem[0x7000],mem[0x7001]); for(int i=0;i<mem[0x7000];i++) printf(" %02X",mem[0x7010+i]); printf(" names:"); for(int i=0;i<mem[0x7000];i++) printf(" [%s]",mem+0x7020+24*i); printf("\n"); } return 0; }
    if(page[0]=='X'){ call(0x5009); FILE *sf=fopen("/home/claude/mvsrc/s6/s6st.sym","r"); char l[256],n[64],e[16],x[32]; int a=-1; while(fgets(l,sizeof l,sf)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,argv[7])) a=(int)strtol(x,0,16);} fclose(sf); if(a<0){fprintf(stderr,"no sym\n");return 1;} entry=a; }
    call(entry);
    fprintf(stderr,"page %s: %.1f ms cart=%d\n",page,last_cycles/3579.545,cart_calls);
    static uint8_t dump[128*212]; vdp_set_reg(&v,14,0); vdp_write_ctrl(&v,0); vdp_write_ctrl(&v,0);
    for(int i=0;i<128*212;i++) dump[i]=vdp_read_data(&v);
    char fn[256]; snprintf(fn,sizeof fn,"%s.bin",out); f=fopen(fn,"wb"); fwrite(dump,1,sizeof dump,f); uint8_t pal[48]; for(int i=0;i<4;i++) for(int c=0;c<3;c++) pal[i*3+c]=v.palette[i][c]; fwrite(pal,1,12,f); fclose(f);
    (void)msym; return 0; }
