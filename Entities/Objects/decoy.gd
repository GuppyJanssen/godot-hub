extends CharacterBody2D
class_name Decoy
## Decoy – lokdoel van de skill "Lokdoel" (skill_decoy, Daan 6 dec; voorlopig een skill, kan later een item worden).
##
## Word je geraakt en is de cooldown voorbij, dan valt er een lokdoel op je plek (Player.take_damage).
## Vijanden in de kamer vergeten jou zolang er een lokdoel is en vallen dat aan (test_body._update_unit_target
## en _can_see). Het lokdoel hoort bij "jouw kant" (faction "player", groep player_allies): jouw kogels gaan
## erdoorheen, die van vijanden raken het.
##
## Wat het kan, uit de mijlpalen van skill_decoy (stats van de speler, via Mods):
##   decoy_health    levens van het lokdoel
##   decoy_mode      0 = stilstaan en lokken (tot level 25), 1 = kamikaze: vliegt naar de dichtstbijzijnde
##                   vijand en ontploft, 2 = schiet met jouw huidige wapen; bij weinig leven ontploft het
##   decoy_blast     schade en straal-factor van de ontploffing (schade = decoy_blast, straal = 2 x decoy_blast + 60)
##   decoy_lifetime  na zoveel seconden verdwijnt het vanzelf
##   decoy_cooldown  seconden tussen twee lokdoelen (leest de speler)
##
## Ontwikkelaarsnotities:
## - Botsvorm op laag 1, zodat vijandkogels het raken; in groep "targets" zodat vijanden het als doel kiezen.
## - Niet saveable: verlaat je de kamer, dan is het weg.
## - Door de code getekend: een cyaan hologram-pijl met healthbalkje (Maik mag er een sprite voor maken).

const ALLY_SIDE := "player"
const RADIUS := 18.0
## Standaard als de mijlpaal decoy_speed / decoy_range leeg is (7 dec: nu instelbaar in skill_milestones).
const KAMIKAZE_SPEED := 280.0
const KAMIKAZE_REACH := 40.0
const SHOOT_RANGE := 600.0
const LOW_HEALTH := 0.3
## Uit de mijlpalen (decoy_speed, decoy_range), anders de standaard hierboven.
var kamikaze_speed: float = KAMIKAZE_SPEED
var shoot_range: float = SHOOT_RANGE
## Standaarden als een mijlpaal leeg is (de stats tellen op vanaf 0, dus 0 = niet ingevuld).
const DEFAULT_HEALTH := 40.0
const DEFAULT_LIFETIME := 20.0
const DEFAULT_COOLDOWN := 15.0

var faction: String = ALLY_SIDE
var current_health: float = 40.0
var max_health: float = 40.0
var mode: int = 0
var blast: float = 0.0
var _life: float = 20.0
var _weapon: SsotWeapon = null
var _fire_left: float = 0.0
var _done: bool = false
var _flash: float = 0.0


## Het lokdoel dat vijanden nu moeten aanvallen (het dichtstbijzijnde), of null.
static func nearest_lure(tree: SceneTree, from: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for node in tree.get_nodes_in_group("decoys"):
		if is_instance_valid(node) and not node.is_queued_for_deletion() and node is Node2D:
			var d: float = (node as Node2D).global_position.distance_squared_to(from)
			if d < best_d:
				best_d = d
				best = node
	return best


## Maakt een lokdoel met de waarden van de speler (Mods-stats van skill_decoy).
static func spawn(player: Node2D, stat_reader: Callable) -> void:
	var scene: Node = player.get_tree().current_scene
	if scene == null:
		return
	var d := Decoy.new()
	d.name = "Decoy"
	var health: float = float(stat_reader.call("decoy_health", 0.0))
	var life: float = float(stat_reader.call("decoy_lifetime", 0.0))
	d.max_health = clampf(health if health > 0.0 else DEFAULT_HEALTH, 1.0, 100000.0)
	d.current_health = d.max_health
	d.mode = clampi(roundi(float(stat_reader.call("decoy_mode", 0.0))), 0, 2)
	d.blast = clampf(float(stat_reader.call("decoy_blast", 0.0)), 0.0, 100000.0)
	var spd: float = float(stat_reader.call("decoy_speed", 0.0))
	var rng: float = float(stat_reader.call("decoy_range", 0.0))
	d.kamikaze_speed = clampf(spd if spd > 0.0 else KAMIKAZE_SPEED, 20.0, 3000.0)
	d.shoot_range = clampf(rng if rng > 0.0 else SHOOT_RANGE, 50.0, 3000.0)
	d._life = clampf(life if life > 0.0 else DEFAULT_LIFETIME, 2.0, 120.0)
	d.position = player.global_position  # vóór add_child, zodat _ready (geluid) al op de goede plek is
	scene.add_child(d)
	d.global_position = player.global_position


func _ready() -> void:
	add_to_group("targets")
	add_to_group("player_allies")
	add_to_group("decoys")
	collision_layer = 1
	collision_mask = 0
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	var shape := CollisionShape2D.new()
	shape.shape = circle
	# Ronde 37 (error Daan, decoy.gd:97): het lokaas wordt soms gemaakt tijdens een botsing (physics-
	# callback). Dan mag er geen botsvorm bij komen; daarom uitgesteld tot na de physics-stap.
	add_child.call_deferred(shape)
	z_index = 5
	if mode >= 2:
		_weapon = SsotWeapon.from_ssot(Game.active_weapon_key, true)
	Sfx.play("decoy_drop", global_position)


func take_damage(amount: float, flash: bool = true, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if _done or amount <= 0.0:
		return
	current_health -= amount
	if flash:
		_flash = 0.08
	if current_health <= 0.0 or (mode >= 2 and current_health <= max_health * LOW_HEALTH):
		_finish(mode >= 1)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_life -= delta
	_flash = maxf(0.0, _flash - delta)
	if _life <= 0.0:
		_finish(false)
		return
	var target: Node2D = _nearest_enemy()
	if mode == 1 and target != null:
		var to: Vector2 = target.global_position - global_position
		if to.length() <= KAMIKAZE_REACH:
			_finish(true)
			return
		velocity = to.normalized() * kamikaze_speed
		move_and_slide()
	elif mode >= 2 and target != null and _weapon != null:
		_fire_left -= delta
		if _fire_left <= 0.0 and global_position.distance_to(target.global_position) <= shoot_range:
			_fire_left = maxf(0.1, _weapon.fire_interval)
			EnemyGun.fire(self, _weapon, target.global_position, RADIUS + 6.0)
	queue_redraw()


func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and node is Node2D and not node.is_queued_for_deletion():
			var d: float = (node as Node2D).global_position.distance_squared_to(global_position)
			if d < best_d:
				best_d = d
				best = node
	return best


## Weg: met ontploffing (kamikaze / weinig leven) of gewoon verdwijnen.
func _finish(explode: bool) -> void:
	if _done:
		return
	_done = true
	remove_from_group("decoys")
	remove_from_group("targets")
	if explode and blast > 0.0:
		var radius: float = blast * 2.0 + 60.0
		Sfx.play("explosion_small", global_position)
		var flash_script: Script = load("res://Entities/Effects/explosion_flash.gd")
		if flash_script != null and get_tree().current_scene != null:
			var fx := Node2D.new()
			fx.set_script(flash_script)
			fx.set("radius", radius)
			get_tree().current_scene.add_child(fx)
			fx.global_position = global_position
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("factories"):
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage") \
					and (node as Node2D).global_position.distance_to(global_position) <= radius:
				DamageCalc.mark_attacker(node, DamageCalc.PLAYER_SIDE)
				node.take_damage(roundi(blast), true, ((node as Node2D).global_position - global_position).normalized())
	queue_free()


func _draw() -> void:
	var c := Color(0.4, 0.95, 1.0, 0.55 if _flash <= 0.0 else 1.0)
	var pts := PackedVector2Array([Vector2(22, 0), Vector2(-14, -13), Vector2(-7, 0), Vector2(-14, 13)])
	draw_colored_polygon(pts, Color(c.r, c.g, c.b, c.a * 0.5))
	pts.append(pts[0])
	draw_polyline(pts, c, 2.0)
	var frac: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-20, -28), Vector2(40, 4)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(Vector2(-20, -28), Vector2(40 * frac, 4)), Color(0.4, 0.95, 1.0))
