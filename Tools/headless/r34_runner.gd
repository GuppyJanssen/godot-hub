extends Node
# Rooktest ronde 34 (Claude): start een run, laadt een kamer en zet alle nieuwe onderdelen neer.
var _frame: int = 0
var _step: int = 0
var _hold: float = 0.0

func _process(_d: float) -> void:
	var tree: SceneTree = get_tree()
	if _hold > 0.0:
		_hold -= _d
		return
	_frame += 1
	match _step:
		0:
			if _frame < 5: return
			Game.active_save_slot = "Slot_9"
			RunState.start_new_run(1, 12345, "")
			LevelManager.current_layer = 3
			LevelManager.current_room_index = 0
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_step = 1; _frame = 0
		1:
			if _frame < 90: return
			var scene: Node = tree.current_scene
			print("SCENE ", scene.name, " player ", is_instance_valid(Game.active_player))
			var hq := 0; var op := 0
			for r in range(1, LevelManager.LAYER_WIDTHS.size() - 1):
				for i in LevelManager.LAYER_WIDTHS[r]:
					var k: String = str(Outposts.kind_at(r, i).get("kind", ""))
					if k == "hq": hq += 1
					elif k == "outpost": op += 1
			var war = tree.root.get_node("FactionWar")
			for i in LevelManager.LAYER_WIDTHS[3]:
				print("R3 room ", i, " owner ", war.get_room_owner(3, i), " ", Outposts.kind_at(3, i))
			print("offsets ", war.start_offsets, " widths ", LevelManager.LAYER_WIDTHS)
			print("HQ ", hq, " OUTPOSTS ", op, " THEMES ", SafeRoomThemes.list().size())
			print("FINAL ", BossOrder.final_boss(), " beyond ", BossOrder.beyond_max_wins())
			print("ITEM can_drop item_star ", ItemUnlocks.can_drop("item_star"), " repair ", ItemUnlocks.can_drop("item_repair"))
			Monolith.place(scene, 3, 0, true)
			RoomEvents.maybe_start(scene, 3, 0, "mayday")
			HqHack.spawn(scene, 3, 0, "a", Game.active_player.global_position)
			ShopTerminal.place(scene)
			EasterEggFlyby.spawn_egg(scene, "dolphins")
			EasterEggFlyby.spawn_egg(scene, "voyager")
			RunState.add_weapon("weapon_drones")
			RunState.add_weapon("weapon_beehive")
			Mods.set_modifier("test", "pierce_fragments", 2.0)
			Mods.set_modifier("test", "bounce_seek", 1.0)
			Mods.set_modifier("test", "singularity_every", 1.0)
			Mods.set_modifier("test", "singularity_radius", 200.0)
			var fb := FinalBoss.new()
			fb.name = "boss_final"; fb.ring = 3; fb.room = 0
			fb.position = Game.active_player.global_position + Vector2(0, -600)
			scene.add_child(fb)
			var u = load("res://Entities/Objects/test_body.tscn").instantiate()
			u.faction = "b"; u.unit_type = "light"; u.name = "TestB"
			u.position = Game.active_player.global_position + Vector2(300, 0)
			scene.add_child(u)
			_step = 2; _frame = 0
		2:
			if _frame == 30:
				var p = Game.active_player
				Game.active_weapon_key = "weapon_beehive"
				p.fire_primary_weapon()
				var mono = tree.current_scene.get_node_or_null("Monolith")
				if mono: mono._ask()
				var panel = tree.current_scene.get_node_or_null("ChoicePanel")
				print("PANEL ", panel != null, " paused ", tree.paused)
				if panel: panel.close()
				var u = tree.current_scene.get_node_or_null("TestB")
				if u: u.apply_knockback(Vector2(500, 0)); u.take_damage(1, true, Vector2.RIGHT)
			if _frame == 60:
				var fb = tree.current_scene.get_node_or_null("boss_final")
				for k in 3:
					fb.take_damage(700.0)
				print("BOSS phase test hp ", fb.current_health, " phase ", fb._phase, " pause ", fb._pause_left, " pos ", fb.global_position, " inv ", fb.invulnerable)
			if _frame == 199:
				_hold = 4.0
			if _frame == 200:
				print("BULLETS ", tree.get_nodes_in_group("projectiles").size(), " boss bullets ", tree.get_node_count_in_group(&"boss_final_bullets"))
				RunState.extra["monolith"] = ["monolith_fury"]
				Monolith.restore()
				print("MODS damage% ", Mods.percent_total("damage"))
			if _frame == 260:
				SecretRoom.enter_from(Game.active_player)
			if _frame == 420:
				print("SECRET scene ", (str(tree.current_scene.name) if tree.current_scene else "none"), " secret ", RunState.extra.get("secret_room"), " room ", LevelManager.current_layer, ",", LevelManager.current_room_index)
				var fb := FinalBoss.new()
				fb.name = "boss_final"; fb.ring = LevelManager.current_layer; fb.room = LevelManager.current_room_index
				fb.position = Vector2(500, 500)
				tree.current_scene.add_child(fb)
			if _frame == 519:
				_hold = 2.5
			if _frame == 520:
				var fb = tree.current_scene.get_node_or_null("boss_final")
				if fb: fb.take_damage(99999.0)
			if _frame == 600:
				_hold = 4.0
			if _frame == 601:
				print("AFTER WIN scene ", (str(tree.current_scene.name) if tree.current_scene else "none"))
				_hold = 3.0
			if _frame > 900:
				print("END scene ", (str(tree.current_scene.name) if tree.current_scene else "none"))
				tree.quit()
	return
