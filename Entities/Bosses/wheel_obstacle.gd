extends Node2D
class_name WheelObstacle
## WheelObstacle – een los wiel (of de kapotte auto) van de hippie-baas: rolt door de kamer, stuitert
## tegen de randen en doet contactschade aan de speler (Daan 12 dec: "de wielen moet je ontwijken").
## Wordt niet onthouden: de boss room begint elke keer opnieuw.

var velocity: Vector2 = Vector2.ZERO
var damage: float = 15.0
var radius: float = 26.0
var sprite_name: String = "hippie_wheel"
var _contact_left: float = 0.0
var _texture: Texture2D = null
const ROLL_FRICTION := 15.0
const MIN_ROLL_SPEED := 90.0


func _ready() -> void:
	add_to_group("boss_obstacles")
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Bosses", sprite_name))


func _physics_process(delta: float) -> void:
	if velocity != Vector2.ZERO:
		position += velocity * delta
		var room_size: Vector2 = RoomBounds.size()
		if position.x < radius or position.x > room_size.x - radius:
			velocity.x = -velocity.x
		if position.y < radius or position.y > room_size.y - radius:
			velocity.y = -velocity.y
		position = position.clamp(Vector2(radius, radius), room_size - Vector2(radius, radius))
		if velocity.length() > MIN_ROLL_SPEED:
			velocity = velocity.move_toward(velocity.normalized() * MIN_ROLL_SPEED, ROLL_FRICTION * delta)
		rotation += velocity.length() / maxf(1.0, radius) * delta
	_contact_left -= delta
	var player: Node2D = Game.active_player
	if _contact_left <= 0.0 and is_instance_valid(player) and player.global_position.distance_to(global_position) <= radius + 30.0:
		_contact_left = 1.0
		DeathCause.note(player, tr("een los wiel van de hippie-auto"))
		player.take_damage(DamageCalc.scaled(damage, "physical", player))
		if "velocity" in player:
			player.velocity += (player.global_position - global_position).normalized() * 500.0
	queue_redraw()


func _draw() -> void:
	if _texture != null:
		var k: float = radius * 2.0 / maxf(1.0, float(maxi(_texture.get_width(), _texture.get_height())))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
	else:
		draw_circle(Vector2.ZERO, radius, Color(0.12, 0.12, 0.12))
		draw_circle(Vector2.ZERO, radius * 0.45, Color(0.6, 0.6, 0.6))
