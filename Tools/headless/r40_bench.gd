extends SceneTree
# Prestatietest ronde 40: wrakstukken, stenen en aaseters. Start met:
#   godot --headless --script Tools/headless/r40_bench.gd
var _done := false
func _process(_d: float) -> bool:
	if not _done:
		_done = true
		var n: Node = load("res://Tools/headless/r40_bench_runner.gd").new()
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(n)
	return false
