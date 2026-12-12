extends Area2D
class_name SpaceMine
## SpaceMine – een mijn uit een oud mijnenveld (Daan, plan neutrals). Neutraal oud oorlogstuig.
##
## Komt een schip te dichtbij (de speler of een unit van welke factie ook), dan gaat de mijn knipperen
## en ontploft hij na ARM_TIME. De ontploffing raakt alles binnen de straal: speler, units, gebouwen,
## andere neutrals (en dus ook andere mijnen: kettingreactie). Sinds 6 dec (11, Daan) gaat hij ook af
## als er een asteroïde of wrakstuk tegenaan komt (laag 2) of als een kogel hem raakt (HitBox, groep
## "projectiles"). Vijanden weten waar mijnen zitten en sturen eromheen (groep "mines", zie
## test_body._compute_separation).
##
## SSoT, rij neutral_mine (leeg = standaard):
##   behavior_kamikaze_trigger   afstand waarop hij afgaat (90)
##   base_explosion_radius       straal van de ontploffing (140)
##   base_explosion_damage       schade (45), via DamageCalc met base_damage_type
##   base_damage_type            damage type (physical)
##   neutral_room_chance / neutral_min_ring / neutral_count_min / neutral_count_max   spawnen (NeutralPopulator)
##
## Ontwikkelaarsnotities:
## - Wat ontploft is, blijft weg: RunState.mark_dead(ring, kamer, naam). De naam komt uit de seed.
## - Plaatje: Placeholders/Neutral/mine.png (of Maiks eigen), anders getekend.
## - Raakt de speler via take_damage, de rest via take_damage van alles in de groepen targets,
##   enemies en neutrals binnen de straal (net als WeaponOutput._explode).

const ROW := "neutral_mine"
const ARM_TIME := 0.6
const DRAW_RADIUS := 12.0
## Hoe dichtbij een kogel moet komen om de mijn te raken (de mijn zelf, niet de afstand waarop hij afgaat).
const BULLET_HIT_RADIUS := 18.0

var ring: int = 0
var room: int = 0
var _armed_left: float = -1.0
var _done: bool = false
var _time: float = 0.0
var _texture: Texture2D = null
## Drift na een duw van de golfkanon (pixels per seconde), remt af met PUSH_FRICTION.
var _drift: Vector2 = Vector2.ZERO
const PUSH_FRICTION := 260.0
const MAX_PUSH_SPEED := 900.0


func _ready() -> void:
	if RunState.is_dead(ring, room, str(name)):
		queue_free()
		return
	add_to_group("neutrals")
	add_to_group("mines")
	collision_layer = 0
	collision_mask = 1 | 2 | 4  # units/gebouwen, asteroïden en wrakstukken (laag 2) en de speler
	monitorable = false
	var circle := CircleShape2D.new()
	circle.radius = maxf(10.0, Ssot.get_number(ROW, "behavior_kamikaze_trigger", 90.0))
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)
	# Kleine eigen raakvorm voor kogels (Area2D op laag 1, zoals WeaponOutput).
	var hitbox := Area2D.new()
	hitbox.name = "HitBox"
	hitbox.collision_layer = 0
	hitbox.collision_mask = 1
	hitbox.monitorable = false
	var hit_shape := CollisionShape2D.new()
	var hit_circle := CircleShape2D.new()
	hit_circle.radius = BULLET_HIT_RADIUS
	hit_shape.shape = hit_circle
	hitbox.add_child(hit_shape)
	hitbox.area_entered.connect(_on_area_entered)
	add_child(hitbox)
	z_index = -4
	var path: String = PlaceholderArt.placeholder_path("Neutral", "mine")
	if path != "":
		_texture = load(path) as Texture2D
	_time = randf() * TAU


func _on_body_entered(body: Node) -> void:
	if _done or _armed_left >= 0.0:
		return
	if body == Game.active_player or body.is_in_group("enemies") or body is NeutralBody:
		_armed_left = ARM_TIME
		Sfx.play("mine_beep", global_position)


## Een kogel raakt de mijn zelf: meteen af (de kogel vliegt gewoon door; de ontploffing doet de rest).
func _on_area_entered(area: Area2D) -> void:
	if not _done and is_instance_valid(area) and area.is_in_group("projectiles"):
		take_damage()


## Golfkanon (Daan, 7 dec): de mijn schuift weg maar gaat niet af. Komt hij daarbij tegen een schip,
## asteroïde of wrakstuk, dan gaat hij wel gewoon af (body_entered). De nieuwe plek wordt niet bewaard:
## bij terugkomst ligt hij weer op zijn plek uit de seed.
func push_without_trigger(push: Vector2) -> void:
	if not _done and push.is_finite():
		_drift = (_drift + push).limit_length(MAX_PUSH_SPEED)


## Een explosie ernaast (of iets anders dat schade doet): meteen afgaan.
func take_damage(_amount: float = 0.0, _flash: bool = true, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if not _done and (_armed_left < 0.0 or _armed_left > 0.05):
		_armed_left = 0.05


func _process(delta: float) -> void:
	_time += delta
	if _drift != Vector2.ZERO:
		position += _drift * delta
		# Binnen de kamer blijven (Daan, 12 dec): een weggeduwde mijn stuit tegen de rand terug.
		var room_size: Vector2 = RoomBounds.size()
		var margin: float = DRAW_RADIUS + 20.0
		var pos: Vector2 = global_position
		if pos.x < margin or pos.x > room_size.x - margin:
			_drift.x = -_drift.x
		if pos.y < margin or pos.y > room_size.y - margin:
			_drift.y = -_drift.y
		global_position = Vector2(clampf(pos.x, margin, maxf(margin, room_size.x - margin)),
				clampf(pos.y, margin, maxf(margin, room_size.y - margin)))
		_drift = _drift.move_toward(Vector2.ZERO, PUSH_FRICTION * delta)
	if _armed_left >= 0.0 and not _done:
		_armed_left -= delta
		if _armed_left <= 0.0:
			_explode()
			return
	queue_redraw()


func _explode() -> void:
	if _done or not is_inside_tree():
		return
	_done = true
	remove_from_group("neutrals")
	RunState.mark_dead(ring, room, str(name))
	Sfx.play("mine_explode", global_position)
	var radius: float = maxf(10.0, Ssot.get_number(ROW, "base_explosion_radius", 140.0))
	var damage: float = maxf(0.0, Ssot.get_number(ROW, "base_explosion_damage", 45.0))
	var damage_type: String = Ssot.get_text(ROW, "base_damage_type", "physical")
	var center: Vector2 = global_position
	var flash_script: Script = load("res://Entities/Effects/explosion_flash.gd")
	var scene: Node = get_tree().current_scene
	if flash_script != null and scene != null:
		var flash := Node2D.new()
		flash.set_script(flash_script)
		flash.set("radius", radius)
		scene.add_child(flash)
		flash.global_position = center
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.global_position.distance_to(center) <= radius:
		player.take_damage(DamageCalc.scaled(damage, damage_type, player))
	var hit: Dictionary = {}
	for node in get_tree().get_nodes_in_group("targets") + get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("neutrals"):
		if node == self or hit.has(node) or not node is Node2D or not node.has_method("take_damage"):
			continue
		if node.global_position.distance_to(center) > radius:
			continue
		hit[node] = true
		var dir: Vector2 = (node.global_position - center).normalized()
		if node is SpaceMine:
			node.take_damage()
		else:
			node.take_damage(DamageCalc.scaled(damage, damage_type, node), true, dir)
	queue_free()


func _draw() -> void:
	var blink: bool = _armed_left >= 0.0 and fmod(_time * 12.0, 1.0) < 0.5
	if _texture != null:
		var side: float = maxf(1.0, maxf(_texture.get_width(), _texture.get_height()))
		var k: float = DRAW_RADIUS * 2.0 / side
		draw_set_transform(Vector2.ZERO, _time * 0.3, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5, Color(2.0, 0.6, 0.6) if blink else Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, DRAW_RADIUS, Color(0.3, 0.32, 0.35))
		for i in 6:
			var d: Vector2 = Vector2.from_angle(TAU * i / 6.0 + _time * 0.3)
			draw_line(d * DRAW_RADIUS, d * (DRAW_RADIUS + 5.0), Color(0.5, 0.52, 0.55), 3.0)
	# Lampje: rustig knipperend, snel en fel rood als hij afgaat.
	var lamp: float = 0.5 + 0.5 * sin(_time * 2.0)
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.15, 0.1, 1.0 if blink else 0.3 + 0.4 * lamp))
