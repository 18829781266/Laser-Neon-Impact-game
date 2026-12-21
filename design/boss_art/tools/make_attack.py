from PIL import Image, ImageFilter, ImageEnhance
import numpy as np, os
BASE=os.path.expanduser('~/workspace/games/Laser-Neon-Impact-boss-art')
RAW=os.path.join(BASE,'sprites_attack/raw'); OUT=os.path.join(BASE,'sprites_attack')
pairs=[
('media-generation-redraw-the-same-two-pixel-art-0-adb8b38d-5a0c-496c-ae67-c983c746abef.webp','S03_ARES-01_重盾破城者_attack.png','S06_TITAN-09_霓虹粉碎者_attack.png'),
('media-generation-redraw-the-same-two-pixel-art-0-8289f80d-cd71-4334-bf06-35015939661b.webp','S10_VALKYRIE-07_苍穹裂风使_attack.png','S15_ARCADIA-X_神圣蜂巢母舰_attack.png'),
('media-generation-redraw-the-same-two-pixel-art-0-e36eb1c6-69ba-4912-b68e-a7d07a9e80bb.webp','S18_KAGERO-ZERO_影流剑圣零式_attack.png','S20_CHRONOS-IV_时空裁决官_attack.png'),
('media-generation-redraw-the-same-two-pixel-art-0-7b4e9b3f-fa88-4474-bf62-5ffd194c302f.webp','S23_SURTR-08_炼狱熔炉巨神_attack.png','S25_OUROBOROS-Ω_衔尾蛇神明核心_attack.png'),
]
def chroma(im):
    a=np.asarray(im).astype(np.float32)
    key=np.median(np.concatenate([a[:20,:20].reshape(-1,3),a[:20,-20:].reshape(-1,3),a[-20:,:20].reshape(-1,3),a[-20:,-20:].reshape(-1,3)]),axis=0)
    dist=np.sqrt(((a-key)**2).sum(axis=2))
    alpha=np.clip((dist-45)/70,0,1)
    r,g,b=a[:,:,0],a[:,:,1],a[:,:,2]
    if key[1]>key[0]+40 and key[1]>key[2]+40:
        dom=g-np.maximum(r,b); alpha*=np.clip((70-dom)/50,0,1)
        a[:,:,1]=np.minimum(g,np.maximum(r,b)+25)
    elif key[0]>key[1]+40 and key[2]>key[1]+40:
        dom=np.minimum(r,b)-g; alpha*=np.clip((70-dom)/50,0,1)
        m=np.minimum(r,b); a[:,:,0]=np.where(r==m,np.minimum(r,g+35),r); a[:,:,2]=np.where(b==m,np.minimum(b,g+35),b)
    out=np.dstack([np.clip(a,0,255),alpha*255]).astype(np.uint8)
    return Image.fromarray(out,'RGBA')
def sprite(half,idle_name):
    cut=chroma(half)
    bbox=cut.getchannel('A').point(lambda v:255 if v>40 else 0).getbbox()
    cut=cut.crop(bbox)
    _a=cut.getchannel('A')
    rgb=ImageEnhance.Contrast(ImageEnhance.Color(cut.convert('RGB')).enhance(1.18)).enhance(1.08)
    cut=rgb.convert('RGBA'); cut.putalpha(_a)
    scale=144/max(cut.size)
    gw,gh=max(1,round(cut.width*scale)),max(1,round(cut.height*scale))
    small=cut.resize((gw,gh),Image.BOX)
    arr=np.asarray(small).copy(); arr[:,:,3]=np.where(arr[:,:,3]>105,255,0)
    rgb=Image.fromarray(arr,'RGBA').convert('RGB').quantize(colors=64,method=Image.MEDIANCUT).convert('RGB')
    small=rgb.convert('RGBA'); small.putalpha(Image.fromarray(arr[:,:,3]))
    dil=small.getchannel('A').filter(ImageFilter.MaxFilter(3))
    outline=Image.new('RGBA',small.size,(12,9,20,255)); outline.putalpha(dil); outline.alpha_composite(small)
    big=outline.resize((gw*3,gh*3),Image.NEAREST)
    # match idle content height so frames swap without body size jump
    idle=Image.open(os.path.join(BASE,'sprites',idle_name))
    ib=idle.getchannel('A').getbbox(); ih=ib[3]-ib[1]
    s=ih/big.height
    if big.width*s>492: s=492/big.width
    nw,nh=max(1,round(big.width*s)),max(1,round(big.height*s))
    big=big.resize((nw,nh),Image.NEAREST)
    canvas=Image.new('RGBA',(512,512),(0,0,0,0))
    canvas.alpha_composite(big,((512-nw)//2,496-nh))
    return canvas
results=[]
for src,ln,rn in pairs:
    im=Image.open(os.path.join(RAW,src)).convert('RGB'); w,h=im.size; mid=w//2
    for half,name in [(im.crop((0,0,mid,h)),ln),(im.crop((mid,0,w,h)),rn)]:
        sp=sprite(half,name.replace('_attack.png','_sprite.png'))
        sp.save(os.path.join(OUT,name)); results.append(sp)
        bb=sp.getchannel('A').getbbox(); print(name,'content',bb[2]-bb[0],'x',bb[3]-bb[1])
sheet=Image.new('RGBA',(2048,1024),(0,0,0,0))
for i,sp in enumerate(results): sheet.alpha_composite(sp,((i%4)*512,(i//4)*512))
sheet.save(os.path.join(OUT,'00_Boss攻击姿态精灵图集_4x2.png'))
prev=Image.new('RGB',(1024,1024),(235,235,235))
for yy in range(0,512,32):
    for xx in range(0,1024,32):
        if (xx//32+yy//32)%2: prev.paste((185,185,185),(xx,yy,xx+32,yy+32))
small=sheet.resize((1024,512),Image.NEAREST); prev.paste(small,(0,0),small)
dark=Image.new('RGB',(1024,512),(16,18,36)); dark.paste(small,(0,0),small); prev.paste(dark,(0,512))
prev.save(os.path.join(OUT,'00_攻击精灵预览_棋盘格与深色底.jpg'),quality=90)
print('done')
