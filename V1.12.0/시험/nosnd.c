/* V1.11.43: "카트리지 없음" 안내 시험. 목록에서 영상을 고르면(nosnd_note) X86 Multimedia 카트리지도 NAME.MVA 도 없을 때만 목록 아랫줄에 안내를 띄우는지.
   진짜 X86MV.COM + 진짜 목록 모듈(X86MV.OVL 의 UI 부분, 5000h) 기계어를 Z80 코어로 돌림. 가짜 DOS(OPEN/READ/CLOSE), 가짜 카트리지 포트(2Ch-2Fh), 가짜 VDP.
   빌드: gcc -O2 -I<z80.h 폴더> -o nosnd nosnd.c <z80.c 폴더>/z80.c    실행: X86MV.COM x86mv.sym X86MV.OVL 이 있는 폴더에서 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static int u8addr, u8e, retwait, endx = -1; static char cap[200]; static int capn;
static uint8_t mem[65536]; static Z80 z; static uint8_t ovl[16384];
static int cart, mva, handles, vdp_w, mva_open_n; static size_t mpos; static uint8_t mvafile[16+8192]; static size_t csig_i; static const char CSIG[4]={'M','V','S',1};
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; p&=0xFF;
    if(p==0x2C){ csig_i=0; return cart?0x00:0xFF; }
    if(p==0x2D){ return cart?(uint8_t)CSIG[csig_i++&3]:0xFF; }
    if(p==0x99) return 0x00;           /* VDP status: S#2 ready, not busy */
    return 0xFF; }
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; (void)x; p&=0xFF;
    if(p==0x98||p==0x99||p==0x9A||p==0x9B) vdp_w++;
    if(p!=0xFE) return;
    int fn=z.bc.b.l; z.af.b.h=0;
    if(fn==0x43){ char nm[80]; int i=0; while(mem[z.de.w+i]&&i<79){nm[i]=mem[z.de.w+i];i++;} nm[i]=0;
        size_t L=strlen(nm); if(L>4 && !strcmp(nm+L-4,".MVA") && mva){ z.bc.b.h=7; handles++; mva_open_n++; mpos=0; } else z.af.b.h=0xD7; }
    else if(fn==0x48){ size_t want=z.hl.w, left=sizeof mvafile-mpos, n=want<left?want:left; memcpy(mem+z.de.w,mvafile+mpos,n); mpos+=n; z.hl.w=(uint16_t)n; if(n<want) z.af.b.h=0xC7; }
    else if(fn==0x64||fn==0x55||fn==0x49||fn==0x44){ if(fn==0x44) z.af.b.h=0xD7; }   /* the diagnostic build's J:\\LOG logger: not kept here */
    else if(fn==0x45){ handles--; }
    else { fprintf(stderr,"BDOS %02X ?\n",fn); exit(1); }
}
static int sym2(const char *fn, const char *name){ FILE *f=fopen(fn,"r"); char l[256], n[64], e[16], x[32]; while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fprintf(stderr,"no symbol %s in %s\n",name,fn); exit(1); }
static int sym(const char *name){ FILE *f=fopen("x86mv.sym","r"); char l[256], n[64], e[16], x[32]; while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fprintf(stderr,"no symbol %s\n",name); exit(1); }
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; long n=0;
    while(z.pc!=0xFFF0){ if(u8addr && z.pc==u8addr){ int i=0; char s[200]; while(mem[z.hl.w+i]&&i<190){s[i]=mem[z.hl.w+i];i++;} s[i]=0; if(!strncmp(s,"Insert",6)){ strcpy(cap,s); capn=i; retwait=mem[z.sp.w]|(mem[z.sp.w+1]<<8); } } if(retwait && z.pc==u8e){ endx=mem[0x8423]|(mem[0x8424]<<8); retwait=0; } z80_step(&z); ++n; if(n%1500==0){ uint16_t j=(uint16_t)(mem[0xFC9E]|(mem[0xFC9F]<<8)); j++; mem[0xFC9E]=(uint8_t)j; mem[0xFC9F]=(uint8_t)(j>>8); } if(n>60000000L){fprintf(stderr,"runaway %04X\n",z.pc);exit(1);} } }
static int bad;
static void verdict(const char *what, int pass, const char *detail){ printf("%-52s %s  %s\n",what,pass?"통과":"실패",detail); if(!pass) bad++; }
static const char *NOTE="Insert X86 Multimedia cartridge (no sound) / \xEC\x86\x8C\xEB\xA6\xAC \xEC\x97\x86\xEC\x9D\xB4 \xEC\x9E\xAC\xEC\x83\x9D";
static void setup(int ui_ok_v){
    memset(mem,0,sizeof mem);
    FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,60000,f); fclose(f);
    f=fopen("X86MV.OVL","rb"); size_t n=fread(ovl,1,sizeof ovl,f); fclose(f); (void)n;
    memcpy(mem+0x5000,ovl,4096);                      /* the list module, as ui_prep leaves it */
    memcpy(mem+0xB200,mem+sym("fontsrc"),768); memcpy(mem+0xB500,mem+sym("fontwsrc"),96);   /* Galmuri7 6x8 as the program copies it at its start */
    mem[5]=0xC3; mem[6]=0x00; mem[7]=0xFF; mem[0xFF00]=0xD3; mem[0xFF01]=0xFE; mem[0xFF02]=0xC9;
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    memset(mvafile,0,sizeof mvafile); memcpy(mvafile,"MVA1",4); mvafile[4]=1; mvafile[12]=2; mvafile[13]=0x00; mvafile[14]=0x01;
    handles=0; vdp_w=0; mva_open_n=0;
    mem[sym("ui_ok")]=(uint8_t)ui_ok_v; mem[sym("br_on")]=1;
    static const char *fn="C:\\MV\\A.MV2"; memcpy(mem+0x7000,fn,strlen(fn)+1); mem[sym("fname")]=0x00; mem[sym("fname")+1]=0x70;
    mem[sym("br_cnt")]=3; mem[sym("br_sel")]=1; mem[sym("br_top")]=0;
    for(int i=0;i<3;i++){ mem[0x6000+16*i]=2; memcpy(mem+0x6000+16*i+1,"A.MV2",6); }   /* three entries of the list (MV2 files) */
}
int main(void){
    char d[200];
    setup(1); { /* the three glyphs must be in the built-in font of the module */
        int found=0; for(int i=0;i<4096-2;i++){ uint16_t cp=(uint16_t)(ovl[i]|(ovl[i+1]<<8)); if(cp==0xC18C||cp==0xB9AC||cp==0xC5C6) found++; }
        verdict("준비: 목록 모듈의 내장 글꼴에 소·리·없", found>=3, ""); }
    /* A: no cartridge, no MVA */
    u8addr=sym2("s6/s6ui.sym","s6_u8"); u8e=sym2("s6/s6ui.sym","u8_e"); setup(1); cart=0; mva=0; capn=0; call(sym("nosnd_note"));
    snprintf(d,sizeof d,"그려진 안내 %d B, VDP 쓰기 %d, 파일 %d개 열림", capn, vdp_w, handles);
    verdict("A 카트리지 없음 + MVA 없음 → 안내가 목록 아랫줄에", !strcmp(cap,NOTE) && vdp_w>0 && handles==0 && mem[sym("br_note")]==0 && mem[sym("br_note")+1]==0, d);
    uint16_t j1=(uint16_t)(mem[0xFC9E]|(mem[0xFC9F]<<8));
    snprintf(d,sizeof d,"그려진 글자 폭 %d 픽셀 (한도 380 안)", endx);
    verdict("A 안내가 줄 폭(380) 안에 다 들어감", endx>200 && endx<=380, d);
    verdict("A 읽을 시간 약 0.75 초(JIFFY 45 이상) 기다림", j1>=45, "");
    /* B: cartridge present */
    setup(1); cart=1; mva=0; call(sym("nosnd_note"));
    snprintf(d,sizeof d,"VDP 쓰기 %d", vdp_w);
    verdict("B 카트리지 있음 → 안내 없음",  vdp_w==0 && mem[sym("br_note")]==0, d);
    /* C: NAME.MVA present */
    setup(1); cart=0; mva=1; call(sym("nosnd_note"));
    snprintf(d,sizeof d,"MVA 열기 %d회, 남은 핸들 %d, aud_on=%d, VDP 쓰기 %d", mva_open_n, handles, mem[sym("aud_on")], vdp_w);
    verdict("C MVA 있음 → 안내 없음, 시험으로 연 파일은 닫음", mva_open_n==1 && handles==0 && mem[sym("aud_on")]==0 && vdp_w==0, d);
    /* D: the list module is not at 5000h (repeat-all / settings): nothing, and no jump into other code */
    setup(0); cart=0; mva=0; memset(mem+0x5000,0xFF,4096); call(sym("nosnd_note"));
    verdict("D 목록 모듈이 없을 때(ui_ok=0) → 아무것도 안 함", vdp_w==0 && mem[sym("br_note")]==0, "");
    /* E: the note must fit: the copy limit 70 and the note 65 bytes + terminator */
    verdict("E 안내 길이 65 B ≤ 복사 한도 70", (int)strlen(NOTE)==65, "");
    puts(bad?"nosnd: 실패 있음":"nosnd: all passed"); return bad;
}
