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
## Zuidpool (Daan, 29 nov): onderin de kamer zie je de hele kamer. Hoe hoger je komt, hoe meer het
## zicht naar je echte zicht gaat (base_view_radius + skills); aan de bovenrand is het precies je echte
## zicht. Opzij vliegen maakt het maar een beetje kleiner (start_view_side_weight), zie radius_at().
## - Zicht = lerp(echt zicht, hele kamer, t). "Hele kamer" = de diagonaal van de kamer,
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
## Hoeveel opzij vliegen het zicht kleiner maakt (SSOT world/start_view_side_weight), 0 t/m 1.
const DEFAULT_SIDE_WEIGHT := 0.25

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
	# Radar (skill_radar): stipjes in het donker, boven het zwart.
	var flares := VisionLights.new()
	flares.name = "VisionLights"
	fog.add_child(flares)
	var radar := RadarBlips.new()
	radar.name = "RadarBlips"
	fog.add_child(radar)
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


## Zicht op deze plek: in de Zuidpool van de hele kamer naar het echte zicht; elders het echte zicht.
## Vooral naar boven (Daan, 29 nov): de hoogte bepaalt het meeste; naar opzij krimpt het maar een beetje
## (start_view_side_weight: 0 = opzij doet niets, 1 = opzij even sterk als naar boven).
static func radius_at(pos: Vector2) -> float:
	var own: float = view_radius()
	if LevelManager.current_layer != 0 or LevelManager.in_test_room:
		return own
	var room: Vector2 = RoomBounds.size()
	var start_y: float = start_position().y
	if start_y <= 1.0 or room.x <= 2.0:
		return own
	# Naar boven: 1 op de startplek (of lager), 0 aan de bovenrand.
	var t_up: float = clampf(pos.y / start_y, 0.0, 1.0)
	# Naar opzij: 1 in het midden, 0 tegen de linker- of rechterrand.
	var t_side: float = clampf(minf(pos.x, room.x - pos.x) / (room.x / 2.0), 0.0, 1.0)
	var falloff: float = clampf(Ssot.get_number("world", "start_view_falloff", DEFAULT_VIEW_FALLOFF), 1.0, 6.0)
	var side_weight: float = clampf(Ssot.get_number("world", "start_view_side_weight", DEFAULT_SIDE_WEIGHT), 0.0, 1.0)
	# t^falloff: bij 3 is halverwege naar boven al 88% van het extra zicht weg.
	var t: float = pow(t_up, falloff) * lerpf(1.0, t_side, side_weight)
	var full: float = room.length()
	return lerpf(own, maxf(own, full), t)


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
	# Ronde 37: extra lichtjes (VisionLights: cursor-cirkel uit de Zicht-mijlpaal, flares en bakens).
	var lights: Array = VisionLights.screen_lights(get_viewport(), player)
	var packed := PackedVector3Array()
	for l in lights:
		packed.append(l)
	while packed.size() < VisionLights.MAX_LIGHTS:
		packed.append(Vector3.ZERO)
	_material.set_shader_parameter("light_count", lights.size())
	_material.set_shader_parameter("lights", packed)
