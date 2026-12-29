# bake.py: rendert ein Modell senkrecht von oben und legt Farbe, Höhe, Normalen, Lichter und Teamflächen als npz ab.
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
# Aufruf: python bake.py <name> [name ...]
import sys,os,math,time; pass
import bpy, numpy as np, OpenEXR
from mathutils import Vector
import models
OUT=WERK+'bk/'
SS=2       # Überabtastung
EIGEN=os.path.join(HIER,'eigen','')   # von Hand geänderte Modelle: eigen/<name>.blend ersetzt die Form aus dem Code
def eigen(name,ob):
    """Nimmt das Objekt aus eigen/<name>.blend, sonst bleibt das gebaute. Maßstab, Triebwerke und Türme kommen weiter aus dem Code."""
    p=EIGEN+name+'.blend'
    if not os.path.exists(p): return ob
    alt=ob.name; ob.name='alt_'+alt
    with bpy.data.libraries.load(p) as (da,zu): zu.objects=list(da.objects)
    teile=[o for o in zu.objects if o is not None and o.type=='MESH']
    if not teile: raise SystemExit('%s: kein Körper in der Datei'%p)
    bpy.data.objects.remove(ob)
    for o in teile: bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in teile: o.hide_set(False); o.hide_render=False; o.select_set(True)
    neu=next((o for o in teile if o.name.split('.')[0]==name),teile[0]); bpy.context.view_layer.objects.active=neu
    if len(teile)>1:   # angebaute Teile gehören dazu
        for o in teile:
            bpy.context.view_layer.objects.active=o
            for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
        bpy.context.view_layer.objects.active=neu; bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    for m in neu.data.materials:
        if m is not None and m.pass_index==0: m.pass_index=1   # neue Farbe: zählt als Hülle
    print('## eigenes Modell',p,len(neu.data.polygons),'Flächen'); return neu
def bake(name,spp=int(os.environ.get('PROBEN','24'))):
    t=time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
    ob,scale,info=models.make(name); ob=eigen(name,ob)   # Objekt mit Bug nach +X, scale = Bildpunkte je Einheit
    me=ob.data; co=np.empty(len(me.vertices)*3,np.float32)
    dg=bpy.context.evaluated_depsgraph_get(); ev=ob.evaluated_get(dg).to_mesh(); co=np.empty(len(ev.vertices)*3,np.float32); ev.vertices.foreach_get('co',co); co=co.reshape(-1,3); lo,hi=co.min(0),co.max(0)
    hx=max(-lo[0],hi[0]); hy=max(-lo[1],hi[1]); W=int(math.ceil(2*hx*scale/4)*4)+8; H=int(math.ceil(2*hy*scale/4)*4)+8
    zb=info.get('zb',lo[2]*.75); zt=hi[2] if 'zt' not in info else info['zt']     # Masten dürfen herausragen
    cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=max(W,H)/scale; cam.clip_end=100; c=bpy.data.objects.new('c',cam); s.collection.objects.link(c); c.location=(0,0,20); s.camera=c
    r=s.render; r.engine='CYCLES'; r.film_transparent=True; r.resolution_x=W*SS; r.resolution_y=H*SS; r.resolution_percentage=100; r.threads_mode='FIXED'; r.threads=int(os.environ.get('T','4'))
    s.cycles.samples=spp; s.cycles.use_denoising=False; s.cycles.use_adaptive_sampling=False; s.cycles.max_bounces=1; s.cycles.pixel_filter_type='BOX'
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.light_settings.distance=.22
    v=bpy.context.view_layer; v.use_pass_diffuse_color=True; v.use_pass_glossy_color=True; v.use_pass_normal=True; v.use_pass_position=True; v.use_pass_emit=True; v.use_pass_ambient_occlusion=True; v.use_pass_material_index=True
    r.image_settings.media_type='MULTI_LAYER_IMAGE' if hasattr(r.image_settings,'media_type') else r.image_settings.media_type
    r.image_settings.file_format='OPEN_EXR_MULTILAYER'; r.image_settings.color_depth='32'; r.filepath=OUT+name+'.exr'; bpy.ops.render.render(write_still=True)
    f=OpenEXR.File(OUT+name+'.exr'); ch={}
    for p in f.parts:
        for k,q in p.channels.items(): ch[k.split('.',1)[1] if k.startswith('ViewLayer') else k]=q.pixels
    if len(sys.argv)==2: print({k:x.shape for k,x in ch.items()})
    for k in ('Position','Normal'): ch[k]=np.stack([ch[k+'.'+q] for q in 'XYZ'],-1)
    ch['Material Index']=ch.get('Material Index.X',ch.get('Material Index'))
    g=lambda n:ch[n] if n in ch else next(x for k,x in ch.items() if k.lower().startswith(n.lower()))
    a=g('Combined')[...,3]; pos=g('Position'); nor=g('Normal'); dif=g('Diffuse Color')[...,:3]; glo=g('Glossy Color')[...,:3]; em=g('Emission')[...,:3]; ao=g('Ambient Occlusion')[...,0]; mi=g('Material Index')
    if mi.ndim==3: mi=mi[...,0]
    z=np.where(a>.5,pos[...,2],zb); h=np.clip((z-zb)/(zt-zb),0,1); h=np.where(a>.5,np.maximum(h,.03),0)
    np.savez_compressed(OUT+name+'.npz',a=a.astype('f2'),h=h.astype('f4'),n=nor.astype('f2'),c=dif.astype('f2'),g=glo.astype('f2'),e=em.astype('f2'),ao=ao.astype('f2'),m=np.round(mi).astype('u1'),size=np.array([W,H]),scale=scale,zr=zt-zb,eng=np.array(info.get('eng',[]),'f4'),muz=np.array(info.get('muz',[]),'f4'),tur=np.array(info.get('tur',[]),'f4'),zb=zb)
    os.remove(OUT+name+'.exr'); print('##',name,W,H,'Höhe %.3f'%(zt-zb),'%.0fs'%(time.time()-t),flush=True)
if __name__=='__main__':
    for n in sys.argv[1:]: bake(n)
