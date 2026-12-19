extends SceneTree
# Rooktest ronde 46: Valse vlag als effect (vermomming, schuld, ontmaskeren, Gestolen kleuren, commando's op 100)
# en flankaanval op gepantserde doelen.  godot --headless --script res://Tools/headless/r46_test.gd  (Slot_9)
var _done := false
func _process(_d: float) -> bool:
	if not _done:
		_done = true
		var n: Node = load("res://Tools/headless/r46_runner.gd").new()
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(n)
	return false
