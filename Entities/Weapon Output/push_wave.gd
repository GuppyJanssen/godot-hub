extends Node2D
class_name PushWave
## PushWave – de golf van de golfkanon: één waaier van duwkracht, zoals een Jedi force push.
##
## Geen kogels: een taartpunt (slice van een cirkel) die vanaf het schip naar voren uitdijt.
## Raakbaar is precies die taartpunt. Alles wat de voorkant van de golf
## raakt (vijanden, gebouwen, asteroïden, de testdummy) krijgt één keer schade en een duw van het
## schip af. De golf gaat door alles heen (hij stopt niet bij het eerste doel).
##
## Alle waarden komen van het wapen (SsotWeapon, met skills en milestones) en worden vóór add_child
## gezet door Player.gd:
##   half_angle  = base_bullet_spread (graden, halve breedte; 30 = een waaier van 60°)
##   push_force  = base_knockback_force
##   max_range   = base_fire_range,  speed = base_bullet_speed
##   damage, damage_type (één element per golf: de scheepsmodules rollen één keer per schot)
## Duw neemt af met de afstand (Daan, 6 dec: van heel dichtbij veel harder, op max bereik nog 10%).
## SSoT, rij van het wapen (weapon_id, standaard weapon_wave_cannon; leeg = standaard):
##   push_near_factor   duw × dit vlak bij het schip (2,5)
##   push_far_factor    duw × dit op het maximale bereik (0,1)
## Daartussen gelijkmatig. Schade neemt NIET af.
##
## Ontwikkelaarsnotities:
## - Per physics-frame loopt hij de groepen targets/enemies/neutrals langs, alleen zolang de golf
##   bestaat (een halve seconde of zo). Elk doel wordt maar één keer geraakt (_hit_ids).
## - Een doel telt als geraakt zodra de golfrand zijn rand bereikt (body_radius van het doel als het
##   die heeft) en hij binnen de waaier ligt (met een beetje speling voor zijn breedte).
## - Vijanden (commando's met de golfkanon, EnemyGun) gebruiken hem ook: from_enemy = true. Dan raakt
##   hij de speler en units/gebouwen van ANDERE facties (net als vijandkogels), plus neutrals.
## - bullet_push (0..1, milestones van de golfkanon): vijandkogels in de taartpunt worden afgeremd of
##   weggeduwd (zie weapon_output.push_by_wave). Player zet dit alleen als de cooldown voorbij is.
## - Wordt niet bewaard bij pauze/afsluiten: hij leeft te kort. Staat op de lijst als dat toch moet.
## - Uiterlijk (kleur, dikte, vervagen) zijn geen balanswaarden en staan daarom hier.

var damage: float = 0.0
var damage_type: String = "physical"
## Grenzen aan de schade per treffer, na resistenties (Daan, 12 dec: golfkanon 1 tot 5). 0 = geen grens.
## Uit de SSoT-kolommen damage_min / damage_max van het wapen.
var damage_min: float = 0.0
## Wie de golf afvuurde (DeathCause).
var shooter_name: String = ""
var damage_max: float = 0.0
var push_force: float = 0.0
## In radialen (Player rekent de graden om).
var half_angle: float = deg_to_rad(30.0)
var max_range: float = 250.0
var speed: float = 600.0
## base_size van het wapen: hoe dik de golf eruitziet.
var size_scale: float = 1.0
## Golf van een vijand: raakt de speler en andere facties, niet de eigen factie en niet de schutter.
var from_enemy: bool = false
var shooter_faction: String = ""
var shooter: Node = null
## 0 = kogels niets, 1 = kogels helemaal weggeduwd. Alleen spelergolven (Player zet het).
var bullet_push: float = 0.0
## Wapenrij voor push_near_factor / push_far_factor.
var weapon_id: String = "weapon_wave_cannon"
const DEFAULT_NEAR_FACTOR := 2.5
const DEFAULT_FAR_FACTOR := 0.1
var _near_factor: float = DEFAULT_NEAR_FACTOR
var _far_factor: float = DEFAULT_FAR_FACTOR
## Kogels zijn klein: zo breed rekenen.
const BULLET_RADIUS := 8.0

## Doelen zonder body_radius: zo breed rekenen.
const DEFAULT_TARGET_RADIUS := 24.0
## Dikte van de getekende rand voorop bij base_size 1.
const EDGE_WIDTH := 10.0
## Na het maximale bereik nog even vervagen.
const FADE_TIME := 0.15
const ARC_POINTS := 24
## Kleur per element (alleen uiterlijk). Onbekend = wit.
const ELEMENT_COLORS := {
	"physical": Color(0.85, 0.9, 1.0),
	"acid": Color(0.4, 1.0, 0.3),
	"heat": Color(1.0, 0.4, 0.2),
	"cold": Color(0.4, 0.7, 1.0),
	"electric": Color(1.0, 0.95, 0.3),
	"magnetic": Color(0.7, 0.4, 1.0),
	"radiation": Color(0.75, 1.0, 0.2),
	"laser": Color(0.3, 1.0, 1.0),
	"gravity": Color(1.0, 0.3, 0.9),
	"phasing": Color(0.9, 0.9, 0.9),
	"light": Color(1.0, 1.0, 0.85),
}

var _radius: float = 0.0
var _fade: float = 0.0
var _hit_ids: Dictionary = {}
var _color: Color = Color.WHITE


func _ready() -> void:
	z_index = 40
	max_range = maxf(1.0, max_range)
	speed = maxf(1.0, speed)
	# Net geen hele cirkel: dan zou de getekende band zichzelf overlappen.
	half_angle = clampf(half_angle, 0.01, PI * 0.95)
	_color = ELEMENT_COLORS.get(DamageCalc.types_of(damage_type)[0], Color.WHITE)
	var row: String = weapon_id if Ssot.has_row(weapon_id) else "weapon_wave_cannon"
	_near_factor = clampf(Ssot.get_number(row, "push_near_factor", DEFAULT_NEAR_FACTOR), 0.0, 20.0)
	_far_factor = clampf(Ssot.get_number(row, "push_far_factor", DEFAULT_FAR_FACTOR), 0.0, 20.0)


func _physics_process(delta: float) -> void:
	if get_tree() == null or get_tree().paused:
		return
	if _radius >= max_range:
		_fade += delta
		if _fade >= FADE_TIME:
			queue_free()
		queue_redraw()
		return
	_radius = minf(max_range, _radius + speed * delta)
	_hit_everything_in_reach()
	queue_redraw()


func _hit_everything_in_reach() -> void:
	var tree: SceneTree = get_tree()
	if from_enemy and shooter_faction != Decoy.ALLY_SIDE:  # golf van een lokdoel raakt de speler niet
		var player: Node = Game.active_player
		if player is Node2D and is_instance_valid(player):
			_try_hit(player)
	if bullet_push > 0.0 and not from_enemy:
		for bullet in tree.get_nodes_in_group("projectiles"):
			if bullet is Node2D and is_instance_valid(bullet) and bool(bullet.get("from_enemy")) \
					and bullet.has_method("push_by_wave"):
				_try_push_bullet(bullet)
	for group in ["targets", "enemies", "neutrals"]:
		for node in tree.get_nodes_in_group(group):
			if not node is Node2D or not is_instance_valid(node) or node.is_queued_for_deletion():
				continue
			if node == shooter:
				continue
			# Vijandgolf: neutrals altijd, verder alleen andere facties (zoals vijandkogels).
			if from_enemy and group != "neutrals" and not TargetPicker.is_hostile_to(shooter_faction, node):
				continue
			_try_hit(node)


# Raakt 'node' als de golfrand hem bereikt heeft en hij binnen de waaier ligt (één keer).
func _try_hit(node: Node2D) -> void:
	var id: int = node.get_instance_id()
	if _hit_ids.has(id) or not node.has_method("take_damage"):
		return
	var forward: float = global_rotation
	var offset: Vector2 = node.global_position - global_position
	var dist: float = offset.length()
	var reach: float = DEFAULT_TARGET_RADIUS
	if "body_radius" in node:
		reach = maxf(1.0, float(node.body_radius))
	if dist - reach > _radius:
		return  # de golf is er nog niet
	# Binnen de waaier? Een breed doel mag er met zijn rand in vallen.
	var margin: float = atan2(reach, maxf(dist, 1.0))
	if dist > reach and absf(angle_difference(forward, offset.angle())) > half_angle + margin:
		return
	_hit_ids[id] = true
	_hit(node, offset.normalized() if dist > 0.001 else Vector2.from_angle(forward), maxf(0.0, dist - reach))


# Een vijandkogel binnen de taartpunt: één keer afremmen/wegduwen.
func _try_push_bullet(bullet: Node2D) -> void:
	var id: int = bullet.get_instance_id()
	if _hit_ids.has(id):
		return
	var offset: Vector2 = bullet.global_position - global_position
	var dist: float = offset.length()
	if dist - BULLET_RADIUS > _radius:
		return
	if dist > BULLET_RADIUS and absf(angle_difference(global_rotation, offset.angle())) > half_angle:
		return
	_hit_ids[id] = true
	bullet.push_by_wave(offset.normalized() if dist > 0.001 else Vector2.from_angle(global_rotation), bullet_push)


## Duw-factor op deze afstand (rand van het doel tot het schip).
func _push_factor(edge_distance: float) -> float:
	var t: float = clampf(edge_distance / max_range, 0.0, 1.0)
	return lerpf(_near_factor, _far_factor, t)


func _hit(target: Node2D, direction: Vector2, edge_distance: float = 0.0) -> void:
	# Mijnen (Daan, 7 dec): de golf duwt ze weg zonder dat ze afgaan.
	if target.has_method("push_without_trigger"):
		target.push_without_trigger(direction * push_force * _push_factor(edge_distance))
		return
	if damage > 0.0:
		if target.has_method("on_hit_info"):
			target.on_hit_info(damage, damage_type)
		DamageCalc.mark_attacker(target, shooter_faction if from_enemy and shooter_faction != "" else DamageCalc.PLAYER_SIDE,
				PlayLog.key_of(shooter))  # speellog: wie raakte
		var dealt: float = DamageCalc.scaled(damage, damage_type, target)
		if damage_max > 0.0:
			dealt = minf(dealt, damage_max)
		if damage_min > 0.0:
			dealt = maxf(dealt, damage_min)
		DeathCause.note(target, shooter_name)
		target.take_damage(dealt, true, direction)
	Sfx.play("push_hit", target.global_position)
	var force: float = push_force * _push_factor(edge_distance)
	if force > 0.0 and is_instance_valid(target):
		if target.has_method("external_push"):
			target.external_push(direction * force)  # de speler: duw die langzaam uitdooft
		elif target.has_method("apply_knockback"):
			target.apply_knockback(direction * force)
		elif "velocity" in target:
			target.velocity += direction * force


func _draw() -> void:
	if _radius <= 1.0:
		return
	var alpha: float = 1.0 - clampf(_fade / FADE_TIME, 0.0, 1.0)
	# Taartpunt (slice van een cirkel) in lokale ruimte: vooruit = +x. Licht gevuld, met een
	# stevigere rand voorop. Een golf die ook kogels wegduwt heeft een extra witte rand.
	var points: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
	for i in ARC_POINTS + 1:
		var a: float = lerpf(-half_angle, half_angle, float(i) / ARC_POINTS)
		points.append(Vector2.from_angle(a) * _radius)
	var fill: Color = _color
	fill.a = 0.18 * alpha
	draw_colored_polygon(points, fill)
	var edge: Color = _color
	edge.a = 0.9 * alpha
	var width: float = clampf(EDGE_WIDTH * size_scale, 2.0, 24.0)
	draw_arc(Vector2.ZERO, _radius - width * 0.5, -half_angle, half_angle, ARC_POINTS, edge, width)
	if bullet_push > 0.0:
		draw_arc(Vector2.ZERO, _radius, -half_angle, half_angle, ARC_POINTS, Color(1, 1, 1, alpha), 2.0)
