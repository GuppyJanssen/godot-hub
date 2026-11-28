class_name BlackHole
extends Node2D
## BlackHole – staat stil en trekt alles naar zich toe: speler, vijanden, asteroïden, kogels en loot.
## Ligt op de achtergrond (getekend achter alles, met subtiele cirkels die naar binnen lopen), maar
## werkt op alles op de voorgrond: het voelt alsof je "naar achteren / naar beneden" wordt getrokken.
##
## SSOT-rij neutral_black_hole (formaat 'size' tussen neutral_size_min en neutral_size_max):
##   neutral_pull_radius    tot hoe ver hij trekt (pixels, bij formaat 1)
##   neutral_pull_strength  trekkracht vlak bij het midden (pixels/s², bij formaat 1); naar de rand
##                          toe neemt hij af tot 0
##   neutral_neighbor_pull  deel van de trekkracht dat al in de kamers ernaast te voelen is (0 = niet)
##   neutral_core_radius    het dodelijke midden (pixels, bij formaat 1)
##   base_damage            schade per seconde in het midden (bij formaat 1)
##
## Ontwikkelaarsnotities:
## - Niet in "saveable": een zwart gat komt elke keer uit de seed van de kamer (NeutralPopulator).
## - 'ghost' = het zwarte gat van een kamer ernaast: geen beeld en geen schade, alleen een zwakke trek.
## - Loot die in het midden komt, is weg. Kogels buigen af (ze draaien naar het gat toe).
## - Prestaties: één lus per frame over de groepen; geen eigen physics-objecten.

const ROW := "neutral_black_hole"
const SWIRL_RINGS := 6
const SWIRL_SPEED := 0.07   # hoe snel de cirkels naar binnen lopen (deel van de straal per seconde)

var size: float = 1.0
var ghost: bool = false
var strength_factor: float = 1.0

var _pull_radius: float = 900.0
var _strength: float = 220.0
var _core: float = 60.0
var _core_dps: float = 40.0
var _phase: float = 0.0
var _damage_left: Dictionary = {}


func setup(new_size: float, is_ghost: bool, factor: float) -> void:
	size = clampf(new_size, 0.1, 10.0)
	ghost = is_ghost
	strength_factor = clampf(factor, 0.0, 1.0)


func _ready() -> void:
	z_index = -90  # boven de achtergrond (-100), onder al het andere
	_pull_radius = maxf(1.0, Ssot.get_number(ROW, "neutral_pull_radius", 900.0) * size)
	_strength = maxf(0.0, Ssot.get_number(ROW, "neutral_pull_strength", 220.0) * size * strength_factor)
	_core = maxf(1.0, Ssot.get_number(ROW, "neutral_core_radius", 60.0) * size)
	_core_dps = 0.0 if ghost else maxf(0.0, Ssot.get_number(ROW, "base_damage", 40.0) * size)
	visible = not ghost


func _physics_process(delta: float) -> void:
	if not is_inside_tree() or get_tree().paused or _strength <= 0.0:
		return
	var player: Node2D = Game.active_player
	if is_instance_valid(player):
		_pull(player, delta)
	for group in ["enemies", "targets", "neutrals", "loot", "projectiles"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is Node2D and node != player:
				_pull(node, delta)
	if not ghost:
		_phase = fposmod(_phase + SWIRL_SPEED * delta, 1.0)
		queue_redraw()


func _pull(node: Node2D, delta: float) -> void:
	var to_hole: Vector2 = global_position - node.global_position
	var dist: float = to_hole.length()
	if dist > _pull_radius or dist < 0.001:
		return
	var closeness: float = 1.0 - dist / _pull_radius
	var accel: float = _strength * closeness * closeness
	var dir: Vector2 = to_hole / dist
	if node.is_in_group("projectiles"):
		# Kogels buigen af: draaien naar het gat, sterker als ze dichterbij en trager zijn.
		var speed: float = maxf(50.0, float(node.get("speed")) if "speed" in node else 600.0)
		node.global_rotation = rotate_toward(node.global_rotation, dir.angle(), accel / speed * delta)
		return
	if node.is_in_group("loot"):
		if dist < _core and not ghost:
			node.queue_free()  # in het gat gevallen: weg
		elif node.has_method("external_push"):
			node.external_push(dir * accel * delta)
		return
	if node is NeutralBody:
		if node.kind != "comet":
			node.velocity += dir * accel * delta
	elif "velocity" in node:
		node.velocity += dir * accel * delta
	if dist < _core and _core_dps > 0.0 and node.has_method("take_damage"):
		_hurt(node, delta)


## Schade in het midden: per seconde, opgespaard tot hele punten (take_damage werkt met hele getallen).
func _hurt(node: Node, delta: float) -> void:
	var id: int = node.get_instance_id()
	var stored: float = float(_damage_left.get(id, 0.0)) + _core_dps * delta
	if stored >= 1.0:
		var whole: int = floori(stored)
		stored -= whole
		var type: String = SsotWeapon.normalize_damage_type(Ssot.get_text(ROW, "base_damage_type", "physical"))
		node.take_damage(DamageCalc.scaled(float(whole), type, node), false, Vector2.ZERO)
	_damage_left[id] = stored
	if _damage_left.size() > 64:
		_damage_left.clear()


func _draw() -> void:
	if ghost:
		return
	# Subtiele cirkels die langzaam naar binnen lopen, in stukjes zodat het op een spiraal lijkt.
	var outer: float = _pull_radius * 0.55
	for i in SWIRL_RINGS:
		var f: float = fposmod(float(i) / SWIRL_RINGS - _phase, 1.0)  # 1 = buiten, 0 = bij de kern
		var r: float = lerpf(_core * 1.2, outer, f)
		var alpha: float = 0.09 * sin(f * PI)
		var turn: float = (1.0 - f) * 2.5 + float(i)
		for k in 3:
			var start: float = turn + TAU * k / 3.0
			draw_arc(Vector2.ZERO, r, start, start + TAU / 4.5, 24, Color(0.7, 0.6, 1.0, alpha), 2.0)
	# Gloed rond de rand en de donkere kern.
	draw_circle(Vector2.ZERO, _core * 1.6, Color(0.35, 0.2, 0.55, 0.12))
	draw_arc(Vector2.ZERO, _core * 1.25, 0.0, TAU, 48, Color(0.8, 0.65, 1.0, 0.25), 2.0)
	draw_circle(Vector2.ZERO, _core * 1.1, Color(0.0, 0.0, 0.0, 0.95))
