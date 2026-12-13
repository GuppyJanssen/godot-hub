class_name Synergies
## Synergies – synergie-mijlpalen van wapen-skills (archief: Doorboorders 125 fragmentatie, Ricochet 125
## hoekschot, Burst 125 resonantie, Heavy Rounds 100 singulariteitskogel, Needle Storm 100 zwerm).
## Ronde 34, voorstel Claude, nog bekijken.
##
## Waarden komen uit skill_milestones van de skills (zoals Aegis), als stats in Mods:
##   skill_pierce     pierce_fragments:125=2        doorboort een kogel, dan 2 splinters schuin opzij
##   skill_bounce     bounce_seek:125=1             na een stuit vliegt de kogel naar de dichtstbijzijnde vijand
##   skill_burst      burst_resonance:125=0.15      elke treffer kort na een vorige op hetzelfde doel +15% (max ×2)
##   skill_heavy_shot singularity_every:100=6;singularity_radius:100=220
##                                                  elke 6e kogel trekt vijanden binnen 220 px naar de treffer
##   skill_rapid_tiny needle_swarm:100=2.5          kleine kogels sturen een beetje bij (radialen/s)
##
## Ontwikkelaarsnotities:
## - Alleen kogels van de speler. Splinters krijgen zelf geen synergieën (geen kettingreactie).
## - Zoekwerk via SpatialGrid (prestaties), alleen op het moment van een treffer of stuit.

const FRAGMENT_DAMAGE := 0.4
const FRAGMENT_SPREAD := 0.6
const FRAGMENT_RANGE := 260.0
const SEEK_RADIUS := 700.0
const RESONANCE_WINDOW_MS := 600
const RESONANCE_MAX := 2.0
const PULL_FORCE := 420.0

static var _shot_counter: int = 0


static func apply_to_bullet(bullet: Node, _player: Node) -> void:
	if bullet == null:
		return
	bullet.set("fragments", clampi(roundi(Mods.flat_total("pierce_fragments")), 0, 6))
	bullet.set("seek_bounce", Mods.flat_total("bounce_seek") >= 1.0)
	bullet.set("resonance", clampf(Mods.flat_total("burst_resonance"), 0.0, 1.0))
	var swarm: float = clampf(Mods.flat_total("needle_swarm"), 0.0, 10.0)
	if swarm > float(bullet.get("homing_turn")):
		bullet.set("homing_turn", swarm)
	var every: int = clampi(roundi(Mods.flat_total("singularity_every")), 0, 100)
	if every > 0:
		_shot_counter += 1
		if _shot_counter >= every:
			_shot_counter = 0
			bullet.set("singularity", clampf(Mods.flat_total("singularity_radius"), 0.0, 800.0))
			bullet.set("modulate", Color(0.75, 0.5, 1.2))


## Resonantie: hoeveel keer zo hard (1 = gewoon). Telt treffers kort na elkaar op hetzelfde doel.
static func resonance_factor(body: Node, per_hit: float) -> float:
	if body == null:
		return 1.0
	var now: int = Time.get_ticks_msec()
	var last: int = int(body.get_meta("res_t", -100000))
	var count: int = int(body.get_meta("res_n", 0)) + 1 if now - last <= RESONANCE_WINDOW_MS else 0
	body.set_meta("res_t", now)
	body.set_meta("res_n", mini(count, 20))
	return minf(RESONANCE_MAX, 1.0 + per_hit * count)


## Splinters na doorboren.
static func fragments(bullet: Node2D, count: int) -> void:
	if bullet == null or bullet.scene_file_path == "" or not bullet.is_inside_tree():
		return
	var packed: PackedScene = load(bullet.scene_file_path) as PackedScene
	var parent: Node = bullet.get_tree().current_scene
	if packed == null or parent == null:
		return
	for i in count:
		var bit = packed.instantiate()
		bit.damage = float(bullet.get("damage")) * FRAGMENT_DAMAGE
		bit.damage_type = str(bullet.get("damage_type"))
		bit.size_scale = 0.4
		bit.speed = float(bullet.get("speed"))
		bit.range_override = FRAGMENT_RANGE
		var side: float = (float(i) / maxf(1.0, float(count - 1)) - 0.5) * 2.0 if count > 1 else 1.0
		bit.global_rotation = bullet.global_rotation + side * FRAGMENT_SPREAD
		bit.global_position = bullet.global_position
		parent.call_deferred("add_child", bit)


## Hoekschot: draai de kogel naar de dichtstbijzijnde vijand (niet 'exclude').
static func aim_at_nearest(bullet: Node2D, exclude: Node) -> void:
	if bullet == null or not bullet.is_inside_tree():
		return
	var best: Node2D = null
	var best_d: float = SEEK_RADIUS
	for node in SpatialGrid.near(bullet.get_tree(), &"enemies", bullet.global_position, SEEK_RADIUS):
		if not is_instance_valid(node) or node == exclude or not node is Node2D:
			continue
		var d: float = (node as Node2D).global_position.distance_to(bullet.global_position)
		if d < best_d and d > 1.0:
			best = node
			best_d = d
	if best != null:
		bullet.global_rotation = (best.global_position - bullet.global_position).angle()


## Singulariteit: vijanden in de straal naar het punt toe trekken.
static func pull(bullet: Node2D, center: Vector2, radius: float) -> void:
	if bullet == null or not bullet.is_inside_tree() or radius <= 0.0:
		return
	Sfx.play("singularity", center)
	for node in SpatialGrid.near(bullet.get_tree(), &"enemies", center, radius):
		if not is_instance_valid(node) or not node is Node2D or not node.has_method("apply_knockback"):
			continue
		var offset: Vector2 = center - (node as Node2D).global_position
		if offset.length() <= radius and offset.length() > 1.0:
			node.apply_knockback(offset.normalized() * PULL_FORCE)
