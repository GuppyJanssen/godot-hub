extends Node2D
class_name HelperDrones
## HelperDrones – drone helpers (archief, wapenvoorstel Cyborgs; ronde 34, voorstel Claude, nog bekijken).
## Zolang het wapen weapon_drones in een van je vier wapenvakken zit, vliegen drone_count drones om je
## schip. Ze schieten zelf op de dichtstbijzijnde vijand binnen drone_range (elke drone_interval s).
## Kies je het drone-wapen en schiet je, dan vuren ze allemaal tegelijk op je vizier.
##
## SSoT rij weapon_drones (data_type weapon_base, weapon_type "drones"): base_damage_type, base_bullet_speed,
##   special_settings "drone_count:2/drone_interval:0.8/drone_range:500/drone_damage:3/drone_orbit:70".
##
## Ontwikkelaarsnotities:
## - Kind van de speler, top_level (draait niet mee met het schip). Zoekt met een timer via SpatialGrid.
## - Kogels zijn gewone spelerkogels (weapon_output.tscn), weapon_id "weapon_drones".

const WEAPON := "weapon_drones"
const BULLET_SCENE := "res://Entities/Weapon Output/weapon_output.tscn"
const CHECK_SECONDS := 0.5

var _player: Node2D = null
var _angle: float = 0.0
var _fire_left: float = 0.0
var _check_left: float = 0.0
var _on: bool = false
var _texture: Texture2D = null


static func attach(player: Node2D) -> void:
	if player == null or player.get_node_or_null("HelperDrones") != null:
		return
	var d := HelperDrones.new()
	d.name = "HelperDrones"
	d._player = player
	player.add_child(d)


## Schieten met het drone-wapen: alle drones op het vizier.
static func focus(player: Node2D, target: Vector2) -> void:
	var d: HelperDrones = player.get_node_or_null("HelperDrones") as HelperDrones if player != null else null
	if d != null and d._on and target.is_finite():
		for i in d._count():
			d._shoot(d._drone_pos(i), target)


func _ready() -> void:
	top_level = true
	z_index = 4
	var path: String = PlaceholderArt.placeholder_path("Weapons", "drone")
	_texture = load(path) as Texture2D if path != "" else null


func _count() -> int:
	return clampi(roundi(SpecialWeapons.setting(WEAPON, "drone_count")), 0, 6) if Ssot.has_row(WEAPON) else 0


func _drone_pos(i: int) -> Vector2:
	var n: int = maxi(1, _count())
	return _player.global_position + Vector2.from_angle(_angle + TAU * float(i) / float(n)) * SpecialWeapons.setting(WEAPON, "drone_orbit")


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		queue_free()
		return
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		var was: bool = _on
		_on = RunState.active and RunState.has_weapon(WEAPON) and _count() > 0
		if was != _on:
			queue_redraw()
	if not _on:
		return
	global_position = Vector2.ZERO
	_angle = fmod(_angle + delta * 1.6, TAU)
	queue_redraw()
	_fire_left -= delta
	if _fire_left > 0.0:
		return
	_fire_left = maxf(0.1, SpecialWeapons.setting(WEAPON, "drone_interval"))
	var reach: float = SpecialWeapons.setting(WEAPON, "drone_range")
	for i in _count():
		var from: Vector2 = _drone_pos(i)
		var best: Node2D = null
		var best_d: float = reach
		for node in SpatialGrid.near(get_tree(), &"enemies", from, reach):
			if not is_instance_valid(node) or not node is Node2D or node.is_in_group("player_allies"):
				continue
			var d: float = (node as Node2D).global_position.distance_to(from)
			if d < best_d:
				best = node
				best_d = d
		if best != null:
			_shoot(from, best.global_position)


func _shoot(from: Vector2, target: Vector2) -> void:
	var packed: PackedScene = load(BULLET_SCENE) as PackedScene
	var parent: Node = get_tree().current_scene
	if packed == null or parent == null:
		return
	var bullet = packed.instantiate()
	bullet.weapon_id = WEAPON
	bullet.damage = SpecialWeapons.setting(WEAPON, "drone_damage")
	bullet.damage_type = Ssot.get_text(WEAPON, "base_damage_type", "physical")
	bullet.speed = clampf(Ssot.get_number(WEAPON, "base_bullet_speed", 900.0), 100.0, 4000.0)
	bullet.range_override = SpecialWeapons.setting(WEAPON, "drone_range") * 1.2
	bullet.size_scale = 0.35
	bullet.global_position = from
	bullet.global_rotation = (target - from).angle()
	parent.add_child(bullet)
	Sfx.play("drone_shot", from)


func _draw() -> void:
	if not _on or not is_instance_valid(_player):
		return
	for i in _count():
		var p: Vector2 = _drone_pos(i)
		if _texture != null:
			draw_texture(_texture, p - _texture.get_size() / 2.0)
		else:
			draw_circle(p, 9.0, Color(0.7, 0.9, 1.0))
			draw_arc(p, 12.0, 0.0, TAU, 16, Color.BLACK, 2.0)
