class_name ElementFx
extends Node2D
## ElementFx – laat zien dat een element een doel raakt (Daan, 7 dec (17): "alle elemental damages
## moeten een visueel effect hebben"). Getekend door de code (geen sprite nodig); Maik kan later
## eigen plaatjes maken, zie de spritetabel.
##
##   cold      zolang het ijs duurt: lichtblauwe waas met ijspunten rondom
##   heat      zolang de hitte duurt: flakkerende oranje rand en opstijgende vonkjes
##   electric  zolang de stroom duurt: bliksemschichten tijdens het stilstaan, losse vonkjes ertussen
##   overige   (zuur, laser, licht, zwaartekracht, phasing, straling, magnetisch): een korte
##             gekleurde flits van HIT_SECONDS bij elke treffer, met een eigen vorm per element
##
## Ontwikkelaarsnotities:
## - Eén ElementFx per doel (kind "ElementFx"), aangemaakt via ElementFx.show_on(target, element).
##   Hij ruimt zichzelf op als er niets meer te tonen is, of als het doel weg is.
## - top_level: tekent op de plek van het doel, maar draait en schaalt niet mee (tollende vijanden).
## - Prestaties: hertekenen hooguit REDRAW_FPS keer per seconde, en nooit meer dan MAX_ACTIVE tegelijk
##   (bij heel veel treffers krijgt een nieuw doel dan geen effect; spel en schade lopen gewoon door).
## - Kleuren en vormen zijn alleen uiterlijk, geen balans (keuze Claude, nog bekijken).

const NODE_NAME := "ElementFx"
const GROUP := "element_fx"
const MAX_ACTIVE := 80
const REDRAW_FPS := 20.0
const HIT_SECONDS := 0.45
## Zelfde kleuren als de golf van de golfkanon (PushWave.ELEMENT_COLORS).
const COLORS := {
	"acid": Color(0.4, 1.0, 0.3), "heat": Color(1.0, 0.45, 0.15), "cold": Color(0.55, 0.8, 1.0),
	"electric": Color(0.75, 0.95, 1.0), "magnetic": Color(0.7, 0.4, 1.0), "radiation": Color(0.75, 1.0, 0.2),
	"laser": Color(0.3, 1.0, 1.0), "gravity": Color(1.0, 0.3, 0.9), "phasing": Color(0.9, 0.9, 0.9),
	"light": Color(1.0, 1.0, 0.85),
}

var target: Node2D = null
## element -> tijdstip (ms) tot wanneer het getoond wordt.
var _until: Dictionary = {}
var _redraw_left: float = 0.0
var _radius: float = 30.0
var _seed: float = 0.0


## Laat element 'element' zien op 'target' (vijand, gebouw of speler). Geen geldig element of doel: niets.
static func show_on(node: Node, element: String) -> void:
	if not node is Node2D or not is_instance_valid(node) or node.is_queued_for_deletion() or not COLORS.has(element):
		return
	var fx: ElementFx = node.get_node_or_null(NODE_NAME) as ElementFx
	if fx == null:
		if node.get_tree() == null or node.get_tree().get_nodes_in_group(GROUP).size() >= MAX_ACTIVE:
			return
		fx = ElementFx.new()
		fx.name = NODE_NAME
		fx.target = node as Node2D
		node.add_child(fx)
	var seconds: float = HIT_SECONDS
	if element in ["cold", "heat", "electric"]:
		seconds = maxf(HIT_SECONDS, ElementStatus.setting("duration"))
	fx._until[element] = maxi(int(fx._until.get(element, 0)), Time.get_ticks_msec() + int(seconds * 1000.0))


func _ready() -> void:
	add_to_group(GROUP)
	top_level = true
	z_index = 50
	_seed = randf() * 100.0
	var r: Variant = target.get("body_radius") if is_instance_valid(target) else null
	_radius = clampf(float(r) if r != null else 30.0, 10.0, 400.0)
	global_position = target.global_position if is_instance_valid(target) else global_position


func _process(delta: float) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		queue_free()
		return
	global_position = target.global_position
	var now: int = Time.get_ticks_msec()
	for element in _until.keys():
		if now >= int(_until[element]):
			_until.erase(element)
	# Ijs en stroom kunnen eerder ophouden dan de tijd hier (bijv. andere duur in de sheet).
	if _until.has("cold") and ElementStatus.slow_factor(target) >= 1.0:
		_until.erase("cold")
	if _until.has("electric") and not ElementStatus.shock_active(target):
		_until.erase("electric")
	if _until.is_empty():
		queue_free()
		return
	_redraw_left -= delta
	if _redraw_left <= 0.0:
		_redraw_left = 1.0 / REDRAW_FPS
		queue_redraw()


func _draw() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0 + _seed
	var now: int = Time.get_ticks_msec()
	for element in _until:
		var color: Color = COLORS.get(element, Color.WHITE)
		# Korte flits: vervaagt van 1 naar 0 over HIT_SECONDS.
		var fade: float = clampf((int(_until[element]) - now) / (HIT_SECONDS * 1000.0), 0.0, 1.0)
		match element:
			"cold":
				_draw_cold(color, t)
			"heat":
				_draw_heat(color, t)
			"electric":
				_draw_electric(color)
			"acid":
				for i in 5:
					var a: float = TAU * i / 5.0 + t
					draw_circle(Vector2.from_angle(a) * _radius * 0.7, _radius * 0.12, Color(color, 0.7 * fade))
			"laser":
				draw_arc(Vector2.ZERO, _radius * 1.05, 0.0, TAU, 32, Color(color, 0.9 * fade), 3.0)
			"light":
				draw_circle(Vector2.ZERO, _radius * 1.2, Color(color, 0.35 * fade * GameSettings.flash()))
			"gravity":
				for i in 3:
					var a: float = TAU * i / 3.0 - t * 4.0
					draw_arc(Vector2.ZERO, _radius * (1.3 - 0.4 * fade), a, a + 1.4, 10, Color(color, 0.8 * fade), 2.5)
			"phasing":
				for i in 12:
					if i % 2 == 0:
						var a: float = TAU * i / 12.0
						draw_arc(Vector2.ZERO, _radius * 1.1, a, a + TAU / 12.0, 4, Color(color, 0.8 * fade), 2.0)
			"radiation":
				for i in 3:
					var a: float = TAU * i / 3.0 + t
					draw_arc(Vector2.ZERO, _radius * 0.9, a, a + 0.8, 8, Color(color, 0.85 * fade), _radius * 0.25)
			"magnetic":
				draw_arc(Vector2.ZERO, _radius * 1.15, PI * 0.15, PI * 0.85, 12, Color(1.0, 0.3, 0.3, 0.8 * fade), 3.0)
				draw_arc(Vector2.ZERO, _radius * 1.15, PI * 1.15, PI * 1.85, 12, Color(0.35, 0.5, 1.0, 0.8 * fade), 3.0)
	# Toegankelijkheid (ronde 32): letters naast de kleur, voor wie kleuren slecht ziet.
	if GameSettings.colorblind():
		var font: Font = ThemeDB.fallback_font
		var x: float = -_radius
		for element in _until:
			if int(_until[element]) <= now:
				continue
			var mark: String = AccessMarks.element_letter(str(element))
			AccessMarks.draw_tag(self, font, Vector2(x, -_radius * 1.35), mark, COLORS.get(element, Color.WHITE))
			x += 18.0


func _draw_cold(color: Color, t: float) -> void:
	draw_circle(Vector2.ZERO, _radius * 1.05, Color(color, 0.22))
	for i in 6:
		var a: float = TAU * i / 6.0 + sin(t * 0.5) * 0.1
		var dir: Vector2 = Vector2.from_angle(a)
		var tip: Vector2 = dir * _radius * 1.3
		var base: Vector2 = dir * _radius * 0.95
		var side: Vector2 = dir.orthogonal() * _radius * 0.1
		draw_colored_polygon(PackedVector2Array([base + side, tip, base - side]), Color(0.85, 0.95, 1.0, 0.8))


func _draw_heat(color: Color, t: float) -> void:
	var flicker: float = 0.6 + 0.4 * sin(t * 13.0) * sin(t * 7.0)
	draw_arc(Vector2.ZERO, _radius * 1.05, 0.0, TAU, 28, Color(color, 0.5 + 0.3 * flicker), 3.0)
	for i in 5:
		var phase: float = fposmod(t * 0.9 + i * 0.2, 1.0)  # 0 -> 1: van onder naar boven
		var x: float = sin(i * 2.3 + t) * _radius * 0.6
		var y: float = _radius * (0.5 - 1.6 * phase)
		draw_circle(Vector2(x, y), _radius * 0.08 * (1.0 - phase) + 1.0, Color(1.0, 0.75, 0.3, 1.0 - phase))


func _draw_electric(color: Color) -> void:
	var stunned: bool = ElementStatus.is_stunned(target)
	var bolts: int = 3 if stunned else 1
	for b in bolts:
		var a: float = randf() * TAU
		var from: Vector2 = Vector2.from_angle(a) * _radius * 1.2
		var to: Vector2 = Vector2.from_angle(a + PI + randf_range(-0.8, 0.8)) * _radius * 1.2
		var points := PackedVector2Array([from])
		for k in range(1, 5):
			var p: Vector2 = from.lerp(to, k / 5.0)
			points.append(p + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _radius * 0.25)
		points.append(to)
		draw_polyline(points, Color(color, 0.95 if stunned else 0.5), 2.5 if stunned else 1.5)
