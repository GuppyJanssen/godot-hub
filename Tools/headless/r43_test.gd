extends SceneTree
# Rooktest ronde 43: speellog met het hoofdscherm, Maser-straal, eieren van de koningin, beschoten scouts.
#   godot --headless --script res://Tools/headless/r43_test.gd      (schrijft in Slot_9; niet op Daans pc)
var _done := false
func _process(_d: float) -> bool:
	if not _done:
		_done = true
		var n: Node = load("res://Tools/headless/r43_runner.gd").new()
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(n)
	return false
