extends Node2D
class_name CandyBowl
## De grote snoepschaal in het midden van de CandyRoom (alleen een tekening; het trekken en de schade
## doet CandyBoss). Verdwijnt als de miniboss verslagen is. Plaatje: Placeholders/Bosses/candy_bowl.png.

var _texture: Texture2D = null


func _ready() -> void:
	z_index = -5
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Bosses", "candy_bowl"))


func _process(_delta: float) -> void:
	if get_tree().get_node_count_in_group("bosses") == 0:
		queue_free()


func _draw() -> void:
	var r: float = BossBody.row_setting(CandyBoss.ROW_ID, "bowl_radius", 220.0)
	if _texture != null:
		var k: float = r * 2.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
	else:
		draw_circle(Vector2.ZERO, r, Color(0.85, 0.85, 0.95, 0.5))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(1, 1, 1, 0.8), 6.0)
