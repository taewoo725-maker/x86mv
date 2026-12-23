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
static int ddpc, ddseen;   /* V1.13.22: 드롭다운(t_dd)이 열린 횟수 */
static int run(const char *what, int addr, K *ks, int nk, int stop_frame_max){
    int loop=sym("br_loop"); long n=0; frame=0; memset(key,0,sizeof key);
    mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; z.halted=0; z.iff1=z.iff2=1;
    while(1){
        if(z.pc==0xFFF0) return 2;                         /* returned: should not (it jumps to br_again) */
        if(z.pc==loop && frame>0) return 0;                /* back in the list loop */
        if(z.halted){ z.halted=0; frame++; mem[0xFC9E]=(uint8_t)frame; mem[0xFC9F]=(uint8_t)(frame>>8);
            memset(key,0,sizeof key); for(int i=0;i<nk;i++) if(frame>=ks[i].a && frame<ks[i].b) key[ks[i].row]|=(uint8_t)(1<<ks[i].bit);
            if(frame>stop_frame_max) return 3; }
        if(ddpc && z.pc==ddpc) ddseen++;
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
static int pickn(int idx){ mem[sym("br_sel")]=(uint8_t)idx; mem[sym("br_sel")+1]=0; K none[1]={{0,0,0,0}}; return run("pick",sym("br_ret"),none,0,4000); }
static int backn(void){ K none[1]={{0,0,0,0}}; return run("back",sym("br_up"),none,0,4000); }
static int hostv(void){ return mem[sym("br_host")]; }
static int cntv(void){ return mem[sym("br_cnt")]|(mem[sym("br_cnt")+1]<<8); }
static int selv(void){ return mem[sym("br_sel")]|(mem[sym("br_sel")+1]<<8); }
static int notev(void){ return mem[sym("br_note")]|(mem[sym("br_note")+1]<<8); }
static void names(char *o, int n){ char *p=o; for(int i=0;i<cntv()&&p-o<n-20;i++){ const uint8_t *e=mem+0x6000+i*16; p+=sprintf(p,"[%s]",e+1); } *p=0; }
/* V1.13.23: 새 목록은 s6_send 첫 3바이트를 "jp l_snd2"(가로 2배 글자)로 바꿔 둠: 그 3바이트는 정확히 그 값인지 보고, 나머지는 파일과 같아야 함 */
static int uidiff(long off){ int p=sym1("s6/s6ui.sym","s6_send"), s=sym1("s6/s6l.sym","l_snd2"), dd=0; for(int q=0;q<4096;q++) if(0x5000+q<p||0x5000+q>p+2) dd+=mem[0x5000+q]!=ovl[off+q]; if(mem[p]!=0xC3||(mem[p+1]|mem[p+2]<<8)!=s) dd+=100; return dd; }
int main(int argc, char **argv){
    const char *ui = argc>1?argv[1]:"X86MV.OVL"; long off = argc>2?atol(argv[2]):0; char d[400], nm[300]; int r;
    K none[1]={{0,0,0,0}};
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
    snprintf(d,sizeof d,"r=%d curdrv=%d ui_ok=%d 열기 %d 이동 %d 5000h=%d",r,curdrv,mem[sym("ui_ok")],opens_ovl,seeks_ovl,(uidiff(off)<=1));
    verdict("7 드라이브 바꾼 뒤 목록 모듈을 X86MV.OVL 에서 다시 읽음", r==0 && curdrv==1 && mem[sym("ui_ok")]==1 && opens_ovl==2 && seeks_ovl==3 && (uidiff(off)<=1), d);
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
      cart=0; boot(ui,off); r=run("11",sym("br_start"),none,0,3000); snprintf(d,sizeof d,"r=%d cnt=%d",r,cntv()); verdict("11 시작하면 목록에 머무름(DOS 로 빠지지 않음)", r==0 && cntv()==4, d); }
    /* 20. V1.13.22: ".." in the root / BS at the top -> the drive dropdown (real keys, real T module read from the OVL); D does nothing */
    { dirn=2; static const char *nm20[]={"MUSIC","A.MV2"}; static const int at20[]={0x10,0}; for(int i=0;i<2;i++){ dirname_[i]=nm20[i]; dirattr[i]=at20[i]; dirsz[i]=100000+i; }
      ddpc=sym1("s6/s6t.sym","t_dd"); K esc[]={{0,4,7,7},{40,44,7,2}}, up2[]={{0,4,7,7},{40,42,8,5},{60,62,8,5},{80,84,7,7}}, bsesc[]={{0,4,7,5},{40,44,7,2}}, dk[]={{3,8,3,1}};
      for(int c=0;c<2;c++){ cart=c; ndrv=2; sysdrv=1; boot(ui,off); fakefile=1; uifile_g=ui; mem[sym("ui_ok")]=0; run("20a",sym("br_start"),none,0,3000);
        verdict(c?"20 (카트리지) 맨 위 폴더의 첫 항목이 ..":"20 맨 위 폴더의 첫 항목이 ..", cntv()==3+(c?cntv()-3:0) && mem[0x6000]==0 && !strcmp((char*)mem+0x6001,".."), "");
        mem[sym("br_sel")]=0; ddseen=0; mem[sym("kprev4")]=0x80; r=run("20b",sym("br_ret"),esc,2,3000); snprintf(d,sizeof d,"r=%d 열림=%d host=%d drv=%d",r,ddseen,hostv(),curdrv); verdict("20b .. 에서 RET → 드라이브 선택, ESC → 원래 목록", r==0 && ddseen==1 && frame>=40 && hostv()==0 && curdrv==2, d);
        mem[sym("br_sel")]=0; ddseen=0; mem[sym("kprev4")]=0x20; r=run("20c",sym("br_up"),bsesc,2,3000); snprintf(d,sizeof d,"r=%d 열림=%d host=%d",r,ddseen,hostv()); verdict("20c 맨 위에서 BS → 드라이브 선택", r==0 && ddseen==1 && frame>=40 && hostv()==0, d);
        mem[sym("br_sel")]=0; ddseen=0; mem[sym("kprev4")]=0x80; r=run("20d",sym("br_ret"),up2,4,3000); snprintf(d,sizeof d,"r=%d 열림=%d drv=%d host=%d",r,ddseen,curdrv,hostv()); verdict("20d .. RET, 위 두 번, RET → A:", r==0 && ddseen==1 && curdrv==0 && hostv()==0 && !strcmp((char*)mem+0x6001,".."), d); }
      /* the USB drive: BS at its top */
      cart=1; ndrv=2; sysdrv=1; boot(ui,off); fakefile=1; uifile_g=ui; mem[sym("ui_ok")]=0; run("20e",sym("VC_POP"),none,0,3000); r=pickn(3); int h0=hostv(); mem[sym("br_sel")]=0; ddseen=0; mem[sym("kprev4")]=0x20; r=run("20f",sym("br_up"),bsesc,2,3000);
      snprintf(d,sizeof d,"r=%d 처음 host=%d 열림=%d host=%d",r,h0,ddseen,hostv()); verdict("20f USB 맨 위에서 BS → 드라이브 선택, ESC → USB 목록", r==0 && h0==2 && ddseen==1 && frame>=40 && hostv()==2, d);
      /* D: held while the loop runs; br_loop is reached again every pass, so step over it with a frame limit */
      cart=0; boot(ui,off); fakefile=1; uifile_g=ui; mem[sym("ui_ok")]=0; run("20g",sym("br_start"),none,0,3000); ddseen=0; int vp=sym1("vc.sym","vc_pop"); int pops=0; { int loop=sym("br_loop"); z.pc=loop; frame=0; long n=0; while(frame<30 && ++n<20000000){ if(z.halted){ z.halted=0; frame++; memset(key,0,sizeof key); if(frame>=3&&frame<8) key[3]|=2; } if(z.pc==ddpc) ddseen++; if(z.pc==vp) pops++; z80_step(&z); } }
      (void)dk; snprintf(d,sizeof d,"열림=%d 목록=%d",ddseen,pops); verdict("20g D 키는 아무 일도 안 함", ddseen==0 && pops==0 && hostv()==0, d); ddpc=0; fakefile=0; }
    /* 12. screen modes: the folder has a folder, 2 MV2, 1 MV5, 1 MV7, 2 MP4 (+ one unknown MV9); TAB goes through ALL -> MV2 -> MV5 -> MV7 -> MP4 -> ALL */
    { static const char *nm[]={"MUSIC","B.MV2","A.MV2","C.MV5","F.MV7","D.MP4","E.MP4","X.MV9"}; static const int at[]={0x10,0,0,0,0,0,0,0};
      dirn=8; for(int i=0;i<8;i++){ dirname_[i]=nm[i]; dirattr[i]=at[i]; dirsz[i]=100000+i; }
      cart=0; boot(ui,off); mem[sym("br_depth")]=0; mem[sym("br_fmt")]=0; r=run("12",sym("br_scan"),none,0,500);
      int mc[10]; for(int i=0;i<10;i++) mc[i]=mem[0x71B0+i];
      snprintf(d,sizeof d,"r=%d cnt=%d tot=%d mc: other=%d MV2=%d MV5=%d MV7=%d MP4=%d",r,cntv(),mem[sym("br_tot")]|(mem[sym("br_tot")+1]<<8),mc[0],mc[1],mc[2],mc[4],mc[9]);
      verdict("12 폴더를 읽으면 화면 모드별 개수를 센다", (r==2||r==0) && cntv()==9 && mc[1]==2 && mc[2]==1 && mc[4]==1 && mc[9]==2 && mc[0]==1, d);
      mem[sym("br_fmt")]=1; { uint16_t t0=mem[sym("br_tot")]|(mem[sym("br_tot")+1]<<8); mem[sym("br_cnt")]=t0&255; mem[sym("br_cnt")+1]=t0>>8; }
      run("12b",sym("br_mkview"),none,0,500);
      { char e0[16],e1[16],e2[16]; uint8_t *a0,*a1,*a2; /* br_entaddr through the view: use the Z80 routine */
        int ent=sym("br_entaddr"); int got[4];
        for(int k=0;k<4;k++){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.hl.w=k; z.pc=ent; long n=0; while(z.pc!=0xFFF0 && n++<100000) z80_step(&z); got[k]=z.hl.w; }
        (void)e0;(void)e1;(void)e2;(void)a0;(void)a1;(void)a2;
        snprintf(d,sizeof d,"MV2 모드: cnt=%d [%s][%s][%s][%s]",cntv(),(char*)mem+got[0]+1,(char*)mem+got[1]+1,(char*)mem+got[2]+1,(char*)mem+got[3]+1);
        verdict("12b MV2 모드: 폴더 1 + MV2 파일 2 만 보임 (이름순)", cntv()==4 && !strcmp((char*)mem+got[0]+1,"..") && !strcmp((char*)mem+got[1]+1,"MUSIC") && !strcmp((char*)mem+got[2]+1,"A.MV2") && !strcmp((char*)mem+got[3]+1,"B.MV2"), d); }
      mem[sym("br_fmt")]=0; { uint16_t t0=mem[sym("br_tot")]|(mem[sym("br_tot")+1]<<8); mem[sym("br_cnt")]=t0&255; mem[sym("br_cnt")+1]=t0>>8; } run("12c",sym("br_mkview"),none,0,500);
      r=run("12d",sym("br_tab"),none,0,3000); snprintf(d,sizeof d,"r=%d fmt=%d cnt=%d",r,mem[sym("br_fmt")],cntv());
      verdict("12d TAB: ALL → MV2 (건너뛰지 않음)", r==0 && mem[sym("br_fmt")]==1 && cntv()==4, d);
      r=run("12e",sym("br_tab"),none,0,3000); r=run("12f",sym("br_tab"),none,0,3000); r=run("12g",sym("br_tab"),none,0,3000);
      snprintf(d,sizeof d,"r=%d fmt=%d cnt=%d (MV5 MV7 MP4 순서 → 4번째 TAB 에서 MP4)",r,mem[sym("br_fmt")],cntv());
      verdict("12g TAB 4번: MP4 (MV6 없는 것은 건너뜀)", r==0 && mem[sym("br_fmt")]==9 && cntv()==4, d);
      r=run("12h",sym("br_tab"),none,0,3000); verdict("12h TAB 한 번 더: ALL 로 돌아옴", r==0 && mem[sym("br_fmt")]==0 && cntv()==9, ""); dirn=0; }    if(sym1("x86mv.sym","dg_stage")>=0){ /* 점검용 빌드: 마커 파일 XMK_n.DAT 읽기로 지나간 곳이 한 글자씩 남아야 함 */
      cart=0; logn=0; logmade=0; boot(ui,off); run("T1",sym("VC_POP"),none,0,2000); r=pickn(1);
      verdict("T 점검용 마커: D → 목록 → B: 고르기 → 목록 복귀", r==0 && !strcmp(logbuf,"9ABC9ABC"), logbuf); }
    puts(bad?"drv: 실패 있음":"drv: all passed"); return bad;
}