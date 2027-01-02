# landeschiff.py: macht aus der Fregatte einer Fraktion ein 3D-Modell mit gebackener Farbe für den Bodenkampf.
#   blender -b -P tools/relief/landeschiff.py -- d_frigate ziel.glb
# Danach wandelt landeschiff.gd die glb in tools/boden/<name>.res um.
import sys,os,math; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER)
import bpy
from mathutils import Matrix
import models
name,ziel=sys.argv[sys.argv.index('--')+1:][:2]
GROSS=2048; LANG=11.0
FARBE={'u':((.05,.19,.62),(.45,.85,1.0)),'d':((.60,.10,.035),(1.0,.55,.20)),'v':((.03,.42,.34),(.45,1.0,.85))}[name[0]]
bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
ob,_,info=models.make(name)
bpy.context.view_layer.objects.active=ob; ob.select_set(True)
for m in list(ob.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
def grund(m,col):
    """Streifen und Lichter bekommen eine feste Farbe."""
    nt=m.node_tree; nt.nodes.clear(); b=nt.nodes.new('ShaderNodeBsdfPrincipled'); o=nt.nodes.new('ShaderNodeOutputMaterial'); b.inputs['Base Color'].default_value=(*col,1); nt.links.new(b.outputs[0],o.inputs[0])
for m in ob.data.materials:
    k=m.name.split('.')[0]
    if k=='t': grund(m,FARBE[0])
    if k in ('g','w'): grund(m,FARBE[1] if k=='g' else (1.0,.90,.68))
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.0008,area_weight=.6); bpy.ops.object.mode_set(mode='OBJECT')
bild=bpy.data.images.new('farbe',GROSS,GROSS)
for m in ob.data.materials:
    for n in m.node_tree.nodes:   # Metall hat keine eigene Farbe, für das Backen ist alles matt
        if n.type=='BSDF_PRINCIPLED':
            for l in list(n.inputs['Metallic'].links): m.node_tree.links.remove(l)
            n.inputs['Metallic'].default_value=0
    t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=bild; m.node_tree.nodes.active=t
r=s.render; r.engine='CYCLES'; r.threads_mode='FIXED'; r.threads=6; s.cycles.samples=8; s.cycles.use_denoising=False
bpy.ops.object.bake(type='DIFFUSE',pass_filter={'COLOR'},margin=4)
neu=bpy.data.materials.new('haut'); neu.use_nodes=True; nt=neu.node_tree; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bild; nt.links.new(t.outputs[0],nt.nodes['Principled BSDF'].inputs['Base Color'])
ob.data.materials.clear(); ob.data.materials.append(neu)
for p in ob.data.polygons: p.material_index=0
co=[v.co for v in ob.data.vertices]; lo=min(c.x for c in co); hi=max(c.x for c in co); unten=min(c.z for c in co); k=LANG/(hi-lo)
ob.data.transform(Matrix.Translation((0,0,.5))@Matrix.Rotation(math.pi/2,4,'Z')@Matrix.Scale(k,4)@Matrix.Translation((-(lo+hi)/2,0,-unten)))
bpy.ops.export_scene.gltf(filepath=ziel,export_format='GLB',use_selection=True,export_image_format='AUTO')
print('##',name,len(ob.data.vertices),'Punkte',[round(q,2) for q in ob.dimensions])
