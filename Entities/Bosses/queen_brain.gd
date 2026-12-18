extends Node
class_name QueenBrain
## QueenBrain – drie fasen voor de alien-koningin (ronde 37, Daan). Hangt als kind onder de koningin
## (een gewone unit, test_body met unit_type "queen"); haar eigen AI blijft werken, dit stuurt bij.
##   Fase 1 (levens > queen_phase2 van max): zelf aanvallen. Ze jaagt (eigen AI) en doet om de
##           queen_charge_every seconden een uitval naar je toe.
##   Fase 2 (tot queen_phase3): trekt zich terug in het nest en roept om de queen_wave_every seconden
##           queen_wave_size aliens op (hooguit queen_max_alive tegelijk).
##   Fase 3: achtervolgt je sneller (× queen_rage_speed) en spuugt zuur (AcidGlob) om de
##           queen_spit_every seconden.
## Instellingen: world/special_settings (keuze Claude, nog bekijken):
##   queen_phase2:0.66 / queen_phase3:0.33 / queen_charge_every:4 / queen_charge_speed:700 /
##   queen_wave_every:6 / queen_wave_size:3 / queen_max_alive:8 / queen_rage_speed:1.35 / queen_spit_every:2.2
##
## Ontwikkelaarsnotities:
## - Geen groepsscans per frame: opgeroepen aliens houdt hij zelf bij (_spawned), en die lijst wordt
##   alleen bij een nieuwe golf opgeschoond.
## - Terugtrekken: de positie schuift zelf naar het nest (de eigen besturing van de unit zou haar
##   anders weer naar de speler sturen). Daarbij geen botsing nodig: het nest is altijd open (CaveLayout).
## - Geluid: queen_roar (nieuwe fase), queen_spit; placeholders voor Karel.

const UNIT_SCENE := "res://Entities/Objects/test_body.tscn"

var nest: Vector2 = Vector2.ZERO
var _queen: Node2D = null
var _phase: int = 1
var _timer: float = 2.0
var _spawned: Array = []
var _base_speed: float = 0.0


static func s(key: String, fallback: float, lo: float = 0.0, hi: float = 10000.0) -> float:
	return RowSettings.number("world", key, fallback, lo, hi)


func _ready() -> void:
	_queen = get_parent() as Node2D
	if _queen == null:
		queue_free()
		return
	if nest == Vector2.ZERO:
		nest = _queen.global_position
	_base_speed = float(_queen.get("movement_speed"))


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_queen) or get_tree().paused:
		return
	var hp: float = float(_queen.get("current_health"))
	var top: float = maxf(1.0, float(_queen.get("max_health")))
	if hp <= 0.0:
		return
	var share: float = hp / top
	var want: int = 1
	if share <= s("queen_phase3", 0.33, 0.0, 1.0):
		want = 3
	elif share <= s("queen_phase2", 0.66, 0.0, 1.0):
		want = 2
	if want != _phase:
		_enter(want)
	_timer -= delta
	var player: Node2D = Game.active_player
	match _phase:
		1:
			if _timer <= 0.0 and is_instance_valid(player):
				_timer = s("queen_charge_every", 4.0, 0.5, 60.0)
				var dir: Vector2 = (player.global_position - _queen.global_position).normalized()
				_queen.set("velocity", dir * s("queen_charge_speed", 700.0, 0.0, 3000.0))
		2:
			# Terug naar het nest en daar blijven.
			var to_nest: Vector2 = nest - _queen.global_position
			if to_nest.length() > 20.0:
				_queen.global_position += to_nest.limit_length(_base_speed * 1.5 * delta)
			_queen.set("velocity", Vector2.ZERO)
			if _timer <= 0.0:
				_timer = s("queen_wave_every", 6.0, 0.5, 60.0)
				_wave()
		3:
			if _timer <= 0.0 and is_instance_valid(player):
				_timer = s("queen_spit_every", 2.2, 0.3, 30.0)
				AcidGlob.spit(_queen, player.global_position)


func _enter(phase: int) -> void:
	_phase = phase
	_timer = 0.5
	Sfx.play("queen_roar", _queen.global_position)
	GameCamera.shake(0.25 * GameSettings.flash())
	_queen.set("movement_speed", _base_speed * (s("queen_rage_speed", 1.35, 0.5, 5.0) if phase == 3 else 1.0))
	if _queen.has_method("on_alarm"):
		_queen.on_alarm()


## Een golf aliens rond het nest (aanvallend, niet schuw).
func _wave() -> void:
	var alive: Array = []
	for u in _spawned:
		if is_instance_valid(u) and not u.is_queued_for_deletion():
			alive.append(u)
	_spawned = alive
	var room: Node = _queen.get_parent()
	var room_cap: int = roundi(s("queen_max_alive", 8.0, 0.0, 50.0))
	for i in roundi(s("queen_wave_size", 3.0, 0.0, 20.0)):
		if _spawned.size() >= room_cap:
			break
		var unit: Node2D = spawn_alien(room, nest + Vector2.from_angle(randf() * TAU) * randf_range(80.0, 200.0), "queen_spawn_%d" % Time.get_ticks_usec())
		if unit != null:
			_spawned.append(unit)


## Een aanvallende kleine alien (ook gebruikt door AlienEgg). Na add_child, zodat de sheet het gedrag
## niet terugzet op "schuw".
static func spawn_alien(room: Node, at: Vector2, unit_name: String) -> Node2D:
	if room == null:
		return null
	var packed: PackedScene = load(UNIT_SCENE) as PackedScene
	if packed == null:
		return null
	var unit: Node2D = packed.instantiate() as Node2D
	unit.set("faction", TargetPicker.WILD_FACTION)
	unit.set("unit_type", "light")
	unit.name = unit_name
	unit.position = at
	room.add_child(unit)
	unit.set("behavior_agro", "chase")
	if unit.has_method("on_alarm"):
		unit.on_alarm()
	return unit
