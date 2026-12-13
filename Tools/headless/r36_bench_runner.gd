extends Node
# Zie r36_bench.gd. Meet de gemiddelde en slechtste physics-frametijd (ms) over MEASURE frames.
const PER_FACTION := 30
const MEASURE := 400
var _state: int = 0
var _hold: float = 0.0
var _frames: int = 0
var _times: Array = []

func _process(d: float) -> void:
	var tree := get_tree()
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			Game.active_save_slot = "Slot_9"
			RunState.start_new_run(1, 777, "")
			LevelManager.current_layer = 2
			LevelManager.current_room_index = 0
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 1.5
			_state = 1
		1:
			var scene: Node = tree.current_scene
			var unit_scene: PackedScene = load("res://Entities/Objects/test_body.tscn")
			var room: Vector2 = RoomBounds.size()
			var i: int = 0
			for f in ["a", "b"]:
				for k in PER_FACTION:
					var u: Node2D = unit_scene.instantiate()
					u.faction = f
					u.unit_type = "heavy" if k % 4 == 0 else "light"
					u.name = "Bench_%s_%d" % [f, k]
					var x: float = room.x * (0.42 if f == "a" else 0.58)
					u.global_position = Vector2(x + randf_range(-200, 200), room.y * 0.5 + randf_range(-500, 500))
					scene.add_child(u)
					u.add_to_group("targets")
					u.add_to_group("enemies")
					i += 1
			if is_instance_valid(Game.active_player):
				Game.active_player.global_position = Vector2(room.x * 0.5, 200)
			print("BENCH units ", i, " enemies in groep ", tree.get_nodes_in_group("enemies").size())
			_state = 2
		2:
			_frames += 1
			if _frames > 30:
				_times.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			if _times.size() >= MEASURE:
				var total: float = 0.0
				var worst: float = 0.0
				for t in _times:
					total += t
					worst = maxf(worst, t)
				print("BENCH physics ms gem %.2f  slechtst %.2f  units nog %d" % [total / _times.size(), worst, tree.get_nodes_in_group("enemies").size()])
				tree.quit()
