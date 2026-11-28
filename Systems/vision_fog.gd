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

const SHADER_PATH := "res://Systems/vision_fog.gdshader"
const PLAYER_ROW := "player_base"
const DEFAULT_RADIUS := 650.0
## Breedte van de zachte rand, als deel van de straal.
const EDGE := 0.18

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
	_material.set_shader_parameter("radius", view_radius() * zoom)
	_material.set_shader_parameter("edge", EDGE)
	_material.set_shader_parameter("rect_size", _rect.size)
