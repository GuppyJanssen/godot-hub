extends Node
class_name GlitchDrive
## GlitchDrive – de skill Glitch drive (idee Daan 3 dec: "jump + glitch samengevoegd"; gebouwd ronde 29).
## Druk op de glitch-toets (standaard V / rondje) en je springt naar de kamer in de richting waarin je
## stuurt (geen stuur-invoer: de kant waar je neus naar wijst). Niet altijd raak:
##   level 1-24   1 op 4 kans dat het lukt; anders gebeurt er niets of spring je de verkeerde kant op
##   level 25     1 op 2
##   level 50     de richting klopt altijd; 1 op 2 kans dat je springt
##   level 75     1 op 4 kans dat je in een zeldzame kamer van deze driehoek uitkomt (speciale kamer)
##   level 100    2 kamers ver (maximum)
##   level 125    aankomstschok: vijanden worden weggeduwd, vijandkogels verdwijnen, even onkwetsbaar
##   level 150    ook springen als er nog vijanden in de kamer zijn
## Nooit onder de thuisplaneet (Zuidpool) of voorbij de Noordpool: daar is geen kamer, dan mislukt het.
##
## Waarden: skill-rij skill_glitch_drive (SSoT). Mijlpalen (skill_milestones) zetten deze stats in Mods:
##   glitch_rooms (0 = niet gekocht), glitch_chance, glitch_aim, glitch_rare, glitch_shock, glitch_enemies.
## special_settings op dezelfde rij (keuze Claude, nog bekijken):
##   "cooldown:30/shock_radius:500/shock_force:900/invulnerable:1.5"
##
## Ontwikkelaarsnotities:
## - Kamerwissel zoals de wormhole: _save_before_transition, LevelManager-metas, coming_from "wormhole" met
##   wormhole_pos = dezelfde plek in de nieuwe kamer. Meta "glitch_arrive" = schok bij aankomst.
## - Cooldown is static (Time in ms): blijft over de kamerwissel heen geldig.
## - "Vijanden in de kamer" = groep enemies zonder Wild Aliens (die zijn neutraal) en zonder testvijanden.
## - Elke worp gebruikt randf(): de sprong hoeft niet herhaalbaar te zijn (geen seed nodig).

const ROW := "skill_glitch_drive"
const ACTION := "glitch_jump"
const SCENE := "res://World/Levels/game_room.tscn"
const DEFAULTS := {"cooldown": 30.0, "shock_radius": 500.0, "shock_force": 900.0, "invulnerable": 1.5}
const LIMITS := {"cooldown": [1.0, 600.0], "shock_radius": [0.0, 3000.0], "shock_force": [0.0, 5000.0], "invulnerable": [0.0, 10.0]}
const SIDES := ["up", "right", "down", "left"]
const ARRIVE_META := "glitch_arrive"

static var _ready_at_ms: int = 0
var _player: Node2D = null


static func attach(player: Node2D) -> void:
	ensure_action()
	if player == null or player.has_node("GlitchDrive"):
		return
	var drive := GlitchDrive.new()
	drive.name = "GlitchDrive"
	drive._player = player
	player.add_child(drive)


## De actie glitch_jump: V op het toetsenbord, rondje op de controller (Daan 14 dec; was touchpad). Beide te
## wijzigen in Besturing. Rondje is in menu's "terug"; het pauzemenu reageert in het spel niet op rondje.
static func ensure_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	InputMap.action_add_event(ACTION, key)
	var button := InputEventJoypadButton.new()
	button.device = -1
	button.button_index = JOY_BUTTON_B
	InputMap.action_add_event(ACTION, button)


static func setting(key: String) -> float:
	var out: float = float(DEFAULTS.get(key, 0.0))
	for part in Ssot.get_text(ROW, "special_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			out = kv[1].strip_edges().to_float()
	var limits: Array = LIMITS.get(key, [0.0, 100000.0])
	return clampf(out, float(limits[0]), float(limits[1]))


func _ready() -> void:
	add_to_group("carried_saveable")
	RunState.restore_carried(self)
	if LevelManager.has_meta(ARRIVE_META):
		LevelManager.remove_meta(ARRIVE_META)
		_arrive_shock.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo():
		get_viewport().set_input_as_handled()
		_try_jump()


func _try_jump() -> void:
	if not is_instance_valid(_player) or get_tree().paused:
		return
	if Mods.flat_total("glitch_rooms") <= 0.0:
		return  # skill niet gekocht: de toets doet niets
	if LevelManager.in_test_room or LevelManager.in_arena:
		_say("Glitch drive werkt hier niet")
		return
	var now: int = Time.get_ticks_msec()
	if now < _ready_at_ms:
		_say(tr("Glitch drive laadt op: %d s") % ceili((_ready_at_ms - now) / 1000.0))
		return
	if Mods.flat_total("glitch_enemies") <= 0.0 and _enemies_in_room():
		_say("Glitch drive: eerst de vijanden weg")
		return
	_ready_at_ms = now + roundi(setting("cooldown") * 1000.0)
	var side: String = _wanted_side()
	var chance: float = clampf(Mods.flat_total("glitch_chance"), 0.0, 1.0)
	if randf() >= chance:
		# Mislukt. Zonder "richting klopt altijd" (level 50) soms de verkeerde kant op in plaats van niets.
		if Mods.flat_total("glitch_aim") > 0.0 or randf() < 0.5:
			Sfx.play_ui("glitch_fail")
			_say("Glitch! De sprong mislukt")
			_start_flicker()
			return
		var others: Array = SIDES.duplicate()
		others.erase(side)
		side = str(others[randi() % others.size()])
	var target: Vector2i = _target_room(side, clampi(roundi(Mods.flat_total("glitch_rooms")), 1, 2))
	if randf() < clampf(Mods.flat_total("glitch_rare"), 0.0, 1.0):
		var rare: Vector2i = _rare_room()
		if rare.x >= 0:
			target = rare
	if target.x < 0:
		Sfx.play_ui("glitch_fail")
		_say("Glitch! Daar is geen kamer")
		_start_flicker()
		return
	_travel(target)


func _enemies_in_room() -> bool:
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not "faction" in node:
			continue
		if str(node.get("faction")) == TargetPicker.WILD_FACTION or node.get("passive") == true:
			continue
		return true
	return false


## Kant waar de speler heen stuurt; zonder stuur-invoer de kant waar de neus naar wijst.
func _wanted_side() -> String:
	var v: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v.length() < 0.3:
		v = Vector2.from_angle(_player.global_rotation)
	if absf(v.x) > absf(v.y):
		return "right" if v.x > 0.0 else "left"
	return "down" if v.y > 0.0 else "up"


## Kamer 'count' stappen die kant op (minder als de rand van de wereld eerder komt). (-1, -1) = geen.
func _target_room(side: String, count: int) -> Vector2i:
	var ring: int = LevelManager.current_layer
	var room: int = LevelManager.current_room_index
	var moved: int = 0
	for i in count:
		var next: Dictionary = NeutralPopulator.neighbor_room(ring, room, side, _player.global_position.x)
		if next.is_empty():
			break
		ring = int(next["ring"])
		room = int(next["room"])
		moved += 1
	return Vector2i(ring, room) if moved > 0 else Vector2i(-1, -1)


## Een zeldzame kamer (speciale kamer) in de driehoek van nu, niet deze kamer. (-1, -1) = geen.
func _rare_room() -> Vector2i:
	var here: int = LevelManager.current_layer
	var triangle: int = LevelManager.triangle_of_ring(here)
	var options: Array = []
	var widths: Array = LevelManager.LAYER_WIDTHS
	for ring in widths.size():
		if ring == 0 or ring >= widths.size() - 1 or LevelManager.triangle_of_ring(ring) != triangle:
			continue
		for room in int(widths[ring]):
			if (ring != here or room != LevelManager.current_room_index) and SpecialRooms.kind_at(ring, room) != "":
				options.append(Vector2i(ring, room))
	return options[randi() % options.size()] if not options.is_empty() else Vector2i(-1, -1)


func _travel(target: Vector2i) -> void:
	var tree: SceneTree = get_tree()
	var current: Node = tree.current_scene
	if current != null and current.has_method("_save_before_transition"):
		current.call("_save_before_transition")
	Sfx.play_ui("glitch_jump")
	LevelManager.in_test_room = false
	LevelManager.in_arena = false
	LevelManager.current_layer = clampi(target.x, 0, LevelManager.LAYER_WIDTHS.size() - 1)
	LevelManager.current_room_index = clampi(target.y, 0, maxi(0, int(LevelManager.LAYER_WIDTHS[LevelManager.current_layer]) - 1))
	LevelManager.set_meta("coming_from", "wormhole")
	LevelManager.set_meta("wormhole_pos", _player.global_position)
	if Mods.flat_total("glitch_shock") > 0.0:
		LevelManager.set_meta(ARRIVE_META, true)
	tree.call_deferred("change_scene_to_file", SCENE)


## Level 125: vijanden wegduwen, vijandkogels weg, even onkwetsbaar.
func _arrive_shock() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	Sfx.play("glitch_shock", _player.global_position)
	_start_flicker()
	if _player.has_method("make_invulnerable"):
		_player.call("make_invulnerable", setting("invulnerable"))
	var radius: float = setting("shock_radius")
	var force: float = setting("shock_force")
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and node.has_method("apply_knockback"):
			var offset: Vector2 = (node as Node2D).global_position - _player.global_position
			if offset.length() <= radius and offset.length() > 1.0:
				node.call("apply_knockback", offset.normalized() * force)
	for node in get_tree().get_nodes_in_group("projectiles"):
		if node is Node2D and is_instance_valid(node) and node.get("from_enemy") == true \
				and (node as Node2D).global_position.distance_to(_player.global_position) <= radius:
			node.queue_free()


## Korte tekst boven het schip die omhoog zweeft en verdwijnt.
func _say(text: String) -> void:
	if not is_instance_valid(_player) or get_tree().current_scene == null:
		return
	var label := Label.new()
	label.text = tr(text)
	label.add_theme_font_size_override("font_size", GameSettings.font_px(22))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.z_index = 80
	label.position = _player.global_position + Vector2(-140, -90)
	label.custom_minimum_size = Vector2(280, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	get_tree().current_scene.add_child(label)
	var tween: Tween = label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 60.0, 1.4)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.4)
	tween.tween_callback(label.queue_free)


# --- Meegenomen toestand (RunState, ronde 32): oplaadtijd blijft ook na opslaan en verder spelen ---
func carried_id() -> String:
	return "glitch_drive"


func carried_state() -> Dictionary:
	return {"left": maxf(0.0, (_ready_at_ms - Time.get_ticks_msec()) / 1000.0)}


func apply_carried_state(data: Dictionary) -> void:
	var left: float = clampf(SaveSystem._safe_float(data.get("left", 0.0)), 0.0, setting("cooldown"))
	_ready_at_ms = Time.get_ticks_msec() + roundi(left * 1000.0)


# --- Glitch-flikkering (ronde 33, plan): het schip trilt en kleurt kort cyaan/magenta bij een mislukte
# sprong en bij aankomst. Alleen positie en self_modulate van het "Ship"-node (de doorzichtigheid voor
# verstoppen zit in modulate en blijft van Player). Zachter met de instelling Flitsen.
const FLICKER_SECONDS := 0.5
const FLICKER_PIXELS := 5.0
const FLICKER_COLORS := [Color(0.5, 1.0, 1.0), Color(1.0, 0.5, 1.0), Color.WHITE]
var _flicker_left: float = 0.0


func _start_flicker() -> void:
	_flicker_left = FLICKER_SECONDS
	set_process(true)


func _process(delta: float) -> void:
	if _flicker_left <= 0.0:
		set_process(false)
		return
	_flicker_left -= delta
	var ship: Node2D = _player.get_node_or_null("Ship") as Node2D if is_instance_valid(_player) else null
	if ship == null:
		return
	if _flicker_left <= 0.0:
		ship.position = Vector2.ZERO
		ship.self_modulate = Color.WHITE
		return
	var strength: float = GameSettings.flash()
	ship.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * FLICKER_PIXELS * strength
	ship.self_modulate = Color.WHITE.lerp(FLICKER_COLORS[randi() % FLICKER_COLORS.size()], strength)
