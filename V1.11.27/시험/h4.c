/* X86MV V1.11.22: the real module code (ui_draw, m8_uidraw, m8_ocache, m8_ovput) on the Z80 core + the emulator's VDP, with a frame of a real MV file */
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
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; p&=0xFF; if(p==0x98) vdp_write_data(&v,x); else if(p==0x99) vdp_write_ctrl(&v,x); else if(p==0x9B) vdp_write_indirect(&v,x); }
static int sym(const char *file, const char *name){ FILE *f=fopen(file,"r"); char l[256], n[64], e[16], x[32]; if(!f){perror(file);exit(1);} while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); fprintf(stderr,"no symbol %s\n",name); exit(1); }
static uint16_t preBC; static FILE *mvf; static long fpos_file; static int bdos_reads, bdos_fail;
static long dirtyhits; static int dirtyaddr=0x5824;
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; z.bc.w=preBC; uint64_t c0=z.cycles; long n=0; while(z.pc!=0xFFF0){ z80_step(&z); if(z.pc==5){ int cc=z.bc.b.l; if(cc==0x48){ int n=z.hl.w; int de=z.de.w; size_t g=fread(mem+de,1,n,mvf); bdos_reads++; z.hl.w=(uint16_t)g; z.af.b.h=0; } else if(cc==0x4A){ long o=(int16_t)z.hl.w; fseek(mvf,o,SEEK_CUR); z.af.b.h=0; } else {z.af.b.h=0;} uint16_t ra=mem[z.sp.w]|mem[z.sp.w+1]<<8; z.sp.w+=2; z.pc=ra; } if(++n>800000000L){fprintf(stderr,"runaway %04X\n",z.pc);exit(1);} } last_cycles=z.cycles-c0; }
static void vaddr(uint32_t a){ vdp_set_reg(&v,14,(uint8_t)(a>>14)); vdp_write_ctrl(&v,(uint8_t)a); vdp_write_ctrl(&v,(uint8_t)(0x40|((a>>8)&0x3F))); }
static void vaddr_r(uint32_t a){ vdp_set_reg(&v,14,(uint8_t)(a>>14)); vdp_write_ctrl(&v,(uint8_t)a); vdp_write_ctrl(&v,(uint8_t)((a>>8)&0x3F)); }
int main(int argc,char**argv){
    char letter=argv[1][0]; const char *path=argv[2]; int frame=atoi(argv[3]); int curv=atoi(argv[4]); int paused=argc>5?atoi(argv[5]):0; const char *out=argc>6?argv[6]:"out";
    const char *pn; int fsz,pic,pal,r0,r25,pm,nch,bcn;
    switch(letter){ case '5': pn="m8_p5"; break; case '6': pn="m8_p6"; break; case '7': pn="m8_p7"; break; case '8': pn="m8_p8"; break; case 'A': pn="m8_pA"; break; case 'B': pn="m8_pB"; break; default: pn="m8_pC"; }
    FILE *f=fopen("X86MV.COM","rb"); if(fread(mem+0x100,1,60000,f)<1) return 9; fclose(f);
    f=fopen("X86MV6.OVL","rb"); if(fread(mem+0x5000,1,4096,f)<1) return 9; fclose(f);
    f=fopen("vk.bin","rb"); if(fread(mem+0x7600,1,0x780,f)<1) return 9; fclose(f);
    memcpy(mem+0xB200,mem+sym("x86mv.sym","fontsrc"),864);
    vdp_init(&v, (letter>='A')?2:1); vdp_reset(&v); v.vram_mask=0x1FFFF;
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    int pb=sym("m6.sym",pn), par=sym("m6.sym","m8_par"), parn=28; memcpy(mem+par,mem+pb,parn);
    nch=mem[par+1]; pm=mem[par+2]; fsz=(mem[par+4]|mem[par+5]<<8); (void)fsz; r0=mem[sym("m6.sym","m8_r0")]; r25=mem[sym("m6.sym","m8_r25")]; bcn=mem[sym("m6.sym","m8_bc")];
    int hp=mem[sym("m6.sym","m8_hp")];
    static const struct { char c; uint32_t fsz,pic,pal; } T[]={{'5',29696,24576,0x6000},{'6',29696,24576,0x6000},{'7',54272,49152,0xC000},{'8',54272,49152,0},{'A',54272,49152,0},{'B',54272,49152,0},{'C',54272,49152,0}};
    uint32_t F=0,P=0,PAL=0; for(int i=0;i<7;i++) if(T[i].c==letter){F=T[i].fsz;P=T[i].pic;PAL=T[i].pal;}
    /* VDP mode like m8_vdp / mv_regs */
    vdp_set_reg(&v,0,r0); vdp_set_reg(&v,1,0x40); vdp_set_reg(&v,2,0x1F); vdp_set_reg(&v,7,0); vdp_set_reg(&v,8,0x02); vdp_set_reg(&v,9,0x80); vdp_set_reg(&v,25,r25);
    static uint8_t fr[65536]; f=fopen(path,"rb"); fseek(f,16384+(long)frame*F,SEEK_SET); if(fread(fr,1,F,f)<F) return 9; fclose(f);
    uint8_t palb[32]={0}; if(PAL){ memcpy(palb,fr+PAL,32); for(int i=0;i<16;i++) vdp_set_pal3(&v,i,(palb[2*i]>>4)&7,palb[2*i+1]&7,palb[2*i]&7); }
    /* the picture into page 1 (the hidden page), like m8_show */
    uint32_t base=(uint32_t)pm*0x4000;
    for(int c=0;c<nch;c++){ vaddr(base+c*0x3000); for(int i=0;i<0x3000;i++) vdp_write_data(&v,fr[c*0x3000+i]); }
    /* module state */
    mem[sym("x86mv.sym","ov_ok")]=1; mem[sym("x86mv.sym","ov_on")]=0; mem[sym("x86mv.sym","paused")]=(uint8_t)paused; mem[sym("x86mv.sym","ui_vis")]=argc>8?atoi(argv[8]):1; mem[sym("x86mv.sym","vol_lv")]=argc>9?atoi(argv[9]):1;
    int cur=sym("x86mv.sym","cur"), nf=sym("x86mv.sym","nframes"); int nfv=(argc>7?atoi(argv[7]):36);
    mem[cur]=curv&255; mem[cur+1]=curv>>8; mem[nf]=nfv&255; mem[nf+1]=nfv>>8;
    mem[sym("m6.sym","m8_fmt")]='6';
    mvf=fopen(path,"rb"); mem[sym("x86mv.sym","handle")]=1;
    int fp=sym("m6.sym","m8_fpos");
    for(int pass=0;pass<3;pass++){
        fseek(mvf,16384+(long)(frame+pass)*F,SEEK_SET); mem[fp]=(frame+pass)&255; mem[fp+1]=(frame+pass)>>8;
        mem[cur]=(curv+pass*15)&255; mem[cur+1]=(curv+pass*15)>>8;
        preBC=frame+pass; call(sym("m6.sym","m8_show")); fprintf(stderr,"pass %d show: carry=%d cycles %.1f ms vcur=%d\n",pass,z.af.b.l&1,last_cycles/3579.545,mem[sym("m6.sym","m8_vcur")]);
        mem[fp]=(frame+pass+1)&255; /* so that the next call seeks */
    }
    int vc=mem[sym("m6.sym","m8_vcur")]; base=(uint32_t)vc*pm*0x4000;
    static uint8_t dump[128*212];
    vaddr_r(base); for(int i=0;i<128*212;i++) dump[i]=vdp_read_data(&v);
    char fnm[256]; snprintf(fnm,sizeof fnm,"%s.bin",out); f=fopen(fnm,"wb"); fwrite(dump,1,128*212,f);
    { uint8_t pl[12]; for(int i=0;i<4;i++){ pl[i*3]=(mem[sym("m6.sym","m8_pal")+2*i]>>4)&7; pl[i*3+1]=mem[sym("m6.sym","m8_pal")+2*i+1]&7; pl[i*3+2]=mem[sym("m6.sym","m8_pal")+2*i]&7; } fwrite(pl,1,12,f); }
    fclose(f); { const char*n[]={"b6_dk","b6_lt","b6_bar","b6_tx"}; for(int i=0;i<4;i++) fprintf(stderr,"%s=%d ",n[i],mem[sym("m6.sym",n[i])]); int sn=sym("m6.sym","b6_sn"); fprintf(stderr,"sn=%d %d %d %d %d %d %d %d\n",mem[sn],mem[sn+1],mem[sn+2],mem[sn+3],mem[sn+4],mem[sn+5],mem[sn+6],mem[sn+7]); int br=sym("m6.sym","b6_br"); fprintf(stderr,"br=%d %d %d %d\n",mem[br],mem[br+1],mem[br+2],mem[br+3]); } return 0; }
