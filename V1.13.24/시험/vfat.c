/* V1.13.21: DOS 드라이브의 긴 이름을 폴더 섹터에서 직접 읽는지. 진짜 COM+UI+L+vk+vc 기계어 + 만든 FAT 이미지(FAT12/FAT16, 조각난 폴더, 250개).
   이름 조회 카트리지(2Ch/2Dh)는 없음(FFh). 인자: OVL x86mv.sym s6l.sym s6ui.sym vk.sym */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536], ovl[32768], *img, vram[131072]; static Z80 z; static char **symf; static int vst,vlow,va,vr14,rdok,secs,reads,failsec=-1,lfnport; static char cwd[70];
static int fat16,spc,root,nroot,data,fatl,fsz,mycl; static char shown[60000]; static int vcmd,vp,rn,rp; static uint8_t par[300],res[600]; static int vwrites,lowbad;
static uint8_t rd(void*c,uint16_t a){return mem[a];} static void wr(void*c,uint16_t a,uint8_t x){mem[a]=x;}
static uint8_t ior(void*c,uint16_t p){ p&=255; if(p==0x99||p==0x24) return 0; if(p==0x98){ uint8_t v=vram[va&0x1FFFF]; va++; return v; } if(p==0x25) return rp<rn?res[rp++]:0; return 0xFF; }
static void iow(void*c,uint16_t p,uint8_t x){ p&=255;
  if(p==0x98){ vram[va&0x1FFFF]=x; va++; return; }
  if(p==0x99){ if(!vst){vlow=x;vst=1;} else {vst=0; if(x&0x80){ if((x&0x3F)==14) vr14=vlow&7; } else va=(vr14<<14)|((x&0x3F)<<8)|vlow; } return; }
  if(p==0x2C){ lfnport++; return; }
  if(p==0x24){ vcmd=x; vp=0; rn=rp=0; return; }
  if(p==0x26){ if(vp<300) par[vp++]=x; if(vcmd==0x30&&vp>=5&&vp==5+par[4]){ int n=par[4],w=n/3*9; if(w>par[2]) w=par[2]/9*9; strncat(shown,(char*)par+5,w/9*3); rn=rp=0; res[rn++]=w/9*3;res[rn++]=w/9;res[rn++]=w;res[rn++]=0;res[rn++]=9; memset(res+rn,0x55,(w+7)/8*9); rn+=(w+7)/8*9; } return; }
  if(p!=0xFE) return; int fn=z.bc.b.l; static int dta; 
  if(fn==0x1A){ dta=z.de.w; z.af.b.h=0; return; }
  if(fn==0x73||fn==0x2F){ int n=fn==0x73?z.bc.b.h:z.hl.b.h; uint32_t s=fn==0x73?((uint32_t)z.hl.w<<16)|z.de.w:z.de.w; int dr=fn==0x73?z.af.b.h:z.hl.b.l; if(fn==0x73&&!rdok){ z.af.b.h=0xDC; return; } if(dr!=0||s+n>secs||(int)s==failsec){ z.af.b.h=0xF7; return; } memcpy(mem+dta,img+s*512,n*512); reads++; z.af.b.h=0; memset(&z.ix,0x5A,2); memset(&z.iy,0x5A,2); return; }
  z.af.b.h=0; if(fn==0x59) strcpy((char*)mem+z.de.w,cwd); if(fn==0x40){ mem[z.ix.w]=0xFF; mem[z.ix.w+19]=mycl; mem[z.ix.w+20]=mycl>>8; } }
static int sym(const char*n){ for(int i=0;i<4;i++){ FILE*f=fopen(symf[i],"r"); char l[256],a[64],e[16],x[32]; while(fgets(l,sizeof l,f)) if(sscanf(l,"%63s %15s %31s",a,e,x)==3&&!strcmp(a,n)){fclose(f);return strtol(x,0,16);} fclose(f);} fprintf(stderr,"no symbol %s\n",n); exit(1); }
static long cyc; static void call(int ad,int a,int hl){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=ad; z.af.b.h=a; z.hl.w=hl; long n=0; unsigned long c0=z.cycles; while(z.pc!=0xFFF0){ z80_step(&z); if(++n>60000000){printf("멈춤 pc=%04X\n",z.pc);exit(2);} } cyc=z.cycles-c0; }
static void fset(int c,int v){ if(fat16){ img[fatl*512+c*2]=v; img[fatl*512+c*2+1]=v>>8; } else { uint8_t*p=img+fatl*512+c*3/2; if(c&1){ p[0]=(p[0]&15)|(v<<4); p[1]=v>>4; } else { p[0]=v; p[1]=(p[1]&0xF0)|((v>>8)&15); } } }
static uint8_t*slot(int*ch,int n){ /* 폴더의 n번째 항목 (ch[0]==0 이면 루트) */ if(!ch[0]) return img+root*512+n*32; int per=spc*16; return img+(data+(ch[n/per]-2)*spc)*512+(n%per)*32; }
static int put(int*ch,int n,const char*s83,const char*u8,int attr,int cl){ uint8_t e[11]; memcpy(e,s83,11); uint16_t u[270]; int k=0; for(const uint8_t*p=(const uint8_t*)u8;*p;){ if(*p<0x80) u[k++]=*p++; else if(*p<0xE0){ u[k++]=((p[0]&31)<<6)|(p[1]&63); p+=2; } else { u[k++]=((p[0]&15)<<12)|((p[1]&63)<<6)|(p[2]&63); p+=3; } }
  int m=(k+12)/13; uint8_t sum=0; for(int i=0;i<11;i++) sum=(sum>>1|sum<<7)+e[i]; static const int pos[13]={1,3,5,7,9,14,16,18,20,22,24,28,30};
  for(int j=m;j>=1;j--){ uint8_t*q=slot(ch,n++); memset(q,0,32); q[0]=j|(j==m?0x40:0); q[11]=15; q[13]=sum; for(int i=0;i<13;i++){ int x=(j-1)*13+i,v=x<k?u[x]:x==k?0:0xFFFF; q[pos[i]]=v; q[pos[i]+1]=v>>8; } }
  uint8_t*q=slot(ch,n++); memset(q,0,32); memcpy(q,e,11); q[11]=attr; q[26]=cl; q[27]=cl>>8; return n; }
static void rec(int i,int ty,const char*s){ uint8_t*e=mem+0x6000+i*16; memset(e,0,16); e[0]=ty; strcpy((char*)e+1,s); }
static int bad; static void ck(const char*w,int ok,const char*d){ printf("  %-34s %s %s\n",w,ok?"통과":"실패",d); if(!ok) bad++; }
static char nmb[300]; static const char*name(int i){ call(0x9912,0,0x6001+i*16); if(z.af.b.l&1) return "(없음)"; strcpy(nmb,(char*)mem+0x7D80); return nmb; }
static void boot(int cnt){ memset(mem,0,65536); mem[0xE200]=0xCD; mem[0xE201]=0; mem[0xE202]=0xE1; mem[0xE203]=0xC9; memset(vram,0xAA,sizeof vram); FILE*f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,60000,f); fclose(f); memcpy(mem+0x5000,ovl,4096); memcpy(mem+0x9900,ovl+0x5400,0x1200); f=fopen("vk.bin","rb"); fread(mem+0x7600,1,0x780,f); fclose(f); f=fopen("vc.bin","rb"); fread(mem+0xB560,1,0xAA0,f); fclose(f);
  mem[5]=0xC3; mem[7]=0xFF; mem[0xFF00]=0xD3; mem[0xFF01]=0xFE; mem[0xFF02]=0xC9; mem[0x38]=0xC9; z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z); memcpy(mem+0xB200,mem+sym("fontsrc"),768); memcpy(mem+0xB500,mem+sym("fontwsrc"),96);
  mem[0x718E]=0xFF; mem[sym("br_cnt")]=cnt; mem[sym("br_tot")]=cnt; mem[sym("br_on")]=1; mem[sym("s6_lv")]=3; shown[0]=0; lfnport=reads=0; }
static void page(void){ /* l_page 는 s6_show 로 돌아가지 않고 그 위로 돌아감 */ mem[0xE100]=0xCD; mem[0xE101]=sym("l_frame"); mem[0xE102]=sym("l_frame")>>8; mem[0xE103]=0x76; call(0xE200,0,0); }
static const char*K1="아기공룡둘리_720p.mp4",*K2="연애의 발견.E01.140818.HDTV.H264.720p-WITH.mp4",*K3="영화 모음",*K4="가카페é_ひら가.mkv";
static void run(const char*t,int f16,int ok,int deep){ printf("%s\n",t); fat16=f16; rdok=ok; spc=f16?8:1; fatl=1; int cl=f16?20000:2500; fsz=f16?(cl+2)*2/512+1:(cl+2)*3/2/512+1; root=fatl+2*fsz; nroot=512; data=root+32; secs=data+cl*spc; free(img); img=calloc(secs,512); img[0x0C]=2; img[0x0D]=spc; img[0x0E]=1; img[0x10]=2; img[0x12]=2; if(secs<65536){img[0x13]=secs;img[0x14]=secs>>8;} else {img[0x20]=secs;img[0x21]=secs>>8;img[0x22]=secs>>16;} img[0x16]=fsz; img[0x17]=fsz>>8;
  int R[1]={0}, P[1]={5}, D[80]; int n; D[0]=301; for(int i=1;i<80;i++) D[i]=900-i*3; for(int i=0;i<80;i++) fset(D[i],i<79?D[i+1]:(f16?0xFFFF:0xFFF)); fset(5,f16?0xFFF8:0xFF8);
  n=put(R,0,"X86MSX     ","",8,0); n=put(R,n,"______~2   ","다른 폴더",16,77); n=put(R,n,"______~1   ",deep?"부모 폴더":K3,16,deep?5:301);
  if(deep){ n=put(P,0,".          ","",16,5); n=put(P,n,"..         ","",16,0); n=put(P,n,"______~1   ",K3,16,301); }
  boot(250); mycl=301; strcpy(cwd,deep?"______~1\\______~1":"______~1");
  n=put(D,0,".          ","",16,301); n=put(D,n,"..         ","",16,deep?5:0); slot(D,n)[0]=0xE5; slot(D,n++)[11]=15;
  n=put(D,n,"______~1MP4",K1,32,0); n=put(D,n,"______~2MP4",K2,32,0); n=put(D,n,"SHORT   MV2","",32,0); n=put(D,n,"____~1  MKV",K4,32,0);
  char L[200]; strcpy(L,""); for(int i=0;i<150;i++) L[i]='a'+i%26; L[150]=0; n=put(D,n,"LONG~1  MP4",L,32,0);
  rec(0,0,".."); rec(1,2,"______~2.MP4"); rec(2,2,"LONG~1.MP4"); rec(3,2,"____~1.MKV"); rec(4,2,"SHORT.MV2"); rec(5,2,"______~1.MP4");
  for(int i=6;i<250;i++){ char a[20],b[20],u[60]; sprintf(a,"F%07dMP4",i); sprintf(b,"F%07d.MP4",i); sprintf(u,"파일 번호 %d.mp4",i); n=put(D,n,a,u,32,0); rec(i,2,b); }
  mem[sym("br_sel")]=5; page(); printf("  읽기 %d번, Z80 %.0f ms (제목줄 포함, 디스크 시간 빼고)\n",reads,cyc/3579.5);
  ck("한글",!strcmp(name(5),K1),nmb); ck("43글자 섞인 이름",!strcmp(name(1),K2),nmb); ck("가(AC00h)·일본어·라틴",!strcmp(name(3),K4),nmb); ck("8.3 그대로",!strcmp(name(4),"(없음)"),""); ck("..",!strcmp(name(0),"(없음)"),"");
  name(2); ck("150자 → 잘림",strlen(nmb)<=85&&!strncmp(nmb,L,75)&&strstr(nmb,".."),nmb); { int g=0; for(int i=6;i<250;i++){ char u[60]; sprintf(u,"파일 번호 %d.mp4",i); g+=!strcmp(name(i),u); } char b[30]; sprintf(b,"%d/244",g); ck("250개 끝까지",g==244,b); }
  { static const char*w[]={"","연애의 발견.E01.1...","abcdefghijklmnop...","","SHORT.MV2","아기공룡둘리_72..."}; int fw=0xB500; for(int i=1;i<6;i++){ int e=sym("u_ent"); mem[e]=i*16; mem[e+1]=0x60; call(sym("l_nm"),0,0); char*s=(char*)mem+z.hl.w; int W=0; for(uint8_t*q=(uint8_t*)s;*q;q++) W+=*q<0x80?mem[fw+*q-32]:(*q>=0xC0?9:0); char b[200]; sprintf(b,"[%s] 폭 %d/86",s,W); int cutd=i==1||i==2||i==5||!strcmp(s+strlen(s)-3,"..."); ck("이름 칸",W<=86&&(cutd?!strcmp(s+strlen(s)-3,"..."):1)&&(i!=4||!strcmp(s,"SHORT.MV2")),b); } }
  { /* V1.13.24: 제목줄 = 고른 파일의 전체 이름. NMBUF 에 남은 글(잘렸으면 ...)과 폭 */
    static const char*want[]={"","연애의 발견.E01.140818.HDTV.H264.720p-WITH.mp4","...",0,"8.3","아기공룡둘리_720p.mp4"}; int old=mem[sym("br_sel")],oc=mem[sym("br_cnt")];
    for(int c=0;c<2;c++) for(int i=1;i<6;i++){ mem[sym("br_cnt")]=c?120:oc>99?90:oc; mem[sym("br_sel")]=i; memset(mem+0x7D80,0,120); call(sym("l_ttl"),0,0); char*s=(char*)mem+0x7D80; int W=0; for(uint8_t*q=(uint8_t*)s;*q;q++) W+=*q<0x80?mem[0xB500+*q-32]:(*q>=0xC0?9:0); int room=c?276:308; char b[300]; sprintf(b,"[%s] 폭 %d/%d %s",s,W,room,W*2<=room?"2배":"좁게"); int L=strlen(s);
      ck("제목줄 이름",W<=room&&(i==2?L>3&&!strcmp(s+L-3,"...")&&W>room-16:i==3?L>0:i==4?L==0:!strcmp(s,want[i]))&&mem[sym("s6_send")]==0xC3,b); }
    mem[sym("br_sel")]=old; mem[sym("br_cnt")]=oc; }
  shown[0]=0; call(sym("l_rows"),0,0); ck("목록 줄에 한글",strstr(shown,"아기공룡둘리")&&strstr(shown,"연애의")!=0,"");
  ck("이름 묻는 포트 안 씀",lfnport==0,"");
  { int d=0; for(int y=0;y<512;y++) if((y&255)<212) for(int x=0;x<256;x++) if(y>=256&&vram[y*256+x]!=0xAA) d++; ck("썸네일 자리(1쪽 0~211줄) 안 건드림",d==0,""); }
  memset(mem+0x8000,0x33,0x3200); memset(vram,0x77,sizeof vram); shown[0]=0; mem[sym("fname")]=0x51; mem[sym("fname")+1]=0x60; mem[sym("show_fps")]=0; call(sym("vk_title"),0,0); ck("재생 화면 제목",strstr(shown,"아기공룡둘리")!=0,shown); }
int main(int c,char**v){ symf=v+2; setvbuf(stdout,0,_IONBF,0); FILE*f=fopen(v[1],"rb"); fread(ovl,1,sizeof ovl,f); fclose(f);
  run("FAT16, _RDDRV, 루트 아래 폴더",1,1,0); run("FAT12, _RDABS(DOS2), 두 단계 폴더",0,0,1);
  printf("읽기 오류\n"); failsec=0; boot(2); rec(1,2,"A.MP4"); strcpy(cwd,"X"); page(); ck("디스크를 못 읽어도 계속",1,""); ck("그때는 카트리지에 물음",lfnport>0,"");
  printf("L 모듈이 없을 때\n"); boot(2); rec(1,2,"A.MP4"); memset(mem+0x9900,0x76,0x1200); mem[sym("s6_lv")]=1; call(sym("s6_nm"),0,0x6010); ck("8.3 이름으로 계속",1,"(멈추지 않음)");
  boot(2); rec(1,2,"A.MP4"); mem[sym("s6_lv")]=3; mem[0x9912]=0x37; mem[0x9913]=0x3E; mem[0x9914]=0x5A; mem[0x9915]=0x32; mem[0x9916]=0; mem[0x9917]=0xE0; mem[0x9918]=0xC9; call(sym("s6_nm"),0,0x6010); ck("L 모듈이 있으면 l_name 을 부름",mem[0xE000]==0x5A,"");
  failsec=-1; printf("V1.13.22: 맨 위 폴더에 .. 만 있음(빈 드라이브)\n"); boot(1); rec(0,0,".."); cwd[0]=0; page(); ck("디스크를 읽지 않음",reads==0,"");
  boot(2); rec(0,0,".."); rec(1,2,"A.MP4"); cwd[0]=0; page(); ck("파일이 있으면 읽음",reads>0,"");
  printf("vfat: %s\n",bad?"실패 있음":"all passed"); return bad!=0; }
