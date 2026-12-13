extends StaticBody2D
class_name EventBeacon
## EventBeacon – baken voor de klus "zoek en vernietig" (RoomEvents, ronde 34). Botst op laag 2 (zoals
## asteroïden), zit in groep "neutrals" zodat kogels hem raken. Kapot = weg (de klus telt mee).
## Placeholder-plaatje: Sprites Models/Placeholders/Neutral/event_beacon.png (ingekleurd met de factiekleur).

const RADIUS := 34.0

var health: float = 120.0
## Factiekleur (de factie van de kamer); de vorm en ring blijven hetzelfde.
var tint: Color = Color.WHITE
var _max: float = 120.0
var _flash: float = 0.0


func _ready() -> void:
	_max = maxf(1.0, health)
	collision_layer = 2
	collision_mask = 0
	add_to_group("neutrals")
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	var path: String = PlaceholderArt.placeholder_path("Neutral", "event_beacon")
	if path != "":
		var s := Sprite2D.new()
		s.texture = load(path) as Texture2D
		s.modulate = tint
		add_child(s)


func take_damage(amount: float, _flash_on: bool = true, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0.0 or is_queued_for_deletion():
		return
	health -= amount
	_flash = 0.08
	Sfx.play("hit_armor", global_position)
	if health <= 0.0:
		Sfx.play("explosion_small", global_position)
		queue_free()
	queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		modulate = Color(2, 2, 2) if _flash > 0.0 else Color.WHITE


func _draw() -> void:
	# Levensbalk en een ring (ook zonder plaatje te zien).
	draw_arc(Vector2.ZERO, RADIUS + 6.0, 0.0, TAU, 32, Color(1.0, 0.4, 0.3), 2.0)
	draw_rect(Rect2(Vector2(-30, -RADIUS - 18), Vector2(60, 6)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(Vector2(-30, -RADIUS - 18), Vector2(60.0 * clampf(health / _max, 0.0, 1.0), 6)), Color(1.0, 0.4, 0.3))
