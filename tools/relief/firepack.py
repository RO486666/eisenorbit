import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import numpy as np
from PIL import Image
def tone(c): c=c*.9; c=(c*(2.51*c+.03))/(c*(2.43*c+.59)+.14); return np.clip(c,0,1)**(1/2.2)
o=[np.load(WERK+'g%d.npy'%i) for i in (0,1)]; n=o[0].shape[1]; S=np.zeros((5*n,10*n,4),'f4')
for v in (0,1):
    for i in range(25):
        f=o[v][i].transpose(1,0,2); a=f[...,3:]; e=np.linspace(-1,1,n); m=np.clip((1-np.hypot(*np.meshgrid(e,e)))/.12,0,1)[...,None]; S[i//5*n:i//5*n+n,v*5*n+i%5*n:v*5*n+i%5*n+n]=np.dstack([tone(f[...,:3])*m,a*m])
S[...,3]=np.maximum(S[...,3],S[...,:3].max(-1)*.45); S[S[...,3]<.012]=0
Image.fromarray((np.clip(S,0,1)*255+.5).astype('u1')).save(SPIEL+'assets/fire.webp',quality=88,exact=True,method=6)
print(S.shape)
