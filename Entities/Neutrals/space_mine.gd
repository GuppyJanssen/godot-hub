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

## SUPERMIJNEN (Daan, Brainstorm 12 dec): herkenbaar aan kleur en formaat. Soort per mijn uit
## NeutralPopulator (kolommen super_mine_chance / super_mine_table op neutral_mine).
##   normal      gewone mijn
##   strong      sterkere en grotere ontploffing
##   push        duwmijn (Daan 12 dec): weinig schade, slingert alles weg
##   flash       flitsmijn: units in de buurt zijn een tijdje blind (geen schade)
##   homing      zoekt je op: kruipt naar de speler toe als die dichtbij is
##   emp         schilden, zicht en alarm uit (ook jouw schild)
##   black_hole  laat een klein zwart gat achter dat na een tijdje verdwijnt
## Instellingen: neutral_mine/super_mine_settings, bijv.
##   "strong_damage:2/strong_radius:1.6/push_force:1400/flash_seconds:4/homing_speed:110/homing_reach:500/
##    emp_seconds:30/hole_seconds:8/hole_size:0.5"   (keuze Claude, nog bekijken)
const KINDS := ["normal", "strong", "push", "flash", "homing", "emp", "black_hole"]
const KIND_COLORS := {"normal": Color(1, 1, 1), "strong": Color(1.0, 0.55, 0.25), "push": Color(0.4, 0.95, 1.0),
	"flash": Color(1.0, 1.0, 0.75), "homing": Color(1.0, 0.35, 0.6), "emp": Color(0.45, 0.6, 1.0),
	"black_hole": Color(0.55, 0.3, 0.8)}
const KIND_SIZES := {"normal": 1.0, "strong": 1.35, "push": 1.15, "flash": 1.0, "homing": 0.9, "emp": 1.15, "black_hole": 1.5}
const SUPER_DEFAULTS := {"strong_damage": 2.0, "strong_radius": 1.6, "push_force": 1400.0, "flash_seconds": 4.0,
	"homing_speed": 110.0, "homing_reach": 500.0, "emp_seconds": 30.0, "hole_seconds": 8.0, "hole_size": 0.5}
var kind: String = "normal"

## Gelegd door een mijnenlegger (SpecialWeapons.drop_mine): "" = oude neutrale mijn. Anders de kant
## van de schutter: gaat alleen af door vijanden van die kant en raakt die kant niet. Niet onthouden.
var owner_side: String = ""
var layer: Node = null
var own_damage: float = 0.0
var own_radius: float = 0.0
var own_arm: float = 0.8
var own_type: String = "physical"


static func super_setting(key: String) -> float:
	var out: float = float(SUPER_DEFAULTS.get(key, 0.0))
	for part in Ssot.get_text(ROW, "super_mine_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			out = kv[1].strip_edges().to_float()
	return clampf(out, 0.0, 100000.0)
var _armed_left: float = -1.0
var _done: bool = false
var _time: float = 0.0
var _texture: Texture2D = null
## Drift na een duw van de golfkanon (pixels per seconde), remt af met PUSH_FRICTION.
var _drift: Vector2 = Vector2.ZERO
const PUSH_FRICTION := 260.0
const MAX_PUSH_SPEED := 900.0


func _ready() -> void:
	if not kind in KINDS:
		kind = "normal"
	if owner_side == "" and RunState.is_dead(ring, room, str(name)):
		queue_free()
		return
	add_to_group("neutrals")
	add_to_group("mines")
	if owner_side == DamageCalc.PLAYER_SIDE:
		# Spelermijnen blijven liggen als je de kamer uit gaat (ronde 32, vaste manier: "saveable").
		add_to_group("saveable")
		add_to_group("laid_mines")
		if layer == null:
			layer = Game.active_player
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
	if owner_side != "":
		# Gelegde mijn: alleen vijanden van de legger.
		var hostile: bool = false
		if owner_side == DamageCalc.PLAYER_SIDE:
			hostile = body.is_in_group("enemies") and not body.is_in_group("player_allies") and not bool(body.get("_charmed"))
		else:
			hostile = body == Game.active_player or (body.is_in_group("enemies") and str(body.get("faction")) != owner_side)
		if not hostile:
			return
		_armed_left = own_arm
		Sfx.play("mine_beep", global_position)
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
	if kind == "homing" and _armed_left < 0.0 and not _done:
		var player: Node2D = Game.active_player
		if is_instance_valid(player):
			var to: Vector2 = player.global_position - global_position
			if to.length() < super_setting("homing_reach"):
				global_position += to.normalized() * super_setting("homing_speed") * delta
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
	if owner_side == "":
		RunState.mark_dead(ring, room, str(name))
	Sfx.play("mine_explode" if kind == "normal" else "mine_" + kind, global_position)
	var radius: float = maxf(10.0, Ssot.get_number(ROW, "base_explosion_radius", 140.0))
	var damage: float = maxf(0.0, Ssot.get_number(ROW, "base_explosion_damage", 45.0))
	var damage_type: String = Ssot.get_text(ROW, "base_damage_type", "physical")
	if owner_side != "":
		radius = own_radius
		damage = own_damage
		damage_type = own_type
	var center: Vector2 = global_position
	match kind:
		"strong":
			damage *= super_setting("strong_damage")
			radius *= super_setting("strong_radius")
		"push":
			damage *= 0.3
			_push_all(center, radius * 1.8)
		"flash":
			damage = 0.0
			_blind_all(center, radius * 2.5)
		"emp":
			damage = 0.0
			_emp_all(center, radius * 2.5)
		"black_hole":
			damage *= 0.5
			_leave_hole(center)
	var flash_script: Script = load("res://Entities/Effects/explosion_flash.gd")
	var scene: Node = get_tree().current_scene
	if flash_script != null and scene != null:
		var flash := Node2D.new()
		flash.set_script(flash_script)
		flash.set("radius", radius)
		scene.add_child(flash)
		flash.global_position = center
	var player: Node2D = Game.active_player
	if damage > 0.0 and owner_side != DamageCalc.PLAYER_SIDE and is_instance_valid(player) \
			and player.global_position.distance_to(center) <= radius:
		DeathCause.note(player, tr("een mijn") if kind == "normal" else tr("een supermijn (%s)") % kind)
		if not AegisOrbs.absorbs(player, global_position):  # Aegis-schildje vangt de ontploffing op (ronde 31)
			player.take_damage(DamageCalc.scaled(damage, damage_type, player))
	var hit: Dictionary = {}
	for node in SpatialGrid.near_groups(get_tree(), ["targets", "enemies", "neutrals"], center, radius):  # ronde 45
		if node == self or hit.has(node) or not node is Node2D or not node.has_method("take_damage"):
			continue
		if node.global_position.distance_to(center) > radius:
			continue
		hit[node] = true
		if owner_side == DamageCalc.PLAYER_SIDE and node.is_in_group("player_allies"):
			continue
		if owner_side != "" and owner_side != DamageCalc.PLAYER_SIDE and str(node.get("faction")) == owner_side:
			continue
		var dir: Vector2 = (node.global_position - center).normalized()
		if node is SpaceMine:
			node.take_damage()
		else:
			if damage > 0.0:
				node.take_damage(DamageCalc.scaled(damage, damage_type, node), true, dir)
	queue_free()


## Duwmijn: alles in de buurt wordt weggeslingerd (speler, units, neutrals).
func _push_all(center: Vector2, reach: float) -> void:
	var force: float = super_setting("push_force")
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.global_position.distance_to(center) <= reach and "velocity" in player:
		player.velocity += (player.global_position - center).normalized() * force
	for node in SpatialGrid.near_groups(get_tree(), ["enemies", "neutrals"], center, reach):  # ronde 45
		if not node is Node2D or node == self or (node as Node2D).global_position.distance_to(center) > reach:
			continue
		var dir: Vector2 = ((node as Node2D).global_position - center).normalized()
		if node.has_method("push_without_trigger"):
			node.push_without_trigger(dir * force * 0.5)
		elif node.has_method("external_push"):
			node.external_push(dir * force)
		elif "velocity" in node:
			node.velocity += dir * force


func _blind_all(center: Vector2, reach: float) -> void:
	for node in SpatialGrid.near_groups(get_tree(), ["enemies"], center, reach):  # ronde 45
		if node is Node2D and node.has_method("blind") and (node as Node2D).global_position.distance_to(center) <= reach:
			node.blind(super_setting("flash_seconds"))


func _emp_all(center: Vector2, reach: float) -> void:
	var seconds: float = super_setting("emp_seconds")
	for node in SpatialGrid.near_groups(get_tree(), ["enemies"], center, reach):  # ronde 45
		if node is Node2D and node.has_method("emp") and (node as Node2D).global_position.distance_to(center) <= reach:
			node.emp(seconds)
	var player: Node2D = Game.active_player
	if owner_side != DamageCalc.PLAYER_SIDE and is_instance_valid(player) and player.has_method("emp") \
			and player.global_position.distance_to(center) <= reach:
		player.emp(seconds)


func _leave_hole(center: Vector2) -> void:
	var packed: PackedScene = load(NeutralPopulator.HOLE_SCENE) as PackedScene
	var scene: Node = get_tree().current_scene
	if packed == null or scene == null:
		return
	var hole := packed.instantiate() as BlackHole
	if hole == null:
		return
	hole.setup(super_setting("hole_size"), false, 1.0)
	hole.lifetime = super_setting("hole_seconds")
	hole.position = center
	scene.call_deferred("add_child", hole)


func _draw() -> void:
	var blink: bool = _armed_left >= 0.0 and fmod(_time * 12.0, 1.0) < 0.5
	var tint: Color = KIND_COLORS.get(kind, Color.WHITE)
	var grow: float = float(KIND_SIZES.get(kind, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	if _texture != null:
		var side: float = maxf(1.0, maxf(_texture.get_width(), _texture.get_height()))
		var k: float = DRAW_RADIUS * 2.0 / side
		draw_set_transform(Vector2.ZERO, _time * 0.3, Vector2(k, k) * grow)
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5, Color(2.0, 0.6, 0.6) if blink else tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	else:
		draw_circle(Vector2.ZERO, DRAW_RADIUS, Color(0.3, 0.32, 0.35) * tint)
		for i in 6:
			var d: Vector2 = Vector2.from_angle(TAU * i / 6.0 + _time * 0.3)
			draw_line(d * DRAW_RADIUS, d * (DRAW_RADIUS + 5.0), Color(0.5, 0.52, 0.55), 3.0)
	# Lampje: rustig knipperend, snel en fel rood als hij afgaat.
	var lamp: float = 0.5 + 0.5 * sin(_time * 2.0)
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.15, 0.1, 1.0 if blink else 0.3 + 0.4 * lamp))


# --- Kamer onthouden (alleen spelermijnen; veldmijnen komen uit de seed + mark_dead) ---
func get_run_id() -> String:
	return str(name)


func get_run_state() -> Dictionary:
	if owner_side != DamageCalc.PLAYER_SIDE or _done:
		return {}
	return {"x": global_position.x, "y": global_position.y, "side": owner_side, "kind": kind,
		"damage": own_damage, "radius": own_radius, "arm": own_arm, "type": own_type, "keep_name": true}


## Vóór _ready: alles wat _ready nodig heeft (de kant bepaalt of hij als spelermijn telt).
func prepare_from_run_state(data: Dictionary) -> void:
	owner_side = DamageCalc.PLAYER_SIDE if str(data.get("side", "")) == DamageCalc.PLAYER_SIDE else ""
	kind = str(data.get("kind", "normal"))
	own_damage = clampf(SaveSystem._safe_float(data.get("damage", 0.0)), 0.0, 100000.0)
	own_radius = clampf(SaveSystem._safe_float(data.get("radius", 120.0)), 10.0, 5000.0)
	own_arm = clampf(SaveSystem._safe_float(data.get("arm", 0.8)), 0.0, 60.0)
	own_type = str(data.get("type", "physical"))
	position = Vector2(SaveSystem._safe_float(data.get("x", 0.0)), SaveSystem._safe_float(data.get("y", 0.0)))


func apply_run_state(_data: Dictionary) -> void:
	pass  # alles is al gezet in prepare_from_run_state
