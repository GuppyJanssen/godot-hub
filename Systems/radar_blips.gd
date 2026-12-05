extends Control
class_name RadarBlips
## RadarBlips – de radar-skill (Daan, 5 dec): zicht en radar zijn ongeveer dezelfde skill, zicht is
## tier 1 (skill_sight: je zichtcirkel wordt groter) en radar tier 2 (skill_radar).
## Radar: vijanden en fabrieken BUITEN je zichtcirkel, maar binnen zicht + radar-bereik, staan als
## rode stipjes op hun plek in het donker. Je ziet niet wat het is, alleen dat er iets is.
##
## SSoT: stat radar_range (pixels extra bovenop je zicht), uit skill_radar (base_radar_range per level)
## via StatCalc op rij player_base. 0 = geen radar (dan tekent dit niets).
##
## Ontwikkelaarsnotities:
## - Kind van VisionFog (zelfde CanvasLayer, boven het zwart), tekent in schermcoördinaten.
## - Zoekt maar SCAN_INTERVAL keer per seconde naar doelen; tussendoor alleen hertekenen.
## - Kleur en grootte zijn uiterlijk, geen balans.

const PLAYER_ROW := "player_base"
const SCAN_INTERVAL := 0.2
const BLIP_COLOR := Color(1.0, 0.3, 0.25, 0.85)
const FACTORY_COLOR := Color(1.0, 0.6, 0.2, 0.85)
const BLIP_RADIUS := 4.0
const MAX_BLIPS := 64

var _scan_left: float = 0.0
## [wereldplek, is_fabriek]
var _blips: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


static func radar_range() -> float:
	return maxf(0.0, StatCalc.player_value(PLAYER_ROW, "radar_range", 0.0))


func _process(delta: float) -> void:
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = SCAN_INTERVAL
		_scan()
	queue_redraw()


func _scan() -> void:
	_blips.clear()
	var player: Node2D = Game.active_player
	var extra: float = radar_range()
	if extra <= 0.0 or not is_instance_valid(player) or Game.debug_view_scale <= 0.0:
		return
	var view: float = VisionFog.radius_at(player.global_position)
	var reach: float = view + extra
	for group in ["enemies", "factories"]:
		for node in get_tree().get_nodes_in_group(group):
			if _blips.size() >= MAX_BLIPS:
				return
			if not node is Node2D or not is_instance_valid(node) or node.is_queued_for_deletion():
				continue
			var distance: float = player.global_position.distance_to((node as Node2D).global_position)
			if distance > view and distance <= reach:
				_blips.append([(node as Node2D).global_position, group == "factories"])


func _draw() -> void:
	if _blips.is_empty():
		return
	var canvas: Transform2D = get_viewport().get_canvas_transform()
	for blip in _blips:
		draw_circle(canvas * (blip[0] as Vector2), BLIP_RADIUS, FACTORY_COLOR if bool(blip[1]) else BLIP_COLOR)
