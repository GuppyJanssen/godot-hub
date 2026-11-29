class_name MenuSpace
extends Node2D
## MenuSpace – de bewegende ruimte achter het titelscherm en het game-over-scherm (zie MenuBackground).
##
## - Achterin: de gewone kamer-achtergrond (SpaceBackground) en een zwart gat (de shader van de neutrals).
## - Asteroïden zweven langzaam rond, botsen tegen elkaar (zwaarder = minder terugstoot) en tegen de
##   randen van het scherm.
## - Kometen vliegen af en toe schuin door beeld, met een ijsblauwe tint en een staart.
##
## Ontwikkelaarsnotities:
## - Puur beeld: geen physics-bodies, geen groepen, niets bewaard. Kost weinig (ASTEROID_COUNT² checks).
## - Het plaatje van de asteroïde is hetzelfde als in het spel (NeutralBody.SPRITE_PATH); ontbreekt het,
##   dan het Godot-icoon (PlaceholderArt), net als in de kamers.
## - Schermgrootte wordt elk frame gelezen, dus een ander venster of andere resolutie werkt meteen.

const ASTEROID_COUNT := 11
const ASTEROID_RADIUS_MIN := 18.0
const ASTEROID_RADIUS_MAX := 62.0
const ASTEROID_SPEED_MAX := 45.0
const RESTITUTION := 0.85
const COMET_COUNT := 2
const COMET_SPEED_MIN := 260.0
const COMET_SPEED_MAX := 420.0
const COMET_RADIUS := 16.0
## Seconden tussen twee kometen (willekeurig daartussen).
const COMET_DELAY_MIN := 2.0
const COMET_DELAY_MAX := 7.0
const TRAIL_POINTS := 28
const TRAIL_STEP := 0.03
const COMET_TINT := Color(0.75, 0.92, 1.25)
const BLACK_HOLE_SHADER := "res://Entities/Neutrals/black_hole.gdshader"
const BLACK_HOLE_SIDE := 760.0
const BLACK_HOLE_CORE := 46.0
## Plek van het zwart gat, als deel van de schermmaat (rechtsboven, achter de titel en knoppen langs).
const BLACK_HOLE_AT := Vector2(0.78, 0.36)

var _rng := RandomNumberGenerator.new()
var _asteroids: Array = []   # elk: {pos, vel, r, rot, spin}
var _comets: Array = []      # elk: {pos, vel, active, wait, trail, trail_timer}
var _texture: Texture2D = null
var _used: Rect2 = Rect2()
var _black_hole: ColorRect = null
var _background: Control = null


func _ready() -> void:
	_rng.randomize()
	var screen: Vector2 = _screen()
	_background = SpaceBackground.create(self, 1, _rng.randi_range(0, 99), screen)
	_texture = PlaceholderArt.load_texture(NeutralBody.SPRITE_PATH)
	if _texture != null:
		var image: Image = _texture.get_image()
		_used = Rect2(image.get_used_rect()) if image != null else Rect2(Vector2.ZERO, _texture.get_size())
		if _used.size.x < 1.0:
			_used = Rect2(Vector2.ZERO, _texture.get_size())
	_make_black_hole()
	for i in ASTEROID_COUNT:
		_asteroids.append(_new_asteroid(screen))
	for i in COMET_COUNT:
		_comets.append({"active": false, "wait": _rng.randf_range(0.5, COMET_DELAY_MAX),
				"pos": Vector2.ZERO, "vel": Vector2.ZERO, "trail": PackedVector2Array(), "trail_timer": 0.0})


func _screen() -> Vector2:
	return get_viewport_rect().size


func _make_black_hole() -> void:
	var shader: Shader = load(BLACK_HOLE_SHADER) as Shader
	if shader == null:
		push_warning("MenuSpace: zwart-gat-shader niet gevonden; zonder zwart gat.")
		return
	_black_hole = ColorRect.new()
	_black_hole.size = Vector2(BLACK_HOLE_SIDE, BLACK_HOLE_SIDE)
	_black_hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("rect_size", _black_hole.size)
	mat.set_shader_parameter("core_px", BLACK_HOLE_CORE)
	mat.set_shader_parameter("pixel_size", clampf(Ssot.get_number("world", "background_pixel_size", 8.0) * 0.5, 1.0, 32.0))
	mat.set_shader_parameter("tilt", -0.18)
	mat.set_shader_parameter("spin_speed", 0.35)
	_black_hole.material = mat
	add_child(_black_hole)


func _new_asteroid(screen: Vector2) -> Dictionary:
	var r: float = _rng.randf_range(ASTEROID_RADIUS_MIN, ASTEROID_RADIUS_MAX)
	return {
		"pos": Vector2(_rng.randf_range(r, maxf(r, screen.x - r)), _rng.randf_range(r, maxf(r, screen.y - r))),
		"vel": Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(10.0, ASTEROID_SPEED_MAX),
		"r": r,
		"rot": _rng.randf() * TAU,
		"spin": _rng.randf_range(-0.4, 0.4),
	}


func _process(delta: float) -> void:
	var screen: Vector2 = _screen()
	if _background != null:
		_background.size = screen
	if _black_hole != null:
		_black_hole.position = screen * BLACK_HOLE_AT - _black_hole.size / 2.0
	_move_asteroids(delta, screen)
	_move_comets(delta, screen)
	queue_redraw()


func _move_asteroids(delta: float, screen: Vector2) -> void:
	for a in _asteroids:
		var r: float = a["r"]
		var pos: Vector2 = a["pos"] + a["vel"] * delta
		var vel: Vector2 = a["vel"]
		a["rot"] += a["spin"] * delta
		# Randen: terugkaatsen (en binnen het scherm houden als het venster kleiner werd).
		if pos.x < r or pos.x > screen.x - r:
			vel.x = absf(vel.x) * (1.0 if pos.x < r else -1.0)
			pos.x = clampf(pos.x, r, maxf(r, screen.x - r))
		if pos.y < r or pos.y > screen.y - r:
			vel.y = absf(vel.y) * (1.0 if pos.y < r else -1.0)
			pos.y = clampf(pos.y, r, maxf(r, screen.y - r))
		a["pos"] = pos
		a["vel"] = vel
	# Botsen: massa = straal², impuls langs de lijn tussen de middens.
	for i in _asteroids.size():
		for j in range(i + 1, _asteroids.size()):
			var first: Dictionary = _asteroids[i]
			var second: Dictionary = _asteroids[j]
			var offset: Vector2 = second["pos"] - first["pos"]
			var min_dist: float = first["r"] + second["r"]
			var dist: float = offset.length()
			if dist >= min_dist or dist < 0.001:
				continue
			var normal: Vector2 = offset / dist
			var ma: float = first["r"] * first["r"]
			var mb: float = second["r"] * second["r"]
			# Uit elkaar schuiven, naar verhouding van de massa.
			var overlap: float = min_dist - dist
			first["pos"] -= normal * overlap * mb / (ma + mb)
			second["pos"] += normal * overlap * ma / (ma + mb)
			var closing: float = (first["vel"] - second["vel"]).dot(normal)
			if closing <= 0.0:
				continue
			var impulse: float = (1.0 + RESTITUTION) * closing / (1.0 / ma + 1.0 / mb)
			first["vel"] -= normal * impulse / ma
			second["vel"] += normal * impulse / mb
			first["spin"] += _rng.randf_range(-0.15, 0.15)
			second["spin"] += _rng.randf_range(-0.15, 0.15)
	for a in _asteroids:
		a["vel"] = a["vel"].limit_length(ASTEROID_SPEED_MAX * 1.5)
		a["spin"] = clampf(a["spin"], -0.8, 0.8)


func _move_comets(delta: float, screen: Vector2) -> void:
	for c in _comets:
		if not c["active"]:
			c["wait"] -= delta
			if c["wait"] <= 0.0:
				_launch_comet(c, screen)
			continue
		c["pos"] += c["vel"] * delta
		c["trail_timer"] -= delta
		if c["trail_timer"] <= 0.0:
			c["trail_timer"] = TRAIL_STEP
			var trail: PackedVector2Array = c["trail"]
			trail.insert(0, c["pos"])
			if trail.size() > TRAIL_POINTS:
				trail.resize(TRAIL_POINTS)
			c["trail"] = trail
		var margin: float = 400.0
		if c["pos"].x < -margin or c["pos"].x > screen.x + margin or c["pos"].y < -margin or c["pos"].y > screen.y + margin:
			c["active"] = false
			c["wait"] = _rng.randf_range(COMET_DELAY_MIN, COMET_DELAY_MAX)


## Start links of rechts buiten beeld en vliegt schuin naar de andere kant.
func _launch_comet(c: Dictionary, screen: Vector2) -> void:
	var from_left: bool = _rng.randf() < 0.5
	var start := Vector2(-100.0 if from_left else screen.x + 100.0, _rng.randf_range(0.05, 0.75) * screen.y)
	var target := Vector2(screen.x + 100.0 if from_left else -100.0, _rng.randf_range(0.25, 0.95) * screen.y)
	c["pos"] = start
	c["vel"] = (target - start).normalized() * _rng.randf_range(COMET_SPEED_MIN, COMET_SPEED_MAX)
	c["trail"] = PackedVector2Array()
	c["trail_timer"] = 0.0
	c["active"] = true


func _draw() -> void:
	for c in _comets:
		if not c["active"]:
			continue
		var trail: PackedVector2Array = c["trail"]
		for k in range(trail.size() - 1):
			var fade: float = 1.0 - float(k) / float(TRAIL_POINTS)
			draw_line(trail[k], trail[k + 1], Color(0.7, 0.9, 1.0, 0.55 * fade), COMET_RADIUS * 1.4 * fade, true)
		_draw_rock(c["pos"], COMET_RADIUS, 0.0, COMET_TINT)
	for a in _asteroids:
		_draw_rock(a["pos"], a["r"], a["rot"], Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_rock(at: Vector2, radius: float, rot: float, tint: Color) -> void:
	if _texture == null:
		draw_circle(at, radius, Color(0.45, 0.42, 0.4) * tint)
		return
	var k: float = radius * 2.0 / maxf(1.0, maxf(_used.size.x, _used.size.y))
	draw_set_transform(at, rot, Vector2(k, k))
	draw_texture_rect_region(_texture, Rect2(-_used.size * 0.5, _used.size), _used, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
