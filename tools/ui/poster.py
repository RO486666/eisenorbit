# poster.py <u|d|v|s> [breite hoehe spp]: Flotte einer Fraktion schräg von vorn mit durchsichtigem Grund für Startbild und Plakate.
# Schreibt <WERK>/ui/<f>.png und <f>.json (Orte der Triebwerke), danach finish.py. Umgebung: WERK, T (Threads), CAM, AIM, LENS, EXP.
import sys,os,math,time,json
HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HIER,'../relief')); WERK=os.environ.setdefault('WERK','/tmp/relief/'); OUT=os.path.join(WERK,'ui'); os.makedirs(OUT,exist_ok=True)
import bpy, numpy as np
from mathutils import Vector, Matrix, Euler
from bpy_extras.object_utils import world_to_camera_view
import models
f,(W,H,spp)=sys.argv[1],[int(a) for a in (sys.argv[2:5] or (1500,900,56))]; t0=time.time()
TEAM={'u':(.02,.13,.55),'d':(.50,.025,.02),'v':(.02,.34,.36),'s':(.25,.5,.02)}[f]; LAMP={'u':(.30,.66,1.0),'d':(1.0,.42,.14),'v':(.45,.95,1.0),'s':(.55,1.0,.05)}[f]
bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
def put(name,loc,rot,k=1.0):
    o,_,info=models.make(name); o.location=loc; o.rotation_euler=Euler([math.radians(a) for a in rot],'XYZ'); o.scale=(k,k,k)
    for sl in o.material_slots:
        m=sl.material
        if m is None or not m.use_nodes: continue
        i=m.pass_index
        for n in m.node_tree.nodes:
            if i==4 and n.type=='EMISSION': n.inputs[0].default_value=(*LAMP,1); n.inputs[1].default_value=9
            if i==5 and n.type=='EMISSION': n.inputs[0].default_value=(1,.80,.50,1); n.inputs[1].default_value=3.2
        if i==3:
            for n in m.node_tree.nodes:
                if n.type=='BSDF_PRINCIPLED':
                    b=n.inputs['Base Color']
                    mx=m.node_tree.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; mx.inputs[7].default_value=(*[c*2 for c in TEAM],1)
                    if b.is_linked: src=b.links[0].from_socket; m.node_tree.links.new(src,mx.inputs[6])
                    else: mx.inputs[6].default_value=b.default_value
                    m.node_tree.links.new(mx.outputs[2],b)
    return o,info
# Bug nach +X. Kamera vorn links tief, Flotte kommt nach links auf den Betrachter zu.
FLEET={'u':[('u_dreadnought',(0,0,0),(0,0,0),1.0),('u_battleship',(-3.6,2.9,-.05),(0,0,0),1),('u_cruiser',(-.9,3.0,-.35),(0,0,0),1),('u_carrier',(-4.6,-1.75,-.9),(0,0,0),1),('u_destroyer',(.55,-1.95,-.62),(0,0,0),1),('u_frigate',(1.3,2.05,.45),(0,0,0),1),('u_corvette',(2.55,-1.75,.05),(0,0,0),1)],}
FLEET['d']=[(n.replace('u_','d_'),*r) for n,*r in FLEET['u']]; FLEET['v']=[(n.replace('u_','v_'),*r) for n,*r in FLEET['u']]
FLEET['s']=[('s_dreadnought',(0,0,0),(0,0,0),1.0),('s_carrier',(-3.6,1.2,.5),(0,0,0),1),('s_special',(-.6,3.3,.3),(0,0,10),1),('s_destroyer',(-.25,-2.35,-.35),(0,0,0),1),('s_missile',(-2.6,-1.25,.95),(0,0,0),1),('s_corvette',(1.75,.55,-.75),(0,0,0),1)]
obs=[]
for n,l,r,k in FLEET[f]: obs.append(put(n,l,r,k))
for i,(x,y,z) in enumerate(([(1.75,-1.35,-.15),(1.35,-1.45,.0),(1.95,-1.0,-.30),(2.9,.9,.75),(3.2,1.3,.68)] if f!='s' else [(-1.6,2.1,.75),(-1.1,2.5,.85),(.9,-1.55,.30),(1.25,-1.35,.12),(1.5,1.5,.35)])): obs.append(put(f+'_fighter',(x,y,z),(12,0,0),1.0))
V={'s':('38','(4.7,-3.6,1.9)','(-.2,.0,-.05)','0.5')}.get(f,('42','(5.6,-3.9,2.3)','(-.35,.15,-.32)','0.1'))   # Brennweite, Ort, Ziel, Belichtung
cam=bpy.data.cameras.new('c'); cam.lens=float(os.environ.get('LENS',V[0])); c=bpy.data.objects.new('c',cam); s.collection.objects.link(c); s.camera=c
pos=Vector(eval(os.environ.get('CAM',V[1]))); aim=Vector(eval(os.environ.get('AIM',V[2]))); c.location=pos; c.rotation_euler=(aim-pos).to_track_quat('-Z','Y').to_euler(); cam.clip_end=500
def sun(d,e,col,ang=.6):
    l=bpy.data.lights.new('s','SUN'); l.energy=e; l.color=col; l.angle=math.radians(ang); o=bpy.data.objects.new('s',l); s.collection.objects.link(o); o.rotation_euler=(-Vector(d)).to_track_quat('-Z','Y').to_euler()
sun((-.75,.30,.42),6.4,(1.0,.74,.48),.5); sun((.35,-.9,.25),.55,(.38,.60,1.0),6); sun((.2,.2,-1),.16,(.35,.55,.9),30)   # warmes Gegenlicht, kühle Schatten
if f=='s': sun((.5,-.55,.75),2.6,(1.0,.62,.60),4); sun((-.3,.9,.1),3.0,(.55,1.0,.10),3)   # Schwarm: Fleisch braucht Licht von vorn, von hinten Säuregrün
w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.02,.035,.06,1); w.node_tree.nodes['Background'].inputs[1].default_value=.30
r=s.render; r.engine='CYCLES'; r.film_transparent=True; r.resolution_x=W; r.resolution_y=H; r.threads_mode='FIXED'; r.threads=int(os.environ.get('T','4'))
s.cycles.samples=spp; s.cycles.use_adaptive_sampling=True; s.cycles.use_denoising=True; s.cycles.max_bounces=4; s.view_settings.view_transform='AgX' if 'AgX' in [i.identifier for i in type(s.view_settings).bl_rna.properties['view_transform'].enum_items] else 'Filmic'
try: s.view_settings.look='AgX - Medium High Contrast'
except Exception as e: print(e)
s.view_settings.exposure=float(os.environ.get('EXP',V[3]))
r.image_settings.file_format='PNG'; r.image_settings.color_mode='RGBA'; r.image_settings.color_depth='8'; r.filepath=os.path.join(OUT,f+'.png'); bpy.ops.render.render(write_still=True)
bpy.context.view_layer.update(); eng=[]
for (o,info),(n,*_) in zip(obs,FLEET[f]+[(f+'_fighter',0,0,0)]*5):
    for x,y,z,rad in info['eng']:
        p=o.matrix_world@Vector((x,y,z)); q=world_to_camera_view(s,c,p); q2=world_to_camera_view(s,c,o.matrix_world@Vector((x-rad*12,y,z))); eng.append([q.x*W,(1-q.y)*H,q2.x*W,(1-q2.y)*H,rad*cam.lens/36*W/q.z])
json.dump(eng,open(os.path.join(OUT,f+'.json'),'w')); print('##',f,'%.0fs'%(time.time()-t0),flush=True)
