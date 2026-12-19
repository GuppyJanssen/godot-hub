extends Node2D
class_name ReloadBar
## ReloadBar – het herlaadbalkje onder het schip (Daan 13 dec, ronde 30). Eerst zat het in de HUD onder de
## energy; nu staat het in de wereld, net onder de speler, en is het even breed als het schip (2 × body_radius).
## Alleen zichtbaar tijdens het herladen. Het gele stukje is de sweet spot: druk dan nog een keer op herladen
## (R / kruisje) voor actief herladen (Player.reload_sweet_spot, reload_settings in de SSoT).
##
## Ontwikkelaarsnotities:
## - Kind van de speler met top_level = true: draait niet mee met het schip, staat altijd recht eronder.
## - Hoogte, afstand en kleuren zijn opmaak (layout-constanten), geen balanswaarden.
## - Leest alleen Player.reload_progress / reload_sweet_spot / body_radius; geen eigen staat.

## Ronde 43 (Daan 19 dec): balkje groter (was 7 hoog en 2 × body_radius breed).
const BAR_HEIGHT := 12.0
const WIDTH_FACTOR := 3.0
const GAP := 10.0
const BACK_COLOR := Color(0.0, 0.0, 0.0, 0.6)
const FILL_COLOR := Color(0.55, 0.75, 1.0)
const SWEET_COLOR := Color(1.0, 0.85, 0.2, 0.9)
const EDGE_COLOR := Color(1.0, 1.0, 1.0, 0.5)

var _player: Node2D = null


static func attach(player: Node2D) -> void:
	if player == null or player.has_node("ReloadBar"):
		return
	var bar := ReloadBar.new()
	bar.name = "ReloadBar"
	bar._player = player
	player.add_child(bar)


func _ready() -> void:
	top_level = true
	z_index = 55


func _process(_delta: float) -> void:
	if not is_instance_valid(_player) or not _player.has_method("reload_progress"):
		visible = false
		return
	var progress: float = float(_player.call("reload_progress"))
	visible = progress >= 0.0
	if not visible:
		return
	global_position = _player.global_position
	global_rotation = 0.0
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_player):
		return
	var radius_raw: Variant = _player.get("body_radius")
	var radius: float = clampf(float(radius_raw) if radius_raw is float else 30.0, 8.0, 200.0)
	var width: float = radius * WIDTH_FACTOR
	var rect := Rect2(Vector2(-width / 2.0, radius + GAP), Vector2(width, BAR_HEIGHT))
	var progress: float = clampf(float(_player.call("reload_progress")), 0.0, 1.0)
	draw_rect(rect, BACK_COLOR)
	var sweet: Vector2 = _player.call("reload_sweet_spot") if _player.has_method("reload_sweet_spot") else Vector2.ZERO
	if sweet.y > 0.0:
		draw_rect(Rect2(rect.position + Vector2(width * clampf(sweet.x, 0.0, 1.0), 0.0), Vector2(width * clampf(sweet.y, 0.0, 1.0), BAR_HEIGHT)), SWEET_COLOR)
	draw_rect(Rect2(rect.position, Vector2(width * progress, BAR_HEIGHT)), FILL_COLOR)
	draw_rect(rect, EDGE_COLOR, false, 1.0)
