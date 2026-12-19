extends Node2D
class_name HqHack
## HqHack – een gesloopt HQ hacken (archief: "HQ slopen, dan binnen een straal blijven tot een balk vol
## is; balk loopt langzaam terug als je weggaat. Beloning: factie-info"). Ronde 34, voorstel Claude.
##
## - Blijf binnen 'range' pixels van het wrak: de balk loopt in 'time' seconden vol.
## - Ga je weg, dan loopt hij terug met 'decay' × de opbouwsnelheid (0,5 = half zo snel).
## - Vol: de factie is gescand (bestiary, zoals een wrakscan) en er valt loot_factor × de factie-loot
##   van een HQ. Daarna verdwijnt de zone (RunState room change hq_hacked).
##
## SSoT rij hq_hack (data_type settings), special_settings "range:250/time:8/decay:0.5/loot_factor:2"
## (keuze Claude, nog bekijken).
##
## Ontwikkelaarsnotities:
## - Kijkt elke CHECK_SECONDS naar de afstand tot de speler (geen per-frame-zoekwerk).
## - Voortgang staat in RunState (room change hq_hack_progress), dus hij blijft na een kamerwissel en
##   na Continue staan.

const ROW := "hq_hack"
const CHECK_SECONDS := 0.1
const PROGRESS_KEY := "hq_hack_progress"
const BAR_SIZE := Vector2(220, 14)

var faction: String = ""
var ring: int = 0
var room: int = 0
var _progress: float = 0.0
var _check_left: float = 0.0
var _inside: bool = false
var _done: bool = false
var _label: Label = null


static func spawn(parent: Node, at_ring: int, at_room: int, for_faction: String, at: Vector2, deferred: bool = false) -> void:
	if parent == null or parent.get_node_or_null("HqHack") != null:
		return
	var zone := HqHack.new()
	zone.name = "HqHack"
	zone.faction = for_faction
	zone.ring = at_ring
	zone.room = at_room
	zone.position = at
	if deferred:
		parent.call_deferred("add_child", zone)
	else:
		parent.add_child(zone)


func _ready() -> void:
	z_index = 5
	_progress = clampf(SaveSystem._safe_float(RunState.get_room_change(ring, room, PROGRESS_KEY, 0.0)), 0.0, 1.0)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(320, 0)
	_label.position = Vector2(-160, -_range() - 56.0)
	_label.add_theme_font_size_override("font_size", GameSettings.font_px(18))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)
	_update_label()


func _range() -> float:
	return RowSettings.number(ROW, "range", 250.0, 50.0, 1000.0)


func _process(delta: float) -> void:
	if _done:
		return
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		var player: Node2D = Game.active_player
		var was_inside: bool = _inside
		_inside = is_instance_valid(player) and player.global_position.distance_to(global_position) <= _range()
		if _inside != was_inside:
			queue_redraw()
			if _inside:
				Sfx.play("hq_hack_tick", global_position)
	var speed: float = 1.0 / RowSettings.number(ROW, "time", 8.0, 0.5, 120.0)
	var before: float = _progress
	if _inside:
		_progress = minf(1.0, _progress + speed * delta)
	else:
		_progress = maxf(0.0, _progress - speed * RowSettings.number(ROW, "decay", 0.5, 0.0, 10.0) * delta)
	if not is_equal_approx(before, _progress):
		RunState.set_room_change(ring, room, PROGRESS_KEY, _progress)
		_update_label()
		queue_redraw()
	if _progress >= 1.0:
		_finish()


func _update_label() -> void:
	if is_instance_valid(_label):
		_label.text = tr("HQ HACKEN %d%%") % roundi(_progress * 100.0) if _progress > 0.0 else tr("HQ HACKEN: blijf in de cirkel")


func _finish() -> void:
	_done = true
	RunState.set_room_change(ring, room, Outposts.HQ_HACKED_KEY, true)
	Sfx.play("hq_hack_done", global_position)
	Discovery.scan_faction(faction)
	var scene: Node = get_tree().current_scene
	if scene != null:
		var settings: Dictionary = LootDrops.splatter_settings(faction, "hq")
		for i in clampi(roundi(RowSettings.number(ROW, "loot_factor", 2.0, 0.0, 10.0)), 0, 10):
			PlayLog.loot_source("hq_hack")  # speellog: loot per bron (ronde 42)
			LootDrops.spawn_faction_loot(scene, global_position, Vector2.from_angle(randf() * TAU), faction, "hq", settings)
	var tween: Tween = create_tween()
	tween.tween_interval(GameSettings.text_seconds(1.0))  # ronde 37: tekst langer in beeld
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var r: float = _range()
	var color: Color = Color(0.4, 1.0, 0.7, 0.9) if _inside else Color(0.7, 0.8, 1.0, 0.6)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, color, 3.0)
	# Gestippelde binnenring: ook zonder kleur te zien dat dit een zone is.
	for i in 24:
		var a: float = TAU * float(i) / 24.0
		draw_line(Vector2.from_angle(a) * (r - 14.0), Vector2.from_angle(a) * (r - 4.0), color, 2.0)
	var top := Vector2(-BAR_SIZE.x / 2.0, -r - 30.0)
	draw_rect(Rect2(top, BAR_SIZE), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(top, Vector2(BAR_SIZE.x * _progress, BAR_SIZE.y)), Color(0.4, 1.0, 0.7))
