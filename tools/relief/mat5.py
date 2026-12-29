# Werkstoffe: große Panzerplatten mit feinen Fugen, Laufspuren, Rost, Kantenabrieb.
import bpy, math
from mats import _nt, emit, flat, rock, earth, clouds, gas
def M(N,L,mode,f,a,b):
    m=N.new('ShaderNodeMix'); m.data_type='RGBA'; m.blend_type=mode
    for i,v in ((0,f),(6,a),(7,b)):
        if hasattr(v,'links'): L.new(v,m.inputs[i])
        elif i==0: m.inputs[0].default_value=v
        else: m.inputs[i].default_value=(*v,1) if len(v)==3 else v
    return m.outputs[2]
def mr(N,L,x,a,b,c=0,d=1):
    r=N.new('ShaderNodeMapRange'); L.new(x,r.inputs[0]); r.inputs[1].default_value=a; r.inputs[2].default_value=b; r.inputs[3].default_value=c; r.inputs[4].default_value=d; return r.outputs[0]
def ma(N,L,op,a,b):
    m=N.new('ShaderNodeMath'); m.operation=op
    for i,v in enumerate((a,b)):
        if hasattr(v,'links'): L.new(v,m.inputs[i])
        else: m.inputs[i].default_value=v
    return m.outputs[0]
def armor(name,col,metal=.5,rough=.45,var=.16,scale=5.0,seam=.6,wear=.5,rust=0.0,dirt=.6,streak=.5,coat=0.0):
    m,nt,N,L=_nt(name); co=N.new('ShaderNodeTexCoord').outputs['Object']
    def brick(sc,w,h,off,v,mo,shift=0):
        mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(sc,)*3; mp.inputs['Location'].default_value=(shift,shift*.37,0); L.new(co,mp.inputs[0])
        # Schmale Verschiebung je Reihe, damit es nicht wie Mauerwerk aussieht
        b=N.new('ShaderNodeTexBrick'); b.offset=off; b.offset_frequency=3; b.squash=.55; b.squash_frequency=2; b.inputs['Scale'].default_value=1; b.inputs['Mortar Size'].default_value=mo; b.inputs['Mortar Smooth'].default_value=.05; b.inputs['Brick Width'].default_value=w; b.inputs['Row Height'].default_value=h
        b.inputs['Color1'].default_value=(1-v,)*3+(1,); b.inputs['Color2'].default_value=(1+v*.5,)*3+(1,); b.inputs['Mortar'].default_value=(1-seam,)*3+(1,); L.new(mp.outputs[0],b.inputs['Vector']); return b
    def noise(sc,det=8,ro=.62,st=(1,1,1),loc=0):
        mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=st; mp.inputs['Location'].default_value=(loc,)*3; L.new(co,mp.inputs[0]); n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=sc; n.inputs['Detail'].default_value=det; n.inputs['Roughness'].default_value=ro; L.new(mp.outputs[0],n.inputs['Vector']); return n.outputs[0]
    big=brick(scale,1.7,.62,.31,var,.012); fine=brick(scale*2.7,1.3,.55,.43,var*.8,.022,3.1); mask=mr(N,L,noise(2.6,2,.5,(1,1,1),7),.50,.54)
    c=M(N,L,'MULTIPLY',1.0,col,big.outputs['Color']); c=M(N,L,'MULTIPLY',ma(N,L,'MULTIPLY',mask,.75),c,fine.outputs['Color'])
    n1=noise(3.0); s1=noise(9.0,6,.6,(.18,1,1),2); c=M(N,L,'MULTIPLY',1.0,c,(1,1,1)); 
    g=N.new('ShaderNodeCombineColor'); q=ma(N,L,'MULTIPLY',mr(N,L,n1,.3,.7,1-.35*dirt,1.10),mr(N,L,s1,.35,.62,1-.45*streak,1.04)); [L.new(q,g.inputs[i]) for i in range(3)]; c=M(N,L,'MULTIPLY',1.0,c,g.outputs[0])
    ao=N.new('ShaderNodeAmbientOcclusion'); ao.samples=4; ao.inputs['Distance'].default_value=.10; aq=mr(N,L,ao.outputs['AO'],.35,.95,1-.70*dirt-.1,1); g2=N.new('ShaderNodeCombineColor'); [L.new(aq,g2.inputs[i]) for i in range(3)]; c=M(N,L,'MULTIPLY',1.0,c,g2.outputs[0])
    bv=N.new('ShaderNodeBevel'); bv.samples=4; bv.inputs[0].default_value=.010; ge=N.new('ShaderNodeNewGeometry'); d=N.new('ShaderNodeVectorMath'); d.operation='DOT_PRODUCT'; L.new(bv.outputs[0],d.inputs[0]); L.new(ge.outputs['Normal'],d.inputs[1]); ed=mr(N,L,d.outputs['Value'],.97,.82)
    c=M(N,L,'MIX',ma(N,L,'MULTIPLY',ma(N,L,'MULTIPLY',ed,wear),mr(N,L,noise(14,4,.6,(1,1,1),4),.35,.6)),c,tuple(min(1,v*1.7+.12) for v in col))
    b=N.new('ShaderNodeBsdfPrincipled'); rg=mr(N,L,n1,.3,.7,rough-.10,rough+.14); me=metal
    if rust:
        r1=noise(4.2,12,.72,(1,1,1),9); r2=mr(N,L,ma(N,L,'ADD',r1,ma(N,L,'MULTIPLY',ma(N,L,'SUBTRACT',1.0,ao.outputs['AO']),.35)),.62-.20*rust,.72-.16*rust); r3=noise(22,8,.7,(1,1,1),1)
        rc=N.new('ShaderNodeValToRGB'); e=rc.color_ramp.elements; e[0].position=.32; e[0].color=(.045,.018,.010,1); e[1].position=.68; e[1].color=(.20,.075,.030,1); L.new(r3,rc.inputs[0]); c=M(N,L,'MIX',ma(N,L,'MULTIPLY',r2,.9),c,rc.outputs[0]); rg=ma(N,L,'ADD',rg,ma(N,L,'MULTIPLY',r2,.35)); me=mr(N,L,r2,0,1,metal,.05)
    L.new(c,b.inputs['Base Color']); L.new(rg,b.inputs['Roughness'])
    if hasattr(me,'links'): L.new(me,b.inputs['Metallic'])
    else: b.inputs['Metallic'].default_value=me
    if coat: b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.12; 
    bm=N.new('ShaderNodeBump'); bm.invert=True; bm.inputs['Strength'].default_value=.35; bm.inputs['Distance'].default_value=.008; L.new(big.outputs['Fac'],bm.inputs['Height']); L.new(bm.outputs[0],b.inputs['Normal'])
    o=N.new('ShaderNodeOutputMaterial'); L.new(b.outputs[0],o.inputs[0]); return m
def ramp(N,L,f,*st):
    r=N.new('ShaderNodeValToRGB'); e=r.color_ramp.elements
    while len(e)<len(st): e.new(.5)
    for i,(p,c) in enumerate(st): e[i].position=p; e[i].color=(*c,1)
    L.new(f,r.inputs[0]); return r.outputs[0]
def world(name,kind):
    m,nt,N,L=_nt(name); co=N.new('ShaderNodeTexCoord').outputs['Object']
    def noise(sc,det=12,ro=.6,dist=0,off=0,st=(1,1,1)):
        mp=N.new('ShaderNodeMapping'); mp.inputs['Location'].default_value=(off,off*.7,off*.3); mp.inputs['Scale'].default_value=st; L.new(co,mp.inputs[0]); n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=sc; n.inputs['Detail'].default_value=det; n.inputs['Roughness'].default_value=ro; n.inputs['Distortion'].default_value=dist; L.new(mp.outputs[0],n.inputs['Vector']); return n.outputs[0]
    b=N.new('ShaderNodeBsdfPrincipled'); b.inputs['Roughness'].default_value=.9; b.inputs['Specular IOR Level'].default_value=.15; bm=N.new('ShaderNodeBump'); bm.inputs['Strength'].default_value=.6; bm.inputs['Distance'].default_value=.05; L.new(bm.outputs[0],b.inputs['Normal'])
    if kind=='saturn':
        n=noise(1.3,10,.62,.35,0,(.10,.10,9)); n2=noise(2.2,12,.6,1.2,4,(.6,.6,5)); f=ma(N,L,'ADD',ma(N,L,'MULTIPLY',n,.75),ma(N,L,'MULTIPLY',n2,.25))
        L.new(ramp(N,L,f,(.30,(.20,.115,.060)),(.42,(.42,.27,.14)),(.50,(.60,.45,.28)),(.57,(.36,.24,.14)),(.68,(.66,.54,.38))),b.inputs['Base Color']); nt.links.remove(b.inputs['Normal'].links[0])
    elif kind=='lava':
        n=noise(1.5,14,.62,.3); v=N.new('ShaderNodeTexVoronoi'); v.feature='DISTANCE_TO_EDGE'; v.inputs['Scale'].default_value=3.2; mp=N.new('ShaderNodeVectorMath'); mp.operation='ADD'; w=N.new('ShaderNodeTexNoise'); w.inputs['Scale'].default_value=2.4; w.inputs['Detail'].default_value=8; L.new(co,w.inputs['Vector']); sc=N.new('ShaderNodeVectorMath'); sc.operation='SCALE'; sc.inputs['Scale'].default_value=.55; L.new(w.outputs[1],sc.inputs[0]); L.new(co,mp.inputs[0]); L.new(sc.outputs[0],mp.inputs[1]); L.new(mp.outputs[0],v.inputs['Vector'])
        L.new(ramp(N,L,n,(.35,(.018,.014,.013)),(.55,(.055,.040,.034)),(.72,(.11,.080,.064))),b.inputs['Base Color']); L.new(noise(6,12,.7),bm.inputs['Height'])
        cr=mr(N,L,v.outputs['Distance'],.055,.0); reg=mr(N,L,noise(1.1,5,.55,.2,3),.47,.66); la=mr(N,L,noise(1.6,10,.6,.6,8),.60,.68); e=ma(N,L,'MAXIMUM',ma(N,L,'MULTIPLY',cr,reg),ma(N,L,'MULTIPLY',la,reg)); L.new(ramp(N,L,e,(0,(0,0,0)),(.35,(.55,.035,.004)),(.8,(1,.22,.02)),(1,(1,.55,.12))),b.inputs['Emission Color']); L.new(ma(N,L,'MULTIPLY',e,5.5),b.inputs['Emission Strength'])
    elif kind=='ice':
        n=noise(1.6,14,.6,.5); L.new(ramp(N,L,n,(.35,(.10,.17,.28)),(.5,(.34,.46,.58)),(.62,(.62,.72,.80)),(.75,(.85,.90,.94))),b.inputs['Base Color']); L.new(noise(5,14,.7,.6,2),bm.inputs['Height']); b.inputs['Roughness'].default_value=.55
    elif kind=='moon':
        n=noise(2.0,14,.62); v=N.new('ShaderNodeTexVoronoi'); v.inputs['Scale'].default_value=5; L.new(co,v.inputs['Vector']); L.new(ramp(N,L,n,(.35,(.10,.095,.09)),(.65,(.30,.285,.27))),b.inputs['Base Color']); L.new(ma(N,L,'ADD',noise(7,12,.7,0,1),mr(N,L,v.outputs['Distance'],0,.35)),bm.inputs['Height'])
    o=N.new('ShaderNodeOutputMaterial'); L.new(b.outputs[0],o.inputs[0]); return m
def ringmat(name):
    """Ringscheibe: Bänder nach Abstand, durchscheinend. Abstand steckt in der UV-Karte (u = 0 innen, 1 außen)."""
    m,nt,N,L=_nt(name); uv=N.new('ShaderNodeTexCoord').outputs['UV']; sp=N.new('ShaderNodeSeparateXYZ'); L.new(uv,sp.inputs[0]); u=sp.outputs[0]
    def n1(sc,off,det=8):
        n=N.new('ShaderNodeTexNoise'); n.noise_dimensions='1D'; n.inputs['Scale'].default_value=sc; n.inputs['Detail'].default_value=det; n.inputs['Roughness'].default_value=.75; L.new(ma(N,L,'ADD',u,off),n.inputs['W']); return n.outputs[0]
    c=ramp(N,L,n1(9,3),(.35,(.30,.22,.15)),(.5,(.55,.44,.32)),(.65,(.75,.66,.54))); a=mr(N,L,n1(14,1),.34,.62,.12,.95); gap=ramp(N,L,u,(0,(0,0,0)),(.03,(.6,.6,.6)),(.18,(.5,.5,.5)),(.20,(1,1,1)),(.60,(1,1,1)),(.615,(.04,.04,.04)),(.665,(.04,.04,.04)),(.68,(.8,.8,.8)),(.96,(.6,.6,.6)),(1,(0,0,0)))
    k=N.new('ShaderNodeSeparateColor'); L.new(gap,k.inputs[0]); al=ma(N,L,'MULTIPLY',a,k.outputs[0]); d=N.new('ShaderNodeBsdfDiffuse'); L.new(c,d.inputs[0]); tl=N.new('ShaderNodeBsdfTranslucent'); L.new(c,tl.inputs[0]); mx=N.new('ShaderNodeMixShader'); mx.inputs[0].default_value=.4; L.new(d.outputs[0],mx.inputs[1]); L.new(tl.outputs[0],mx.inputs[2]); t=N.new('ShaderNodeBsdfTransparent'); x=N.new('ShaderNodeMixShader'); L.new(al,x.inputs[0]); L.new(t.outputs[0],x.inputs[1]); L.new(mx.outputs[0],x.inputs[2]); o=N.new('ShaderNodeOutputMaterial'); L.new(x.outputs[0],o.inputs[0]); return m
