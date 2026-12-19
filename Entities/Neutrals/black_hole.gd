class_name BlackHole
extends Node2D
## BlackHole – staat stil en werkt als een langzame draaikolk: alles wordt rondgedraaid en naar binnen
## getrokken (speler, vijanden, asteroïden, kogels en loot) en gaat in het midden kapot en verdwijnt.
## Pak de loot dus vóór hij in het putje verdwijnt.
## Ligt op de achtergrond (getekend achter alles, zoals Gargantua in Interstellar: schaduw, dunne
## accretieschijf voor de schaduw langs, omgebogen gloed erboven en eronder, fotonring en subtiele
## kolk-slierten; zie black_hole.gdshader), maar werkt op alles op de voorgrond.
##
## SSOT-rij neutral_black_hole (formaat 'size' tussen neutral_size_min en neutral_size_max):
##   neutral_pull_radius    tot hoe ver hij trekt (pixels, bij formaat 1)
##   neutral_pull_strength  trekkracht vlak bij het midden (pixels/s², bij formaat 1); naar de rand
##                          toe neemt hij gelijkmatig af tot 0 (dus ook van ver al merkbaar)
##   neutral_swirl          draaikolk: zijwaartse kracht als deel van de trekkracht (0 = recht naar
##                          binnen, 1 = even sterk rond als naar binnen)
##   neutral_neighbor_pull  deel van de trekkracht dat al in de kamers ernaast te voelen is (0 = niet)
##   neutral_core_radius    het dodelijke midden (pixels, bij formaat 1)
##   neutral_core_boost     hoeveel sterker dicht bij het midden (7 dec; 12)
##   neutral_capture        hoe hard snelheid die niet naar binnen wijst wordt afgeremd dicht bij het midden (4)
##   base_damage            schade per seconde in het midden (bij formaat 1). Loot, kogels en
##                          asteroïden verdwijnen in het midden meteen.
##
## Ontwikkelaarsnotities:
## - Niet in "saveable": een zwart gat komt elke keer uit de seed van de kamer (NeutralPopulator).
## - 'ghost' = het zwarte gat van een kamer ernaast: geen beeld en geen schade, alleen een zwakke trek.
## - Loot, kogels en asteroïden in het midden zijn meteen weg (zonder loot). Kogels buigen af.
## - Prestaties: één lus per frame over de groepen; geen eigen physics-objecten.
## - Ronde 37 (freeze Maik, ring 3): de groepen komen uit SpatialGrid (gedeeld rooster, niet elk frame
##   vijf keer get_nodes_in_group). Rond het midden ligt een HORIZON (horizon × kernstraal): alles behalve
##   de speler en bazen verdwijnt daar meteen (loot, wapen-pickups, kogels, rotsen, vijanden zonder loot).
##   Loot die gevangen is (vanaf capture_start) botst en smelt niet meer (LootDrop.black_hole_capture):
##   anders duwen honderd stukjes elkaar weg van het midden en rekent elk stukje tegen alle andere.
##   Dichter bij het midden trekt hij steeds rechter naar binnen (draaikolk 0 vanaf capture_start) en
##   remt zijwaartse vaart af (tangent_damp), zodat er bijna niets meer omheen slingert.
##   Instellingen (special_settings van neutral_black_hole, keuze Claude, nog bekijken):
##   horizon:1.6 / capture_start:0.55 / tangent_damp:3

const ROW := "neutral_black_hole"
const SHADER_PATH := "res://Entities/Neutrals/black_hole.gdshader"
## Hoe groot het beeld is, in keer de straal van het midden (schijf + kolk-slierten).
const VISUAL_REACH := 9.0
## Kolk-slierten tot dit deel van de trekafstand zichtbaar (Daan, 7 dec: het gat is sterker, dus de
## krachtlijnen moeten al van verder weg te zien zijn). Alleen uiterlijk.
## Ronde 38 (Maik): de slierten lopen nu tot de rand van de trekafstand, zodat je het gat eerder ziet.
const VISUAL_PULL_SHARE := 1.0
## Snelheid van de schijf en de kolk-slierten in beeld (alleen uiterlijk).
const SPIN_SPEED := 1.2
## Ronde 43 (Daan 19 dec): de slierten draaien mee en schuiven naar binnen, als een afvoerputje (de richting
## zit nu in de shader; hier alleen hoe snel). Alleen uiterlijk.
const SWIRL_SPEED := 4.5

var size: float = 1.0
var ghost: bool = false
## Hoeveel sterker de trek vlak bij het midden is (bovenop de gewone trek; alleen het verloop).
const INNER_BOOST := 4.0
## Zwart gat (7 dec): verloop van de extra kracht bij het midden (macht) en waar het vangen begint
## (deel van de weg naar binnen). Sterkte van beide: kolommen neutral_core_boost en neutral_capture.
const CORE_POWER := 6.0
const CAPTURE_START := 0.7
## Schade loopt af tot zoveel keer de kernstraal.
const DAMAGE_EDGE := 1.6
const DEFAULT_CORE_BOOST := 12.0
const DEFAULT_CAPTURE := 4.0
var _core_boost: float = DEFAULT_CORE_BOOST
var _capture: float = DEFAULT_CAPTURE
var strength_factor: float = 1.0
## Tijdelijk gat (zwartgat-mijn, Daan 12 dec): verdwijnt na zoveel seconden. -1 = blijft.
var lifetime: float = -1.0

var _pull_radius: float = 900.0
var _strength: float = 220.0
var _core: float = 60.0
var _core_dps: float = 40.0
var _swirl: float = 0.8
var _damage_left: Dictionary = {}
var _horizon: float = 96.0
var _capture_start: float = CAPTURE_START
var _tangent_damp: float = 3.0
const PULL_GROUPS: Array[StringName] = [&"enemies", &"targets", &"neutrals", &"loot", &"projectiles", &"weapon_pickups"]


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
	_swirl = clampf(Ssot.get_number(ROW, "neutral_swirl", 0.8), 0.0, 3.0)
	_core_boost = clampf(Ssot.get_number(ROW, "neutral_core_boost", DEFAULT_CORE_BOOST), 0.0, 100.0)
	_capture = clampf(Ssot.get_number(ROW, "neutral_capture", DEFAULT_CAPTURE), 0.0, 50.0)
	_horizon = _core * RowSettings.number(ROW, "horizon", 1.6, 1.0, 10.0)
	_capture_start = RowSettings.number(ROW, "capture_start", CAPTURE_START, 0.05, 0.95)
	_tangent_damp = RowSettings.number(ROW, "tangent_damp", 3.0, 0.0, 50.0)
	DropShadow.add_dark_zone(self, _core * VISUAL_REACH * 0.5)  # geen schaduwen boven het gat
	visible = not ghost
	if not ghost:
		Sfx.attach_loop("black_hole_loop", self)  # brom; stopt vanzelf met het gat
	if not ghost:
		_build_visual()


func _build_visual() -> void:
	var shader: Shader = load(SHADER_PATH) as Shader
	if shader == null:
		push_warning("BlackHole: shader niet gevonden; geen beeld.")
		return
	var reach: float = _visual_reach()
	var side: float = _core * reach * 2.0
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(side, side)
	rect.position = -rect.size * 0.5
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("rect_size", rect.size)
	mat.set_shader_parameter("core_px", _core / 1.1)  # de schaduw iets kleiner dan het dodelijke midden
	mat.set_shader_parameter("pixel_size", clampf(Ssot.get_number("world", "background_pixel_size", 8.0) * 0.5, 1.0, 32.0))
	mat.set_shader_parameter("tilt", fposmod(global_position.x * 0.013 + global_position.y * 0.007, 0.7) - 0.35)
	mat.set_shader_parameter("swirl_reach", reach)
	# Snellere schijf en kolk: het gat zuigt hard (Daan, 6 dec). Alleen uiterlijk.
	mat.set_shader_parameter("spin_speed", SPIN_SPEED)
	mat.set_shader_parameter("swirl_speed", SWIRL_SPEED)
	rect.material = mat
	add_child(rect)
	_mat = mat


## Ronde 43 (Daan 19 dec): de klok van de shader loopt via _process, dus staat stil op pauze.
var _mat: ShaderMaterial = null
var _shader_time: float = 0.0


func _process(delta: float) -> void:
	if _mat == null:
		return
	_shader_time += delta
	_mat.set_shader_parameter("time", _shader_time)


## Hoe ver (in kernstralen) het beeld loopt: minstens VISUAL_REACH, en tot ~85% van de trekafstand.
func _visual_reach() -> float:
	return clampf(maxf(VISUAL_REACH, _pull_radius / maxf(1.0, _core) * VISUAL_PULL_SHARE), VISUAL_REACH, 80.0)


func _physics_process(delta: float) -> void:
	if lifetime > 0.0:
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return
	if not is_inside_tree() or get_tree().paused or _strength <= 0.0:
		return
	var player: Node2D = Game.active_player
	if is_instance_valid(player):
		_pull(player, delta)
		_outer_pull(player, delta)
	var seen: Dictionary = {}
	for group in PULL_GROUPS:
		for node in SpatialGrid.near(get_tree(), group, global_position, _pull_radius):
			if not is_instance_valid(node) or node.is_queued_for_deletion() or not node is Node2D or node == player:
				continue
			var id: int = node.get_instance_id()
			if seen.has(id):
				continue  # zit in twee groepen (enemies + targets): één keer trekken
			seen[id] = true
			_pull(node, delta)


func _pull(node: Node2D, delta: float) -> void:
	var to_hole: Vector2 = global_position - node.global_position
	var dist: float = to_hole.length()
	if dist > _pull_radius or dist < 0.001:
		return
	var closeness: float = 1.0 - dist / _pull_radius
	# Dichtbij het midden VEEL sterker (Daan, 7 dec: "eruit slingeren moet bijna niet kunnen").
	# Aan de rand zacht (lineair); naar binnen toe komt er core_boost × closeness⁶ bij: op 90% van de weg
	# naar binnen ongeveer 7× de gewone kracht, op de helft nauwelijks extra.
	var accel: float = _strength * (closeness + _core_boost * pow(closeness, CORE_POWER))
	var dir: Vector2 = to_hole / dist
	var inside: bool = dist < _core and not ghost
	# Draaikolk: naar binnen plus rond (tegen de klok in, zoals de schijf draait). Dichtbij het midden
	# bijna niet meer rond, alleen naar binnen: zo slinger je er niet meer vanzelf omheen en eruit.
	# Ronde 37: vanaf capture_start helemaal geen draaikolk meer, alleen recht naar binnen.
	var swirl: float = _swirl * pow(clampf(1.0 - closeness / _capture_start, 0.0, 1.0), 2.0)
	var push: Vector2 = (dir + dir.orthogonal() * swirl) * accel * delta
	var captured: bool = closeness > _capture_start and not ghost
	# Horizon (ronde 37, Maik): alles behalve de speler en bazen verdwijnt hier al, niet pas in het midden.
	if not ghost and dist < _horizon and _swallow(node):
		return
	if captured and node.is_in_group("loot") and node.has_method("black_hole_capture"):
		node.black_hole_capture()
	if node.is_in_group("weapon_pickups"):
		_drift(node, push, dir, captured, delta)  # pickups hebben geen eigen beweging
		return
	if node.is_in_group("projectiles"):
		# Kogels buigen af: draaien naar het gat, sterker als ze dichterbij en trager zijn.
		var speed: float = maxf(50.0, float(node.get("speed")) if "speed" in node else 600.0)
		node.global_rotation = rotate_toward(node.global_rotation, dir.angle(), accel / speed * delta)
		return
	if node.is_in_group("loot"):
		if node.has_method("external_push"):
			node.external_push(push)
		if captured and "velocity" in node:
			node.velocity = _damp_sideways(node.velocity, dir, closeness, delta)
		return
	if node is NeutralBody:
		if node.kind == "comet":
			return
		if inside:
			node.swallow()  # asteroïde in het putje: weg, zonder loot
			return
		node.velocity += push
		if captured:
			node.velocity = _damp_sideways(node.velocity, dir, closeness, delta)
	elif node.has_method("external_push"):
		# De speler: een duw die blijft hangen bovenop de besturing. Zwaartekracht-immuniteit (7 dec,
		# CombatSkills.gravity_factor) maakt de duw kleiner, op level 100 helemaal weg.
		var player_side: bool = node == Game.active_player
		var gravity: float = CombatSkills.gravity_factor() if player_side else 1.0
		node.external_push(push * gravity)
		# Vangen (7 dec): dicht bij het midden remt alle snelheid die NIET naar binnen wijst af, zodat je
		# niet door het midden heen schiet en er aan de andere kant weer uit vliegt. Wie zelf vol gas
		# naar buiten vliegt kan op de rand nog ontsnappen; dieper niet meer.
		if closeness > _capture_start and node.has_method("damp_drift"):
			var depth: float = (closeness - _capture_start) / (1.0 - _capture_start)
			node.damp_drift(dir, clampf(_capture * depth * gravity * delta, 0.0, 0.9))
		if player_side and inside and CombatSkills.core_immune():
			return  # mijlpaal 150: de kern doet je niets
	elif "velocity" in node:
		node.velocity += push
		if captured:
			node.velocity = _damp_sideways(node.velocity, dir, closeness, delta)
	# Schade: in het midden de volle base_damage, en tot DAMAGE_EDGE × de kernstraal aflopend (7 dec: het
	# midden deed te weinig).
	if not ghost and _core_dps > 0.0 and dist < _core * DAMAGE_EDGE and node.has_method("take_damage"):
		_hurt(node, delta * (1.0 if inside else clampf((_core * DAMAGE_EDGE - dist) / (_core * (DAMAGE_EDGE - 1.0)), 0.0, 1.0)))


## Schade in het midden: per seconde, opgespaard tot hele punten (take_damage werkt met hele getallen).
func _hurt(node: Node, delta: float) -> void:
	var id: int = node.get_instance_id()
	var stored: float = float(_damage_left.get(id, 0.0)) + _core_dps * delta
	if stored >= 1.0:
		var whole: int = floori(stored)
		stored -= whole
		var type: String = SsotWeapon.normalize_damage_type(Ssot.get_text(ROW, "base_damage_type", "physical"))
		DeathCause.note(node, tr("een zwart gat"))
		node.take_damage(DamageCalc.scaled(float(whole), type, node), false, Vector2.ZERO)
	_damage_left[id] = stored
	if _damage_left.size() > 64:
		_damage_left.clear()


## Ronde 39 (Daan): van verder weg (tot outer_reach × de trekafstand) al een lichte, gelijke trek op de
## speler, zodat je merkt dat er een gat is voordat je het ziet. outer_pull = deel van de trekkracht
## (special_settings, keuze Claude: outer_reach 1.8 / outer_pull 0.06). Alleen de speler (goedkoop).
func _outer_pull(player: Node2D, delta: float) -> void:
	if ghost or not player.has_method("external_push"):
		return
	var to_hole: Vector2 = global_position - player.global_position
	var dist: float = to_hole.length()
	var outer: float = _pull_radius * RowSettings.number(ROW, "outer_reach", 1.8, 1.0, 5.0)
	if dist <= _pull_radius or dist > outer:
		return
	var share: float = RowSettings.number(ROW, "outer_pull", 0.06, 0.0, 1.0)
	var gravity: float = CombatSkills.gravity_factor()
	player.external_push(to_hole / dist * _strength * share * gravity * delta)


## Ronde 37: zijwaartse vaart afremmen (alles behalve de speler; die heeft damp_drift). Hoe dieper, hoe harder.
func _damp_sideways(vel: Vector2, dir: Vector2, closeness: float, delta: float) -> Vector2:
	var depth: float = clampf((closeness - _capture_start) / maxf(0.01, 1.0 - _capture_start), 0.0, 1.0)
	var inward: Vector2 = dir * vel.dot(dir)
	var side: Vector2 = vel - inward
	return inward + side * (1.0 - clampf(_tangent_damp * depth * delta, 0.0, 0.95))


## Ronde 37: wapen- en item-pickups liggen stil; het gat schuift ze zelf naar binnen.
func _drift(node: Node2D, push: Vector2, dir: Vector2, captured: bool, delta: float) -> void:
	var vel: Vector2 = node.get_meta("bh_velocity", Vector2.ZERO) + push
	if captured:
		vel = dir * maxf(0.0, vel.dot(dir))
	node.set_meta("bh_velocity", vel)
	node.global_position += vel * delta


## Ronde 37: in de horizon verdwijnen. Niet: de speler, bazen, gebouwen (staan vast) en kometen.
## Geeft true als het ding weg is.
func _swallow(node: Node2D) -> bool:
	if node == Game.active_player or node.has_meta("final_boss") or node.is_in_group("bosses"):
		return false
	if node.is_in_group("projectiles") or node.is_in_group("loot") or node.is_in_group("weapon_pickups"):
		node.remove_from_group("saveable")
		node.queue_free()
		return true
	if node is NeutralBody:
		if node.kind == "comet":
			return false
		node.swallow()
		return true
	if node.has_method("swallow"):
		return bool(node.call("swallow"))
	return false
