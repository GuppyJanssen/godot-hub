extends Node
# Zie r45_test.gd.
var _state: int = 0
var _hold: float = 0.0
var _units: Array = []

func _spawn(faction: String, unit_type: String, at: Vector2) -> Node:
	var u: Node = load("res://Entities/Objects/test_body.tscn").instantiate()
	u.faction = faction
	u.unit_type = unit_type
	u.position = at
	get_tree().current_scene.add_child(u)
	return u

func _process(d: float) -> void:
	var tree := get_tree()
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			Game.debug_is_invincible = true
			Game.active_save_slot = "Slot_9"
			RunState.start_new_run(1, 4545, "")
			LevelManager.current_layer = 2
			LevelManager.current_room_index = 1
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 2.0
			_state = 1
		1:
			var p: Vector2 = Game.active_player.global_position
			_units = [_spawn("b", "light", p + Vector2(900, 0)), _spawn("b", "medium", p + Vector2(900, 200)),
					_spawn("c", "light", p + Vector2(1300, 0)), _spawn("a", "light", p + Vector2(-900, 0))]
			for i in 6:
				_spawn("a", "light", p + Vector2(-600, 80 * i))
			_hold = 0.5
			_state = 2
		2:
			# Chevrons: alleen commando's (medium) mogen een rang hebben.
			var wrong := 0
			for e in tree.get_nodes_in_group("enemies"):
				if int(e.get("rank")) > 0 and str(e.get("unit_type")) != "medium": wrong += 1
			print("R45 gewone units met rang: ", wrong)
			# Valse vlag op een Apex-grunt: geeft Luminance de schuld.
			var flag: Dictionary = {"blame": 5.0, "search": 4.0, "immune": 12.0, "fury": 8.0, "fury_factor": 1.3}
			var ok: bool = _units[0].call("false_flag", flag)
			var target: Variant = _units[0].get("_flag_target")
			var blamed: String = "-"
			if is_instance_valid(target):
				blamed = str(target.get("faction"))
			print("R45 valse vlag werkt: ", ok, " schuld bij factie: ", blamed,
					" commando trapt erin: ", _units[1].call("false_flag", flag))
			# Scherend langs: zonder skill gebeurt er niets (geen crash).
			Game.active_player.call("on_graze")
			# Ontploffing van spores (SpatialGrid).
			for e in tree.get_nodes_in_group("enemies"):
				if str(e.get("faction")) == "a" and e.has_method("explode_on_contact"):
					e.call("explode_on_contact")
			_hold = 1.0
			_state = 3
		3:
			print("R45 vijanden na ontploffingen: ", tree.get_node_count_in_group("enemies"))
			# ChoicePanel met 30 keuzes: scrollt, en alles zit erin.
			var options: Array = []
			for i in 30:
				options.append({"text": "Keuze %d" % i, "info": "uitleg", "keep_open": true})
			ChoicePanel.open(self, "Test", "lange lijst", options)
			_hold = 0.3
			_state = 4
		4:
			var panel: Node = tree.current_scene.get_node_or_null("ChoicePanel")
			var sc: ScrollContainer = null
			if panel != null:
				sc = panel.get("_scroll")
			print("R45 keuzevenster: knoppen ", (panel.get("_list") as Node).get_child_count() if panel != null else -1,
					" scrollhoogte ", sc.custom_minimum_size.y if sc != null else -1.0)
			if panel != null: panel.call("close")
			# Arena: hoeveel Vanguard-grunts komen er?
			print("R45 arena_light_factor Vanguard: ", RowSettings.number(EnemyStats.faction_row("a"), "arena_light_factor", 1.0, 0.0, 10.0))
			print("R45 valse-vlag-instellingen wapen: ", WeaponOutput_settings())
			RunState.end_run()
			print("R45 klaar")
			tree.quit()

func WeaponOutput_settings() -> Dictionary:
	return load("res://Entities/Weapon Output/weapon_output.gd").false_flag_settings("weapon_false_flag")
