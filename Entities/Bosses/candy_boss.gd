extends BossBody
class_name CandyBoss
## CandyBoss – rode snoepjes-miniboss (Daan 12 dec; geen merkfiguur, gewoon een rood snoepje) in een
## speciale kamer (CandyRoom). Roept "You get in the bowl!" en wil dat je in de grote schaal in het
## midden gaat: dichtbij de schaal trekt hij je erin, in de schaal krijg je schade. Hij stuitert rond en
## schiet snoepjes (rond, alle kleuren). Verslagen: loot en een skill token (SkillToken).
##
## SSoT rij boss_candy: max_health, base_speed, base_damage (per snoepje), boss_loot, boss_settings
## "shot_interval:0.9/burst:5/candy_speed:420/candy_range:800/bowl_radius:220/bowl_pull:500/
## bowl_reach:520/bowl_dps:12/shout_interval:6/contact_damage:15" (keuze Claude, nog bekijken).

const ROW_ID := "boss_candy"
const SHOUT := "You get in the bowl!"
var bowl_center: Vector2 = Vector2.ZERO
## Eindbaas in de boss room (BossOrder, driehoek 2): verslaan = run gewonnen.
var final_boss: bool = false
var _shot_left: float = 2.0
var _shout_left: float = 0.5
var _shout_show: float = 0.0
var _dir: Vector2 = Vector2.RIGHT
var _bowl_tick: float = 0.0


func _init() -> void:
	setup_from(ROW_ID, 55.0)


func _ready() -> void:
	super._ready()
	if is_queued_for_deletion():
		return
	Discovery.note("boss", ROW_ID)  # bestiary (ronde 32)
	set_texture(PlaceholderArt.placeholder_path("Bosses", "candy_red"), 120.0)
	_dir = Vector2.from_angle(randf() * TAU)


func _physics_process(delta: float) -> void:
	var player: Node2D = Game.active_player
	if not is_instance_valid(player):
		return
	velocity = _dir * Ssot.get_number(row, "base_speed", 160.0)
	move_and_slide()
	var room_size: Vector2 = RoomBounds.size()
	var m: float = body_radius + 40.0
	if global_position.x < m or global_position.x > room_size.x - m:
		_dir.x = -_dir.x
	if global_position.y < m or global_position.y > room_size.y - m:
		_dir.y = -_dir.y
	global_position = global_position.clamp(Vector2(m, m), room_size - Vector2(m, m))
	contact_damage(delta, setting("contact_damage", 15.0), body_radius + 30.0)
	_pull_into_bowl(player, delta)
	# Schieten: een salvo snoepjes in een waaiertje naar de speler.
	_shot_left -= delta
	if _shot_left <= 0.0:
		_shot_left = setting("shot_interval", 0.9) * maxf(1.0, setting("burst", 5.0)) * 0.5
		var burst: int = clampi(roundi(setting("burst", 5.0)), 1, 12)
		for i in burst:
			var spread: float = deg_to_rad(8.0) * (float(i) - float(burst - 1) / 2.0)
			var aim: Vector2 = global_position + (player.global_position - global_position).rotated(spread)
			throw("boss_candy", aim, setting("candy_speed", 420.0), Ssot.get_number(row, "base_damage", 6.0),
					setting("candy_range", 800.0), 0.6)
		Sfx.play("candy_shoot", global_position)
	_shout_left -= delta
	_shout_show -= delta
	if _shout_left <= 0.0:
		_shout_left = setting("shout_interval", 6.0)
		_shout_show = 2.0
		Sfx.play("candy_shout", global_position)


## Dichtbij de schaal word je erin getrokken; in de schaal krijg je schade over tijd.
func _pull_into_bowl(player: Node2D, delta: float) -> void:
	var to_bowl: Vector2 = bowl_center - player.global_position
	var d: float = to_bowl.length()
	if d < setting("bowl_reach", 520.0) and "velocity" in player and d > 5.0:
		player.velocity += to_bowl.normalized() * setting("bowl_pull", 500.0) * delta
	if d < setting("bowl_radius", 220.0):
		_bowl_tick -= delta
		if _bowl_tick <= 0.0:
			_bowl_tick = 0.5
			DeathCause.note(player, tr("de snoepschaal"))
			player.take_damage(DamageCalc.scaled(setting("bowl_dps", 12.0) * 0.5, "physical", player))


func _draw() -> void:
	super._draw()
	if _shout_show > 0.0:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(-130, -body_radius - 46), tr(SHOUT), HORIZONTAL_ALIGNMENT_CENTER, 260, 24, Color(1, 0.9, 0.9))


func on_death() -> void:
	if not final_boss:
		return
	var player: Node = Game.active_player
	if is_instance_valid(player) and player.has_method("win_run"):
		player.call_deferred("win_run")
