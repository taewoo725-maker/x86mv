from PIL import Image, ImageDraw, ImageFont
import glob
fp='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
F=ImageFont.truetype(fp,15,index=1); FB=ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc',16,index=1)
W,H=644,552
im=Image.new('RGB',(W,H),(240,240,240)); d=ImageDraw.Draw(im)
def lab(t,x,y,f=F,c=(0,0,0)): d.text((x,y+1),t,font=f,fill=c)
def edit(x,y,w,h,t='',c=(0,0,0)):
    d.rectangle([x,y,x+w,y+h],fill='white',outline=(122,122,122)); d.text((x+4,y+3),t,font=F,fill=c)
def btn(x,y,w,h,t,f=F,default=False):
    d.rectangle([x,y,x+w,y+h],fill=(225,225,225),outline=(0,120,215) if default else (173,173,173),width=2 if default else 1)
    tw=d.textlength(t,font=f); d.text((x+(w-tw)/2,y+(h-18)/2),t,font=f,fill=(0,0,0))
def combo(x,y,w,t):
    edit(x,y,w,24,t); d.rectangle([x+w-20,y+1,x+w-1,y+23],fill=(225,225,225)); d.polygon([(x+w-15,y+10),(x+w-5,y+10),(x+w-10,y+15)],fill=(60,60,60))
L0=14;Wd=616
lab('영상 파일',L0,15); edit(L0+84,10,Wd-84-96,24,'D:\\영상\\뮤직비디오.mp4'); btn(L0+Wd-90,9,90,26,'찾아보기...')
lab('저장 파일',L0,49); edit(L0+84,44,Wd-84-96,24,'D:\\영상\\뮤직비디오.MVC'); btn(L0+Wd-90,43,90,26,'저장 위치...')
lab('형식',L0,89); combo(L0+84,84,Wd-84,'MVC  — SCREEN 12 (YJK, 19268색)')
lab('V9958 이상 필요. 색이 가장 풍부합니다. 기본 5프레임/초.',L0+84,114,c=(90,90,90))
lab('속도',L0,145); combo(L0+84,140,160,'자동 (형식 기본값)')
lab('화면 비율',L0+262,145); combo(L0+336,140,Wd-336,'꽉 채움 (좌우가 잘림)')
lab('디더(0~100)',L0,181); edit(L0+84,176,56,24,'75')
lab('시작(초)',L0+160,181); edit(L0+224,176,64,24,'')
lab('길이(초)',L0+306,181); edit(L0+370,176,64,24,'')
d.rectangle([L0+456,180,L0+469,193],fill='white',outline=(51,51,51)); lab('소리 넣지 않음',L0+476,177)
lab('ffmpeg',L0,217); edit(L0+84,212,Wd-84-96,24,''); btn(L0+Wd-90,211,90,26,'찾아보기...')
lab('ffmpeg.exe: 이 프로그램 옆에서 찾았습니다',L0+84,240,c=(90,90,90))
btn(L0,270,130,34,'변환 시작',FB,True); btn(L0+140,270,90,34,'중지'); 
d.rectangle([L0,316,L0+Wd,336],fill=(230,230,230),outline=(188,188,188)); d.rectangle([L0,316,L0+int(Wd*0.37),336],fill=(6,176,37))
lab('1,850 / 5,000 프레임  (37%)   초당 21.4 프레임   남은 시간 약 2:27',L0,340)
d.rectangle([L0,366,L0+Wd,516],fill='white',outline=(122,122,122))
logt=['X86MVCONV V1.3.0','wrote ...  (변환이 끝나면 여기에 결과가 적힙니다)']
for i,t in enumerate(logt): d.text((L0+5,370+i*18),t,font=ImageFont.truetype(fp,13,index=1),fill=(0,0,0))
lab('X86MVCONV V1.3.0  —  변환한 파일을 MSX 의 X86MV 와 같은 폴더(또는 USB)에 복사해서 보세요.',L0,527,c=(90,90,90))
im.save('/home/claude/cv/gui/창시안.png')
