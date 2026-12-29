# logo.py <schrift.ttf>: Schriftzug aus gewalztem Eisen, von hinten oben beleuchtet, nach assets/logo.webp. Schrift: Barlow Condensed Bold.
import os,sys,bpy
from PIL import Image
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
c=bpy.data.curves.new('t','FONT'); c.body='EISENORBIT'; c.font=bpy.data.fonts.load(os.path.abspath(sys.argv[1])); c.size=1; c.space_character=1.06; c.align_x='CENTER'; c.align_y='CENTER'; c.extrude=.085; c.bevel_depth=.012; c.bevel_resolution=3
o=bpy.data.objects.new('t',c); s.collection.objects.link(o)
m=bpy.data.materials.new('m'); m.use_nodes=True; N,L=m.node_tree.nodes,m.node_tree.links; b=N['Principled BSDF']; b.inputs['Metallic'].default_value=1
tc=N.new('ShaderNodeTexCoord'); mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.2,26,8); L.new(tc.outputs['Object'],mp.inputs[0]); br=N.new('ShaderNodeTexNoise'); br.inputs['Scale'].default_value=9; br.inputs['Detail'].default_value=8; L.new(mp.outputs[0],br.inputs['Vector'])
wo=N.new('ShaderNodeTexNoise'); wo.inputs['Scale'].default_value=5.5; wo.inputs['Detail'].default_value=9; wo.inputs['Roughness'].default_value=.68; L.new(tc.outputs['Object'],wo.inputs['Vector'])
r=N.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.38; r.color_ramp.elements[0].color=(.17,.12,.09,1); r.color_ramp.elements[1].position=.62; r.color_ramp.elements[1].color=(.62,.63,.65,1); L.new(wo.outputs['Fac'],r.inputs[0]); L.new(r.outputs[0],b.inputs['Base Color'])
mr=N.new('ShaderNodeMapRange'); mr.inputs[3].default_value=.26; mr.inputs[4].default_value=.55; L.new(br.outputs['Fac'],mr.inputs[0]); L.new(mr.outputs[0],b.inputs['Roughness']); bu=N.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=.22; bu.inputs['Distance'].default_value=.02; L.new(br.outputs['Fac'],bu.inputs['Height']); L.new(bu.outputs[0],b.inputs['Normal'])
o.data.materials.append(m)
def area(p,q,e,col,sz):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.color=col; l.size=sz; l.size_y=.6; l.shape='RECTANGLE'; k=bpy.data.objects.new('l',l); s.collection.objects.link(k); k.location=p; k.rotation_euler=(Vector(q)-Vector(p)).to_track_quat('-Z','Y').to_euler()
area((1.6,1.5,1.4),(.8,0,0),150,(1,.62,.30),4); area((-2.0,1.0,2.6),(-.8,0,0),120,(.55,.75,1),4); area((0,-1.6,1.8),(0,0,0),26,(.45,.65,1),5); area((0,.2,5),(0,0,0),60,(.9,.95,1),3)
w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.03,.045,.07,1)
cam=bpy.data.cameras.new('c'); cam.type='PERSP'; cam.lens=70; k=bpy.data.objects.new('c',cam); s.collection.objects.link(k); s.camera=k; k.location=(0,-1.1,8.4); k.rotation_euler=(Vector((0,0,0))-Vector(k.location)).to_track_quat('-Z','Y').to_euler()
R=s.render; R.engine='CYCLES'; R.film_transparent=True; R.resolution_x=1200; R.resolution_y=300; s.cycles.samples=64; s.cycles.use_denoising=True; R.threads_mode='FIXED'; R.threads=2; s.view_settings.view_transform='AgX'; s.view_settings.exposure=.4
R.image_settings.file_format='PNG'; R.image_settings.color_mode='RGBA'; OUT=os.path.join(os.environ.get('WERK','/tmp/relief/'),'ui'); os.makedirs(OUT,exist_ok=True); R.filepath=os.path.join(OUT,'logo.png'); bpy.ops.render.render(write_still=True)
l=Image.open(R.filepath).convert('RGBA'); b=l.getbbox(); l.crop((b[0]-12,b[1]-10,b[2]+12,b[3]+12)).save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/logo.webp'),quality=92,method=6)
