"""Builds grown plants seen from above, with fruit, out of our own photos. Writes top-*.webp (leaves) and ripe-*.webp (leaves and fruit)."""
from PIL import Image,ImageFilter,ImageChops
import numpy as np,random,math,os,sys
A='/home/user/planta-app/'
T=A+'Garden/Resources/Tops/'; P=A+'Art/photos/'
SRC='/home/user/tools/tops-src/'; os.makedirs(SRC,exist_ok=True)
def top(n):
    if not os.path.exists(SRC+n+'.webp'): Image.open(T+'top-'+n+'.webp').save(SRC+n+'.webp',lossless=True)
    return Image.open(SRC+n+'.webp').convert('RGBA')
def comp(m,seed=None):
    from collections import deque
    h,w=m.shape; lab=np.zeros((h,w),int); best=None;k=0
    for y in range(0,h,3):
        for x in range(0,w,3):
            if m[y,x] and not lab[y,x]:
                k+=1;q=deque([(y,x)]);lab[y,x]=k;c=0
                while q:
                    a,b=q.popleft();c+=1
                    for u,v in((a+1,b),(a-1,b),(a,b+1),(a,b-1)):
                        if 0<=u<h and 0<=v<w and m[u,v] and not lab[u,v]: lab[u,v]=k;q.append((u,v))
                if best is None or c>best[1]: best=(k,c)
    return lab==best[0]
def ball(photo,box,ok,size=300,grow=0):
    im=Image.open(P+photo+'.jpg').convert('RGB'); W,H=im.size; im=im.crop([int(b*(W if i%2==0 else H)) for i,b in enumerate(box)]); im.thumbnail((size,size))
    hsv=np.asarray(im.convert('HSV')).astype(int); rgb=np.asarray(im).astype(int)
    m=comp(ok(hsv,rgb)); M=Image.fromarray((m*255).astype('uint8')).filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.MinFilter(15)).filter(ImageFilter.GaussianBlur(1.6))
    im=im.convert('RGBA'); im.putalpha(M); b=M.getbbox(); return im.crop(b)
red=lambda h,r:((h[...,0]<14)|(h[...,0]>240))&(h[...,1]>130)&(h[...,2]>70)
def put(C,im,x,y,s,a,sh=.5,bright=1.0):
    k=s/max(im.size); i=im.resize((max(1,round(im.width*k)),max(1,round(im.height*k))),Image.LANCZOS).rotate(a,expand=True,resample=Image.BICUBIC)
    if bright!=1: r=np.asarray(i).astype(float); r[...,:3]*=bright; i=Image.fromarray(r.clip(0,255).astype('uint8'),'RGBA')
    p=(round(x-i.width/2),round(y-i.height/2)); al=i.getchannel('A').filter(ImageFilter.GaussianBlur(4)).point(lambda v:int(v*sh)); d=Image.new('RGBA',i.size,(0,0,0,0)); d.putalpha(al)
    C.alpha_composite(Image.new('RGBA',C.size),(0,0)); lay=Image.new('RGBA',C.size); lay.paste(d,(p[0]+3,p[1]+5)); C.alpha_composite(lay); lay=Image.new('RGBA',C.size); lay.paste(i,p); C.alpha_composite(lay)
def bush(n,leaf,seed,rings,fruit=None,fs=70,nf=7,over=3):
    random.seed(seed); N=520; out=[]
    for ripe in(False,True):
        random.seed(seed); C=Image.new('RGBA',(N,N))
        for r,c,s,b in rings:
            o=random.random()*360
            for i in range(c):
                a=math.radians(o+360/c*i+random.uniform(-12,12)); put(C,leaf,N/2+math.cos(a)*r,N/2+math.sin(a)*r,s*random.uniform(.92,1.08),random.uniform(0,360),bright=b)
        if ripe and fruit:
            pts=[(math.radians(360/nf*i+random.uniform(-18,18)),random.uniform(80,175)) for i in range(nf)]
            for i,(a,r) in enumerate(pts): f=fruit[i%len(fruit)]; put(C,f,N/2+math.cos(a)*r,N/2+math.sin(a)*r,fs*random.uniform(.85,1.12),random.uniform(-40,40),sh=.7)
            # a few leaves lie over the fruit
            for i in range(over): a,r=pts[i*2%nf]; put(C,leaf,N/2+math.cos(a+.24)*(r+22),N/2+math.sin(a+.24)*(r+22),rings[-1][2]*.62,random.uniform(0,360))
        out.append(C.resize((420,420),Image.LANCZOS))
    return out
def save(n,a):
    a[0].save(T+f'top-{n}.webp',quality=86,method=6)
    if a[1]: a[1].save(T+f'ripe-{n}.webp',quality=86,method=6)
def oval(photo,cx,cy,rx,ry,p=2.2):
    im=Image.open(P+photo+'.jpg').convert('RGB'); W,H=im.size; x0,y0,x1,y1=[int(v) for v in((cx-rx)*W,(cy-ry)*H,(cx+rx)*W,(cy+ry)*H)]; im=im.crop((x0,y0,x1,y1)); w,h=im.size
    y,x=np.mgrid[0:h,0:w]; m=(np.abs((x-w/2)/(w/2))**p+np.abs((y-h/2)/(h/2))**p)<.97
    im=im.convert('RGBA'); im.putalpha(Image.fromarray((m*255).astype('uint8')).filter(ImageFilter.GaussianBlur(2))); im.thumbnail((300,300)); return im
tom=oval('tomato',.512,.63,.155,.215); pep=oval('bell-pepper',.295,.41,.152,.232,2.8)
ber=oval('strawberry',.487,.735,.066,.155,1.9); head=oval('broccoli',.5,.45,.33,.45,2.3)
if __name__=='__main__':
    tl=top('tomato'); bl=top('bell-pepper')
    save('tomato',bush('tomato',tl,3,[(150,7,230,.72),(95,6,230,.88),(0,1,250,1)],[tom],80,8,3))
    save('cherry-tomato',bush('cherry',tl,8,[(150,7,220,.72),(90,6,220,.88),(0,1,240,1)],[tom],44,16,2))
    save('bell-pepper',bush('pepper',bl,5,[(165,9,190,.62),(110,8,190,.8),(50,5,180,.95),(0,1,190,1.05)],[pep],96,6,2))
    sl=top('strawberry'); a=bush('straw',sl,4,[(120,6,250,.8),(0,1,300,1)],[ber],54,9,2); a[0]=None; a[1].save(T+'ripe-strawberry.webp',quality=86,method=6)
    br=top('broccoli'); C=bush('broc',br,6,[(60,3,470,.75),(0,1,480,.95)])[0]; put(C,head,210,210,170,0,sh=.7); C.save(T+'ripe-broccoli.webp',quality=86,method=6)
    S=Image.new('RGB',(1500,620),'#4a3a2c')
    for i,n in enumerate(['tomato','cherry-tomato','bell-pepper']):
        for j,k in enumerate(['top','ripe']): im=Image.open(T+f'{k}-{n}.webp').convert('RGBA').resize((300,300)); S.paste(im,(i*310+5,j*310+5),im)
    for i,n in enumerate(['strawberry','broccoli']): im=Image.open(T+f'ripe-{n}.webp').convert('RGBA').resize((280,280)); S.paste(im,(930+i*285,320),im)
    for i,f in enumerate((tom,pep,ber)): f=f.copy(); f.thumbnail((180,180)); S.paste(f,(950+i*185,10),f)
    S.save('/tmp/t2.jpg')
