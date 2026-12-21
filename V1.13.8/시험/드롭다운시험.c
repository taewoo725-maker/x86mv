/* V1.11.49: 목록의 드라이브 선택(D 키 → 드라이브 목록) 시험. 진짜 X86MV.COM + 진짜 목록 모듈 + 진짜 vc 모듈(vc.bin) 기계어를 Z80 코어로 돌리고,
   가짜 DOS(_LOGIN/_CURDRV/_SELDSK/_GETCD/_CHDIR/_FFIRST...) · 가짜 X86 Video 카트리지(포트 24h-27h: USB 드라이브 목록) · 가짜 키보드(PPI)를 붙임.
   D 키(VC_POP)로 드라이브 목록을 만들고(br_host=3), 고르거나(br_ret) 되돌아가서(br_up), 목록으로 되돌아오는지(br_loop 도착), 드라이브가 바뀌었는지, 오류 안내(br_note)가 없는지 본다.
   빌드: gcc -O2 -w -I<z80.h> -o drv drv.c <z80.c>    실행: X86MV.COM x86mv.sym vc.sym vc.bin vk.bin vk.sym s6/s6ui.sym 이 있는 폴더에서, 인자: UI모듈파일 위치(예: X86MV.OVL 0) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536]; static Z80 z; static uint8_t ovl[32768];
static char logbuf[400]; static int logn, logmade;
static int dirn=0, dirpos=0; static const char *dirname_[32]; static int dirattr[32]; static long dirsz[32]; static int nodisk=0; static int cart, ndrv, sysdrv, curdrv, frame, nkeys, loginmask=7, fakefile, opens_ovl, seeks_ovl; static size_t fpos, flen; static uint8_t ovlfile[32768]; static const char *uifile_g; static uint8_t key[16];
static uint8_t resp[256]; static int rn, rp, cmd, pcount; static uint8_t par[300]; static int capsval=0x03, text_cmds;
static int pend3d;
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
    if(p==0x3D) pend3d=1; if(p==0x24){ cmd=x; pcount=0; build(); return; }
    if(p==0x26){ if(pcount<300) par[pcount++]=x; build(); return; }
    if(p!=0xFE) return;
    int fn=z.bc.b.l; z.af.b.h=0;
    switch(fn){
    case 0x18: z.hl.w=(uint16_t)loginmask; break;                       /* _LOGIN: A: B: C: */
    case 0x19: z.af.b.h=(uint8_t)curdrv; break;            /* _CURDRV */
    case 0x0E: curdrv=z.de.b.l; z.af.b.h=3; z.hl.b.l=3; break; /* _SELDSK */
    case 0x59: mem[z.de.w]=0; break;                       /* _GETCD: root */
    case 0x5A: break;                                      /* _CHDIR */
    case 0x40: case 0x41: { if(z.bc.b.l==0x40) dirpos=0; if(dirpos>=dirn){ z.af.b.h=0xD7; break; } uint8_t *f=mem+z.ix.w; memset(f,0,64); f[0]=0xFF; strncpy((char*)f+1,dirname_[dirpos],12); f[14]=dirattr[dirpos]; long sz=dirsz[dirpos]; f[21]=sz&255; f[22]=(sz>>8)&255; f[23]=(sz>>16)&255; f[24]=(sz>>24)&255; dirpos++; z.af.b.h=0; } break;   /* _FFIRST/_FNEXT: the fake folder */
    case 0x6B: { const char *s="H:\\X86MV\\X86MV.COM"; memcpy(mem+z.de.w,s,strlen(s)+1); } break;
    case 0x44: { char nm[80]; int i=0; while(mem[z.de.w+i]&&i<79){nm[i]=mem[z.de.w+i];i++;} nm[i]=0; z.af.b.h=0xD7; } break;
    case 0x49: if(z.bc.b.h==8){ for(int i=0;i<z.hl.w && logn<399;i++) logbuf[logn++]=(char)mem[z.de.w+i]; logbuf[logn]=0; } break;
    case 0x1B: { int dr=z.de.b.l-1; if(nodisk&(1<<dr)){ z.af.b.h=0xFE; } else { z.af.b.h=2; z.de.w=1000; } } break;  /* _ALLOC: drive without disk = error code */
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
        z80_step(&z); if(pend3d){ pend3d=0; /* DEVICE_QUERY: A = question, C = device 1..8, HL = buffer. 1 = hard 255.9M, 2 = empty floppy, 3 = floppy 720K in */ int q=z.af.b.h, d=z.bc.b.l; uint16_t hl=z.hl.w; if(d<1||d>3){ z.af.b.h=2; } else { uint32_t secs= d==1?524000: d==2?0:1440; if(q==2){ uint8_t t[12]={0,0,2,(uint8_t)secs,(uint8_t)(secs>>8),(uint8_t)(secs>>16),(uint8_t)(secs>>24),(uint8_t)(d==1?0:5),0,0,0,0}; if(hl) memcpy(mem+hl,t,12); z.af.b.h=0; } else if(q==4){ z.af.b.h=0; z.bc.b.h= d==2?0:1; } else z.af.b.h=0xFF; } }  if(++n>80000000L){ fprintf(stderr,"%s: runaway pc=%04X\n",what,z.pc); return 4; } }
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
static int pickn(int idx){ mem[sym("br_sel")]=(uint8_t)idx; mem[sym("br_sel")+1]=0; K none[1]={{0,0,0,0}}; return run("pick",sym("br_ret"),none,0,4000); }
static int backn(void){ K none[1]={{0,0,0,0}}; return run("back",sym("br_up"),none,0,4000); }
static int hostv(void){ return mem[sym("br_host")]; }
static int cntv(void){ return mem[sym("br_cnt")]|(mem[sym("br_cnt")+1]<<8); }
static int selv(void){ return mem[sym("br_sel")]|(mem[sym("br_sel")+1]<<8); }
static int notev(void){ return mem[sym("br_note")]|(mem[sym("br_note")+1]<<8); }
static void names(char *o, int n){ char *p=o; for(int i=0;i<cntv()&&p-o<n-20;i++){ const uint8_t *e=mem+0x6000+i*16; p+=sprintf(p,"[%s]",e+1); } *p=0; }
int main(int argc, char **argv){
    const char *ui = argc>1?argv[1]:"X86MV.OVL"; long off = argc>2?atol(argv[2]):0; char d[400], nm[300]; int r;
    K none[1]={{0,0,0,0}};

    { int t_ok_a=sym1("s6/s6ui.sym","t_ok"); K none2[1]={{0,0,0,0}};
      cart=1; ndrv=2; sysdrv=1; boot(ui,off); memcpy(mem+0x4000,ovl+off+0x4000,4096); mem[t_ok_a]=1; curdrv=2;
      r=run("dd0",0x500C,none2,0,40); printf("open: r=%d (3 = still waiting in the dropdown)\n",r); { int b=sym1("s6/s6t.sym","dd_buf"); printf("td_dv=%d dv_i=%d DV_N=%d br_host=%d\n",mem[sym1("s6/s6t.sym","td_dv")],mem[sym1("s6/s6t.sym","dv_i")],mem[0x7000],mem[sym("br_host")]); printf("RB2: "); for(int i=0;i<12;i++) printf("%02X ",mem[0x9200+i]); printf("\n"); for(int i=0;i<4;i++){ printf("item%d: %s\n",i,mem+b); b+=strlen((char*)mem+b)+1; } }
      cart=1; ndrv=2; sysdrv=1; boot(ui,off); memcpy(mem+0x4000,ovl+off+0x4000,4096); mem[t_ok_a]=1; curdrv=2;
      { K ks[]={{3,5,8,6},{8,10,7,7}}; r=run("dd1",0x500C,ks,2,3000); } snprintf(d,sizeof d,"r=%d host=%d vu_cur=%d note=%04X",r,hostv(),mem[sym("vu_cur")],notev());
      verdict("D1 드롭다운: 아래 + ENTER → USB 드라이브", r==0 && hostv()==2 && notev()==0, d);
      cart=1; ndrv=2; sysdrv=1; boot(ui,off); memcpy(mem+0x4000,ovl+off+0x4000,4096); mem[t_ok_a]=1; curdrv=2;
      { K ks[]={{3,5,8,5},{8,10,8,5},{13,15,7,7}}; r=run("dd2",0x500C,ks,3,3000); } snprintf(d,sizeof d,"r=%d host=%d curdrv=%d",r,hostv(),curdrv);
      verdict("D2 드롭다운: 위 위 + ENTER → A:", r==0 && hostv()==0 && curdrv==0, d);
      cart=1; ndrv=2; sysdrv=1; boot(ui,off); memcpy(mem+0x4000,ovl+off+0x4000,4096); mem[t_ok_a]=1; curdrv=2;
      { K ks[]={{3,5,7,2}}; r=run("dd3",0x500C,ks,1,3000); } snprintf(d,sizeof d,"r=%d host=%d curdrv=%d",r,hostv(),curdrv);
      verdict("D3 드롭다운: ESC → 그대로 C: 목록", r==0 && hostv()==0 && curdrv==2, d);
      cart=0; boot(ui,off); memcpy(mem+0x4000,ovl+off+0x4000,4096); mem[t_ok_a]=1; curdrv=2;
      { K ks[]={{3,5,8,6},{8,10,7,7}}; r=run("dd4",0x500C,ks,2,3000); } snprintf(d,sizeof d,"r=%d host=%d curdrv=%d",r,hostv(),curdrv);
      verdict("D4 카트리지 없음: 드롭다운 A: B: C: 에서 아래는 끝 → C: 그대로", r==0 && hostv()==0 && curdrv==2, d);

      cart=0; boot(ui,off); memcpy(mem+0x4000,ovl+off+0x4000,4096); mem[t_ok_a]=1; curdrv=2; mem[sym("vmask")]=7; mem[sym("vsc")]=0; mem[sym("rep")]=0; mem[sym("show_fps")]=0;
      { K ks[]={{3,5,7,7},{8,10,8,6},{13,15,7,7},{18,20,8,6},{23,25,7,7},{28,30,7,2}}; r=run("st1",0x500F,ks,6,3000); } snprintf(d,sizeof d,"r=%d vsc=%d rep=%d fps=%d",r,mem[sym("vsc")],mem[sym("rep")],mem[sym("show_fps")]);
      verdict("S1 설정 드롭다운: ENTER(SCREEN 다음), 아래 ENTER(REPEAT), 아래 ENTER(FPS), ESC", r==0 && mem[sym("vsc")]==1 && mem[sym("rep")]==1 && mem[sym("show_fps")]==1, d);
      printf("bad=%d\n",bad); return bad; }
    /* 1. DOS only: D -> the list shows A: B: C: (C: selected), BS goes back to the folder list of C: */
    cart=0; boot(ui,off); r=run("1",sym("VC_POP"),none,0,2000); names(nm,sizeof nm);
    snprintf(d,sizeof d,"r=%d host=%d n=%d sel=%d %s",r,hostv(),cntv(),selv(),nm);
    verdict("1 DOS 드라이브만: D → 드라이브 목록 A: B: C: (C: 선택)", r==0 && hostv()==3 && cntv()==3 && selv()==2 && !strcmp(nm,"[A:][B:][C:]"), d);
    r=backn(); snprintf(d,sizeof d,"r=%d host=%d curdrv=%d",r,hostv(),curdrv);
    verdict("1b BS → 원래 드라이브(C:)의 폴더 목록으로", r==0 && hostv()==0 && curdrv==2, d);
    /* 3. cartridge with one normal USB and the system USB: A: B: C: + MYUSB (BOOT hidden) */
    cart=1; ndrv=2; sysdrv=1; boot(ui,off); r=run("3",sym("VC_POP"),none,0,3000); names(nm,sizeof nm);
    snprintf(d,sizeof d,"r=%d host=%d n=%d %s",r,hostv(),cntv(),nm);
    verdict("3 카트리지 + USB 2개(시스템 1개): 목록 A: B: C: + USB 이름", r==0 && hostv()==3 && cntv()==4 && !strncmp(nm,"[A:][B:][C:][",13), d);
    r=pickn(3);
    snprintf(d,sizeof d,"r=%d host=%d vu_cur=%d br_note=%04X",r,hostv(),mem[sym("vu_cur")],notev());
    verdict("4 USB 드라이브 고르기(RET)", r==0 && hostv()==2 && notev()==0, d);
    /* 5. cartridge present, back to a DOS drive A: */
    cart=1; ndrv=2; sysdrv=0; boot(ui,off); curdrv=2; run("5a",sym("VC_POP"),none,0,3000); r=pickn(0);
    snprintf(d,sizeof d,"r=%d curdrv=%d host=%d",r,curdrv,hostv());
    verdict("5 카트리지 있는 상태에서 A: 고르기", r==0 && curdrv==0 && hostv()==0, d);
    /* 2b: pick B: */
    cart=0; boot(ui,off); run("2a",sym("VC_POP"),none,0,2000); r=pickn(1);
    snprintf(d,sizeof d,"r=%d curdrv=%d br_note=%04X br_host=%d",r,curdrv,notev(),hostv());
    verdict("2b DOS 드라이브만: B: 고르기", r==0 && curdrv==1 && notev()==0 && hostv()==0, d);
    /* 6. 8 DOS drives + 2 USB */
    cart=1; ndrv=2; sysdrv=0; boot(ui,off); loginmask=0xFF; curdrv=7; r=run("6",sym("VC_POP"),none,0,3000);
    snprintf(d,sizeof d,"r=%d n=%d sel=%d",r,cntv(),selv());
    verdict("6 DOS 8개 + USB(한글 긴 이름): 목록 9개, H: 선택", r==0 && hostv()==3 && cntv()==9 && selv()==7, d);
    sysdrv=1; cart=1; ndrv=3; boot(ui,off); loginmask=0xFF; curdrv=7; mem[sym("vcpres")]=1; r=run("6b",sym("VC_POP"),none,0,3000);
    snprintf(d,sizeof d,"r=%d n=%d (최대 10)",r,cntv());
    verdict("6b DOS 8개 + USB 3개(한글 이름 포함, 시스템 1개 숨김)", r==0 && cntv()==10, d);
    r=pickn(9); snprintf(d,sizeof d,"r=%d host=%d br_note=%04X",r,hostv(),notev());
    verdict("6c 맨 아래(한글 이름 USB) 고르기", r==0 && hostv()==2 && notev()==0, d);
    /* 7. UI module not resident when the drive is picked: the list reads it again from X86MV.OVL (the new loader) */
    cart=0; boot(ui,off); run("7a",sym("VC_POP"),none,0,2000); fakefile=1; opens_ovl=seeks_ovl=0; mem[sym("ui_ok")]=0; uifile_g=ui; r=pickn(1);
    snprintf(d,sizeof d,"r=%d curdrv=%d ui_ok=%d 열기 %d 이동 %d 5000h=%d",r,curdrv,mem[sym("ui_ok")],opens_ovl,seeks_ovl,!memcmp(mem+0x5000,ovl+off,4096));
    verdict("7 드라이브 바꾼 뒤 목록 모듈을 X86MV.OVL 에서 다시 읽음", r==0 && curdrv==1 && mem[sym("ui_ok")]==1 && opens_ovl==2 && seeks_ovl==2 && !memcmp(mem+0x5000,ovl+off,4096), d);
    /* 8. a cartridge that draws the Korean text itself (caps bit 2: TEXT command 30h) */
    capsval=0x07; text_cmds=0;
    cart=1; ndrv=2; sysdrv=0; boot(ui,off); r=run("8",sym("VC_POP"),none,0,3000);
    snprintf(d,sizeof d,"r=%d n=%d TEXT 명령 %d번", r, cntv(), text_cmds);
    verdict("8 카트리지가 한글을 그림(caps 7): 드라이브 목록", r==0 && cntv()==4, d);
    cart=1; ndrv=3; sysdrv=0; boot(ui,off); loginmask=0xFF; curdrv=7; run("8a",sym("VC_POP"),none,0,5000); r=pickn(9);
    snprintf(d,sizeof d,"r=%d host=%d br_note=%04X TEXT %d번",r,hostv(),notev(),text_cmds);
    verdict("8b 같은 카트리지: 한글 이름 USB 고르기", r==0 && hostv()==2 && notev()==0, d);
    capsval=0x03;
    /* 9. the drive list is not drawn twice: D inside it does nothing */
    cart=0; boot(ui,off); run("9a",sym("VC_POP"),none,0,2000); r=run("9",sym("VC_POP"),none,0,2000);
    verdict("9 드라이브 목록에서 D 를 또 눌러도 그대로", r==0 && hostv()==3 && cntv()==3, "");
    /* 10. every DOS drive is listed; an empty one says so when it is entered */
    nodisk=2; cart=0; boot(ui,off); loginmask=7; curdrv=2; r=run("10",sym("VC_POP"),none,0,2000); names(nm,sizeof nm);
    snprintf(d,sizeof d,"r=%d n=%d %s",r,cntv(),nm);
    verdict("10 B: 에 디스크 없음: 그래도 목록에 있음 (A: B: C:)", r==0 && cntv()==3 && !strcmp(nm,"[A:][B:][C:]"), d);
    nodisk=0;
    /* 10b. an empty floppy (the list module marked it in the table at 9040h) is not entered: a note, no SELDSK, back to the drive list */
    cart=0; boot(ui,off); loginmask=7; curdrv=2; run("10b",sym("VC_POP"),none,0,2000); mem[0x9040+1]=1; r=pickn(1);
    snprintf(d,sizeof d,"r=%d curdrv=%d host=%d note=%04X",r,curdrv,hostv(),notev());
    verdict("10b 빈 플로피 B: 고르기: 들어가지 않고 드라이브 목록에 머무름 (SELDSK 안 부름)",r==0 && curdrv==2 && hostv()==3, d); mem[0x9040+1]=0;
    /* 11. start: the browser starts and stays in its key loop (does not fall back to DOS) */
    { dirn=3; static const char *nm3[]={"MUSIC","A.MV2","B.MV5"}; static const int at3[]={0x10,0,0}; for(int i=0;i<3;i++){ dirname_[i]=nm3[i]; dirattr[i]=at3[i]; dirsz[i]=100000+i; }
      cart=0; boot(ui,off); r=run("11",sym("br_start"),none,0,3000); snprintf(d,sizeof d,"r=%d cnt=%d",r,cntv()); verdict("11 시작하면 목록에 머무름(DOS 로 빠지지 않음)", r==0 && cntv()==3, d); }
    /* 12. screen modes: the folder has a folder, 2 MV2, 1 MV5, 1 MV7, 2 MP4 (+ one unknown MV9); TAB goes through ALL -> MV2 -> MV5 -> MV7 -> MP4 -> ALL */
    { static const char *nm[]={"MUSIC","B.MV2","A.MV2","C.MV5","F.MV7","D.MP4","E.MP4","X.MV9"}; static const int at[]={0x10,0,0,0,0,0,0,0};
      dirn=8; for(int i=0;i<8;i++){ dirname_[i]=nm[i]; dirattr[i]=at[i]; dirsz[i]=100000+i; }
      cart=0; boot(ui,off); mem[sym("br_depth")]=0; mem[sym("br_fmt")]=0; r=run("12",sym("br_scan"),none,0,500);
      int mc[10]; for(int i=0;i<10;i++) mc[i]=mem[0x71B0+i];
      snprintf(d,sizeof d,"r=%d cnt=%d tot=%d mc: other=%d MV2=%d MV5=%d MV7=%d MP4=%d",r,cntv(),mem[sym("br_tot")]|(mem[sym("br_tot")+1]<<8),mc[0],mc[1],mc[2],mc[4],mc[9]);
      verdict("12 폴더를 읽으면 화면 모드별 개수를 센다", (r==2||r==0) && cntv()==8 && mc[1]==2 && mc[2]==1 && mc[4]==1 && mc[9]==2 && mc[0]==1, d);
      mem[sym("br_fmt")]=1; { uint16_t t0=mem[sym("br_tot")]|(mem[sym("br_tot")+1]<<8); mem[sym("br_cnt")]=t0&255; mem[sym("br_cnt")+1]=t0>>8; }
      run("12b",sym("br_mkview"),none,0,500);
      { char e0[16],e1[16],e2[16]; uint8_t *a0,*a1,*a2; /* br_entaddr through the view: use the Z80 routine */
        int ent=sym("br_entaddr"); int got[3];
        for(int k=0;k<3;k++){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.hl.w=k; z.pc=ent; long n=0; while(z.pc!=0xFFF0 && n++<100000) z80_step(&z); got[k]=z.hl.w; }
        (void)e0;(void)e1;(void)e2;(void)a0;(void)a1;(void)a2;
        snprintf(d,sizeof d,"MV2 모드: cnt=%d [%s][%s][%s]",cntv(),(char*)mem+got[0]+1,(char*)mem+got[1]+1,(char*)mem+got[2]+1);
        verdict("12b MV2 모드: 폴더 1 + MV2 파일 2 만 보임 (이름순)", cntv()==3 && !strcmp((char*)mem+got[0]+1,"MUSIC") && !strcmp((char*)mem+got[1]+1,"A.MV2") && !strcmp((char*)mem+got[2]+1,"B.MV2"), d); }
      mem[sym("br_fmt")]=0; { uint16_t t0=mem[sym("br_tot")]|(mem[sym("br_tot")+1]<<8); mem[sym("br_cnt")]=t0&255; mem[sym("br_cnt")+1]=t0>>8; } run("12c",sym("br_mkview"),none,0,500);
      r=run("12d",sym("br_tab"),none,0,3000); snprintf(d,sizeof d,"r=%d fmt=%d cnt=%d",r,mem[sym("br_fmt")],cntv());
      verdict("12d TAB: ALL → MV2 (건너뛰지 않음)", r==0 && mem[sym("br_fmt")]==1 && cntv()==3, d);
      r=run("12e",sym("br_tab"),none,0,3000); r=run("12f",sym("br_tab"),none,0,3000); r=run("12g",sym("br_tab"),none,0,3000);
      snprintf(d,sizeof d,"r=%d fmt=%d cnt=%d (MV5 MV7 MP4 순서 → 4번째 TAB 에서 MP4)",r,mem[sym("br_fmt")],cntv());
      verdict("12g TAB 4번: MP4 (MV6 없는 것은 건너뜀)", r==0 && mem[sym("br_fmt")]==9 && cntv()==3, d);
      r=run("12h",sym("br_tab"),none,0,3000); verdict("12h TAB 한 번 더: ALL 로 돌아옴", r==0 && mem[sym("br_fmt")]==0 && cntv()==8, ""); dirn=0; }    if(sym1("x86mv.sym","dg_stage")>=0){ /* 점검용 빌드: 마커 파일 XMK_n.DAT 읽기로 지나간 곳이 한 글자씩 남아야 함 */
      cart=0; logn=0; logmade=0; boot(ui,off); run("T1",sym("VC_POP"),none,0,2000); r=pickn(1);
      verdict("T 점검용 마커: D → 목록 → B: 고르기 → 목록 복귀", r==0 && !strcmp(logbuf,"9ABC9ABC"), logbuf); }
    puts(bad?"drv: 실패 있음":"drv: all passed"); return bad;
}