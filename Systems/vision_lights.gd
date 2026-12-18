extends Node
class_name VisionLights
## VisionLights – extra plekken die je in het donker ziet (ronde 37, brainstorm Daan; getallen keuze
## Claude, nog bekijken). Alles komt uit de mijlpalen van skill_sight (Zicht, kolom skill_milestones):
##   sight_cursor         straal (px) van een tweede zichtcirkel om de cursor (0 = niet gekocht)
##   sight_cursor_reach   hoe ver van je schip die cirkel mag (px); verder = op de rand geklemd
##   sight_flares         zoveel flares per kamer (C / L3); 0 = niet gekocht
##   sight_flare_radius   straal van een flare (px)
##   sight_flare_seconds  hoe lang een flare brandt; 0 = blijft (baken) zolang je in de kamer bent
##
## Ontwikkelaarsnotities:
## - VisionFog vraagt elk frame screen_lights(): hooguit MAX_LIGHTS lichtjes naar de shader.
## - Flares horen bij de kamer: nieuwe kamer = lijst leeg (room key verandert). Niet bewaard.
## - Geluid: flare_drop (placeholder, Karel). Door de code getekend (VisionFlare).

const MAX_LIGHTS := 9
static var _flares: Array = []  # VisionFlare-nodes in deze kamer
static var _room_key: String = ""
static var _used: int = 0


static func stat(name: String) -> float:
	return CombatSkills.stat(name)


static func screen_lights(viewport: Viewport, player: Node2D) -> Array:
	var out: Array = []
	var canvas: Transform2D = viewport.get_canvas_transform()
	var zoom: float = canvas.get_scale().x
	var cursor_r: float = stat("sight_cursor")
	if cursor_r > 0.0 and is_instance_valid(player):
		var world_mouse: Vector2 = canvas.affine_inverse() * viewport.get_mouse_position()
		if InputDevice.using_pad():
			world_mouse = player.global_position + InputDevice.aim_vector() * stat("sight_cursor_reach")
		var reach: float = maxf(0.0, stat("sight_cursor_reach"))
		var spot: Vector2 = player.global_position + (world_mouse - player.global_position).limit_length(reach if reach > 0.0 else 600.0)
		var p: Vector2 = canvas * spot
		out.append(Vector3(p.x, p.y, cursor_r * zoom))
	for f in _flares:
		if out.size() >= MAX_LIGHTS:
			break
		if is_instance_valid(f):
			var q: Vector2 = canvas * (f as Node2D).global_position
			out.append(Vector3(q.x, q.y, float(f.radius) * f.strength() * zoom))
	return out


func _process(_delta: float) -> void:
	var key: String = "%d_%d" % [LevelManager.current_layer, LevelManager.current_room_index]
	if key != _room_key:
		_room_key = key
		_flares.clear()
		_used = 0
	var cleaned: Array = []
	for f in _flares:
		if is_instance_valid(f):
			cleaned.append(f)
	_flares = cleaned
	if InputMap.has_action(InputDevice.DROP_FLARE) and Input.is_action_just_pressed(InputDevice.DROP_FLARE):
		_drop()


func _drop() -> void:
	var player: Node2D = Game.active_player
	var allowed: int = roundi(stat("sight_flares"))
	if not is_instance_valid(player) or allowed <= 0 or _used >= allowed:
		return
	var room: Node = player.get_parent()
	if room == null:
		return
	_used += 1
	var flare := VisionFlare.new()
	flare.radius = maxf(50.0, stat("sight_flare_radius"))
	flare.seconds = stat("sight_flare_seconds")
	room.add_child(flare)
	flare.global_position = player.global_position
	_flares.append(flare)
	Sfx.play("flare_drop", player.global_position)
