from PIL import Image, ImageDraw, ImageFont, ImageEnhance
import os
BASE=os.path.expanduser('~/workspace/games/Laser-Neon-Impact-boss-art')
OUT=os.path.join(BASE,'gifs'); os.makedirs(OUT,exist_ok=True)
BOLD='/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
bosses=[
('S03','ARES-01','重盾破城者',(34,211,238)),('S06','TITAN-09','霓虹粉碎者',(244,63,180)),
('S10','VALKYRIE-07','苍穹裂风使',(125,232,255)),('S15','ARCADIA-X','神圣蜂巢母舰',(52,255,160)),
('S18','KAGERO-ZERO','影流剑圣零式',(192,110,255)),('S20','CHRONOS-IV','时空裁决官',(255,196,64)),
('S23','SURTR-08','炼狱熔炉巨神',(255,122,26)),('S25','OUROBOROS-Ω','衔尾蛇神明核心',(255,80,200)),
]
def bg(accent,label=None,sub=None):
    im=Image.new('RGB',(512,512),(10,12,28))
    d=ImageDraw.Draw(im,'RGBA')
    for y in range(512):
        t=y/512; d.line([(0,y),(512,y)],fill=(int(10+14*t),int(12+10*t),int(28+22*t),255))
    # grid dots
    for x in range(32,512,64):
        for y in range(32,480,64): d.ellipse([x-2,y-2,x+2,y+2],fill=accent+(46,))
    d.ellipse([86,462,426,508],fill=accent+(42,))
    d.line([(24,496),(488,496)],fill=accent+(230,),width=3)
    for x in range(24,489,46): d.line([(x,496),(x-14,512)],fill=accent+(110,),width=3)
    if label:
        d.text((28,24),label,font=ImageFont.truetype(BOLD,30,index=2),fill=(255,255,255,255))
        d.text((29,62),sub,font=ImageFont.truetype(BOLD,20,index=2),fill=accent+(255,))
    return im
def frame(sprite,accent,label,sub,dx=0,dy=0,flash=False,tag=''):
    im=bg(accent,label,sub)
    sp=sprite
    if flash:
        sp=ImageEnhance.Brightness(sp.convert('RGB')).enhance(2.2).convert('RGBA')
        sp.putalpha(sprite.getchannel('A'))
    im.paste(sp,(dx,dy),sp)
    if tag:
        d=ImageDraw.Draw(im,'RGBA')
        f=ImageFont.truetype(BOLD,22,index=2); tw=d.textlength(tag,font=f)
        d.rounded_rectangle([512-tw-52,24,484,62],radius=8,fill=accent+(235,))
        d.text((512-tw-38,31),tag,font=f,fill=(6,8,20,255))
    return im
def save_gif(frames,durations,path):
    frames[0].save(path,save_all=True,append_images=frames[1:],duration=durations,loop=0,optimize=True)
    print(path,os.path.getsize(path)//1024,'KB')
all_idle=[]; all_atk=[]
for stage,code,name,accent in bosses:
    idle=Image.open(os.path.join(BASE,'sprites',f'{stage}_{code}_{name}_sprite.png')).convert('RGBA')
    atk=Image.open(os.path.join(BASE,'sprites_attack',f'{stage}_{code}_{name}_attack.png')).convert('RGBA')
    all_idle.append((idle,accent,stage)); all_atk.append((atk,accent,stage))
    label=f'{stage} · {name}'; sub=code
    frames=[
        frame(idle,accent,label,sub,tag='待机'),
        frame(idle,accent,label,sub,dy=-5,tag='待机'),
        frame(idle,accent,label,sub,tag='待机'),
        frame(atk,accent,label,sub,flash=True,tag='攻击!'),
        frame(atk,accent,label,sub,tag='攻击!'),
        frame(atk,accent,label,sub,dx=-4,tag='攻击!'),
        frame(atk,accent,label,sub,tag='攻击!'),
    ]
    save_gif(frames,[620,190,260,75,620,85,300],os.path.join(OUT,f'{stage}_{code}_{name}_待机攻击.gif'))
# combined 4x2, cell 256
def grid(items,dy=0,dx=0,flash=False,tag=''):
    im=Image.new('RGB',(1024,512),(10,12,28)); d=ImageDraw.Draw(im,'RGBA')
    for i,(sp,accent,stage) in enumerate(items):
        cx,cy=(i%4)*256,(i//4)*256
        d.rectangle([cx,cy,cx+255,cy+255],outline=accent+(160,),width=2)
        d.line([(cx+10,cy+248),(cx+246,cy+248)],fill=accent+(220,),width=2)
        s=sp.resize((256,256),Image.NEAREST)
        if flash:
            s2=ImageEnhance.Brightness(s.convert('RGB')).enhance(2.2).convert('RGBA'); s2.putalpha(s.getchannel('A')); s=s2
        im.paste(s,(cx+dx,cy+dy),s)
        d.text((cx+10,cy+8),stage,font=ImageFont.truetype(BOLD,18,index=2),fill=accent+(255,))
    if tag:
        f=ImageFont.truetype(BOLD,24,index=2); tw=d.textlength(tag,font=f)
        d.rounded_rectangle([1024-tw-40,10,1014,50],radius=8,fill=(255,60,60,235))
        d.text((1024-tw-27,16),tag,font=f,fill=(255,255,255,255))
    return im
frames=[grid(all_idle,tag='待机'),grid(all_idle,dy=-3,tag='待机'),grid(all_idle,tag='待机'),
        grid(all_atk,flash=True,tag='攻击!'),grid(all_atk,tag='攻击!'),grid(all_atk,dx=-2,tag='攻击!'),grid(all_atk,tag='攻击!')]
save_gif(frames,[620,190,260,75,620,85,300],os.path.join(OUT,'00_全部Boss待机攻击两帧动画.gif'))
