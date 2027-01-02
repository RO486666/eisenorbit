extends SceneTree
## Wandelt die glb aus landeschiff.py in ein Modell für den Bodenkampf um:
##   godot --headless --path tools/boden -s ../relief/landeschiff.gd -- quelle.glb res://d_frigate.res
func _init():
	var a=OS.get_cmdline_user_args()
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	doc.append_from_file(a[0],state)
	var scene=doc.generate_scene(state)
	var found=scene.find_children("*","MeshInstance3D",true,false)[0]
	var mesh=found.mesh
	var old=mesh.surface_get_material(0)
	var image=old.albedo_texture.get_image()
	var mat=StandardMaterial3D.new()
	var paint=PortableCompressedTexture2D.new()
	paint.keep_compressed_buffer=true   # sonst fehlt das Bild in der Datei
	paint.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.85)
	mat.albedo_texture=paint
	mat.roughness=.7
	var out=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(0))
	out.surface_set_material(0,mat)
	print(out.get_aabb()," ",image.get_size()," ",ResourceSaver.save(out,a[1],ResourceSaver.FLAG_COMPRESS))
	quit()
