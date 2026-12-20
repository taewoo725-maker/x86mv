/* V1.11.43: 목록의 드라이브 선택(D 키 창) 시험. 진짜 X86MV.COM + 진짜 목록 모듈 + 진짜 vc 모듈(vc.bin) 기계어를 Z80 코어로 돌리고,
   가짜 DOS(_LOGIN/_CURDRV/_SELDSK/_GETCD/_CHDIR/_FFIRST...) · 가짜 X86 Video 카트리지(포트 24h-27h: USB 드라이브 목록) · 가짜 키보드(PPI)를 붙임.
   창을 열고(VC_POP) 키 순서(위/아래/RET/ESC)를 넣어, 목록으로 되돌아오는지(br_loop 도착), 드라이브가 바뀌었는지, 오류 안내(br_note)가 없는지 본다.
   빌드: gcc -O2 -w -I<z80.h> -o drv drv.c <z80.c>    실행: X86MV.COM x86mv.sym vc.sym vc.bin vk.bin vk.sym s6/s6ui.sym 이 있는 폴더에서, 인자: UI모듈파일 위치(예: X86MV.OVL 0) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536]; static Z80 z; static uint8_t ovl[16384];
static char logbuf[400]; static int logn, logmade;
static int cart, ndrv, sysdrv, curdrv, frame, nkeys, loginmask=7, fakefile, opens_ovl, seeks_ovl; static size_t fpos, flen; static uint8_t ovlfile[16384]; static const char *uifile_g; static uint8_t key[16];
static uint8_t resp[256]; static int rn, rp, cmd, pcount; static uint8_t par[300]; static int capsval=0x03, text_cmds;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static int ppirow;
static uint8_t ior(void *c, uint16_t p){ (void)c; p&=0xFF;
    if(p==0xA9) return (uint8_t)~key[ppirow];
    if(p==0x24) return cart?0x00:0xFF;
    if(p==0x25) return cart&&rp<rn?resp[rp++]:0;
    if(p==0x26||p==0x27) return 0;
    if(p==0x99) return 0x00;
    return 0xFF; }
static void putr(int b){ resp[rn++]=(uint8_t)b; }
static void build(void){
    rn=rp=0;
    if(cmd==0x01){ putr('X');putr('V');putr('D');putr(1);putr(capsval); }
    else if(cmd==0x20){ putr(1); putr(ndrv); }
    else if(cmd==0x21 && pcount>=1){ int i=par[0]; if(i>=ndrv){ putr(0xFF); } else { putr(0); putr(i+1); putr(i==sysdrv?1:0); const char *nm=i==sysdrv?"BOOT":(i==1?"\xEB\x82\xB4USB\xEB\x93\x9C\xEB\x9D\xBC\xEC\x9D\xB4\xEB\xB8\x8C\xEC\x9D\xB4\xEB\xA6\x84\xEC\x9D\xB4\xEA\xB8\xB8\xEB\x8B\xA4":"MYUSB"); putr((int)strlen(nm)); while(*nm) putr(*nm++); } }
    else if(cmd==0x30){ if(pcount>=5 && pcount>=5+par[4]){ int n=par[4], ch=n/3>0?n/3:1, w=9*ch; if(w>par[2]) w=par[2]; text_cmds++; rn=rp=0; putr(n); putr(ch); putr(w); putr(0); putr(9); int bpr=(w+7)/8; for(int r=0;r<9;r++) for(int b=0;b<bpr;b++) putr(0x55); } }
    else if(cmd==0x24 && pcount>=3){ putr(0);putr(0);putr(0);putr(0); }
    else { putr(0);putr(0);putr(0);putr(0); }
}
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; p&=0xFF;
    if(p==0xAA){ ppirow=x&0x0F; return; }
    if(p==0x24){ cmd=x; pcount=0; build(); return; }
    if(p==0x26){ if(pcount<300) par[pcount++]=x; build(); return; }
    if(p!=0xFE) return;
    int fn=z.bc.b.l; z.af.b.h=0;
    switch(fn){
    case 0x18: z.hl.w=(uint16_t)loginmask; break;                       /* _LOGIN: A: B: C: */
    case 0x19: z.af.b.h=(uint8_t)curdrv; break;            /* _CURDRV */
    case 0x0E: curdrv=z.de.b.l; z.af.b.h=3; z.hl.b.l=3; break; /* _SELDSK */
    case 0x59: mem[z.de.w]=0; break;                       /* _GETCD: root */
    case 0x5A: break;                                      /* _CHDIR */
    case 0x40: case 0x41: z.af.b.h=0xD7; break;            /* _FFIRST/_FNEXT: no (more) files */
    case 0x6B: { const char *s="H:\\X86MV\\X86MV.COM"; memcpy(mem+z.de.w,s,strlen(s)+1); } break;
    case 0x44: { char nm[80]; int i=0; while(mem[z.de.w+i]&&i<79){nm[i]=mem[z.de.w+i];i++;} nm[i]=0; z.af.b.h=0xD7; } break;
    case 0x49: if(z.bc.b.h==8){ for(int i=0;i<z.hl.w && logn<399;i++) logbuf[logn++]=(char)mem[z.de.w+i]; logbuf[logn]=0; } break;
    case 0x55: case 0x64: break;
    case 0x43: { char nm[80]; int i=0; while(mem[z.de.w+i]&&i<79){nm[i]=mem[z.de.w+i];i++;} nm[i]=0; if(!strncmp(nm+1,":XMK_",5) && !strcmp(nm+7,".DAT")){ if(logn<399){ logbuf[logn++]=nm[6]; logbuf[logn]=0; } z.bc.b.h=8; logmade=1; break; } if(fakefile && !strcmp(nm,"H:\\X86MV\\X86MV.OVL")){ z.bc.b.h=5; fpos=0; opens_ovl++; } else z.af.b.h=0xD7; } break;
    case 0x4A: if(z.bc.b.h==8) break; fpos=((size_t)z.de.w<<16)|z.hl.w; seeks_ovl++; break;
    case 0x48: if(z.bc.b.h==8){ mem[z.de.w]=0x2E; z.hl.w=1; break; } { size_t want=z.hl.w, left=fpos<flen?flen-fpos:0, n=want<left?want:left; memcpy(mem+z.de.w,ovlfile+fpos,n); fpos+=n; z.hl.w=(uint16_t)n; if(n<want) z.af.b.h=0xC7; } break;
    case 0x45: case 0x09: break;
    default: fprintf(stderr,"BDOS %02X ?\n",fn); break; }
}
static int sym1(const char *fn, const char *name){ FILE *f=fopen(fn,"r"); if(!f) return -1; char l[256], n[64], e[16], x[32]; while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); return -1; }
static int sym(const char *name){ int v=sym1("x86mv.sym",name); if(v<0) v=sym1("vc.sym",name); if(v<0) v=sym1("vk.sym",name); if(v<0){ fprintf(stderr,"no symbol %s\n",name); exit(1);} return v; }
/* keys: script of (frame_from, frame_to, row, bit) */
typedef struct { int a, b, row, bit; } K;
static int run(const char *what, int addr, K *ks, int nk, int stop_frame_max){
    int loop=sym("br_loop"); long n=0; frame=0; memset(key,0,sizeof key);
    mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; z.halted=0; z.iff1=z.iff2=1;
    while(1){
        if(z.pc==0xFFF0) return 2;                         /* returned: should not (it jumps to br_again) */
        if(z.pc==loop && frame>0) return 0;                /* back in the list loop */
        if(z.halted){ z.halted=0; frame++; mem[0xFC9E]=(uint8_t)frame; mem[0xFC9F]=(uint8_t)(frame>>8);
            memset(key,0,sizeof key); for(int i=0;i<nk;i++) if(frame>=ks[i].a && frame<ks[i].b) key[ks[i].row]|=(uint8_t)(1<<ks[i].bit);
            if(frame>stop_frame_max) return 3; }
        z80_step(&z); if(++n>80000000L){ fprintf(stderr,"%s: runaway pc=%04X\n",what,z.pc); return 4; } }
}
static void boot(const char *uifile, long uioff){
    memset(mem,0,sizeof mem);
    FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,60000,f); fclose(f);
    f=fopen(uifile,"rb"); size_t n=fread(ovl,1,sizeof ovl,f); fclose(f); (void)n; memcpy(mem+0x5000,ovl+uioff,4096);
    f=fopen("vc.bin","rb"); fread(mem+0xB560,1,0xAA0,f); fclose(f);
    f=fopen("vk.bin","rb"); fread(mem+0x7600,1,0x780,f); fclose(f);
    memcpy(mem+0xB200,mem+sym("fontsrc"),768); memcpy(mem+0xB500,mem+sym("fontwsrc"),96);
    mem[5]=0xC3; mem[6]=0x00; mem[7]=0xFF; mem[0xFF00]=0xD3; mem[0xFF01]=0xFE; mem[0xFF02]=0xC9;
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    mem[0x0038]=0xC9; memcpy(ovlfile,ovl,sizeof ovl); flen=sizeof ovl; fakefile=0; opens_ovl=seeks_ovl=0; loginmask=7;
    mem[sym("ui_ok")]=1; mem[sym("br_on")]=1; mem[sym("sp0")]=0xF0; mem[sym("sp0")+1]=0xEF;
    mem[sym("br_cnt")]=0; mem[sym("br_host")]=0; mem[sym("ov_ok")]=1;
    curdrv=2; rn=rp=0;
    if(cart){ z.pc=0xB560; /* VC_DETECT */ { int save=z.pc; (void)save; }
        mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; long k=0; while(z.pc!=0xFFF0 && k<1000000){ z80_step(&z); k++; }
        mem[sym("vcpres")]=(uint8_t)((z.af.b.l&1)?0:1); }
}
static int bad;

static void verdict(const char *what, int pass, const char *detail){ printf("%-58s %s  %s\n",what,pass?"통과":"실패",detail); if(!pass) bad++; }
int main(int argc, char **argv){
    const char *ui = argc>1?argv[1]:"X86MV.OVL"; long off = argc>2?atol(argv[2]):0; char d[200]; int r;
    /* row 8: UP bit5, DOWN bit6; row 7: RET bit7, ESC bit2, BS bit5 */
    K esc[]   = { {30,36,7,2} };
    K d2_ret[] = { {30,36,8,6}, {50,56,8,6}, {70,76,7,7} };           /* DOWN DOWN RET */
    K d3_ret[] = { {30,36,8,6}, {50,56,8,6}, {70,76,8,6}, {90,96,7,7} };
    /* 1. DOS only: popup open, ESC */
    cart=0; boot(ui,off); r=run("1",sym("VC_POP"),esc,1,2000);
    verdict("1 DOS 드라이브만: 창 열고 ESC → 목록으로", r==0, "");
    /* 3. cartridge with one normal USB and the system USB: popup shows A: B: C: + MYUSB (BOOT hidden) */
    cart=1; ndrv=2; sysdrv=0; boot(ui,off); r=run("3",sym("VC_POP"),esc,1,3000);
    snprintf(d,sizeof d,"r=%d dp_n=%d", r, mem[sym("dp_n")]);
    verdict("3 카트리지 + USB 2개(시스템 1개): 창 열고 ESC", r==0 && mem[sym("dp_n")]==4, d);
    cart=1; ndrv=2; sysdrv=0; boot(ui,off); r=run("4",sym("VC_POP"),d3_ret,4,4000);
    snprintf(d,sizeof d,"r=%d br_host=%d vu_cur=%d br_note=%04X dp_n=%d",r,mem[sym("br_host")],mem[sym("vu_cur")],mem[sym("br_note")]|(mem[sym("br_note")+1]<<8),mem[sym("dp_n")]);
    verdict("4 USB 드라이브로 들어가기(아래 3번 + RET)", r==0 && mem[sym("br_host")]==2 && (mem[sym("br_note")]|mem[sym("br_note")+1])==0, d);
    /* 5. USB present, then back to a DOS drive: UP... (DOWN from C: stays?) use UP UP UP RET -> A: */
    K up3[] = { {30,36,8,5}, {50,56,8,5}, {70,76,8,5}, {90,96,8,5}, {110,116,7,7} };
    cart=1; ndrv=2; sysdrv=0; boot(ui,off); mem[sym("br_host")]=0; curdrv=2; r=run("5",sym("VC_POP"),up3,5,4000);
    snprintf(d,sizeof d,"r=%d curdrv=%d br_host=%d",r,curdrv,mem[sym("br_host")]);
    verdict("5 카트리지 있는 상태에서 위로 올라가 A: 로", r==0 && curdrv==0, d);
    /* 2b: UP RET -> B: (the C: entry is the last one, DOWN does not move) */
    K up_ret[] = { {30,36,8,5}, {60,66,7,7} };
    cart=0; boot(ui,off); r=run("2b",sym("VC_POP"),up_ret,2,2000);
    snprintf(d,sizeof d,"r=%d curdrv=%d br_note=%04X br_host=%d",r,curdrv,mem[sym("br_note")]|(mem[sym("br_note")+1]<<8),mem[sym("br_host")]);
    verdict("2b DOS 드라이브만: 위+RET → B: 드라이브로", r==0 && curdrv==1 && (mem[sym("br_note")]|mem[sym("br_note")+1])==0 && mem[sym("br_host")]==0, d);
    /* 6. 8 DOS drives + 2 USB (one with a long Korean name): popup, ESC */
    cart=1; ndrv=2; sysdrv=0; boot(ui,off); loginmask=0xFF; curdrv=7; r=run("6",sym("VC_POP"),esc,1,3000);
    snprintf(d,sizeof d,"r=%d dp_n=%d", r, mem[sym("dp_n")]);
    verdict("6 DOS 8개 + USB(한글 긴 이름) : 창 열고 ESC", r==0 && mem[sym("dp_n")]==9, d);
    sysdrv=1; cart=1; ndrv=3; boot(ui,off); loginmask=0xFF; curdrv=7; mem[sym("vcpres")]=1; r=run("6b",sym("VC_POP"),esc,1,3000);
    snprintf(d,sizeof d,"r=%d dp_n=%d (최대 10)", r, mem[sym("dp_n")]);
    verdict("6b DOS 8개 + USB 3개(한글 이름 포함, 시스템 1개 숨김)", r==0 && mem[sym("dp_n")]==10, d);
    /* 7. UI module not resident (ui_ok=0): after the drive change the list reloads it from X86MV.OVL (the new loader) */
    { K k7[]={ {30,36,8,5}, {60,66,7,7} };
      cart=0; boot(ui,off); fakefile=1; mem[sym("ui_ok")]=0; uifile_g=ui; r=run("7",sym("VC_POP"),k7,2,3000);
      snprintf(d,sizeof d,"r=%d curdrv=%d ui_ok=%d 열기 %d 이동 %d 5000h=%d",r,curdrv,mem[sym("ui_ok")],opens_ovl,seeks_ovl,!memcmp(mem+0x5000,ovl+off,4096));
      verdict("7 드라이브 바꾼 뒤 목록 모듈을 X86MV.OVL 에서 다시 읽음", r==0 && curdrv==1 && mem[sym("ui_ok")]==1 && opens_ovl==1 && seeks_ovl==1 && !memcmp(mem+0x5000,ovl+off,4096), d); }
    /* 8. the same with a cartridge that draws the Korean text itself (caps bit 2: TEXT command 30h) */
    capsval=0x07; text_cmds=0;
    cart=1; ndrv=2; sysdrv=0; boot(ui,off); r=run("8",sym("VC_POP"),esc,1,3000);
    snprintf(d,sizeof d,"r=%d dp_n=%d TEXT 명령 %d번", r, mem[sym("dp_n")], text_cmds);
    verdict("8 카트리지가 한글을 그림(caps 7): 창 열고 ESC", r==0 && mem[sym("dp_n")]==4, d);
    cart=1; ndrv=3; sysdrv=0; boot(ui,off); loginmask=0xFF; curdrv=7; r=run("8b",sym("VC_POP"),d3_ret,4,5000);
    snprintf(d,sizeof d,"r=%d br_host=%d br_note=%04X TEXT %d번",r,mem[sym("br_host")],mem[sym("br_note")]|(mem[sym("br_note")+1]<<8),text_cmds);
    verdict("8b 같은 카트리지: DOS 8개 + USB(한글 이름)에서 선택", r==0, d);
    capsval=0x03;
    if(sym1("x86mv.sym","dg_stage")>=0){ /* 점검용 빌드: J:\LOG\마커 파일 XMK_n.DAT 읽기로 지나간 곳이 한 글자씩 남아야 함 */
      cart=0; logn=0; logmade=0; boot(ui,off); r=run("T",sym("VC_POP"),up_ret,2,2000);
      verdict("T 점검용 J:\\LOG\\X86MV.LOG: 창 열기 → B: 선택 → 목록 복귀", r==0 && !strcmp(logbuf,"12343456IJ79ABC"), logbuf); }
    puts(bad?"drv: 실패 있음":"drv: all passed"); return bad;
}
