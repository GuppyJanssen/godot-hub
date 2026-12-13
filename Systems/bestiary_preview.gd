extends Control
class_name BestiaryPreview
## BestiaryPreview – plaatje bovenaan een vak in de Bestiary (ronde 36, Daan: "plaatjes van de units
## enzo, zodat ze makkelijk herkenbaar zijn; bij de wapens hoe een salvo kogels eruit ziet, of een
## loopende animatie").
##
## - Units, gebouwen, bazen, neutrals, items, modules, grondstoffen: het plaatje dat het spel ook
##   gebruikt (placeholder van Claude, of de sprite van Maik zodra die er is), langzaam draaiend of stil.
## - Wapens: een herhalende animatie van salvo's uit de SSoT-waarden van dat wapen: base_fire_rate
##   (seconden tussen schoten), base_burst_count + base_bullet_spread (hagel), burst_delay (salvo na
##   elkaar), base_muzzle_count (lopen naast elkaar), base_bullet_speed. Kogelplaatje = bullet_sprite op
##   de rij damage_<type>, anders een gekleurd bolletje.
##
## Ontwikkelaarsnotities:
## - Alleen tekenen in deze Control (geen echte kogels, geen physics): veilig in het hoofdmenu.
## - Alle SSoT-waarden worden begrensd, zodat een typfout geen duizenden kogels geeft (MAX_BULLETS).
## - Hertekent alleen als er een wapen-animatie of draaiend plaatje is.

const MAX_BULLETS := 160
const SPEED_SCALE := 0.35   # kogels sneller dan het vakje breed is: rustig afspelen (layout, geen balans)
const SPIN := 0.25

var _texture: Texture2D = null
var _spin_it: bool = false
var _angle: float = 0.0
# Wapen
var _weapon: bool = false
var _interval: float = 0.5
var _pellets: int = 1
var _spread: float = 0.0
var _burst_delay: float = 0.0
var _muzzles: int = 1
var _speed: float = 700.0
var _bullet_tex: Texture2D = null
var _bullet_color: Color = Color(1.0, 0.9, 0.5)
var _clock: float = 0.0
var _queued: Array = []    # [tijd, hoek, loop-offset]
var _bullets: Array = []   # [positie, snelheid]
var _ship_tex: Texture2D = null


func _ready() -> void:
	custom_minimum_size = Vector2(0, 220)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## Toon een plaatje (null = niets). spin = langzaam draaien (units, neutrals).
func show_texture(texture: Texture2D, spin: bool = false) -> void:
	_weapon = false
	_texture = texture
	_spin_it = spin
	_bullets.clear()
	_queued.clear()
	visible = texture != null
	queue_redraw()


## Toon een herhalende salvo-animatie van dit wapen (SSoT-rij weapon_id).
func show_weapon(weapon_id: String, ship: Texture2D) -> void:
	_weapon = true
	_texture = null
	_ship_tex = ship
	_interval = clampf(Ssot.get_number(weapon_id, "base_fire_rate", 0.5), 0.05, 5.0)
	_pellets = clampi(roundi(Ssot.get_number(weapon_id, "base_burst_count", 1.0)), 1, 30)
	_spread = clampf(Ssot.get_number(weapon_id, "base_bullet_spread", 0.0), 0.0, 180.0)
	_burst_delay = clampf(Ssot.get_number(weapon_id, "burst_delay", 0.0), 0.0, 1.0)
	_muzzles = clampi(roundi(Ssot.get_number(weapon_id, "base_muzzle_count", 1.0)), 1, 8)
	_speed = clampf(Ssot.get_number(weapon_id, "base_bullet_speed", 700.0), 50.0, 5000.0) * SPEED_SCALE
	var type: String = Ssot.get_text(weapon_id, "base_damage_type", "physical").split(",", false)[0].strip_edges() \
			if Ssot.get_text(weapon_id, "base_damage_type", "") != "" else "physical"
	_bullet_tex = null
	var path: String = Ssot.get_text("damage_" + type, "bullet_sprite", "").strip_edges()
	if path != "" and PlaceholderArt.is_safe_image_path(path) and ResourceLoader.exists(path):
		_bullet_tex = load(path) as Texture2D
	var hex: String = Ssot.get_text("damage_" + type, "faction_color", "").strip_edges()
	_bullet_color = Color.from_string(hex, Color(1.0, 0.9, 0.5)) if hex != "" else Color(1.0, 0.9, 0.5)
	_clock = 0.0
	_bullets.clear()
	_queued.clear()
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	if _weapon:
		_tick_weapon(delta)
		queue_redraw()
	elif _spin_it and _texture != null:
		_angle = wrapf(_angle + SPIN * delta, 0.0, TAU)
		queue_redraw()


func _tick_weapon(delta: float) -> void:
	_clock -= delta
	if _clock <= 0.0:
		_clock = maxf(_interval, 0.05)
		for p in _pellets:
			var a: float = 0.0
			if _pellets > 1:
				a = deg_to_rad(lerpf(-_spread * 0.5, _spread * 0.5, float(p) / float(_pellets - 1)))
			elif _spread > 0.0:
				a = deg_to_rad(randf_range(-_spread * 0.5, _spread * 0.5))
			for m in _muzzles:
				var offset: float = (float(m) - float(_muzzles - 1) * 0.5) * 12.0
				_queued.append([_burst_delay * p, a, offset])
	var origin := Vector2(70.0, size.y * 0.5)
	for i in range(_queued.size() - 1, -1, -1):
		_queued[i][0] -= delta
		if _queued[i][0] <= 0.0:
			if _bullets.size() < MAX_BULLETS:
				var dir := Vector2.from_angle(_queued[i][1])
				_bullets.append([origin + Vector2(10.0, _queued[i][2]), dir * _speed])
			_queued.remove_at(i)
	for i in range(_bullets.size() - 1, -1, -1):
		_bullets[i][0] += _bullets[i][1] * delta
		var p: Vector2 = _bullets[i][0]
		if p.x > size.x + 20.0 or p.y < -20.0 or p.y > size.y + 20.0:
			_bullets.remove_at(i)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.07, 0.12, 0.9))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.45, 0.6, 0.6), false, 2.0)
	if _weapon:
		var origin := Vector2(70.0, size.y * 0.5)
		if _ship_tex != null:
			var s: float = 64.0 / maxf(1.0, maxf(_ship_tex.get_width(), _ship_tex.get_height()))
			draw_set_transform(origin, PI * 0.5, Vector2(s, s))  # schip-plaatjes wijzen omhoog
			draw_texture(_ship_tex, -_ship_tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			# Geen schip-plaatje (de speler wordt getekend): een simpel driehoekje.
			draw_colored_polygon(PackedVector2Array([origin + Vector2(26, 0), origin + Vector2(-18, -18), origin + Vector2(-10, 0), origin + Vector2(-18, 18)]), Color(0.55, 0.8, 1.0))
		for b in _bullets:
			var at: Vector2 = b[0]
			if _bullet_tex != null:
				var k: float = 14.0 / maxf(1.0, float(_bullet_tex.get_height()))
				draw_set_transform(at, (b[1] as Vector2).angle(), Vector2(k, k))
				draw_texture(_bullet_tex, -_bullet_tex.get_size() * 0.5)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_circle(at, 4.0, _bullet_color)
				draw_circle(at, 2.0, Color.WHITE)
		return
	if _texture == null:
		return
	var side: float = maxf(1.0, maxf(_texture.get_width(), _texture.get_height()))
	var k2: float = (size.y - 30.0) / side
	draw_set_transform(size * 0.5, _angle, Vector2(k2, k2))
	draw_texture(_texture, -_texture.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
