extends Area2D
class_name SanctuaryFountain
## SanctuaryFountain – de "fontein" op de Engelenplaneet (SanctuaryRoom): een zeshoekig platform met een
## pulserende lichtzuil, door de code getekend (geen sprite nodig; Maik mag er later een maken).
## Vlieg erdoorheen: alle vloeken weg (CurseTeleport.clear_all), met geluid "cleanse" en een korte
## lichtflits. Zonder vloek gebeurt er niets (wel het licht).

const RADIUS := 90.0
var _time: float = 0.0
var _burst: float = 0.0
static var _healed_seed: int = -1


func _ready() -> void:
	z_index = -5
	collision_layer = 0
	collision_mask = 0xFFFF  # alle lagen; hieronder alleen de speler (groep "player") doorlaten
	monitorable = false
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_area_entered)


func _on_area_entered(other: Node) -> void:
	if other == null or not (other.is_in_group("player") or other == Game.active_player):
		return
	var cleansed: bool = CurseTeleport.clear_all()
	# Ronde 37 (Daan): de Engelenplaneet herstelt ook alles (levens, schild, energie). Eén keer per run
	# (keuze Claude, nog bekijken), anders is heen en weer vliegen gratis genezen.
	var healed: bool = false
	if _healed_seed != RunState.run_seed and other == Game.active_player or (other.is_in_group("player") and _healed_seed != RunState.run_seed):
		var ship: Node = Game.active_player
		if is_instance_valid(ship) and ship.has_method("full_repair"):
			ship.full_repair()
			_healed_seed = RunState.run_seed
			healed = true
	if cleansed or healed:
		Sfx.play_ui("cleanse")
		_burst = 1.0


func _process(delta: float) -> void:
	_time += delta
	_burst = maxf(0.0, _burst - delta)
	queue_redraw()


func _draw() -> void:
	# Platform: zeshoek met rand.
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(Vector2.from_angle(PI / 6.0 + i * PI / 3.0) * RADIUS)
	draw_colored_polygon(pts, Color(0.12, 0.14, 0.22, 0.9))
	pts.append(pts[0])
	draw_polyline(pts, Color(0.95, 0.85, 0.5), 4.0)
	# Lichtzuil: lagen die zacht pulseren, bij opheffen even feller.
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.0)
	for k in 5:
		var r: float = RADIUS * (0.75 - k * 0.13)
		var a: float = (0.10 + 0.05 * pulse + 0.4 * _burst) * (1.0 + k * 0.4)
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.95, 0.75, clampf(a, 0.0, 1.0)))
	# Opstijgende lichtdeeltjes.
	for i in 8:
		var phase: float = fmod(_time * 0.6 + i * 0.125, 1.0)
		var x: float = sin(i * 2.1 + _time) * RADIUS * 0.45
		draw_circle(Vector2(x, -phase * RADIUS * 1.6), 3.0, Color(1, 1, 0.9, 1.0 - phase))
