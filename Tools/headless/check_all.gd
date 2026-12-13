extends SceneTree
# Laadt elk .gd- en .tscn-bestand zodat parse-fouten zichtbaar worden.
var _done := false
func _process(_d: float) -> bool:
	if _done: return true
	_done = true
	var bad := 0
	var files: Array = []
	_walk("res://", files)
	for f in files:
		var r = load(f)
		if r == null:
			bad += 1
			printerr("LOADFAIL ", f)
		elif r is GDScript and not r.can_instantiate() and not (r as GDScript).is_abstract():
			printerr("NOINST ", f)
	print("CHECKED ", files.size(), " bad=", bad)
	quit()
	return true
func _walk(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for sub in d.get_directories():
		if sub.begins_with("."): continue
		_walk(dir.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			out.append(dir.path_join(f))
