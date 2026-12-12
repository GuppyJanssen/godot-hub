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

const ROW := "neutral_black_hole"
const SHADER_PATH := "res://Entities/Neutrals/black_hole.gdshader"
## Hoe groot het beeld is, in keer de straal van het midden (schijf + kolk-slierten).
const VISUAL_REACH := 9.0
## Kolk-slierten tot dit deel van de trekafstand zichtbaar (Daan, 7 dec: het gat is sterker, dus de
## krachtlijnen moeten al van verder weg te zien zijn). Alleen uiterlijk.
const VISUAL_PULL_SHARE := 0.85
## Snelheid van de schijf en de kolk-slierten in beeld (alleen uiterlijk).
const SPIN_SPEED := 1.2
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


## Hoe ver (in kernstralen) het beeld loopt: minstens VISUAL_REACH, en tot ~85% van de trekafstand.
func _visual_reach() -> float:
	return clampf(maxf(VISUAL_REACH, _pull_radius / maxf(1.0, _core) * VISUAL_PULL_SHARE), VISUAL_REACH, 60.0)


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
	for group in ["enemies", "targets", "neutrals", "loot", "projectiles"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is Node2D and node != player:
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
	var swirl: float = _swirl * pow(1.0 - closeness, 2.0)
	var push: Vector2 = (dir + dir.orthogonal() * swirl) * accel * delta
	if inside and (node.is_in_group("projectiles") or node.is_in_group("loot")):
		node.queue_free()  # in het putje: weg
		return
	if node.is_in_group("projectiles"):
		# Kogels buigen af: draaien naar het gat, sterker als ze dichterbij en trager zijn.
		var speed: float = maxf(50.0, float(node.get("speed")) if "speed" in node else 600.0)
		node.global_rotation = rotate_toward(node.global_rotation, dir.angle(), accel / speed * delta)
		return
	if node.is_in_group("loot"):
		if node.has_method("external_push"):
			node.external_push(push)
		return
	if node is NeutralBody:
		if node.kind == "comet":
			return
		if inside:
			node.swallow()  # asteroïde in het putje: weg, zonder loot
			return
		node.velocity += push
	elif node.has_method("external_push"):
		# De speler: een duw die blijft hangen bovenop de besturing. Zwaartekracht-immuniteit (7 dec,
		# CombatSkills.gravity_factor) maakt de duw kleiner, op level 100 helemaal weg.
		var player_side: bool = node == Game.active_player
		var gravity: float = CombatSkills.gravity_factor() if player_side else 1.0
		node.external_push(push * gravity)
		# Vangen (7 dec): dicht bij het midden remt alle snelheid die NIET naar binnen wijst af, zodat je
		# niet door het midden heen schiet en er aan de andere kant weer uit vliegt. Wie zelf vol gas
		# naar buiten vliegt kan op de rand nog ontsnappen; dieper niet meer.
		if closeness > CAPTURE_START and node.has_method("damp_drift"):
			var depth: float = (closeness - CAPTURE_START) / (1.0 - CAPTURE_START)
			node.damp_drift(dir, clampf(_capture * depth * gravity * delta, 0.0, 0.9))
		if player_side and inside and CombatSkills.core_immune():
			return  # mijlpaal 150: de kern doet je niets
	elif "velocity" in node:
		node.velocity += push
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
