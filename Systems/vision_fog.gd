class_name VisionFog
extends CanvasLayer
## VisionFog – je ziet alleen wat binnen een cirkel om je schip ligt; daarbuiten is het zwart
## (Daan, 28 nov). Dat maakt vliegen spannender en geeft een reden voor een detectie-/scan-skill.
##
## SSOT, rij player_base (met skills via StatCalc, zoals andere spelerstats):
##   base_view_radius      straal van de zichtcirkel in pixels (wereld)
##   view_radius_modifier  procent erbij per skill-level (bijvoorbeeld een scan-skill)
## F1: "Zicht" zet een vermenigvuldiger (Game.debug_view_scale) in stappen; 0 = zichtcirkel uit.
##
## Ontwikkelaarsnotities:
## - Eén ColorRect over het scherm met een shader (vision_fog.gdshader); per frame alleen de plek
##   van het schip op het scherm en de straal (rekening houdend met de camerazoom).
## - Laag 2: net boven de wereld, onder alle menu's (pauze 120, wapenwiel 50, HUD 100, F1 100).
## - Alles op de grond (vizier, labels) buiten de cirkel valt ook weg; de HUD blijft zichtbaar.
##
## Zuidpool (Daan, 29 nov): onderin de kamer zie je de hele kamer. Hoe dichter je bij een uitgang komt
## (de rand boven, links of rechts; onderin is geen uitgang), hoe meer het zicht naar je echte zicht
## gaat (base_view_radius + skills). Aan de rand is het precies je echte zicht.
## - Hoe ver je bent: afstand tot de dichtstbijzijnde uitgang-rand, gedeeld door die afstand op de
##   startplek (South Pole spawn, zie start_position()). 1 = startplek of verder, 0 = op de rand.
## - Zicht = lerp(echt zicht, hele kamer, verhouding ^ start_view_falloff). "Hele kamer" = de diagonaal van de kamer,
##   zodat je vanaf elke plek alles ziet. Geldt elke keer dat je in de Zuidpool bent, niet alleen bij de start.
## - F1 "Zicht" UIT zet ook dit uit; de F1-vermenigvuldiger werkt op het echte zicht.

const SHADER_PATH := "res://Systems/vision_fog.gdshader"
const PLAYER_ROW := "player_base"
const DEFAULT_RADIUS := 650.0
## Breedte van de zachte rand, als deel van de straal.
const EDGE := 0.18
## Startplek in de Zuidpool: zoveel pixels boven de onderrand (SSOT world/start_spawn_from_bottom).
const DEFAULT_START_FROM_BOTTOM := 150.0
## Hoe snel het Zuidpool-zicht kleiner wordt (SSOT world/start_view_falloff). 1 = gelijkmatig
## tot de rand; hoger = het krimpt al vlak na de startplek (Daan, 29 nov: eerder beginnen). 1 t/m 6.
const DEFAULT_VIEW_FALLOFF := 3.0

var _rect: ColorRect = null
var _material: ShaderMaterial = null


static func create(parent: Node) -> VisionFog:
	var shader: Shader = load(SHADER_PATH) as Shader
	if shader == null or parent == null:
		push_warning("VisionFog: shader niet gevonden; geen zichtcirkel.")
		return null
	var fog := VisionFog.new()
	fog.name = "VisionFog"
	fog.layer = 2  # net boven de wereld, onder alle menu's en de HUD
	fog._material = ShaderMaterial.new()
	fog._material.shader = shader
	fog._rect = ColorRect.new()
	fog._rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog._rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fog._rect.material = fog._material
	fog.add_child(fog._rect)
	parent.add_child(fog)
	return fog


## Straal in wereld-pixels: SSOT met skills, keer de F1-stand.
static func view_radius() -> float:
	var base: float = StatCalc.player_value(PLAYER_ROW, "view_radius", DEFAULT_RADIUS)
	return maxf(50.0, base) * maxf(0.0, Game.debug_view_scale)


## Startplek van een nieuwe run: onderin het midden van de Zuidpool (game_room.gd stap 5a).
static func start_position() -> Vector2:
	var room: Vector2 = RoomBounds.size()
	var from_bottom: float = clampf(Ssot.get_number("world", "start_spawn_from_bottom", DEFAULT_START_FROM_BOTTOM),
		60.0, room.y / 2.0)
	return Vector2(room.x / 2.0, room.y - from_bottom)


## Afstand tot de dichtstbijzijnde uitgang van de Zuidpool: boven, links of rechts.
static func _exit_distance(pos: Vector2) -> float:
	var room: Vector2 = RoomBounds.size()
	return maxf(0.0, minf(pos.y, minf(pos.x, room.x - pos.x)))


## Zicht op deze plek: in de Zuidpool van de hele kamer naar het echte zicht; elders het echte zicht.
static func radius_at(pos: Vector2) -> float:
	var own: float = view_radius()
	if LevelManager.current_layer != 0 or LevelManager.in_test_room:
		return own
	var full: float = RoomBounds.size().length()
	var start_dist: float = _exit_distance(start_position())
	if start_dist <= 1.0:
		return own
	var t: float = clampf(_exit_distance(pos) / start_dist, 0.0, 1.0)
	# t^falloff: bij 3 is op een kwart van de weg al ~58% van het extra zicht weg, halverwege 88%.
	var falloff: float = clampf(Ssot.get_number("world", "start_view_falloff", DEFAULT_VIEW_FALLOFF), 1.0, 6.0)
	return lerpf(own, maxf(own, full), pow(t, falloff))


func _process(_delta: float) -> void:
	var player: Node2D = Game.active_player
	var on: bool = Game.debug_view_scale > 0.0 and is_instance_valid(player)
	_rect.visible = on
	if not on:
		return
	var canvas: Transform2D = get_viewport().get_canvas_transform()
	var screen_pos: Vector2 = canvas * player.global_position
	var zoom: float = canvas.get_scale().x
	_material.set_shader_parameter("center", screen_pos)
	_material.set_shader_parameter("radius", radius_at(player.global_position) * zoom)
	_material.set_shader_parameter("edge", EDGE)
	_material.set_shader_parameter("rect_size", _rect.size)
