/* V1.13.11: 카트리지 썸네일(X86MVC) 시험.  진짜 썸네일 모듈(T, 4000h)과 진짜 카트리지 모듈(C, 9500h)의 기계어를 Z80 코어로 돌리고,
   가짜 DOS(_CURDRV/_GETCD/_OPEN/_SEEK/_READ/_CLOSE: OVL 파일을 읽어 C 모듈을 올림)와 가짜 X86 Multimedia 카트리지(포트 24h-27h: EXTCAP, SETPATH, THUMB, THUMBGET, THUMBABORT)를 붙임.
   th_gen 을 직접 불러서: 그림이 규격대로 96x26 으로 줄어 VRAM 의 슬롯에 들어갔는지(기대값은 이 파일 안의 C 계산), 보낸 명령(경로·위치), 물러서는 경우(카트리지 없음·옛 에뮬레이터·능력 비트 없음·오류 9·시간 초과)를 본다.
   빌드: gcc -O2 -w -I. -o tcart tcart.c z80.c    실행: X86MV.OVL s6/s6t.sym 이 있는 폴더에서 ./tcart X86MV.OVL */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536]; static Z80 z; static uint8_t ovl[65536]; static size_t flen, fpos;
static uint8_t vram[131072]; static uint8_t vreg[64]; static int vstate, vlow, vaddr;
static int bad;
/* fake cartridge */
static int cart_present, cart_old, caps_val, thumb_code, thumb_ready_after, thumb_never, polls;
static uint8_t resp[2048]; static int rn, rp, cmd, pcount; static uint8_t par[300];
static char cwd_sub[64]; static int curdrv;
static int n_thumb, n_abort, n_setpath, n_extcap; static char sp_path[100]; static int sp_drive; static uint8_t th_args[6];
static int status;   /* 0 idle, 1 busy, 2 ready */
static uint8_t nib(int x, int y){ return (uint8_t)((x*7 + y*13 + ((x*y)>>3)) & 15); }
static void build(void){
    rn=rp=0;
    if(cmd==0x01){ resp[rn++]='X'; resp[rn++]='V'; resp[rn++]='D'; resp[rn++]=1; resp[rn++]=0x0B; }
    else if(cmd==0x02){ if(!cart_old){ n_extcap++; resp[rn++]='E'; resp[rn++]='X'; resp[rn++]=1; resp[rn++]=(uint8_t)caps_val; resp[rn++]=112; resp[rn++]=32; } else { n_extcap++; /* an old emulator ignores 02h: the answer of IDENT stays */ resp[rn++]='X'; resp[rn++]='V'; resp[rn++]='D'; resp[rn++]=1; resp[rn++]=0x0B; resp[rn++]=0; } }
    else if(cmd==0x2A && pcount>=2 && par[pcount-1]==0){ n_setpath++; sp_drive=par[0]; strncpy(sp_path,(char*)par+1,99); }
    else if(cmd==0x31 && pcount==6){ n_thumb++; memcpy(th_args,par,6); status=1; polls=0; }
    else if(cmd==0x32){ status=0; resp[rn++]=(uint8_t)thumb_code; resp[rn++]=10; resp[rn++]=0; for(int y=0;y<32;y++) for(int b=0;b<56;b++) resp[rn++]=(uint8_t)((nib(2*b,y)<<4)|nib(2*b+1,y)); }
    else if(cmd==0x33){ n_abort++; status=0; }
}
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; p&=0xFF;
    if(p==0x24){ if(!cart_present) return 0xFF; if(status==1){ polls++; if(!thumb_never && polls>=thumb_ready_after) status=2; } return status==1?0x01:(status==2?0x80:0x00); }
    if(p==0x25) return cart_present&&rp<rn?resp[rp++]:0;
    if(p==0x26||p==0x27) return 0;
    return 0xFF; }
static void vdp_w99(uint8_t b){ if(!vstate){ vlow=b; vstate=1; } else { vstate=0; if(b&0x80){ int r=b&0x3F; vreg[r]=(uint8_t)vlow; } else { vaddr=(((vreg[14]&7)<<14)|((b&0x3F)<<8)|vlow); } } }
static void vdp_w98(uint8_t b){ vram[vaddr&0x1FFFF]=b; vaddr=(vaddr+1)&0x1FFFF; }
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; p&=0xFF;
    if(p==0x99){ vdp_w99(x); return; } if(p==0x98){ vdp_w98(x); return; }
    if(p==0x24){ cmd=x; pcount=0; build(); return; }
    if(p==0x26){ if(pcount<300) par[pcount++]=x; build(); return; }
    if(p!=0xFE) return;
    int fn=z.bc.b.l; z.af.b.h=0;
    switch(fn){
    case 0x19: z.af.b.h=(uint8_t)curdrv; break;
    case 0x59: strcpy((char*)mem+z.de.w,cwd_sub); break;
    case 0x43: { char nm[80]; int i=0; while(mem[z.de.w+i]&&i<79){nm[i]=mem[z.de.w+i];i++;} nm[i]=0; if(!strcmp(nm,"H:\\X86MV\\X86MV.OVL")){ z.bc.b.h=5; fpos=0; } else z.af.b.h=0xD7; } break;
    case 0x4A: fpos=((size_t)z.de.w<<16)|z.hl.w; break;
    case 0x48: { size_t want=z.hl.w, left=fpos<flen?flen-fpos:0, n=want<left?want:left; memcpy(mem+z.de.w,ovl+fpos,n); fpos+=n; z.hl.w=(uint16_t)n; } break;
    case 0x45: break;
    default: fprintf(stderr,"BDOS %02X ?\n",fn); break; }
}
static int sym(const char *name){ FILE *f=fopen("s6/s6t.sym","r"); char l[256], n[64], e[16], x[32]; if(!f){ fprintf(stderr,"no s6t.sym\n"); exit(1);} while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fclose(f); fprintf(stderr,"no symbol %s\n",name); exit(1); }
static int frames; static uint64_t cyc_made;
static int call(int addr){
    mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; z.halted=0; z.iff1=z.iff2=1; long n=0; frames=0; uint64_t c0=z.cycles;
    while(1){ if(z.pc==0xFFF0){ cyc_made=z.cycles-c0; return z.af.b.l&1; }       /* carry */
        if(z.halted){ z.halted=0; frames++; }
        z80_step(&z); if(++n>200000000L){ fprintf(stderr,"runaway pc=%04X\n",z.pc); bad++; return -1; } }
}
static void verdict(const char *what, int pass, const char *detail){ printf("%-62s %s  %s\n",what,pass?"통과":"실패",detail); if(!pass) bad++; }
static void boot(void){
    memset(mem,0,sizeof mem); memset(vram,0,sizeof vram); memset(vreg,0,sizeof vreg); vstate=0;
    FILE *f=fopen("X86MV.COM","rb"); if(!f){ fprintf(stderr,"no X86MV.COM\n"); exit(1);} fread(mem+0x100,1,60000,f); fclose(f);
    memcpy(mem+0x4000,ovl+0x4000,0x1000); memcpy(mem+0x5000,ovl,0x1000); /* V1.13.27: the list module is at 5000h too (5021h, 5023h) */
    mem[5]=0xC3; mem[6]=0x00; mem[7]=0xFF; mem[0xFF00]=0xD3; mem[0xFF01]=0xFE; mem[0xFF02]=0xC9;
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
    strcpy((char*)mem+0x6FA0,"H:\\X86MV\\");
    cart_present=1; cart_old=0; caps_val=13; thumb_code=0; thumb_ready_after=3; thumb_never=0; status=0; curdrv=2; cwd_sub[0]=0;
    n_thumb=n_abort=n_setpath=n_extcap=0; sp_path[0]=0; sp_drive=-1; rn=rp=0;
}
int main(int argc, char **argv){
    const char *ui = argc>1?argv[1]:"X86MV.OVL";
    FILE *f=fopen(ui,"rb"); if(!f){ fprintf(stderr,"no OVL\n"); return 1; } flen=fread(ovl,1,sizeof ovl,f); fclose(f);
    int th_gen=sym("th_gen"), th_slot=sym("th_slot"), th_cs=sym("th_cs"), th_msk=sym("th_msk"), th_bay=sym("th_bay");
    /* u_ent is a word of the list module's variables (s6vars.inc): find its address in the source of the module */
    int u_ent=-1; { FILE *g=fopen("s6/s6vars.inc","r"); char l[256]; while(g&&fgets(l,sizeof l,g)){ char n[64], e[16], x[32]; if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,"u_ent")){ char *h=strchr(x,'h'); if(!h) h=strchr(x,'H'); if(h) *h=0; u_ent=(int)strtol(x,0,16); } } if(g) fclose(g); }
    if(u_ent<0){ fprintf(stderr,"no u_ent\n"); return 1; }
    char buf[200];
    /* 1: a normal MV8 in the root of drive C: (2) */
    boot(); strcpy((char*)mem+0x6000+1,"F1.MV8"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=5; mem[th_cs]=0;
    int r=call(th_gen);
    verdict("MV8: th_gen = made (carry clear)", r==0, "");
    verdict("th_cs = 1 (cartridge module loaded and usable)", mem[th_cs]==1, "");
    verdict("EXTCAP once, SETPATH once, THUMB once", n_extcap==1&&n_setpath==1&&n_thumb==1, "");
    snprintf(buf,sizeof buf,"drive=%d path=%s",sp_drive,sp_path); verdict("SETPATH: drive 2, \\F1.MV8", sp_drive==2&&!strcmp(sp_path,"\\F1.MV8"), buf);
    snprintf(buf,sizeof buf,"%02X %02X %02X %02X %02X %02X",th_args[0],th_args[1],th_args[2],th_args[3],th_args[4],th_args[5]); verdict("THUMB: FFFDh, item 0, position 32, flags 0", th_args[0]==0xFD&&th_args[1]==0xFF&&th_args[2]==0&&th_args[3]==0&&th_args[4]==32&&th_args[5]==0, buf);
    { int wrong=0, first=-1; for(int rr=0;rr<26;rr++){ int sr=(157+rr*315)>>8; for(int i=0;i<96;i+=2){ int pa[2]; for(int k=0;k<2;k++){ int ii=i+k, j=(ii*299)>>8; int b=nib(j,sr); int idx=5*b+mem[th_bay+(rr&3)*4+(ii&3)]; pa[k]=mem[th_msk+idx]; }
          int addr=0x10000+(((5>>2)*26+rr)*256)+(5&3)*48+i/2; int want=(pa[0]<<4)|pa[1]; if(vram[addr]!=want){ wrong++; if(first<0) first=rr*100+i; } } }
      snprintf(buf,sizeof buf,"wrong bytes %d (first %d)",wrong,first); verdict("96x26 picture in the slot = the model (ramp + dither)", wrong==0, buf); }
    verdict("R#14 back to 0", vreg[14]==0, ""); printf("  한 타일(카트리지 길, 모듈 읽기·EXTCAP 포함) Z80 %llu 사이클 = %.0f ms (3.58 MHz)\n",(unsigned long long)cyc_made,cyc_made/3579.545);
    /* 2: a folder */
    boot(); strcpy((char*)mem+0x6000+1,"CLIP.MV8"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=0; strcpy(cwd_sub,"VIDEO\\SUB");
    r=call(th_gen); snprintf(buf,sizeof buf,"path=%s",sp_path); verdict("a folder: SETPATH \\VIDEO\\SUB\\CLIP.MV8", r==0&&!strcmp(sp_path,"\\VIDEO\\SUB\\CLIP.MV8"), buf);
    /* 3: the same module, a second tile: no new EXTCAP, the cached state */
    strcpy((char*)mem+0x6000+1,"CLIP2.MVC"); mem[th_slot]=7; r=call(th_gen); verdict("second tile: made, EXTCAP still once, THUMB twice", r==0&&n_extcap==1&&n_thumb==2, "");
    /* 4: caps without bit3 (an MP4-only cartridge) and an MV file: the MSX does it (the fake DOS cannot open it -> carry), no THUMB */
    boot(); caps_val=5; strcpy((char*)mem+0x6000+1,"F1.MV8"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=1;
    r=call(th_gen); verdict("caps 5 (no MV bit): no THUMB sent, falls back (carry set by the MSX path)", r==1&&n_thumb==0&&mem[th_cs]==1, "");
    /* 5: no cartridge */
    boot(); cart_present=0; strcpy((char*)mem+0x6000+1,"F1.MV8"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=1;
    r=call(th_gen); verdict("no cartridge (24h = FFh): th_cs = 2, nothing sent", r==1&&mem[th_cs]==2&&n_thumb==0&&n_setpath==0, "");
    /* 6: an old emulator that ignores 02h */
    boot(); cart_old=1; strcpy((char*)mem+0x6000+1,"F1.MV8"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=1;
    r=call(th_gen); verdict("old emulator (no EXTCAP signature): th_cs = 2, no THUMB", r==1&&mem[th_cs]==2&&n_thumb==0, "");
    /* 7: error 9 (the drive is not a virtual hard disk): once, then not again for this drive */
    boot(); thumb_code=9; strcpy((char*)mem+0x6000+1,"F1.MV8"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=1;
    r=call(th_gen); int t1=n_thumb; strcpy((char*)mem+0x6000+1,"F2.MV8"); r=call(th_gen); verdict("code 9: THUMB once, the second tile does not ask again", t1==1&&n_thumb==1&&r==1, "");
    /* 8: the cartridge never gets ready: abort after the wait, the MSX does it */
    boot(); thumb_never=1; strcpy((char*)mem+0x6000+1,"F1.MV8"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=1;
    r=call(th_gen); snprintf(buf,sizeof buf,"frames %d",frames); verdict("no answer: THUMBABORT sent after about 100 frames", r==1&&n_abort==1&&frames>=95&&frames<=110, buf);
    /* 9: MP4 with the MP4 bit */
    boot(); caps_val=1; strcpy((char*)mem+0x6000+1,"CLIP.MP4"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=3;
    r=call(th_gen); verdict("MP4 with caps bit0: THUMB sent and made", r==0&&n_thumb==1, "");
    /* 9b: MKV goes the MP4 way (V1.13.14) */
    boot(); caps_val=1; strcpy((char*)mem+0x6000+1,"CLIP.MKV"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=3;
    r=call(th_gen); verdict("MKV with caps bit0: THUMB sent and made", r==0&&n_thumb==1, "");
    /* 10: a text file: nothing */
    /* V1.13.28: every video container asks the cartridge (caps bit0), a look-alike does not */
    { static const char *yes[]={"A.AVI","a.avi","B.MOV","b.mov","C.M4V","c.m4v","D.MP4","E.MKV"}; static const char *no[]={"F.AVX","G.MOX","H.M4X","I.AXI","J.AV"};
      for(int i=0;i<13;i++){ const char *nm=i<8?yes[i]:no[i-8]; boot(); caps_val=1; strcpy((char*)mem+0x6000+1,nm); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=3; r=call(th_gen);
        snprintf(buf,sizeof buf,"%s: THUMB %d",nm,n_thumb); verdict(i<8?"caps bit0: a video container is asked":"not a video: not asked", i<8?(r==0&&n_thumb==1):n_thumb==0, buf); } }
    boot(); caps_val=8; strcpy((char*)mem+0x6000+1,"A.AVI"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=3; r=call(th_gen); verdict("caps without bit0: AVI not asked", n_thumb==0, "");
    boot(); strcpy((char*)mem+0x6000+1,"README.TXT"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=3;
    r=call(th_gen); verdict("another kind of file: no THUMB", n_thumb==0, "");
    /* 11: the stamp of the module must match or the module is not used */
    boot(); { uint8_t *o=ovl+0x5000+0x3FE; o[0]^=0xFF; } strcpy((char*)mem+0x6000+1,"F1.MV8"); mem[0x6000]=2; mem[u_ent]=0x00; mem[u_ent+1]=0x60; mem[th_slot]=1;
    r=call(th_gen); { uint8_t *o=ovl+0x5000+0x3FE; o[0]^=0xFF; } verdict("a module from another build: th_cs = 2, no THUMB", mem[th_cs]==2&&n_thumb==0, "");
    printf("tcart: %s\n", bad?"FAILED":"all passed");
    return bad?1:0;
}
