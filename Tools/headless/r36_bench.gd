extends SceneTree
# Prestatietest ronde 36: frontkamer-achtig gevecht (2 facties x N units). Start met:
#   godot --headless --script Tools/headless/r36_bench.gd
var _done := false
func _process(_d: float) -> bool:
	if not _done:
		_done = true
		var n: Node = load("res://Tools/headless/r36_bench_runner.gd").new()
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(n)
	return false
