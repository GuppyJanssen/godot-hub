extends Node2D
class_name AcidGlob
## AcidGlob – een klodder zuur van de koningin (ronde 37, fase 3). Vliegt naar de plek waar je was en
## laat daar een zuurwolk achter (CorrosiveCloud). Raakt hij onderweg de speler, dan meteen.
## Instellingen: world/special_settings queen_spit_speed:520 / queen_spit_radius:110 / queen_spit_dps:14 /
##   queen_spit_seconds:3 (keuze Claude, nog bekijken). Door de code getekend (geen sprite nodig).

var _target: Vector2 = Vector2.ZERO
var _speed: float = 520.0
var _life: float = 3.0


static func spit(from: Node2D, at: Vector2) -> void:
	var room: Node = from.get_parent()
	if room == null:
		return
	var glob := AcidGlob.new()
	glob._target = at
	glob._speed = QueenBrain.s("queen_spit_speed", 520.0, 50.0, 3000.0)
	room.add_child(glob)
	glob.global_position = from.global_position
	Sfx.play("queen_spit", from.global_position)


func _physics_process(delta: float) -> void:
	_life -= delta
	var to: Vector2 = _target - global_position
	global_position += to.limit_length(_speed * delta)
	var player: Node2D = Game.active_player
	if to.length() < 8.0 or _life <= 0.0 or (is_instance_valid(player) and player.global_position.distance_to(global_position) < 40.0):
		_burst()
	queue_redraw()


func _burst() -> void:
	var room: Node = get_parent()
	if room != null:
		CorrosiveCloud.spawn(room, global_position, QueenBrain.s("queen_spit_seconds", 3.0, 0.2, 30.0),
			QueenBrain.s("queen_spit_radius", 110.0, 10.0, 600.0), QueenBrain.s("queen_spit_dps", 14.0, 0.0, 500.0))
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 12.0, Color(0.55, 1.0, 0.25, 0.9))
	draw_circle(Vector2(-3, -3), 5.0, Color(0.85, 1.0, 0.6, 0.9))
