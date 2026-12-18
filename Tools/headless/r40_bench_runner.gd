extends Node
# Zie r40_bench.gd. Prestatietest ronde 40 (haperingen Maik): 40 wrakstukken, 60 stenen en 12 wilde
# aliens (aaseters) in een kamer. Meet gemiddelde en slechtste physics-frametijd (ms).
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
			var room: Vector2 = RoomBounds.size()
			var rock_scene: PackedScene = load("res://Entities/Neutrals/neutral_body.tscn")
			var tex_path: String = "res://Sprites Models/Placeholders/Units/a_heavy.png"
			for i in 40:
				var w: NeutralBody = rock_scene.instantiate()
				w.setup_wreck(tex_path, Rect2(0, 0, 32, 32), 1.0, Color.WHITE, "a", i, randf() * TAU)
				w.name = "bench_wreck_%d" % i
				w.position = Vector2(room.x * 0.6 + randf_range(-700, 700), room.y * 0.5 + randf_range(-700, 700))  # bij het front
				scene.add_child(w)
			for i in 60:
				var r: NeutralBody = rock_scene.instantiate()
				r.setup("asteroid", randf_range(0.6, 1.6), 1000 + i)
				r.name = "bench_rock_%d" % i
				r.position = Vector2(randf_range(400, room.x - 400), randf_range(400, room.y - 400))
				scene.add_child(r)
			var unit_scene: PackedScene = load("res://Entities/Objects/test_body.tscn")
			for k in 12:
				var u: Node2D = unit_scene.instantiate()
				u.faction = "x"
				u.unit_type = "light"
				u.name = "bench_alien_%d" % k
				u.global_position = Vector2(room.x * 0.25 + randf_range(-300, 300), room.y * 0.5 + randf_range(-400, 400))  # ver van het front
				scene.add_child(u)
			# Factie-units bij de wrakken: dan zijn de wrakken niet "rustig" (zoals in Maiks frontkamer).
			for k in 8:
				var f: Node2D = unit_scene.instantiate()
				f.faction = "a" if k % 2 == 0 else "b"
				f.unit_type = "light"
				f.name = "bench_front_%d" % k
				f.global_position = Vector2(room.x * 0.6 + randf_range(-500, 500), room.y * 0.5 + randf_range(-500, 500))
				scene.add_child(f)
			if is_instance_valid(Game.active_player):
				Game.active_player.global_position = Vector2(200, 200)
			print("BENCH neutrals ", tree.get_nodes_in_group("neutrals").size(), " aliens 12")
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
				print("BENCH physics ms gem %.2f  slechtst %.2f" % [total / _times.size(), worst])
				var states: Dictionary = {}
				for u in tree.get_nodes_in_group("enemies"):
					var st: String = str(u.get("_ai_state"))
					states[st] = int(states.get(st, 0)) + 1
				print("BENCH staten ", states)
				tree.quit()
