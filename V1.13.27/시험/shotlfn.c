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
static int dirn=0, dirpos=0; static const char *dirname_[32]; static int dirattr[32]; static long dirsz[32]; static int nodisk=0; static int cart, ndrv, sysdrv, curdrv, frame, nkeys, loginmask=7, fakefile, opens_ovl, seeks_ovl; static size_t fpos, flen; static uint8_t ovlfile[32768]; static const char *uifile_g; static uint8_t key[16]; static uint8_t *mfile; static size_t mlen, mpos; static int curh;
static uint8_t resp[5400]; static uint8_t colpic[5184]; static int fmtok,colreq; static int rn, rp, cmd, pcount; static uint8_t par[300]; static int capsval=0x07, text_cmds;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static int ppirow;
static uint8_t vram[131072]; static uint8_t vreg[64]; static int vstate=0, vlow, vaddr; static uint8_t pal[16][3]; static int pidx, pphase, pfirst;
static int tr=0; static void vdp_cmd(void){ if(!(vreg[40]|(vreg[41]&1))) { vreg[41]=2; } if(tr) fprintf(stderr,"cmd %X dx=%d dy=%d nx=%d ny=%d col=%d\n",vreg[46]>>4,vreg[36]|((vreg[37]&1)<<8),vreg[38]|((vreg[39]&3)<<8),vreg[40]|((vreg[41]&1)<<8),vreg[42]|((vreg[43]&3)<<8),vreg[44]); int cmd=vreg[46]>>4; int dx=vreg[36]|((vreg[37]&1)<<8), dy=vreg[38]|((vreg[39]&3)<<8), nx=vreg[40]|((vreg[41]&3)<<8), ny=vreg[42]|((vreg[43]&3)<<8);
  if(cmd==0xC){ for(int y=0;y<ny;y++) for(int xx=0;xx<nx;xx+=2){ int a=((dy+y)*256+(dx+xx)/2)&0x1FFFF; vram[a]=vreg[44]; } }
  else if(cmd==0x8){ int c=vreg[44]&15; for(int y=0;y<ny;y++) for(int xx=0;xx<nx;xx++){ int px=dx+xx; int a=((dy+y)*256+px/2)&0x1FFFF; int sh=(px&1)?0:4; vram[a]=(vram[a]&~(15<<sh))|(c<<sh); } }
  else if(cmd==0xD){ int sx=vreg[32]|((vreg[33]&1)<<8), sy=vreg[34]|((vreg[35]&3)<<8); for(int y=0;y<ny;y++) for(int xx=0;xx<nx;xx+=2){ int yy=(vreg[45]&8)?-y:y; int sa=((sy+yy)*256+(sx+xx)/2)&0x1FFFF, da=((dy+yy)*256+(dx+xx)/2)&0x1FFFF; vram[da]=vram[sa]; } } }
static void vdp_reg(int r,int v){ vreg[r&63]=(uint8_t)v; if(r==46) vdp_cmd(); if(r==16){ pidx=v&15; pphase=0; } }
static int ar=0;
static void vdp_w99(uint8_t b){ if(!vstate){ vlow=b; vstate=1; } else { vstate=0; if(b&0x80){ int r=b&0x3F; if(r==17) ar=vlow&0x3F; vdp_reg(r,vlow); } else { vaddr=(((vreg[14]&7)<<14)|((b&0x3F)<<8)|vlow); } } }
static void vdp_w9b(uint8_t b){ vdp_reg(ar,b); ar=(ar+1)&0x3F; }
static void vdp_w98(uint8_t b){ vram[vaddr&0x1FFFF]=b; vaddr=(vaddr+1)&0x1FFFF; }
static void vdp_w9a(uint8_t b){ if(!pphase){ pfirst=b; pphase=1; } else { pal[pidx][0]=(pfirst>>4)&7; pal[pidx][2]=pfirst&7; pal[pidx][1]=b&7; pidx=(pidx+1)&15; pphase=0; } }
static int sc,idp,lm,ln,up,un; static char lp[100]; static uint8_t ub[200]; static const char *CWD="______~2"; static int texts;
static const char *look(const char*p){ if(strstr(p,"______~1.MP4")) return "\xEC\x95\x84\xEA\xB8\xB0\xEA\xB3\xB5\xEB\xA3\xA1\xEB\x91\x98\xEB\xA6\xAC_720p.mp4"; if(strstr(p,"CLIPAA~1.MP4")) return "연애의 발견 1화.mp4"; if(strstr(p,"CLIPAA~2.MP4")) return "연애의 발견.E01.140818.HDTV.H264.720p-WITH.mp4"; if(strstr(p,"CONCER~1.MP4")) return "가나다라마바사아자차카타파하가나다라마바사아자차카타파하가나다.mp4"; if(!strcmp(p,"C:\\______~2")) return "\xEC\x98\x81\xED\x99\x94 \xEB\xAA\xA8\xEC\x9D\x8C"; return ""; }
static int t31,tab,tbusy=-1,thcaps=9,tlen=12; static int frame;
static uint8_t ior(void *c, uint16_t p){ (void)c; p&=0xFF; if(p==0x2D){ if(sc==0) return idp<6?(uint8_t)"MVS\1\x1F\3"[idp++]:0; if(sc==13) return up<=un?ub[up++]:0; return 0; }
    if(p==0xA9) return (uint8_t)~key[ppirow];
    if(p==0x24){ if(cart&&tbusy>=0) return frame-tbusy>=tlen?0x80:1; return cart?0x00:0xFF; }
    if(p==0x25) return cart&&rp<rn?resp[rp++]:0;
    if(p==0x26||p==0x27) return 0;
    if(p==0x99) return 0x00;
    return 0xFF; }
static void putr(int b){ resp[rn++]=(uint8_t)b; }
static void build(void){
    rn=rp=0;
    if(cmd==0x01){ putr('X');putr('V');putr('D');putr(1);putr(capsval); }
    else if(cmd==0x02){ putr('E');putr('X');putr(1);putr(thcaps);putr(112);putr(32);putr(0x1B); }
    else if(cmd==0x34){ if(pcount==34){ static const uint8_t w[]={192,54,2,1,0x77,7}; fmtok=!memcmp(par,w,6)&&par[2+26]==0x31&&par[2+27]==2; } }
    else if(cmd==0x32&&(thcaps&16)){ putr(fmtok&&colreq?0:6);putr(0);putr(7); for(int i=0;i<5184;i++) putr(colpic[i]); }
    else if(cmd==0x32){ putr(0);putr(0);putr(7); for(int y=0;y<32;y++) for(int x=0;x<112;x+=2){ int v[2]; for(int k=0;k<2;k++){ int X=x+k,dx=X-80,dy=(y-10)*2; v[k]=dx*dx+dy*dy<150?15:y>22?3+(X/8+y)%3:5+X/20; } putr(v[0]<<4|v[1]); } }
    else if(cmd==0x20){ putr(1); putr(ndrv); }
    else if(cmd==0x21 && pcount>=1){ int i=par[0]; if(i>=ndrv){ putr(0xFF); } else { putr(0); putr(i+1); putr(i==sysdrv?1:0); const char *nm=i==sysdrv?"BOOT":(i==1?"\xEB\x82\xB4USB\xEB\x93\x9C\xEB\x9D\xBC\xEC\x9D\xB4\xEB\xB8\x8C\xEC\x9D\xB4\xEB\xA6\x84\xEC\x9D\xB4\xEA\xB8\xB8\xEB\x8B\xA4":"MYUSB"); putr((int)strlen(nm)); while(*nm) putr(*nm++); } }
    else if(cmd==0x30){ if(pcount>=5 && pcount>=5+par[4]){ int n=par[4], ch=n/3>0?n/3:1, w=9*ch; if(w>par[2]) w=par[2]; text_cmds++; rn=rp=0; putr(n); putr(ch); putr(w); putr(0); putr(9); int bpr=(w+7)/8; for(int r=0;r<9;r++) for(int b=0;b<bpr;b++){ int v=0; for(int x=0;x<8;x++){ int q=(b*8+x)%9; if(q<7&&(b*8+x)<w&&(r==0||r==8||q==0||q==6||r==4)) v|=0x80>>x; } putr(v); } } }
    else if(cmd==0x24 && pcount>=3){ putr(0);putr(0);putr(0);putr(0); }
    else { putr(0);putr(0);putr(0);putr(0); }
}
static int pend3d;
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; p&=0xFF; if(p==0x3D) pend3d=1;
    if(p==0x2C){ sc=x; idp=0; if(x==7){ lm=1; ln=0; } if(x==13){ lp[ln]=0; const char*l=look(lp); un=strlen(l); ub[0]=un; memcpy(ub+1,l,un); up=0; } return; }
    if(p==0x2D){ if(lm){ if(!x||ln>=79) lm=0; else lp[ln++]=x; } return; }
    if(p==0xAA){ ppirow=x&0x0F; return; }
    if(p==0x99){ vdp_w99(x); return; } if(p==0x98){ vdp_w98(x); return; } if(p==0x9A){ vdp_w9a(x); return; } if(p==0x9B){ vdp_w9b(x); return; }
    if(p==0x24){ cmd=x; pcount=0; if(x==0x31){ t31++; tbusy=frame; } if(x==0x33){ tab++; tbusy=-1; } build(); if(x==0x32) tbusy=-1; return; }
    if(p==0x26){ if(pcount<300) par[pcount++]=x; if(cmd==0x31&&pcount==6) colreq=par[5]==4; build(); return; }
    if(p!=0xFE) return;
    int fn=z.bc.b.l, reqa=z.af.b.h; z.af.b.h=0;
    switch(fn){
    case 0x18: z.hl.w=(uint16_t)loginmask; break;                       /* _LOGIN: A: B: C: */
    case 0x19: z.af.b.h=(uint8_t)curdrv; break;            /* _CURDRV */
    case 0x0E: curdrv=z.de.b.l; z.af.b.h=3; z.hl.b.l=3; break; /* _SELDSK */
    case 0x59: strcpy((char*)mem+z.de.w,CWD); break;                       /* _GETCD: root */
    case 0x5A: break;                                      /* _CHDIR */
    case 0x40: case 0x41: { if(z.bc.b.l==0x40) dirpos=0; if(dirpos>=dirn){ z.af.b.h=0xD7; break; } uint8_t *f=mem+z.ix.w; memset(f,0,64); f[0]=0xFF; strncpy((char*)f+1,dirname_[dirpos],12); f[14]=dirattr[dirpos]; long sz=dirsz[dirpos]; f[21]=sz&255; f[22]=(sz>>8)&255; f[23]=(sz>>16)&255; f[24]=(sz>>24)&255; f[17]=0x97; f[18]=0x5D; dirpos++; z.af.b.h=0; } break;   /* _FFIRST/_FNEXT: the fake folder */
    case 0x6B: { const char *s="H:\\X86MV\\X86MV.COM"; memcpy(mem+z.de.w,s,strlen(s)+1); } break;
    case 0x44: { char nm[80]; int i=0; while(mem[z.de.w+i]&&i<79){nm[i]=mem[z.de.w+i];i++;} nm[i]=0; z.af.b.h=0xD7; } break;
    case 0x49: if(z.bc.b.h==8){ for(int i=0;i<z.hl.w && logn<399;i++) logbuf[logn++]=(char)mem[z.de.w+i]; logbuf[logn]=0; } break;
    case 0x1B: { int dr=z.de.b.l-1; if(nodisk&(1<<dr)){ z.af.b.h=0xFE; } else { z.af.b.h=2; z.de.w=1000; } } break;  /* _ALLOC: drive without disk = error code */
    case 0x55: case 0x64: break;
    case 0x43: { char nm[80]; int i=0; while(mem[z.de.w+i]&&i<79){nm[i]=mem[z.de.w+i];i++;} nm[i]=0; if(!strncmp(nm+1,":XMK_",5) && !strcmp(nm+7,".DAT")){ if(logn<399){ logbuf[logn++]=nm[6]; logbuf[logn]=0; } z.bc.b.h=8; logmade=1; break; } if(fakefile && !strcmp(nm,"H:\\X86MV\\X86MV.OVL")){ z.bc.b.h=5; fpos=0; opens_ovl++; } else { char pth[120]; snprintf(pth,sizeof pth,"mv/%s",nm); FILE *mf=fopen(pth,"rb"); if(mf){ fseek(mf,0,SEEK_END); mlen=ftell(mf); fseek(mf,0,SEEK_SET); free(mfile); mfile=malloc(mlen); fread(mfile,1,mlen,mf); fclose(mf); mpos=0; z.bc.b.h=6; } else z.af.b.h=0xD7; } } break;
    case 0x4A: if(z.bc.b.h==8) break; if(z.bc.b.h==6){ if(reqa==2){ mpos=mlen; z.de.w=(uint16_t)(mlen>>16); z.hl.w=(uint16_t)mlen; } else { mpos=((size_t)z.de.w<<16)|z.hl.w; } z.af.b.h=0; break; } fpos=((size_t)z.de.w<<16)|z.hl.w; seeks_ovl++; break;
    case 0x48: if(z.bc.b.h==6){ size_t want=z.hl.w, left=mpos<mlen?mlen-mpos:0, n=want<left?want:left; memcpy(mem+z.de.w,mfile+mpos,n); mpos+=n; z.hl.w=(uint16_t)n; break; } if(z.bc.b.h==8){ mem[z.de.w]=0x2E; z.hl.w=1; break; } { size_t want=z.hl.w, left=fpos<flen?flen-fpos:0, n=want<left?want:left; memcpy(mem+z.de.w,ovlfile+fpos,n); fpos+=n; z.hl.w=(uint16_t)n; if(n<want) z.af.b.h=0xC7; } break;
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
        z80_step(&z); if(pend3d){ pend3d=0; /* DEVICE_QUERY: A = question, C = device 1..8, HL = buffer. 1 = hard 255.9M, 2 = empty floppy, 3 = floppy 720K in */ int q=z.af.b.h, d=z.bc.b.l; uint16_t hl=z.hl.w; if(d<1||d>3){ z.af.b.h=2; } else { uint32_t secs= d==1?524000: d==2?0:1440; if(q==2){ uint8_t t[12]={0,0,2,(uint8_t)secs,(uint8_t)(secs>>8),(uint8_t)(secs>>16),(uint8_t)(secs>>24),(uint8_t)(d==1?0:5),0,0,0,0}; if(hl) memcpy(mem+hl,t,12); z.af.b.h=0; } else if(q==4){ z.af.b.h=0; z.bc.b.h= d==2?0:1; } else z.af.b.h=0xFF; } } if(++n>80000000L){ fprintf(stderr,"%s: runaway pc=%04X\n",what,z.pc); return 4; } }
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
/* V1.13.25: 목록 고리(br_loop)를 n 프레임 돌림. 프레임은 시간(59659 클록)으로 넘어감 → 그림을 만드는 도중에도 키가 눌림. ks = 누르는 키 */
static void loopn(int n,K*ks,int nk){ mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=sym("br_loop"); z.halted=0; frame=0; memset(key,0,sizeof key); uint64_t nx=z.cycles+59659;
  while(frame<n){ if(z.cycles>=nx||z.halted){ if(z.halted&&z.cycles<nx) z.cycles=nx; nx+=59659; z.halted=0; frame++; mem[0xFC9E]=(uint8_t)frame; memset(key,0,sizeof key); for(int i=0;i<nk;i++) if(frame>=ks[i].a&&frame<ks[i].b) key[ks[i].row]|=(uint8_t)(1<<ks[i].bit); } z80_step(&z); } }
static int box(void){ int L=(thcaps&16)&&cart?153:185,B=(thcaps&16)&&cart?101:83; int a=0,b=0; for(int x=L;x<251;x++) a+=vram[18*256+x]==0x11&&vram[B*256+x]==0x11; for(int y=19;y<B-28;y++) for(int x=L+1;x<250;x++) b+=vram[y*256+x]!=0; if(a==251-L&&b>500) return 18; return 0; }

static void verdict(const char *what, int pass, const char *detail){ printf("%-58s %s  %s\n",what,pass?"통과":"실패",detail); if(!pass) bad++; }
static int pickn(int idx){ mem[sym("br_sel")]=(uint8_t)idx; mem[sym("br_sel")+1]=0; K none[1]={{0,0,0,0}}; return run("pick",sym("br_ret"),none,0,4000); }
static int backn(void){ K none[1]={{0,0,0,0}}; return run("back",sym("br_up"),none,0,4000); }
static int hostv(void){ return mem[sym("br_host")]; }
static int cntv(void){ return mem[sym("br_cnt")]|(mem[sym("br_cnt")+1]<<8); }
static int selv(void){ return mem[sym("br_sel")]|(mem[sym("br_sel")+1]<<8); }
static int notev(void){ return mem[sym("br_note")]|(mem[sym("br_note")+1]<<8); }
static void names(char *o, int n){ char *p=o; for(int i=0;i<cntv()&&p-o<n-20;i++){ const uint8_t *e=mem+0x6000+i*16; p+=sprintf(p,"[%s]",e+1); } *p=0; }
static void shot(const char *fn){ FILE *f=fopen(fn,"wb"); fprintf(f,"P6\n512 212\n255\n"); for(int y=0;y<212;y++) for(int xx=0;xx<512;xx++){ int b=vram[y*256+xx/2]; int c=(xx&1)?(b&15):(b>>4); fputc(pal[c][0]*36,f); fputc(pal[c][1]*36,f); fputc(pal[c][2]*36,f); } fclose(f); }
int main(int argc, char **argv){
    const char *ui = argc>1?argv[1]:"X86MV.OVL"; const char *out=argc>2?argv[2]:"shot.ppm"; int fmt=argc>3?atoi(argv[3]):0; int mode=argc>4?atoi(argv[4]):0;
    static const char *nm[]={"MUSIC","CLIPS","FLYHIGH.MV2","GHOSTSTR.MV2","CREEP.MV2","YOUYOUNG.MV2","MOVIE08.MV2","MOVIE09.MV2","MOVIE10.MV2","C1.MV5","C2.MV5","D1.MV6","E1.MV7","F1.MV8","G1.MVA","H1.MVC","CONCER~1.MP4","______~1.MP4","CLIPAA~1.MP4","CLIPAA~2.MP4"};
    dirn=20; for(int i=0;i<20;i++){ dirname_[i]=nm[i]; dirattr[i]=i<2?0x10:0; dirsz[i]=60000000L+i*1000000L; }
    cart=1; boot(ui,0); if(argc>6) CWD=argv[6]; fakefile=1; strcpy((char*)mem+0x6FA0,"H:\\X86MV\\"); memset(vram,0,sizeof vram);
    mem[sym("br_depth")]=1; mem[sym("br_fmt")]=fmt; run("scan",sym("br_scan"),NULL,0,500);
    if(mode==3){ loginmask=7; run("pop",sym("VC_POP"),NULL,0,3000); printf("host=%d cnt=%d\n",mem[sym("br_host")],mem[sym("br_cnt")]|(mem[sym("br_cnt")+1]<<8)); mem[sym("br_sel")]=0; mem[sym("br_top")]=0; int r=run("show",0x5000,NULL,0,800); shot(out); printf("r=%d\n",r); return 0; }
    if(mode==4||mode==5){ int want=1; if(mode==4){ run("full",0x5000,NULL,0,800); } mem[sym("br_fmt")]=want; { int t=mem[sym("br_tot")]|(mem[sym("br_tot")+1]<<8); mem[sym("br_cnt")]=t&255; mem[sym("br_cnt")+1]=t>>8; } run("mk",sym("br_mkview"),NULL,0,500); mem[sym("br_sel")]=0; mem[sym("br_sel")+1]=0; mem[sym("br_top")]=0; mem[sym("br_top")+1]=0; mem[sym("br_part")]=(mode==4); int r=run("show",0x5000,NULL,0,800); shot(out); printf("r=%d cnt=%d\n",r,mem[sym("br_cnt")]); return 0; }
    if(mode==2){ int keys[]={1,3,1,0,2,2,1,1,1,1,1,1,1,1,3,3}; const char*kn[]={"down","right","down","up","left","left"};
      mem[sym("br_cnt")]=21; mem[sym("br_cnt")+1]=0; mem[sym("br_sel")]=0; mem[sym("br_sel")+1]=0; mem[sym("br_top")]=0; mem[sym("br_top")+1]=0;
      for(int k=0;k<16;k++){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.af.b.h=keys[k]; z.pc=0x5009; long n=0; while(z.pc!=0xFFF0 && n++<3000000) z80_step(&z);
        printf("k=%d sel=%d top=%d%s\n",keys[k],mem[sym("br_sel")],mem[sym("br_top")],n>=3000000?" HANG":""); }
      return 0; }    if(mode==1){ mem[sym("br_sel")]=3; }
    mem[sym("br_sel")]=argc>5?atoi(argv[5]):3; mem[sym("br_top")]=argc>5?atoi(argv[5]):0; mem[sym("br_host")]=0;
    mem[sym("vsc")]=1;
    if(argc>7){ capsval=atoi(argv[7]); mem[0x718E]=capsval; }
    if(argc>5){ int s=atoi(argv[5]); mem[sym("br_top")]=s>14?s-14:0; }
    int r=run("show",0x5000,NULL,0,800); long c0=z.cycles; shot(out);
    if(mode>=6){ loginmask=7; mem[sym("ui_ok")]=1; K none[1]={{0,0,0,0}}; K tog[]={{5,8,8,6},{15,18,8,6},{25,28,8,6},{35,38,7,7},{45,48,7,2}}; char fn[60];
      if(mode==6) r=run("set",0x500F,none,0,20); if(mode==7) r=run("drv",0x500C,none,0,20); if(mode==6||mode==7){ shot(out); printf("r=%d\n",r); return 0; }
      if(mode==8){ static uint8_t v0[54272]; memcpy(v0,vram,54272); r=run("tog",0x500F,tog,5,400); sprintf(fn,"t_%s",out); shot(fn); int r2=run("tog2",0x500F,tog,5,400); shot(out); int df=0; for(int i=0;i<54272;i++) df+=v0[i]!=vram[i]; printf("보기 바꾸기 r=%d,%d 목록으로 돌아온 화면 차이 %d %s\n",r,r2,df,(r==0&&r2==0&&!df)?"통과":"실패"); return 0; }
      if(mode==11){ /* V1.13.26: TAB. 영상이 있는 폴더, 폴더만 있는 루트, 썸네일 보기 */ char b[200]; K tb[]={{5,8,7,3}}, en[]={{5,8,7,7}}, dn[]={{5,8,8,6}}; static uint8_t v1[131072];
        for(int c=0;c<3;c++){ if(c==1){ dirn=2; mem[sym("br_fmt")]=0; run("scan",sym("br_scan"),NULL,0,500); } if(c==2){ dirn=20; mem[sym("br_fmt")]=0; run("scan",sym("br_scan"),NULL,0,500); }
          mem[sym("br_sel")]=mem[sym("br_top")]=0; run("again",0x5000,NULL,0,800); if(c==2){ r=run("tog",0x500F,tog,5,400); mem[sym("br_fmt")]=0; }
          int seq[12],o=0,df=0; for(int i=0;i<10;i++){ loopn(110,tb,1); seq[i]=mem[sym("br_fmt")]; if(c==1&&i==2) shot(out); o+=sprintf(b+o,"%d ",seq[i]); if(c<2){ memcpy(v1,vram,sizeof v1); run("again",0x5000,NULL,0,800); for(int q=0;q<54272;q++) df+=v1[q]!=vram[q]; } }
          static const int w[10]={1,2,3,4,5,6,8,9,0,1}; int ok=!df; for(int i=0;i<10;i++) ok&=seq[i]==w[i]; sprintf(b+o,"화면 차이 %d",df); verdict(c==0?"TAB: 영상이 있는 폴더":c==1?"TAB: 폴더만 있는 곳":"TAB: 썸네일 보기",ok,b);
          if(c==1){ loopn(40,dn,1); loopn(40,tb,1); verdict("빈 모드에서 키를 눌러도 멈추지 않음",mem[sym("br_fmt")]==2,""); } }
        printf("TAB: %s\n",bad?"실패 있음":"all passed"); return 0; }
      if(mode==10){ /* 스크린샷 팝업. argv[7]=9 카트리지가 만듦, argv[8]=0 이면 MSX 가 만듦 */
        int own=argc>8&&argv[8][0]=='0'; if(own) thcaps=0; if(argc>8&&argv[8][0]=='C'){ thcaps=0x19; FILE*q=fopen("col.bin","rb"); if(q){ fread(colpic,1,5184,q); fclose(q); } run("again",0x5000,NULL,0,800); } if(argc>8&&argv[8][0]=='F'){ thcaps=0x10; own=1; run("again",0x5000,NULL,0,800); } static uint8_t v1[131072]; char b[160]; K dn[]={{5,150,8,6}}, one1[]={{3,6,8,6}}, mid[]={{26,29,8,6}};
        #define CNT (own?0:t31)
        loopn(18,NULL,0); verdict("멈춘 지 0.3초 전에는 안 만듦",!box()&&t31==0,""); loopn(200,NULL,0); sprintf(b,"요청 %d번",t31); verdict("멈추면 뜸",box()&&(own||t31==1),b); shot(out);
        loopn(60,NULL,0); verdict("그대로 두면 다시 안 만듦",box()&&(own||t31==1),"");
        loopn(26,one1,1); int s=mem[sym("br_sel")]; memcpy(v1,vram,sizeof v1); int bx=box(); run("again",0x5000,NULL,0,800); int df=0; for(int i=0;i<54272;i++) df+=v1[i]!=vram[i]; sprintf(b,"sel=%d 다른 바이트 %d",s,df); verdict("한 칸 움직이면 사라지고 화면이 그대로",!bx&&!df,b);
        int c0=t31; loopn(148,dn,1); sprintf(b,"sel=%d top=%d 요청 %d번",mem[sym("br_sel")],mem[sym("br_top")],t31-c0); verdict("누르고 내리는 동안 안 만듦",!box()&&t31==c0,b);
        mem[sym("br_sel")]=4; mem[sym("br_top")]=0; run("again",0x5000,NULL,0,800); c0=t31; tab=0; tlen=30; loopn(34,mid,1); sprintf(b,"sel=%d 중단 %d번",mem[sym("br_sel")],tab); verdict("만드는 중 키 → 멈추고 움직임",mem[sym("br_sel")]==5&&!box()&&(own||tab==1),b);
        mem[sym("br_sel")]=4; run("again",0x5000,NULL,0,800); loopn(200,NULL,0); verdict("멈췄던 파일도 다시 만듦",box(),"");
        mem[sym("br_sel")]=1; run("again",0x5000,NULL,0,800); loopn(100,NULL,0); verdict("폴더에서는 안 뜸",!box(),""); printf("팝업(%s): %s\n",argc>8&&argv[8][0]=='C'?"카트리지, 색":argc>8&&argv[8][0]=='F'?"MSX, 큰 그림":own?"MSX":"카트리지",bad?"실패 있음":"all passed"); return 0; }
      if(mode==9){ static const char*nt="No cartridge: X86 Multimedia is needed for this file (MP4) 1234567"; strcpy((char*)mem+0x7D00,nt); mem[sym("br_note")]=0; mem[sym("br_note")+1]=0x7D; static uint8_t v0[54272]; memcpy(v0,vram,54272); run("n",0x5000,NULL,0,800); shot(out);
        for(int q=1;q>=0;q--){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.af.b.h=q; z.pc=0x5009; long n=0; while(z.pc!=0xFFF0 && n++<9000000) z80_step(&z); } int df=0; for(int i=0;i<54272;i++) df+=v0[i]!=vram[i]; printf("안내문 뒤 키를 누르면 원래 화면: 차이 %d %s\n",df,df?"실패":"통과"); return 0; } }
    if(argc>8){ /* 키로 움직인 화면 = 처음부터 다시 그린 화면 인지. 1 아래 0 위 3 쪽 아래 2 쪽 위 */
      const char*ks=argv[8]; static uint8_t v1[131072]; int bad=0; long worst[4]={0};
      for(int k=0;ks[k];k++){ int q=ks[k]-'0'; mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.af.b.h=q; z.pc=0x5009; uint64_t a=z.cycles; long n=0; while(z.pc!=0xFFF0 && n++<9000000) z80_step(&z); long d=z.cycles-a; if(d>worst[q]) worst[q]=d;
        memcpy(v1,vram,sizeof v1); run("again",0x5000,NULL,0,800); int df=0,fy=-1; for(int i=0;i<212*256;i++) if(v1[i]!=vram[i]){ df++; if(fy<0) fy=i>>8; } if(df||n>=9000000){ bad++; printf("키 %d(%c) sel=%d top=%d 다른 바이트 %d (줄 %d)\n",k,ks[k],mem[sym("br_sel")],mem[sym("br_top")],df,fy); } }
      printf("키 %d번: %s  가장 긴 시간(Z80 ms, VDP 대기 빼고) 위 %.0f 아래 %.0f 쪽위 %.0f 쪽아래 %.0f\n",(int)strlen(ks),bad?"실패":"all passed",worst[0]/3579.5,worst[1]/3579.5,worst[2]/3579.5,worst[3]/3579.5); shot(out); } printf("r=%d cnt=%d pal: ",r,mem[sym("br_cnt")]|(mem[sym("br_cnt")+1]<<8)); for(int i=0;i<16;i++) printf("%d:%d%d%d ",i,pal[i][0],pal[i][1],pal[i][2]); puts(""); return 0;
}