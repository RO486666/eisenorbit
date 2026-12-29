import bpy, math
def _nt(name):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); return m,nt,nt.nodes,nt.links
def emit(name,col,k=1.0):
    m,nt,N,L=_nt(name); e=N.new('ShaderNodeEmission'); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=k
    o=N.new('ShaderNodeOutputMaterial'); L.new(e.outputs[0],o.inputs[0]); return m
def flat(name,col,rough=.5,metal=0.0,coat=0.0,em=0.0):
    m,nt,N,L=_nt(name); b=N.new('ShaderNodeBsdfPrincipled'); b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if coat: b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.08
    if em: b.inputs['Emission Color'].default_value=(*col,1); b.inputs['Emission Strength'].default_value=em
    o=N.new('ShaderNodeOutputMaterial'); L.new(b.outputs[0],o.inputs[0]); return m
def metal(name,col,var=.25,scale=9.0,metallic=.55,rough=.48,wear=.5,seam=.55):
    """Rumpfplatten: Farbfelder, Fugen, Kantenabrieb, Schmutz in den Ecken."""
    m,nt,N,L=_nt(name)
    co=N.new('ShaderNodeTexCoord'); 
    mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(scale,scale,scale); L.new(co.outputs['Object'],mp.inputs[0])
    br=N.new('ShaderNodeTexBrick'); br.offset=.37; br.inputs['Scale'].default_value=1.0; br.inputs['Mortar Size'].default_value=.022; br.inputs['Mortar Smooth'].default_value=.1; br.inputs['Brick Width'].default_value=.9; br.inputs['Row Height'].default_value=.42
    br.inputs['Color1'].default_value=(1-var,1-var,1-var,1); br.inputs['Color2'].default_value=(1+var*.4,1+var*.4,1+var*.4,1); br.inputs['Mortar'].default_value=(1-seam,)*3+(1,)
    L.new(mp.outputs[0],br.inputs['Vector'])
    ns=N.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value=3.2; ns.inputs['Detail'].default_value=8; ns.inputs['Roughness'].default_value=.65; L.new(co.outputs['Object'],ns.inputs['Vector'])
    rp=N.new('ShaderNodeMapRange'); rp.inputs[1].default_value=.3; rp.inputs[2].default_value=.7; rp.inputs[3].default_value=.72; rp.inputs[4].default_value=1.12; L.new(ns.outputs[0],rp.inputs[0])
    m1=N.new('ShaderNodeMix'); m1.data_type='RGBA'; m1.blend_type='MULTIPLY'; m1.inputs[0].default_value=1; m1.inputs[6].default_value=(*col,1); L.new(br.outputs['Color'],m1.inputs[7])
    m2=N.new('ShaderNodeMix'); m2.data_type='RGBA'; m2.blend_type='MULTIPLY'; m2.inputs[0].default_value=1; L.new(m1.outputs[2],m2.inputs[6]); L.new(rp.outputs[0],m2.inputs[7])
    ao=N.new('ShaderNodeAmbientOcclusion'); ao.samples=4; ao.inputs['Distance'].default_value=.12
    ar=N.new('ShaderNodeMapRange'); ar.inputs[1].default_value=.35; ar.inputs[2].default_value=.95; ar.inputs[3].default_value=.32; ar.inputs[4].default_value=1; L.new(ao.outputs['AO'],ar.inputs[0])
    m3=N.new('ShaderNodeMix'); m3.data_type='RGBA'; m3.blend_type='MULTIPLY'; m3.inputs[0].default_value=1; L.new(m2.outputs[2],m3.inputs[6]); L.new(ar.outputs[0],m3.inputs[7])
    b=N.new('ShaderNodeBsdfPrincipled'); b.inputs['Metallic'].default_value=metallic; b.inputs['Roughness'].default_value=rough
    if wear:   # blanke Kanten
        bv=N.new('ShaderNodeBevel'); bv.samples=4; bv.inputs[0].default_value=.012; g=N.new('ShaderNodeNewGeometry')
        dt=N.new('ShaderNodeVectorMath'); dt.operation='DOT_PRODUCT'; L.new(bv.outputs[0],dt.inputs[0]); L.new(g.outputs['Normal'],dt.inputs[1])
        w=N.new('ShaderNodeMapRange'); w.inputs[1].default_value=.97; w.inputs[2].default_value=.82; w.inputs[3].default_value=0; w.inputs[4].default_value=wear; L.new(dt.outputs['Value'],w.inputs[0])
        m4=N.new('ShaderNodeMix'); m4.data_type='RGBA'; L.new(w.outputs[0],m4.inputs[0]); L.new(m3.outputs[2],m4.inputs[6]); m4.inputs[7].default_value=(min(1,col[0]*1.9+.15),min(1,col[1]*1.9+.15),min(1,col[2]*1.9+.16),1)
        L.new(m4.outputs[2],b.inputs['Base Color'])
    else: L.new(m3.outputs[2],b.inputs['Base Color'])
    bm=N.new('ShaderNodeBump'); bm.inputs['Strength'].default_value=.35; bm.inputs['Distance'].default_value=.01; L.new(br.outputs['Fac'],bm.inputs['Height']); bm.invert=True
    L.new(bm.outputs[0],b.inputs['Normal'])
    o=N.new('ShaderNodeOutputMaterial'); L.new(b.outputs[0],o.inputs[0]); return m
def rock(name,col,ore=None):
    m,nt,N,L=_nt(name); co=N.new('ShaderNodeTexCoord'); n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=3; n.inputs['Detail'].default_value=10; n.inputs['Roughness'].default_value=.7; L.new(co.outputs['Object'],n.inputs[0])
    r=N.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.3; r.color_ramp.elements[1].position=.75; r.color_ramp.elements[0].color=(*[c*.35 for c in col],1); r.color_ramp.elements[1].color=(*[min(1,c*1.4) for c in col],1); L.new(n.outputs[0],r.inputs[0])
    b=N.new('ShaderNodeBsdfPrincipled'); b.inputs['Roughness'].default_value=.95; L.new(r.outputs[0],b.inputs['Base Color'])
    bm=N.new('ShaderNodeBump'); bm.inputs['Strength'].default_value=.8; bm.inputs['Distance'].default_value=.12; L.new(n.outputs[0],bm.inputs['Height']); L.new(bm.outputs[0],b.inputs['Normal'])
    if ore:
        v=N.new('ShaderNodeTexVoronoi'); v.inputs['Scale'].default_value=1.7; L.new(co.outputs['Object'],v.inputs['Vector']); q=N.new('ShaderNodeMapRange'); q.inputs[1].default_value=.20; q.inputs[2].default_value=.13; L.new(v.outputs['Distance'],q.inputs[0])
        ml=N.new('ShaderNodeMath'); ml.operation='MULTIPLY'; ml.inputs[1].default_value=9; L.new(q.outputs[0],ml.inputs[0]); b.inputs['Emission Color'].default_value=(*ore,1); L.new(ml.outputs[0],b.inputs['Emission Strength'])
    o=N.new('ShaderNodeOutputMaterial'); L.new(b.outputs[0],o.inputs[0]); return m
def earth(name):
    """Erdartige Welt: Kontinente, Wüste, Wald, Eis, Meer mit Glanz, Lichter auf der Nachtseite."""
    m,nt,N,L=_nt(name); co=N.new('ShaderNodeTexCoord')
    def noise(sc,det=12,ro=.6,dist=0,off=(0,0,0)):
        mp=N.new('ShaderNodeMapping'); mp.inputs['Location'].default_value=off; L.new(co.outputs['Object'],mp.inputs[0])
        n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=sc; n.inputs['Detail'].default_value=det; n.inputs['Roughness'].default_value=ro; n.inputs['Distortion'].default_value=dist; L.new(mp.outputs[0],n.inputs['Vector']); return n.outputs[0]
    def ramp(f,*st):
        r=N.new('ShaderNodeValToRGB'); e=r.color_ramp.elements
        while len(e)<len(st): e.new(.5)
        for i,(p,c) in enumerate(st): e[i].position=p; e[i].color=(*c,1)
        L.new(f,r.inputs[0]); return r.outputs[0]
    land=noise(1.05,15,.56,.25,(4.2,1.7,.3)); wet=noise(2.3,8,.6,.4,(1,5,2)); rough=noise(7,12,.7,0,(3,3,1))
    ls=ramp(wet,(.34,(.16,.10,.045)),(.46,(.17,.14,.06)),(.54,(.045,.085,.025)),(.68,(.02,.05,.015)))
    ld=N.new('ShaderNodeMix'); ld.data_type='RGBA'; ld.blend_type='MULTIPLY'; ld.inputs[0].default_value=.8; L.new(ls,ld.inputs[6]); L.new(ramp(rough,(.3,(.45,.42,.4)),(.7,(1.35,1.3,1.2))),ld.inputs[7])
    sea=ramp(land,(.38,(.002,.010,.035)),(.505,(.005,.035,.085)),(.522,(.02,.12,.16)))
    ms=ramp(land,(.520,(0,0,0)),(.527,(1,1,1)))
    c=N.new('ShaderNodeMix'); c.data_type='RGBA'; L.new(ms,c.inputs[0]); L.new(sea,c.inputs[6]); L.new(ld.outputs[2],c.inputs[7])
    b=N.new('ShaderNodeBsdfPrincipled'); L.new(c.outputs[2],b.inputs['Base Color']); 
    rr=N.new('ShaderNodeMapRange'); rr.inputs[3].default_value=.28; rr.inputs[4].default_value=.95; L.new(ms,rr.inputs[0]); L.new(rr.outputs[0],b.inputs['Roughness']); b.inputs['Specular IOR Level'].default_value=.35
    bm=N.new('ShaderNodeBump'); bm.inputs['Strength'].default_value=.55; bm.inputs['Distance'].default_value=.05; h=N.new('ShaderNodeMath'); h.operation='MULTIPLY'; L.new(rough,h.inputs[0]); L.new(ms,h.inputs[1]); L.new(h.outputs[0],bm.inputs['Height']); L.new(bm.outputs[0],b.inputs['Normal'])
    # Städte
    v=N.new('ShaderNodeTexVoronoi'); v.inputs['Scale'].default_value=34; L.new(co.outputs['Object'],v.inputs['Vector']); cl=noise(5,6,.7,0,(9,2,4))
    q=N.new('ShaderNodeMapRange'); q.inputs[1].default_value=.20; q.inputs[2].default_value=.02; L.new(v.outputs['Distance'],q.inputs[0])
    q2=N.new('ShaderNodeMapRange'); q2.inputs[1].default_value=.50; q2.inputs[2].default_value=.62; L.new(cl,q2.inputs[0])
    x=N.new('ShaderNodeMath'); x.operation='MULTIPLY'; L.new(q.outputs[0],x.inputs[0]); L.new(q2.outputs[0],x.inputs[1]); y=N.new('ShaderNodeMath'); y.operation='MULTIPLY'; L.new(x.outputs[0],y.inputs[0]); L.new(ms,y.inputs[1])

    b.inputs['Emission Color'].default_value=(1,.55,.18,1); g=N.new('ShaderNodeNewGeometry'); d=N.new('ShaderNodeVectorMath'); d.operation='DOT_PRODUCT'; d.name='sonne'; L.new(g.outputs['Normal'],d.inputs[0])
    nq=N.new('ShaderNodeMapRange'); nq.inputs[1].default_value=.10; nq.inputs[2].default_value=-.12; L.new(d.outputs['Value'],nq.inputs[0]); z=N.new('ShaderNodeMath'); z.operation='MULTIPLY'; L.new(y.outputs[0],z.inputs[0]); L.new(nq.outputs[0],z.inputs[1]); z2=N.new('ShaderNodeMath'); z2.operation='MULTIPLY'; z2.inputs[1].default_value=3.2; L.new(z.outputs[0],z2.inputs[0]); L.new(z2.outputs[0],b.inputs['Emission Strength'])
    o=N.new('ShaderNodeOutputMaterial'); L.new(b.outputs[0],o.inputs[0]); return m
def clouds(name,k=1.0):
    m,nt,N,L=_nt(name); co=N.new('ShaderNodeTexCoord'); mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1,1,1.9); L.new(co.outputs['Object'],mp.inputs[0])
    n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=1.25; n.inputs['Detail'].default_value=15; n.inputs['Roughness'].default_value=.60; n.inputs['Distortion'].default_value=1.1; L.new(mp.outputs[0],n.inputs['Vector'])
    r=N.new('ShaderNodeMapRange'); r.inputs[1].default_value=.52; r.inputs[2].default_value=.80; r.inputs[4].default_value=k; L.new(n.outputs[0],r.inputs[0])
    d=N.new('ShaderNodeBsdfDiffuse'); d.inputs[0].default_value=(.9,.93,.97,1); t=N.new('ShaderNodeBsdfTransparent'); x=N.new('ShaderNodeMixShader'); L.new(r.outputs[0],x.inputs[0]); L.new(t.outputs[0],x.inputs[1]); L.new(d.outputs[0],x.inputs[2])
    o=N.new('ShaderNodeOutputMaterial'); L.new(x.outputs[0],o.inputs[0]); return m
def gas(name,c1,c2,c3):
    m,nt,N,L=_nt(name); co=N.new('ShaderNodeTexCoord'); n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=1.6; n.inputs['Detail'].default_value=9; n.inputs['Distortion'].default_value=.6
    mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(.35,.35,5.5); L.new(co.outputs['Object'],mp.inputs[0]); L.new(mp.outputs[0],n.inputs['Vector'])
    r=N.new('ShaderNodeValToRGB'); e=r.color_ramp.elements; e.new(.5)
    for i,(p,c) in enumerate(((.32,c1),(.5,c2),(.66,c3))): e[i].position=p; e[i].color=(*c,1)
    L.new(n.outputs[0],r.inputs[0]); b=N.new('ShaderNodeBsdfDiffuse'); L.new(r.outputs[0],b.inputs[0]); o=N.new('ShaderNodeOutputMaterial'); L.new(b.outputs[0],o.inputs[0]); return m
