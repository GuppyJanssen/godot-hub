extends BossBody
class_name FinalBoss
## FinalBoss – eindbaas 4 "alles in één" (archief: boss 4 = alles in één, bullet hell met fasen en
## uitwijkruimte). Ronde 34, voorstel Claude, nog bekijken (Open punten 11).
##
## Komt in de boss room als de wereld al op haar grootst is en je daar de hippie al versloeg
## (BossOrder.final_boss). Vier fasen, telkens als een kwart van zijn levens weg is:
##   fase 1  driehoek 1: zuur, magnetisch, licht   – ringen van kogels met een gat erin (daar ontwijk je)
##   fase 2  driehoek 2: kou, stroom, hitte        – draaiende spiraal met drie armen
##   fase 3  driehoek 3: zwaartekracht, phasing, straling – waaiers op de speler + langzame grote bollen
##   fase 4  alles door elkaar: de patronen wisselen elkaar af, elk schot een willekeurig element
## Tussen twee fasen is hij even niet te raken (fase-wissel, flits en geluid).
## De kogelkleur laat het element zien; onder de levensbalk staat ook in tekst welke elementen
## (kleur nooit als enige informatie, toegankelijkheid).
##
## SSoT rij boss_final (data_type boss): max_health, base_speed (draaien om het midden), base_damage
## (per kogel), boss_loot, boss_settings (allemaal keuze Claude, nog bekijken):
##   ring_bullets:20/ring_gap:4/ring_interval:1.6/spiral_arms:3/spiral_rate:0.09/spiral_turn:0.35/
##   fan_bullets:7/fan_angle:50/fan_interval:1.1/orb_interval:3/orb_size:2.2/orb_speed:140/
##   bullet_speed:260/bullet_range:1600/move_radius:320/phase_pause:1.5/contact_damage:25
##
## Ontwikkelaarsnotities:
## - Kogels zijn gewone vijandkogels (weapon_output.tscn, shooter_faction "boss") met het element als
##   damage_type, dus ze krijgen vanzelf de kogelkleur van dat element (bullet_sprite op damage_<type>).
## - Prestaties: hooguit MAX_BULLETS kogels van deze baas tegelijk (telt de groep "boss_final_bullets"
##   alleen bij het schieten, niet elk frame).
## - Zoals elke baas: levens niet bewaard (begint elke keer vol, Daan 6 dec), dood = RunState.mark_dead.

const ROW_ID := "boss_final"
const PHASES := [
	["acid", "magnetic", "light"],
	["cold", "electric", "heat"],
	["gravity", "phasing", "radiation"],
	["acid", "magnetic", "light", "cold", "electric", "heat", "gravity", "phasing", "radiation"],
]
const PHASE_NAMES := ["zuur, magnetisch, licht", "kou, stroom, hitte", "zwaartekracht, phasing, straling", "alles door elkaar"]
const MAX_BULLETS := 260
const BULLET_GROUP := &"boss_final_bullets"

var _phase: int = -1
var _pause_left: float = 0.0
var _ring_left: float = 1.0
var _spiral_left: float = 0.0
var _spiral_angle: float = 0.0
var _fan_left: float = 1.0
var _orb_left: float = 2.0
var _mix_pattern: int = 0
var _mix_left: float = 4.0
var _orbit: float = 0.0
var _center: Vector2 = Vector2.ZERO
var _phase_label: Label = null


func _init() -> void:
	setup_from(ROW_ID, 90.0)


func _ready() -> void:
	super._ready()
	if is_queued_for_deletion():
		return
	Discovery.note("boss", ROW_ID)
	_center = global_position
	set_texture(PlaceholderArt.placeholder_path("Bosses", "final_boss"), 200.0)
	_phase_label = Label.new()
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.custom_minimum_size = Vector2(420, 0)
	_phase_label.position = Vector2(-210, -body_radius - 70.0)
	_phase_label.add_theme_font_size_override("font_size", GameSettings.font_px(18))
	_phase_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_phase_label.add_theme_constant_override("outline_size", 5)
	add_child(_phase_label)
	_enter_phase(0)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	var wanted: int = clampi(floori((1.0 - current_health / maxf(1.0, max_health)) * 4.0), 0, 3)
	if wanted > _phase:
		_enter_phase(wanted)
	# Langzaam rond het midden draaien (ruimte om te ontwijken blijft aan de overkant).
	_orbit += delta * maxf(0.0, Ssot.get_number(ROW_ID, "base_speed", 90.0)) / maxf(60.0, setting("move_radius", 320.0))
	global_position = _center + Vector2(cos(_orbit), sin(_orbit) * 0.6) * setting("move_radius", 320.0)
	contact_damage(delta, setting("contact_damage", 25.0), body_radius + 20.0)
	if _pause_left > 0.0:
		_pause_left -= delta
		if _pause_left <= 0.0:
			invulnerable = false
		return
	match _phase:
		0:
			_tick_rings(delta, false)
		1:
			_tick_spiral(delta, false)
		2:
			_tick_fans(delta, false)
			_tick_orbs(delta, false)
		_:
			_tick_mix(delta)


func _enter_phase(phase: int) -> void:
	_phase = phase
	_pause_left = setting("phase_pause", 1.5) if phase > 0 else 0.6
	invulnerable = true
	_flash_left = 0.25
	if phase > 0:
		Sfx.play("boss_phase", global_position)
		GameCamera.shake(0.4 * GameSettings.flash())
	if is_instance_valid(_phase_label):
		_phase_label.text = tr("Fase %d/4: %s") % [phase + 1, tr(PHASE_NAMES[phase])]


func _element(mixed: bool, index: int) -> String:
	var list: Array = PHASES[_phase]
	if mixed:
		return str(list[randi() % list.size()])
	return str(list[posmod(index, list.size())])


# --- Patronen ---

func _tick_rings(delta: float, mixed: bool) -> void:
	_ring_left -= delta
	if _ring_left > 0.0:
		return
	_ring_left = setting("ring_interval", 1.6)
	var count: int = clampi(roundi(setting("ring_bullets", 20.0)), 4, 60)
	var gap: int = clampi(roundi(setting("ring_gap", 4.0)), 1, count - 2)
	var gap_start: int = randi() % count
	var turn: float = randf() * TAU
	var element: String = _element(mixed, randi())
	for i in count:
		if posmod(i - gap_start, count) < gap:
			continue  # het gat: daar kun je doorheen
		_fire(turn + TAU * float(i) / float(count), element, 1.0, 1.0)
	Sfx.play("boss_throw", global_position)


func _tick_spiral(delta: float, mixed: bool) -> void:
	_spiral_left -= delta
	if _spiral_left > 0.0:
		return
	_spiral_left = setting("spiral_rate", 0.09)
	var arms: int = clampi(roundi(setting("spiral_arms", 3.0)), 1, 8)
	_spiral_angle += setting("spiral_turn", 0.35)
	for a in arms:
		_fire(_spiral_angle + TAU * float(a) / float(arms), _element(mixed, a), 0.9, 1.0)


func _tick_fans(delta: float, mixed: bool) -> void:
	_fan_left -= delta
	if _fan_left > 0.0:
		return
	_fan_left = setting("fan_interval", 1.1)
	var player: Node2D = Game.active_player
	if not is_instance_valid(player):
		return
	var aim: float = (player.global_position - global_position).angle()
	var count: int = clampi(roundi(setting("fan_bullets", 7.0)), 1, 21)
	var spread: float = deg_to_rad(setting("fan_angle", 50.0))
	var element: String = _element(mixed, randi())
	for i in count:
		var t: float = 0.0 if count == 1 else float(i) / float(count - 1) - 0.5
		_fire(aim + t * spread, element, 1.15, 0.9)
	Sfx.play("boss_throw", global_position)


func _tick_orbs(delta: float, mixed: bool) -> void:
	_orb_left -= delta
	if _orb_left > 0.0:
		return
	_orb_left = setting("orb_interval", 3.0)
	var player: Node2D = Game.active_player
	if not is_instance_valid(player):
		return
	var aim: float = (player.global_position - global_position).angle()
	var speed_factor: float = setting("orb_speed", 140.0) / maxf(1.0, setting("bullet_speed", 260.0))
	_fire(aim, _element(mixed, randi()), speed_factor, setting("orb_size", 2.2), 2.0)


func _tick_mix(delta: float) -> void:
	_mix_left -= delta
	if _mix_left <= 0.0:
		_mix_left = 4.0
		_mix_pattern = (_mix_pattern + 1) % 3
	match _mix_pattern:
		0:
			_tick_rings(delta, true)
		1:
			_tick_spiral(delta, true)
		_:
			_tick_fans(delta, true)
	_tick_orbs(delta, true)


## Eén vijandkogel. speed_factor/size: t.o.v. bullet_speed en een gewone kogel; damage_mult op base_damage.
func _fire(angle: float, element: String, speed_factor: float, size: float, damage_mult: float = 1.0) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.get_node_count_in_group(BULLET_GROUP) >= MAX_BULLETS:
		return
	var packed: PackedScene = load(BULLET_SCENE) as PackedScene
	var parent: Node = tree.current_scene
	if packed == null or parent == null:
		return
	var bullet = packed.instantiate()
	bullet.from_enemy = true
	bullet.shooter_faction = BOSS_FACTION
	bullet.shooter_name = DeathCause.name_of(self)
	bullet.shooter_key = PlayLog.key_of(self)  # speellog (ronde 42)
	bullet.damage_type = element
	bullet.damage = maxf(0.0, Ssot.get_number(ROW_ID, "base_damage", 8.0)) * damage_mult
	bullet.size_scale = clampf(size, 0.3, 4.0)
	bullet.speed = setting("bullet_speed", 260.0) * speed_factor
	bullet.range_override = setting("bullet_range", 1600.0)
	bullet.global_rotation = angle
	bullet.global_position = global_position + Vector2.from_angle(angle) * (body_radius + 10.0)
	bullet.add_to_group(BULLET_GROUP)
	parent.add_child(bullet)


func on_death() -> void:
	var player: Node = Game.active_player
	if is_instance_valid(player) and player.has_method("win_run"):
		player.call_deferred("win_run")
