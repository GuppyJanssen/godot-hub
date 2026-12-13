extends SceneTree
var _done := false
func _process(_d: float) -> bool:
	if not _done:
		_done = true
		var n: Node = load("res://Tools/headless/r34_runner2.gd").new()
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(n)
	return false
