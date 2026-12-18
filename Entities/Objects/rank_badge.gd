extends Node2D
class_name RankBadge
## RankBadge – chevrons rechtsboven op een commando met een rang (Daan, 5 dec; klein en in het
## rechterbovenhoekje van de sprite: Daan, 6 dec). Zie EnemyRank.
## 1-3 chevrons voor rang 1-3, een ster voor elite. Draait niet mee met de vijand (top_level) en
## blijft even groot op het scherm (GameCamera.ui_scale). Alleen uiterlijk, geen balans.

const COLOR := Color(1.0, 0.85, 0.3, 0.95)
const ELITE_COLOR := Color(1.0, 0.45, 0.25, 1.0)
const WIDTH := 1.5
const CHEVRON_W := 3.5
const CHEVRON_H := 2.0
const GAP := 2.0
const STAR_OUTER := 4.0
const STAR_INNER := 1.8
## Hoek van de sprite: zo ver naar rechts en omhoog, als deel van de straal (0,7 ≈ op de rand).
const CORNER := Vector2(0.7, -0.7)

var rank: int = 0
## Straal van de vijand (body_radius); de badge staat in zijn rechterbovenhoek.
var offset_y: float = 40.0


func _ready() -> void:
	top_level = true
	z_index = 90


func _process(_delta: float) -> void:
	var host: Node2D = get_parent() as Node2D
	if host == null:
		return
	global_position = host.global_position + CORNER * offset_y
	# Ronde 37 (Maik): top_level neemt de doorzichtigheid van de unit niet over. In een stofwolk is de
	# unit (bijna) onzichtbaar, dus de chevrons ook.
	modulate.a = host.modulate.a
	visible = host.visible
	queue_redraw()


func _draw() -> void:
	var k: float = GameCamera.ui_scale()
	if rank >= EnemyRank.MAX_RANK:
		var points: PackedVector2Array = PackedVector2Array()
		for i in 11:
			var r: float = (STAR_OUTER if i % 2 == 0 else STAR_INNER) * k
			points.append(Vector2.from_angle(-PI / 2.0 + TAU * float(i) / 10.0) * r)
		draw_polyline(points, ELITE_COLOR, WIDTH * k, true)
		return
	for i in clampi(rank, 0, EnemyRank.MAX_RANK - 1):
		var y: float = -float(i) * (CHEVRON_H + GAP) * k
		draw_polyline(PackedVector2Array([
			Vector2(-CHEVRON_W * k, y + CHEVRON_H * k),
			Vector2(0.0, y),
			Vector2(CHEVRON_W * k, y + CHEVRON_H * k),
		]), COLOR, WIDTH * k, true)
