extends SceneTree
# Rooktest ronde 42: het speellog (PlayLog). Speelt een stukje run en controleert daarna het logbestand.
#   godot --headless --script res://Tools/headless/r42_test.gd
# Schrijft in Slot_9 (niet op Daans pc draaien).
var _done := false
func _process(_d: float) -> bool:
	if not _done:
		_done = true
		var n: Node = load("res://Tools/headless/r42_runner.gd").new()
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(n)
	return false
