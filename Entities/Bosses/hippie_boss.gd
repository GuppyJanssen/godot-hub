extends BossBody
class_name HippieBoss
## HippieBoss – placeholder-eindbaas in de boss room (Daan 12 dec, Karels versie).
## Fase 1 "auto": de hippie zit in zijn autootje (Aixam e-Truck) en is niet te raken. Hij rijdt rond en
##   gooit blikjes bier en joints, sneller als je dichtbij bent. Schiet je op de auto, dan raakt het
##   een wiel; is een wiel kapot, dan valt het eraf en rolt het als obstakel door de kamer (ontwijken,
##   doet contactschade). Na 4 wielen rijdt de auto niet meer.
## Fase 2 "uit": hij stapt uit, nu is hij te raken. Hij loopt op je af en gooit. Na sleep_after blikjes
##   valt hij even in slaap (dubbele schade). Mag op Tom lijken (vriend, vindt het grappig).
## Nu in alle seeds (placeholder); later ander uiterlijk, eventueel als easter egg in één seed.
##
## SSoT rij boss_hippie: max_health (de hippie zelf), base_speed (lopen), base_damage (per blikje),
## boss_loot, boss_settings "wheel_health:150/car_speed:240/wheels:4/throw_interval:1.4/
## throw_interval_close:0.6/close_distance:450/sleep_after:6/sleep_seconds:3/contact_damage:20/
## wheel_damage:15/can_speed:520/can_range:900" (keuze Claude, nog bekijken).

const ROW_ID := "boss_hippie"
var _phase: String = "car"
var _wheels_left: int = 4
var _wheel_hp: float = 150.0
var _throw_left: float = 1.5
var _thrown: int = 0
var _sleep_left: float = 0.0
var _dir: Vector2 = Vector2.from_angle(0.7)


func _init() -> void:
	setup_from(ROW_ID, 70.0)


func _ready() -> void:
	super._ready()
	if is_queued_for_deletion():
		return
	Discovery.note("boss", ROW_ID)  # bestiary (ronde 32)
	_wheels_left = clampi(roundi(setting("wheels", 4.0)), 1, 8)
	_wheel_hp = setting("wheel_health", 150.0)
	invulnerable = true
	set_texture(PlaceholderArt.placeholder_path("Bosses", "hippie_car"), 150.0)
	_dir = Vector2.from_angle(randf() * TAU)


func on_blocked_hit(amount: float) -> void:
	if _phase != "car":
		return
	_wheel_hp -= amount
	if _wheel_hp > 0.0:
		return
	_wheels_left -= 1
	_wheel_hp = setting("wheel_health", 150.0)
	_drop_wheel()
	if _wheels_left <= 0:
		_get_out()


func _drop_wheel() -> void:
	var wheel := WheelObstacle.new()
	wheel.damage = setting("wheel_damage", 15.0)
	wheel.velocity = Vector2.from_angle(randf() * TAU) * 260.0
	wheel.position = global_position + Vector2.from_angle(randf() * TAU) * 60.0
	get_parent().call_deferred("add_child", wheel)
	Sfx.play("boss_wheel_off", global_position)


func _get_out() -> void:
	_phase = "out"
	invulnerable = false
	# De kapotte auto blijft staan als obstakel.
	var wreck := WheelObstacle.new()
	wreck.damage = setting("wheel_damage", 15.0)
	wreck.radius = 70.0
	wreck.sprite_name = "hippie_car_wreck"
	wreck.velocity = Vector2.ZERO
	wreck.position = global_position
	get_parent().call_deferred("add_child", wreck)
	global_position += Vector2(0, 140)
	body_radius = 45.0
	set_texture(PlaceholderArt.placeholder_path("Bosses", "hippie"), 110.0)
	Sfx.play("boss_get_out", global_position)


## Verslagen: de run is gewonnen (eindscherm, bossoverwinning).
func on_death() -> void:
	var player: Node = Game.active_player
	if is_instance_valid(player) and player.has_method("win_run"):
		player.call_deferred("win_run")


func damage_factor() -> float:
	return 2.0 if _sleep_left > 0.0 else 1.0


func _physics_process(delta: float) -> void:
	var player: Node2D = Game.active_player
	if not is_instance_valid(player):
		return
	var to_player: Vector2 = player.global_position - global_position
	if _sleep_left > 0.0:
		_sleep_left -= delta
		return
	if _phase == "car":
		# Rondrijden en tegen de randen stuiteren; minder wielen = langzamer.
		var speed: float = setting("car_speed", 240.0) * (0.5 + 0.5 * float(_wheels_left) / 4.0)
		velocity = _dir * speed
		move_and_slide()
		var room_size: Vector2 = RoomBounds.size()
		var m: float = body_radius + 40.0
		if global_position.x < m or global_position.x > room_size.x - m:
			_dir.x = -_dir.x
		if global_position.y < m or global_position.y > room_size.y - m:
			_dir.y = -_dir.y
		global_position = global_position.clamp(Vector2(m, m), room_size - Vector2(m, m))
		rotation = _dir.angle()
	else:
		velocity = to_player.normalized() * Ssot.get_number(row, "base_speed", 90.0)
		move_and_slide()
		RoomBounds.apply(self, body_radius, true)
		rotation = 0.0
	contact_damage(delta, setting("contact_damage", 20.0), body_radius + 30.0)
	# Gooien: sneller als je dichtbij bent (Karel).
	_throw_left -= delta
	if _throw_left <= 0.0:
		var close: float = clampf(1.0 - to_player.length() / maxf(1.0, setting("close_distance", 450.0)), 0.0, 1.0)
		_throw_left = lerpf(setting("throw_interval", 1.4), setting("throw_interval_close", 0.6), close)
		var sprite_id: String = "boss_joint" if _thrown % 3 == 2 else "boss_can"
		throw(sprite_id, player.global_position, setting("can_speed", 520.0),
				Ssot.get_number(row, "base_damage", 10.0), setting("can_range", 900.0))
		Sfx.play("boss_throw", global_position)
		_thrown += 1
		if _phase == "out" and _thrown % maxi(1, roundi(setting("sleep_after", 6.0))) == 0:
			_sleep_left = setting("sleep_seconds", 3.0)
			Sfx.play("boss_sleep", global_position)


func _draw() -> void:
	super._draw()
	# Wielen-teller (auto) of Zzz (slapend).
	var font: Font = ThemeDB.fallback_font
	if _phase == "car":
		for i in 4:
			var at := Vector2(-36.0 + 24.0 * i, -body_radius - 44.0).rotated(-rotation)
			draw_circle(at, 8.0, Color(0.15, 0.15, 0.15) if i < _wheels_left else Color(0.4, 0.4, 0.4, 0.3))
	elif _sleep_left > 0.0:
		draw_string(font, Vector2(-20, -body_radius - 40), "Zzz", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.8, 0.9, 1.0))
