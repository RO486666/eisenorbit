# fire2.py <nr> [n]: Explosion als Rauchkugel mit glühenden Ritzen, 25 Bilder, vormultipliziert
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import numpy as np,sys
from scipy import ndimage as nd
from multiprocessing import Pool
S=int(sys.argv[1]); n=int(sys.argv[2]) if len(sys.argv)>2 else 192; D=int(n*.42); f4=np.float32; R=np.random.default_rng(70+S)
V=[nd.zoom(R.standard_normal((32,)*3).astype(f4),2,order=3,mode='grid-wrap',grid_mode=True) for _ in range(3)]; V=[v/v.std() for v in V]
def N(x,y,z,i=0): return nd.map_coordinates(V[i],[x*8%64,y*8%64,z*8%64],order=1,mode='grid-wrap',output=f4)   # eine Beule je Einheit etwa
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def ramp(T):
    x=np.clip(T,0,1.6)[...,None]; return np.concatenate([np.clip(x*1.9,0,None)**1.8*1.5,np.clip(x*1.55-.22,0,None)**2.2*1.35,np.clip(x*1.35-.62,0,None)**2.4*1.6],-1).astype(f4)
q=np.linspace(-1,1,n,endpoint=False,dtype=f4)+1/n; zz=np.linspace(-1,1,D,dtype=f4); lob=R.standard_normal((9,3)); lob/=np.linalg.norm(lob,axis=1)[:,None]; lk=R.uniform(.10,.34,9); ls=R.uniform(6,16,9)
def frame(i):
    t=i/24; Rr=.17+.55*(1-(1-t)**3.2); X,Y,Z=np.meshgrid(q,q,zz,indexing='xy'); x,y,z=X/Rr,Y/Rr,Z/Rr; r=np.sqrt(x*x+y*y+z*z)+1e-4
    L=sum(k*np.exp((( x*v[0]+y*v[1]+z*v[2])/r-1)*s) for v,k,s in zip(lob,lk,ls)); ev=.55*t
    wx=.16*N(x*.45+3,y*.45,z*.45+ev,1); wy=.16*N(x*.45,y*.45+7,z*.45+ev,1); wz=.16*N(x*.45,y*.45,z*.45+5+ev,1); x,y,z=x+wx,y+wy,z+wz
    b=np.zeros_like(r); a=.5; fr=.62
    for o in range(5): b+=a*(np.minimum(np.abs(N(x*fr+o*3.1,y*fr+o*1.7,z*fr+ev*(1+.4*o)+o,o%3)),1.6)*.9); a*=.47; fr*=2.0   # rund nach außen, scharfe Ritzen
    b=b/.93; h=.56+1.15*L+.80*b-r*(1+.25*t); er=.95*sm(.30,1,t)*(.35+1.1*sm(.25,.95,1-b)); dens=h-er; s=sm(0,.17+.20*t,dens)*sm(1.0,.86,np.sqrt(X*X+Y*Y+Z*Z))
    s*=(1-sm(.62,1,t))**.8; crack=1-sm(.12,.62,b); heat=1.42-1.45*t**.80; T=heat+crack*(.62-.25*t)*sm(1.02,.45,t)+.45*np.clip(dens,0,.8)*(1-t)-.50*b*sm(0,.25,t); T=np.clip(T,0,1.5)*sm(1.0,.55,t+.18*b)
    dz=2/D; sg=s*(26-13*t); tau=np.cumsum(sg,2)*dz; tr=np.exp(-tau); w=tr*(1-np.exp(-sg*dz)); e=ramp(T)
    lit=np.clip(s-np.roll(s,(-int(n*.03),int(n*.02)),(0,1)),-.5,1)*0+sm(-.3,.5,nd.shift(dens,(int(n*.045),0,0),order=0,mode='nearest')*-1+dens); gl=np.stack([nd.gaussian_filter((e[...,j]*w).sum(2),n*.05) for j in range(3)],-1)
    smoke=np.array([.075,.060,.056],f4)*(.18+1.0*lit[...,None])*(1+.5*(b[...,None]-.5)); col=e*1.7+smoke
    rgb=(col*w[...,None]).sum(2)+gl*(1-tr[:,:,-1:])*.35+gl*.10; return np.dstack([rgb,1-tr[:,:,-1]]).astype(f4)
if __name__=='__main__':
    with Pool(4) as p: o=np.stack(p.map(frame,range(25),1))
    np.save(WERK+'g%d.npy'%S,o.transpose(0,2,1,3))
