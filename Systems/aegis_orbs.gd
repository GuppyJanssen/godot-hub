extends Node2D
class_name AegisOrbs
## AegisOrbs – de skill Aegis (plan 29 nov met Daan; gebouwd ronde 31, 13 dec).
##   - Een paar schildjes cirkelen om het schip. Elk vangt één treffer op en laadt daarna weer op.
##   - Vijandkogels die een schildje raken verdwijnen. Explosies (kogels, mijnen) en stralen (pulsar) raken
##     de schildjes ook (Daan 13 dec): zo'n treffer kost één schildje en de speler krijgt dan niets.
##     Die plekken roepen absorbs(speler, van_waar) aan vóór player.take_damage.
##   - Hoger level: elke N-de kogel van de speler krijgt zelf een schildje (weapon_output.aegis_shield,
##     zie Player): die heft één vijandkogel op en vliegt dan zonder schildje door.
##
## Stats uit skill_milestones van skill_aegis (keuze Claude, nog bekijken):
##   aegis_orbs   aantal schildjes (0 = skill niet gekocht)
##   aegis_every  elke hoeveelste eigen kogel een schildje krijgt (0 = geen), plan: 25 = 8, 50 = 4, 75 = 2, 100 = 1
## special_settings op skill_aegis: "radius:70/spin:2.2/recharge:6/orb_size:14"
##   radius = afstand tot het schip, spin = draaisnelheid (rad/s), recharge = seconden tot een schildje terug is,
##   orb_size = straal van een schildje (raakt kogels binnen deze afstand).
##
## Ontwikkelaarsnotities:
## - Kind van de speler, top_level (draait niet mee met het schip). Alleen vijandkogels worden gecontroleerd
##   (groep projectiles met from_enemy), en alleen zolang er een schildje klaar is (prestaties).
## - static _instance: absorbs() werkt zonder de node te zoeken. Hooguit MAX_ORBS schildjes.

const ROW := "skill_aegis"
const MAX_ORBS := 8
const DEFAULTS := {"radius": 70.0, "spin": 2.2, "recharge": 6.0, "orb_size": 14.0}
const LIMITS := {"radius": [20.0, 400.0], "spin": [0.0, 20.0], "recharge": [0.2, 120.0], "orb_size": [4.0, 60.0]}
const READY_COLOR := Color(0.45, 0.85, 1.0, 0.9)
const EMPTY_COLOR := Color(0.45, 0.85, 1.0, 0.2)

static var _instance: AegisOrbs = null

var _player: Node2D = null
var _angle: float = 0.0
## Per schildje: tijd (ms) waarop het weer klaar is. 0 = klaar.
var _ready_at: Array = []


static func attach(player: Node2D) -> void:
	if player == null or player.has_node("AegisOrbs"):
		return
	var orbs := AegisOrbs.new()
	orbs.name = "AegisOrbs"
	orbs._player = player
	player.add_child(orbs)


static func setting(key: String) -> float:
	var out: float = float(DEFAULTS.get(key, 0.0))
	for part in Ssot.get_text(ROW, "special_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			out = kv[1].strip_edges().to_float()
	var limits: Array = LIMITS.get(key, [0.0, 100000.0])
	return clampf(out, float(limits[0]), float(limits[1]))


## Een explosie of straal raakt de speler vanaf 'from'. Is er een schildje klaar, dan vangt dat hem op:
## true = geen schade doen. Kiest het klare schildje dat het dichtst bij 'from' staat.
static func absorbs(player: Node, from: Vector2) -> bool:
	if not is_instance_valid(_instance) or player != _instance._player:
		return false
	return _instance._use_orb_near(from)


func _ready() -> void:
	top_level = true
	z_index = 40
	_instance = self
	add_to_group("carried_saveable")
	RunState.restore_carried(self)


# --- Meegenomen toestand (RunState, ronde 32): oplaadtijd per schildje, als resterende seconden ---
func carried_id() -> String:
	return "aegis"


func carried_state() -> Dictionary:
	var now: int = Time.get_ticks_msec()
	var left: Array = []
	for t in _ready_at:
		left.append(maxf(0.0, (int(t) - now) / 1000.0) if t != null else 0.0)
	return {"left": left}


func apply_carried_state(data: Dictionary) -> void:
	var left: Array = SaveSystem.array_or_empty(data.get("left"))
	var now: int = Time.get_ticks_msec()
	_ready_at.clear()
	for i in mini(left.size(), MAX_ORBS):
		_ready_at.append(now + roundi(clampf(SaveSystem._safe_float(left[i]), 0.0, setting("recharge")) * 1000.0))


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _count() -> int:
	return clampi(roundi(Mods.flat_total("aegis_orbs")), 0, MAX_ORBS)


func _orb_position(index: int, count: int) -> Vector2:
	return _player.global_position + Vector2.from_angle(_angle + TAU * index / float(maxi(1, count))) * setting("radius")


func _physics_process(delta: float) -> void:
	var count: int = _count()
	if count <= 0 or not is_instance_valid(_player):
		if not _ready_at.is_empty():
			_ready_at.clear()
			queue_redraw()
		return
	_ready_at.resize(count)
	for i in count:
		if _ready_at[i] == null:
			_ready_at[i] = 0
	global_position = Vector2.ZERO
	_angle = fmod(_angle + setting("spin") * delta, TAU)
	var now: int = Time.get_ticks_msec()
	var size: float = setting("orb_size")
	for i in count:
		if int(_ready_at[i]) > now:
			continue
		var at: Vector2 = _orb_position(i, count)
		for node in SpatialGrid.near(get_tree(), &"projectiles", at, size + 6.0):
			if not is_instance_valid(node) or not node is Node2D or node.is_queued_for_deletion() or node.get("from_enemy") != true:
				continue
			if (node as Node2D).global_position.distance_to(at) <= size + 6.0:
				node.queue_free()
				_spend(i, at)
				break
	queue_redraw()


func _use_orb_near(from: Vector2) -> bool:
	var count: int = _count()
	if count <= 0 or _ready_at.size() < count:
		return false
	var now: int = Time.get_ticks_msec()
	var best: int = -1
	var best_d: float = INF
	for i in count:
		if int(_ready_at[i]) > now:
			continue
		var d: float = _orb_position(i, count).distance_to(from)
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return false
	_spend(best, _orb_position(best, count))
	return true


func _spend(index: int, at: Vector2) -> void:
	_ready_at[index] = Time.get_ticks_msec() + roundi(setting("recharge") * 1000.0)
	Sfx.play("aegis_block", at)


func _draw() -> void:
	var count: int = _count()
	if count <= 0 or not is_instance_valid(_player) or _ready_at.size() < count:
		return
	var now: int = Time.get_ticks_msec()
	var size: float = setting("orb_size")
	for i in count:
		var at: Vector2 = _orb_position(i, count)
		if int(_ready_at[i]) <= now:
			draw_circle(at, size, Color(READY_COLOR, 0.25))
			draw_arc(at, size, 0.0, TAU, 20, READY_COLOR, 2.0)
		else:
			draw_arc(at, size, 0.0, TAU, 20, EMPTY_COLOR, 1.0)
