extends Node2D
class_name RankBadge
## RankBadge – chevrons boven een commando met een rang (Daan, 5 dec). Zie EnemyRank.
## 1-3 chevrons voor rang 1-3, een ster voor elite. Draait niet mee met de vijand (top_level) en
## blijft even groot op het scherm (GameCamera.ui_scale). Alleen uiterlijk, geen balans.

const COLOR := Color(1.0, 0.85, 0.3, 0.95)
const ELITE_COLOR := Color(1.0, 0.45, 0.25, 1.0)
const WIDTH := 2.0
const CHEVRON_W := 7.0
const CHEVRON_H := 4.0
const GAP := 4.0

var rank: int = 0
## Hoe ver boven het midden van de vijand (zijn body_radius + wat ruimte).
var offset_y: float = 40.0


func _ready() -> void:
	top_level = true
	z_index = 90


func _process(_delta: float) -> void:
	var host: Node2D = get_parent() as Node2D
	if host == null:
		return
	global_position = host.global_position + Vector2(0.0, -offset_y)
	queue_redraw()


func _draw() -> void:
	var k: float = GameCamera.ui_scale()
	if rank >= EnemyRank.MAX_RANK:
		var points: PackedVector2Array = PackedVector2Array()
		for i in 11:
			var r: float = (8.0 if i % 2 == 0 else 3.5) * k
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
