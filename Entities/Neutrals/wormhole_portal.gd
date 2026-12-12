extends Node2D
class_name WormholePortal
## WormholePortal – één opening van de wormhole (zie Wormhole). Vlieg erin en je komt uit bij de andere
## opening, in een andere driehoek. Daarna zijn beide openingen weg.
## Uiterlijk: Placeholders/Neutral/wormhole.png (draaiend), met een paar stipjes in de kleur van de factie
## die de doelkamer beheerst (wit = niemand).
## Ontwikkelaarsnotities: de plek is de vrijste van 12 kandidaten (vast per seed): het verst van fabrieken,
## vijanden en doelen, minstens min_distance als dat lukt. Overstappen gaat zoals de Rode laarzen
## (_save_before_transition, LevelManager-metas), met coming_from "wormhole" en wormhole_pos.

const SCENE := "res://World/Levels/game_room.tscn"
const CANDIDATES := 12

var target: Vector2i = Vector2i(-1, -1)
var seed_value: int = 0
var _texture: Texture2D = null
var _time: float = 0.0
var _gone: bool = false
var _dots: Color = Color.WHITE


static func setting(key: String, fallback: float, lo: float, hi: float) -> float:
	var value: float = fallback
	for part in Ssot.get_text(Wormhole.ROW, "special_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			value = kv[1].strip_edges().to_float()
	return clampf(value, lo, hi)


## Waar komt de speler uit in de doelkamer? Dezelfde berekening als daar de opening staat.
static func exit_spot(room_seed: int) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = room_seed
	var area: Rect2 = NeutralPopulator._area().grow(-400.0)
	return Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))


func _ready() -> void:
	add_to_group("neutrals")
	z_index = -5
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "wormhole"))
	position = _free_spot()
	var owner_id: String = FactionWar.get_room_owner(target.x, target.y)
	var hex: String = Ssot.get_text("faction_" + owner_id, "faction_color", "") if owner_id != "" else ""
	_dots = Color.from_string(hex, Color.WHITE) if hex != "" else Color.WHITE
	Sfx.play("wormhole_open", global_position)


func _free_spot() -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var area: Rect2 = NeutralPopulator._area().grow(-400.0)
	var others: Array = []
	for group in ["factories", "enemies", "targets"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is Node2D and is_instance_valid(node):
				others.append((node as Node2D).global_position)
	var best: Vector2 = RoomBounds.center()
	var best_d: float = -1.0
	for i in CANDIDATES:
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		var d: float = INF
		for o in others:
			d = minf(d, p.distance_to(o))
		if d > best_d:
			best_d = d
			best = p
		if best_d >= setting("min_distance", 600.0, 0.0, 5000.0) and i >= 2:
			break
	return best


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _gone:
		return
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.global_position.distance_to(global_position) <= setting("radius", 90.0, 20.0, 600.0):
		_enter(player)


func _enter(player: Node2D) -> void:
	_gone = true
	Wormhole.mark_used()
	Sfx.play_ui("wormhole_travel")
	var tree: SceneTree = player.get_tree()
	var current: Node = tree.current_scene
	if current != null and current.has_method("_save_before_transition"):
		current.call("_save_before_transition")
	LevelManager.in_test_room = false
	LevelManager.in_arena = false
	LevelManager.current_layer = clampi(target.x, 0, LevelManager.LAYER_WIDTHS.size() - 1)
	LevelManager.current_room_index = clampi(target.y, 0, maxi(0, LevelManager.LAYER_WIDTHS[LevelManager.current_layer] - 1))
	LevelManager.set_meta("coming_from", "wormhole")
	LevelManager.set_meta("wormhole_pos", exit_spot(hash([RunState.run_seed, target.x, target.y, Wormhole.SEED])))
	tree.call_deferred("change_scene_to_file", SCENE)


func _draw() -> void:
	var r: float = setting("radius", 90.0, 20.0, 600.0)
	if _texture != null:
		var k: float = r * 2.4 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, _time * 1.5, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		for i in 4:
			draw_arc(Vector2.ZERO, r * (1.0 - i * 0.2), _time * (2.0 + i), _time * (2.0 + i) + PI * 1.4, 32, Color(0.7, 0.5, 1.0, 0.7), 4.0)
	# Een paar pixels in de kleur van de doelkamer (Daan: zo zie je waar je uitkomt).
	for i in 5:
		var a: float = -_time * 2.0 + TAU * i / 5.0
		draw_rect(Rect2(Vector2.from_angle(a) * r * 0.35 - Vector2(3, 3), Vector2(6, 6)), _dots)
