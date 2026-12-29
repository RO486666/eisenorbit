# Übersicht der gebackenen Modelle: einfache Beleuchtung, nebeneinander
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import sys,glob,os,numpy as np; pass
from pack1 import tex
from PIL import Image,ImageDraw
P=sys.argv[1]; o=Image.new('RGB',(1900,1500),(8,10,16)); d=ImageDraw.Draw(o); x=y=10; row=0
for f in sorted(glob.glob(WERK+'bk/%s*.npz'%P),key=lambda f:-int(np.load(f)['size'][0])):
    n=os.path.basename(f)[:-4]; A,H,N,E,T,q=tex(n); L=np.array([.62,.45,.64]); s=np.clip((N*L).sum(-1),0,1); c=(A**2.2)*(s*2.0+.12)[...,None]; tc=np.array([.02,.25,1.]) if P[0]!='d' else np.array([1.,.04,.02]); c=c*(1-T[...,None])+c*3*tc*T[...,None]+E[...,None]*(np.array([1,.7,.35])*(1-T[...,None])+tc*T[...,None]); im=Image.fromarray((np.clip(c,0,1)**(1/2.2)*255).astype('u1')); m=Image.fromarray(((H>.02)*255).astype('u1'))
    if x+im.width>1890: x=10; y+=row+26; row=0
    o.paste(im,(x,y),m); d.text((x,y+im.height+4),n+' %dx%d'%im.size,fill=(200,200,200)); x+=max(im.width,110)+14; row=max(row,im.height)
o.crop((0,0,1900,min(1500,y+row+30))).save('/tmp/sheet_%s.png'%P)
