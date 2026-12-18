extends Node2D
class_name CaveLayout
## CaveLayout – een grot "binnen in een asteroïde" (ronde 37, Daan): rotswanden over de hele kamer, met
## een nest-holte voor de koningin en eieren in de gangen. Gebruikt door QueenRoom (en de boss room als
## de koningin de baas is). Later misschien ook een speciale kamer met alleen Wild Aliens.
##
## Hoe de grot ontstaat (uit de seed van de kamer, dus elke keer dezelfde):
## 1. Rooster van CELL pixels. Willekeurig ~fill rots, dan een paar rondes "cellulaire automaat"
##    (een vakje wordt rots als er veel rots omheen ligt): dat geeft natuurlijke, ronde holtes.
## 2. Vrij maken: de nest-holte (cirkel rond NEST), de vier deuren met een stukje gang, de rand dicht.
## 3. Alles verbinden (Daan: "niet alleen doodlopende gangen"): elke losse holte krijgt een gang naar de
##    grote holte, en daarna nog loops extra gangen tussen willekeurige open plekken. Zo zijn er
##    rondjes en meerdere wegen.
## 4. Wanden: per rij aaneengesloten rotsvakjes één StaticBody2D-rechthoek (laag 2, zoals asteroïden):
##    de speler, units, rotsen en kogels botsen ertegen (kogels: WeaponOutput, groep cave_walls).
## Instellingen: world/special_settings (keuze Claude, nog bekijken):
##   cave_cell:80 / cave_fill:0.46 / cave_steps:4 / cave_loops:5 / cave_nest:300
##
## Ontwikkelaarsnotities:
## - Eén keer bij het bouwen van de kamer; niets per frame. _draw tekent alleen bij het bouwen.
## - free_spots() geeft open plekken (voor eieren en aliens), nest_center() het midden van het nest.
## - Placeholder-uiterlijk door de code (donkere rots met lichtere rand). Sprite voor Maik: cave_wall.

@warning_ignore_start("integer_division")  # rooster-rekenwerk: hele vakjes zijn bedoeld
const WALL_LAYER := 2
const ROCK := Color(0.22, 0.19, 0.17)
const EDGE := Color(0.42, 0.36, 0.30)

var cell: float = 80.0
var _w: int = 0
var _h: int = 0
var _rock := PackedByteArray()
var _nest := Vector2.ZERO
var _nest_r: float = 300.0
var _texture: Texture2D = null


static func setting(key: String, fallback: float, lo: float, hi: float) -> float:
	return RowSettings.number("world", key, fallback, lo, hi)


## Bouw de grot. nest = midden van de nest-holte (kamercoördinaten).
func build(seed_value: int, nest: Vector2) -> void:
	add_to_group("cave_layouts")
	z_index = -15
	cell = setting("cave_cell", 80.0, 40.0, 200.0)
	_nest = nest
	_nest_r = setting("cave_nest", 300.0, 120.0, 600.0)
	var size: Vector2 = RoomBounds.size()
	_w = maxi(6, ceili(size.x / cell))
	_h = maxi(6, ceili(size.y / cell))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_rock.resize(_w * _h)
	var fill: float = setting("cave_fill", 0.46, 0.2, 0.7)
	for i in _rock.size():
		_rock[i] = 1 if rng.randf() < fill else 0
	for step in roundi(setting("cave_steps", 4.0, 0.0, 10.0)):
		_smooth()
	_carve_fixed()
	_connect_all(rng)
	for n in roundi(setting("cave_loops", 5.0, 0.0, 30.0)):
		_carve_line(_random_open(rng), _random_open(rng), 1)
	_carve_fixed()  # nest en deuren altijd vrij, ook na de gangen
	_build_walls()
	var path: String = PlaceholderArt.placeholder_path("Neutral", "cave_wall")
	if path != "":
		_texture = PlaceholderArt.load_texture(path)
	queue_redraw()


func nest_center() -> Vector2:
	return _nest


## Open plekken (midden van een vrij vakje) met minstens 'margin' afstand tot rots en buiten het nest.
func free_spots(rng: RandomNumberGenerator, count: int, outside_nest: bool) -> Array:
	var out: Array = []
	for attempt in count * 30:
		if out.size() >= count:
			break
		var x: int = rng.randi_range(1, _w - 2)
		var y: int = rng.randi_range(1, _h - 2)
		if _is_rock(x, y) or _rock_around(x, y) > 0:
			continue
		var p := Vector2((x + 0.5) * cell, (y + 0.5) * cell)
		if outside_nest and p.distance_to(_nest) < _nest_r:
			continue
		out.append(p)
	return out


## Ronde 38 (Daan: "ik spawnde in een muur"): zit de speler in rots (bijvoorbeeld binnenkomen via een
## deur op een andere plek, of Mirror Spawn), dan zet hij hem in de dichtstbijzijnde opening. Elke
## CHECK seconden, geen werk per frame.
const CHECK := 0.2
var _check_left: float = 0.0

func _physics_process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0 or _w == 0:
		return
	_check_left = CHECK
	var player: Node2D = Game.active_player
	if not is_instance_valid(player) or not is_rock_at(player.global_position - global_position):
		return
	var spot: Vector2 = nearest_open(player.global_position - global_position)
	player.global_position = global_position + spot
	if "velocity" in player:
		player.velocity = Vector2.ZERO


## Midden van het dichtstbijzijnde open vakje dat niet tegen rots aan ligt (breedte-eerst zoeken).
func nearest_open(p: Vector2) -> Vector2:
	var start := Vector2i(clampi(floori(p.x / cell), 0, _w - 1), clampi(floori(p.y / cell), 0, _h - 1))
	var seen: Dictionary = {start: true}
	var queue: Array = [start]
	var fallback: Vector2i = Vector2i(-1, -1)
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if not _is_rock(c.x, c.y):
			if _rock_around(c.x, c.y) == 0:
				return Vector2((c.x + 0.5) * cell, (c.y + 0.5) * cell)
			if fallback.x < 0:
				fallback = c
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x >= 0 and n.y >= 0 and n.x < _w and n.y < _h and not seen.has(n):
				seen[n] = true
				queue.append(n)
	if fallback.x >= 0:
		return Vector2((fallback.x + 0.5) * cell, (fallback.y + 0.5) * cell)
	return _nest


## Ligt 'p' in rots? (bijvoorbeeld om iets niet in een wand neer te zetten)
func is_rock_at(p: Vector2) -> bool:
	return _is_rock(floori(p.x / cell), floori(p.y / cell))


# --- opbouw ---

func _is_rock(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= _w or y >= _h:
		return true
	return _rock[y * _w + x] == 1


func _put(x: int, y: int, v: int) -> void:
	if x >= 0 and y >= 0 and x < _w and y < _h:
		_rock[y * _w + x] = v


func _rock_around(x: int, y: int) -> int:
	var n: int = 0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if (dx != 0 or dy != 0) and _is_rock(x + dx, y + dy):
				n += 1
	return n


func _smooth() -> void:
	var next := _rock.duplicate()
	for y in _h:
		for x in _w:
			var n: int = _rock_around(x, y)
			next[y * _w + x] = 1 if n >= 5 else (0 if n <= 3 else _rock[y * _w + x])
	_rock = next


func _carve_disc(center: Vector2, radius: float) -> void:
	for y in _h:
		for x in _w:
			if Vector2((x + 0.5) * cell, (y + 0.5) * cell).distance_to(center) <= radius:
				_put(x, y, 0)


## Nest, deuren (midden van elke rand, met een gang naar binnen) en het midden van de kamer.
func _carve_fixed() -> void:
	_carve_disc(_nest, _nest_r)
	var size: Vector2 = RoomBounds.size()
	var doors: Array = [Vector2(size.x / 2.0, size.y), Vector2(size.x / 2.0, 0.0), Vector2(0.0, size.y / 2.0), Vector2(size.x, size.y / 2.0)]
	for d in doors:
		_carve_disc(d, cell * 2.2)
	_carve_disc(size / 2.0, cell * 1.6)


## Gang (breedte 'half' vakjes naar elke kant) tussen twee vakjes, met een kleine slinger.
func _carve_line(a: Vector2i, b: Vector2i, half: int) -> void:
	var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in steps + 1:
		var t: float = float(i) / maxf(1.0, float(steps))
		var p: Vector2 = Vector2(a).lerp(Vector2(b), t)
		for dy in range(-half, half + 1):
			for dx in range(-half, half + 1):
				_put(roundi(p.x) + dx, roundi(p.y) + dy, 0)


func _random_open(rng: RandomNumberGenerator) -> Vector2i:
	for attempt in 200:
		var c := Vector2i(rng.randi_range(1, _w - 2), rng.randi_range(1, _h - 2))
		if not _is_rock(c.x, c.y):
			return c
	return Vector2i(_w / 2, _h / 2)


## Vind alle losse holtes (flood fill) en verbind elke holte met de holte van het nest.
func _connect_all(_rng: RandomNumberGenerator) -> void:
	var region := PackedInt32Array()
	region.resize(_w * _h)
	region.fill(-1)
	var regions: Array = []  # per holte één vakje
	for i in _rock.size():
		if _rock[i] == 1 or region[i] != -1:
			continue
		var id: int = regions.size()
		regions.append(Vector2i(i % _w, i / _w))
		var stack: Array = [i]
		region[i] = id
		while not stack.is_empty():
			var j: int = stack.pop_back()
			var x: int = j % _w
			var y: int = j / _w
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= _w or ny >= _h:
					continue
				var k: int = ny * _w + nx
				if _rock[k] == 0 and region[k] == -1:
					region[k] = id
					stack.append(k)
	var nest_cell := Vector2i(clampi(floori(_nest.x / cell), 0, _w - 1), clampi(floori(_nest.y / cell), 0, _h - 1))
	for r in regions:
		_carve_line(r, nest_cell, 1)


## Per rij aaneengesloten rots = één botsrechthoek (weinig physics-objecten).
func _build_walls() -> void:
	var body := StaticBody2D.new()
	body.name = "CaveWalls"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	body.add_to_group("cave_walls")
	for y in _h:
		var x: int = 0
		while x < _w:
			if not _is_rock(x, y):
				x += 1
				continue
			var start: int = x
			while x < _w and _is_rock(x, y):
				x += 1
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2((x - start) * cell, cell)
			shape.shape = rect
			shape.position = Vector2((start + (x - start) / 2.0) * cell, (y + 0.5) * cell)
			body.add_child(shape)
	add_child(body)


func _draw() -> void:
	for y in _h:
		for x in _w:
			if not _is_rock(x, y):
				continue
			var r := Rect2(x * cell, y * cell, cell, cell)
			if _texture != null:
				draw_texture_rect(_texture, r, false)
			else:
				draw_rect(r, ROCK)
			# Lichtere rand waar rots aan een holte grenst (dan zie je de vorm van de gang).
			if not _is_rock(x, y - 1):
				draw_line(r.position, r.position + Vector2(cell, 0), EDGE, 6.0)
			if not _is_rock(x, y + 1):
				draw_line(r.position + Vector2(0, cell), r.end, EDGE, 6.0)
			if not _is_rock(x - 1, y):
				draw_line(r.position, r.position + Vector2(0, cell), EDGE, 6.0)
			if not _is_rock(x + 1, y):
				draw_line(r.position + Vector2(cell, 0), r.end, EDGE, 6.0)
