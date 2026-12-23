/* DOS 드라이브(A:\MP4)의 한글 긴 이름이 목록·아래 띠·상세 패널·경로 칩에 나오는지: 진짜 COM+UI+L+vk 기계어, 가짜 소리 카트리지(2Ch/2Dh 07h·0Dh)와 가짜 TEXT(24h~26h 30h).
   인자: OVL x86mv.sym s6l.sym s6ui.sym [caps] */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536], ovl[32768]; static Z80 z; static const char *symf[3];
static char path[200]; static int pn, pmode, vcmd, vp, u8n, u8p, scmd, ident; static uint8_t u8[200], par[300], res[600]; static int rn, rp; static uint8_t vlat;
static const char *cwd="MP4", *fold="\xEC\x98\x81\xED\x99\x94 \xEB\xAA\xA8\xEC\x9D\x8C", *curlong;
static const char *look(const char *p){ if(!strcmp(p,"A:\\MP4\\______~1.MP4")||!strcmp(p,"A:\\______~2\\______~1.MP4")) return "\xEC\x95\x84\xEA\xB8\xB0\xEA\xB3\xB5\xEB\xA3\xA1\xEB\x91\x98\xEB\xA6\xAC_720p.mp4"; if(!strcmp(p,"A:\\______~2")) return fold; return ""; }
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static char shown[2000];
static uint8_t ior(void *c, uint16_t p){ (void)c; p&=255; if(p==0x99||p==0x24) return 0; if(p==0x25) return rp<rn?res[rp++]:0;
  if(p==0x2D){ if(scmd==0) return ident<6?(uint8_t)"MVS\1\x1F\3"[ident++]:0; if(scmd==0x0D) return u8p<=u8n?u8[u8p++]:0; return 0; } return 0xFF; }
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; p&=255;
  if(p==0x2C){ scmd=x; ident=0; if(x==7){ pmode=1; pn=0; } if(x==0x0D){ path[pn]=0; const char *l=look(path); u8n=strlen(l); u8[0]=u8n; memcpy(u8+1,l,u8n); u8p=0; if(getenv("V")) printf("   LFN 요청 [%s] -> [%s]\n",path,l);} return; }
  if(p==0x2D){ if(pmode){ if(!x||pn>=79) pmode=0; else path[pn++]=x; } return; }
  if(p==0x24){ vcmd=x; vp=0; rn=rp=0; return; }
  if(p==0x26){ if(vp<300) par[vp++]=x; if(vcmd==0x30&&vp>=5&&vp==5+par[4]){ int n=par[4],w=n/3*9; if(w>par[2]) w=par[2]/9*9; strncat(shown,(char*)par+5,w/9*3); rn=rp=0; res[rn++]=w/9*3; res[rn++]=w/9; res[rn++]=w; res[rn++]=0; res[rn++]=9; memset(res+rn,0x55,(w+7)/8*9); rn+=(w+7)/8*9; } return; }
  if(p!=0xFE) return; int fn=z.bc.b.l; z.af.b.h=0; if(fn==0x59) strcpy((char*)mem+z.de.w,cwd); }
static int sym(const char *n){ for(int i=0;i<3;i++){ FILE *f=fopen(symf[i],"r"); char l[256],a[64],e[16],x[32]; while(fgets(l,sizeof l,f)) if(sscanf(l,"%63s %15s %31s",a,e,x)==3&&!strcmp(a,n)){ fclose(f); return strtol(x,0,16);} fclose(f);} fprintf(stderr,"no symbol %s\n",n); exit(1); }
static void call(int addr,int a,int hl){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=addr; z.af.b.h=a; z.hl.w=hl; long n=0; while(z.pc!=0xFFF0){ z80_step(&z); if(++n>8000000){ printf("멈춤 pc=%04X\n",z.pc); exit(2);} } }
static int bad; static void chk(const char *w,const char *want){ int ok=strstr(shown,want)!=0; printf("%-18s 한글 [%s] %s\n",w,shown,ok?"통과":"실패"); if(!ok) bad++; shown[0]=0; }
int main(int c,char**v){ (void)c; symf[0]=v[2];symf[1]=v[3];symf[2]=v[4]; FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,60000,f); fclose(f); f=fopen(v[1],"rb"); fread(ovl,1,sizeof ovl,f); fclose(f);
  memcpy(mem+0x5000,ovl,4096); memcpy(mem+0x9900,ovl+0x5400,0xD00); f=fopen("vk.bin","rb"); fread(mem+0x7600,1,0x780,f); fclose(f);
  f=fopen("vc.bin","rb"); fread(mem+0xB560,1,0xAA0,f); fclose(f);
  mem[5]=0xC3; mem[7]=0xFF; mem[0xFF00]=0xD3; mem[0xFF01]=0xFE; mem[0xFF02]=0xC9; mem[0x38]=0xC9;
  z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
  memcpy(mem+0xB200,mem+sym("fontsrc"),768); memcpy(mem+0xB500,mem+sym("fontwsrc"),96);
  mem[0x718E]=c>5?strtol(v[5],0,16):0x3F; mem[sym("br_cnt")]=1; mem[sym("br_on")]=1; mem[sym("s6_lv")]=3;
  call(sym("br_entaddr"),0,0); int e=z.hl.w; mem[e]=2; strcpy((char*)mem+e+1,"______~1.MP4");
  call(sym("l_row"),0,0); chk("목록 줄","\xEC\x95\x84\xEA\xB8\xB0"); call(sym("l_strip"),0,0); chk("아래 띠+상세","\xEC\x95\x84\xEA\xB8\xB0");
  cwd="______~2"; call(sym("l_frame"),0,0); { char *q=strstr(shown,"\xEC\x98\x81\xED\x99\x94"); (void)q; } chk("경로 칩(한글 폴더)","\xEC\x98\x81\xED\x99\x94");
  printf("lfn: %s\n",bad?"실패 있음":"all passed"); return bad!=0; }
