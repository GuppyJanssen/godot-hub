extends SceneTree
# Rooktest ronde 44-45: chevrons alleen bij commando's, arena met meer Vanguard-grunts, Valse vlag,
# Scherend langs, ontploffingen via SpatialGrid, ChoicePanel met scroll.
#   godot --headless --script res://Tools/headless/r45_test.gd      (schrijft in Slot_9; niet op Daans pc)
var _done := false
func _process(_d: float) -> bool:
	if not _done:
		_done = true
		var n: Node = load("res://Tools/headless/r45_runner.gd").new()
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(n)
	return false
