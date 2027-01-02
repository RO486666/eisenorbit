extends RefCounted
## Bilder und Töne des Hauptspiels. Eingebaut im Hauptspiel kommen sie aus dem Paket,
## allein gestartet liest die Bodenprobe sie aus dem Ordner zwei Ebenen höher.

## Das Hauptspiel setzt set_meta("orbit",true), solange es den Bodenkampf zeigt.
static func embedded(f): return f.get_tree().has_meta("orbit")
## Echtes Spiel, keine Probe und kein Werkzeug.
static func real(f): return embedded(f) or f.get_tree().current_scene==f

static func outside(name): return ProjectSettings.globalize_path("res://../../assets/"+name).simplify_path()

static func inside(name):
	for path in ["res://assets/"+name,"res://"+name.get_file()]:
		if ResourceLoader.exists(path): return load(path)
	return null

static func picture(name):
	var found=inside(name)
	if found!=null: return found
	if not FileAccess.file_exists(outside(name)): return null
	var image=Image.load_from_file(outside(name))
	return ImageTexture.create_from_image(image) if image!=null else null

static func clip(name):
	var found=inside("audio/"+name+".ogg")
	# Eigenes Exemplar: Der Boden schaltet Schleifen an, das Hauptspiel spielt dieselbe Datei einmal.
	if found!=null: return found.duplicate()
	var path=outside("audio/"+name+".ogg")
	return AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else null
