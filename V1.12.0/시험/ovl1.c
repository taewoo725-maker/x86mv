/* V1.11.42: 모듈 3개를 한 파일(X86MV.OVL)로 합친 뒤의 진짜 읽기 경로 시험 (가짜 DOS: GENV / OPEN / SEEK / READ / CLOSE).
   본체의 ui_prep(UI) · mod_load(ST) · m2_load(M, 두 조각) 를 진짜 X86MV.COM 기계어로 돌려, 5000h / CC80h 에 올라온 내용이 파일의 제 위치와 같은지 본다.
   빌드: gcc -O2 -I<z80.h 폴더> -o ovl1 ovl1.c <z80.c 폴더>/z80.c    실행: X86MV.COM x86mv.sym X86MV.OVL 이 있는 폴더에서 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "z80.h"
static uint8_t mem[65536]; static Z80 z; static uint8_t ovl[16384]; static size_t ovln; static int have_file, seeks, opens;
static uint8_t rd(void *c, uint16_t a){ (void)c; return mem[a]; }
static void wr(void *c, uint16_t a, uint8_t x){ (void)c; mem[a]=x; }
static uint8_t ior(void *c, uint16_t p){ (void)c; (void)p; return 0xFF; }
static size_t rdpos; static int isopen; static char lastname[80];
static void iow(void *c, uint16_t p, uint8_t x){ (void)c; (void)x;
    if((p&0xFF)!=0xFE) return;
    int fn=z.bc.b.l; int meth=z.af.b.h; z.af.b.h=0;
    if(fn==0x6B){ const char *s="H:\\X86MV\\X86MV.COM"; memcpy(mem+z.de.w,s,strlen(s)+1); }
    else if(fn==0x43){ int i=0; while(mem[z.de.w+i]&&i<79){lastname[i]=mem[z.de.w+i];i++;} lastname[i]=0; opens++;
        if(strcmp(lastname,"H:\\X86MV\\X86MV.OVL")||!have_file){ z.af.b.h=0xD7; } else { z.bc.b.h=5; rdpos=0; isopen=1; } }
    else if(fn==0x4A){ if(!isopen||z.bc.b.h!=5||meth!=0){ fprintf(stderr,"_SEEK bad args (open=%d B=%d A=%d)\n",isopen,z.bc.b.h,meth); exit(1); }
        rdpos=((size_t)z.de.w<<16)|z.hl.w; seeks++; z.de.w=(uint16_t)(rdpos>>16); z.hl.w=(uint16_t)rdpos; }
    else if(fn==0x48){ if(!isopen||z.bc.b.h!=5){ fprintf(stderr,"_READ on a closed handle\n"); exit(1); }
        size_t want=z.hl.w, left=rdpos<ovln?ovln-rdpos:0, n=want<left?want:left; memcpy(mem+z.de.w,ovl+rdpos,n); rdpos+=n; z.hl.w=(uint16_t)n; if(n<want) z.af.b.h=0xC7; }
    else if(fn==0x64||fn==0x55||fn==0x49||fn==0x44){ if(fn==0x44) z.af.b.h=0xD7; }   /* the diagnostic build's J:\\LOG logger: not kept here */
    else if(fn==0x45){ isopen=0; }
    else { fprintf(stderr,"BDOS %02X ?\n",fn); exit(1); }
}
static int sym(const char *name){ FILE *f=fopen("x86mv.sym","r"); char l[256], n[64], e[16], x[32]; while(fgets(l,sizeof l,f)){ if(sscanf(l,"%63s %15s %31s",n,e,x)==3 && !strcmp(n,name)){ fclose(f); return (int)strtol(x,0,16);} } fprintf(stderr,"no symbol %s\n",name); exit(1); }
static void call(int addr){ mem[0xFFF0]=0x76; mem[0xEFFE]=0xF0; mem[0xEFFF]=0xFF; z.sp.w=0xEFFE; z.pc=(uint16_t)addr; long n=0; while(z.pc!=0xFFF0){ z80_step(&z); if(++n>50000000L){fprintf(stderr,"runaway %04X\n",z.pc);exit(1);} } }
static int zflag(void){ return (z.af.b.l>>6)&1; }
static void init(int file, int flip_off){
    memset(mem,0,sizeof mem);
    FILE *f=fopen("X86MV.COM","rb"); fread(mem+0x100,1,60000,f); fclose(f);
    f=fopen("X86MV.OVL","rb"); ovln=fread(ovl,1,sizeof ovl,f); fclose(f);
    if(flip_off>=0) ovl[flip_off+0xFFE]^=0x55;
    have_file=file; seeks=opens=0; isopen=0;
    mem[5]=0xC3; mem[6]=0x00; mem[7]=0xFF; mem[0xFF00]=0xD3; mem[0xFF01]=0xFE; mem[0xFF02]=0xC9;
    z80_init(&z); z.mem_read=rd; z.mem_write=wr; z.io_read=ior; z.io_write=iow; z.m1_wait=1; z80_reset(&z);
}
static int bad;
static void verdict(const char *what, int pass, const char *detail){ printf("%-46s %s  %s\n",what,pass?"통과":"실패",detail); if(!pass) bad++; }
int main(void){
    char d[160];
    /* 파일 안 위치가 서로 다른 내용인지(시험이 의미 있으려면) */
    init(1,-1);
    int distinct = memcmp(ovl,ovl+0x1000,4096) && memcmp(ovl,ovl+0x2000,4096) && memcmp(ovl+0x1000,ovl+0x2000,4096);
    verdict("준비: UI/ST/M 앞 조각이 서로 다름", distinct, "");
    int stampok = !memcmp(ovl+0xFFE,ovl+0x1FFE,2) && !memcmp(ovl+0xFFE,ovl+0x2FFE,2);
    verdict("준비: 세 곳의 도장이 같음", stampok, "");

    /* 1. UI: ui_prep */
    init(1,-1); mem[sym("ui_ok")]=0; call(sym("ui_prep"));
    int ok=!memcmp(mem+0x5000,ovl,4096) && mem[sym("ui_ok")]==1; snprintf(d,sizeof d,"ui_ok=%d seeks=%d opens=%d",mem[sym("ui_ok")],seeks,opens);
    verdict("UI (ui_prep) 5000h = 파일 0000h~", ok && seeks==1 && opens==1, d);

    /* 2. ST: mod_load(OFS_ST) */
    init(1,-1); mem[sym("mb_x")]=0; z.hl.w=0x1000; call(sym("mod_load"));
    ok=zflag() && !memcmp(mem+0x5000,ovl+0x1000,4096); snprintf(d,sizeof d,"Z=%d seeks=%d",zflag(),seeks);
    verdict("ST (mod_load, 1000h) 5000h = 파일 1000h~", ok, d);

    /* 3. M: m2_load (두 조각) */
    init(1,-1); mem[sym("ov_ok")]=1; mem[sym("ui_ok")]=1; mem[sym("m2_ok")]=0xAA; call(sym("m2_load"));
    size_t p2=ovln-0x3000; if(p2>0x380) p2=0x380;
    ok=mem[sym("m2_ok")]==1 && !memcmp(mem+0x5000,ovl+0x2000,4096) && !memcmp(mem+0xCC80,ovl+0x3000,p2) && mem[sym("mb_x")]==0 && mem[sym("ui_ok")]==0;
    snprintf(d,sizeof d,"m2_ok=%d 뒤조각 %zu B mb_x=%d ui_ok=%d",mem[sym("m2_ok")],p2,mem[sym("mb_x")],mem[sym("ui_ok")]);
    verdict("M (m2_load) 5000h / CC80h = 파일 2000h / 3000h~", ok, d);

    /* 4. 순서 섞어 읽기: UI → M → ST → UI (이전 읽기의 위치가 남지 않는지) */
    init(1,-1); mem[sym("ui_ok")]=0; call(sym("ui_prep"));
    mem[sym("ov_ok")]=1; call(sym("m2_load")); int a1=!memcmp(mem+0x5000,ovl+0x2000,4096);
    mem[sym("mb_x")]=0; z.hl.w=0x1000; call(sym("mod_load")); int a2=!memcmp(mem+0x5000,ovl+0x1000,4096);
    mem[sym("ui_ok")]=0; call(sym("ui_prep")); int a3=!memcmp(mem+0x5000,ovl,4096);
    snprintf(d,sizeof d,"M=%d ST=%d UI=%d 열기 %d회",a1,a2,a3,opens);
    verdict("순서 섞어 읽기 UI→M→ST→UI", a1&&a2&&a3, d);

    /* 5. 다른 버전(도장 불일치): 모듈마다 */
    const char *nm[3]={"UI","ST","M"}; int off[3]={0,0x1000,0x2000};
    for(int k=0;k<3;k++){
        init(1,off[k]); mem[sym("mb_x")]=0; mem[sym("mb_bad")]=0; z.hl.w=(uint16_t)off[k]; call(sym("mod_load"));
        snprintf(d,sizeof d,"Z=%d mb_bad=%d",zflag(),mem[sym("mb_bad")]);
        char w[64]; snprintf(w,sizeof w,"%s 도장 불일치 → 거부",nm[k]); verdict(w, !zflag() && mem[sym("mb_bad")]!=0, d);
    }
    init(1,0x2000); mem[sym("ov_ok")]=1; mem[sym("m2_ok")]=0xAA; call(sym("m2_load"));
    verdict("M 도장 불일치 → m2_ok=0 (옛 모양)", mem[sym("m2_ok")]==0, "");

    /* 6. 파일 없음: 안내문 "<폴더>X86MV.OVL not found" */
    init(0,-1); mem[sym("mb_x")]=0; z.hl.w=0x1000; call(sym("mod_load")); int nz=!zflag();
    call(sym("m8_msg"));
    char note[200]; int i=0; while(mem[sym("mn_note")+i]!='$'&&i<190){note[i]=mem[sym("mn_note")+i]; i++;} note[i]=0;
    for(int k=0;note[k];k++) if(note[k]<32) note[k]=' ';
    snprintf(d,sizeof d,"\"%s\"",note);
    verdict("파일 없음 → 거부 + 안내문", nz && !strncmp(note,"H:\\X86MV\\X86MV.OVL not found",28), d);
    init(0,-1); mem[sym("ov_ok")]=1; mem[sym("m2_ok")]=0xAA; call(sym("m2_load"));
    verdict("M 파일 없음 → m2_ok=0", mem[sym("m2_ok")]==0, "");

    /* 7. 메모리 모자람: 모듈을 읽지 않음 */
    init(1,-1); mem[sym("ov_ok")]=0; mem[sym("ui_ok")]=1; mem[sym("m2_ok")]=0xAA; call(sym("m2_load"));
    snprintf(d,sizeof d,"m2_ok=%d ui_ok=%d 열기 %d회",mem[sym("m2_ok")],mem[sym("ui_ok")],opens);
    verdict("메모리 모자람(ov_ok=0) → 안 읽음", mem[sym("m2_ok")]==0 && mem[sym("ui_ok")]==1 && opens==0, d);

    /* 8. 크기: 파일이 짧을 때(M 뒤 조각 끝) 와 파일 끝이 .EOF 로 끝나는 경우 */
    printf("X86MV.OVL %zu B, M 뒤 조각 %zu B\n", ovln, ovln-0x3000);
    puts(bad?"ovl1: 실패 있음":"ovl1: all passed"); return bad;
}
