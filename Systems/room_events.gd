extends Node2D
class_name RoomEvents
## RoomEvents – "incoming transmission": een getimede klus in een gewone kamer (archief; ronde 34,
## voorstel Claude, nog bekijken).
##
##   mayday          Red het vrachtschip: vijanden in de buurt van het schip beschadigen het. Houd het
##                   'seconds' seconden heel = beloning. Kapot = mislukt.
##   search_destroy  Sloop 'targets' bakens binnen 'seconds' seconden = beloning.
##
## SSoT rijen event_<soort> (data_type event):
##   neutral_room_chance   kans per kamer (één worp per kamer per run, alleen kamers met vijanden)
##   neutral_min_ring      vanaf welke ring
##   special_settings      mayday: "seconds:45/ship_health:300/danger_radius:260/dps_per_enemy:6/
##                         reward:olrite 40; metal 20"
##                         search_destroy: "seconds:60/targets:3/target_health:120/reward:olrite 50; metal 25"
##
## Ontwikkelaarsnotities:
## - Bericht en klok staan op een eigen CanvasLayer (lettergrootte via GameSettings.font_px), bovenin.
## - Mayday kijkt elke TICK seconden met SpatialGrid wie er bij het schip is (geen per-frame-zoekwerk).
## - Verlaat je de kamer, dan is de klus voorbij (niet bewaard; RunState room change "event_done").

const KINDS := ["mayday", "search_destroy"]
const ROW_PREFIX := "event_"
const DONE_KEY := "event_done"
const SEED_EVENT := 7041
const TICK := 0.5
const INTRO_SECONDS := 3.0

var kind: String = ""
var ring: int = 0
var room: int = 0
var _time_left: float = 60.0
var _intro_left: float = INTRO_SECONDS
var _tick_left: float = 0.0
var _finished: bool = false
var _ship: Node2D = null
var _ship_health: float = 300.0
var _beacons: Array = []
var _layer: CanvasLayer = null
var _label: Label = null


static func row(event_kind: String) -> String:
	return ROW_PREFIX + event_kind


## Vanuit NeutralPopulator.populate. forced_kind = F1-test.
static func maybe_start(parent: Node, at_ring: int, at_room: int, forced_kind: String = "") -> void:
	if parent == null or parent.get_node_or_null("RoomEvent") != null:
		return
	var chosen: String = forced_kind
	if chosen == "":
		if bool(RunState.get_room_change(at_ring, at_room, DONE_KEY, false)) or NeutralPopulator.is_safe_room(at_ring, at_room):
			return
		RunState.set_room_change(at_ring, at_room, DONE_KEY, true)
		if RunState.is_cleared(at_ring, at_room) or str(RunState.get_room_change(at_ring, at_room, "pop_owner", "")) == "":
			return  # alleen in kamers waar een factie zit
		var rng := RandomNumberGenerator.new()
		rng.seed = RunState.room_seed(at_ring, at_room, SEED_EVENT)
		for k in KINDS:
			if Ssot.has_row(row(k)) and NeutralPopulator.allowed(row(k), at_ring) \
					and rng.randf() < clampf(Ssot.get_number(row(k), "neutral_room_chance", 0.0), 0.0, 1.0):
				chosen = k
				break
	if not chosen in KINDS:
		return
	var event := RoomEvents.new()
	event.name = "RoomEvent"
	event.kind = chosen
	event.ring = at_ring
	event.room = at_room
	parent.add_child(event)


func _ready() -> void:
	_time_left = RowSettings.number(row(kind), "seconds", 45.0 if kind == "mayday" else 60.0, 5.0, 600.0)
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_label.position = Vector2(0, 90)
	_label.add_theme_font_size_override("font_size", GameSettings.font_px(26))
	_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.8))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 7)
	_layer.add_child(_label)
	_label.text = tr("INCOMING TRANSMISSION")
	Sfx.play_ui("transmission")
	Discovery.note("neutral", row(kind))
	call_deferred("_setup")


func _setup() -> void:
	var area: Rect2 = Rect2(Vector2(300, 260), RoomBounds.size() - Vector2(600, 520))
	var player: Node2D = Game.active_player
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_EVENT + 1)
	if kind == "mayday":
		_ship_health = RowSettings.number(row(kind), "ship_health", 300.0, 1.0, 100000.0)
		_ship = Sprite2D.new()
		var path: String = PlaceholderArt.placeholder_path("Neutral", "mayday_ship")
		if path != "":
			(_ship as Sprite2D).texture = load(path) as Texture2D
		_ship.position = _far_spot(rng, area, player)
		_ship.z_index = 1
		add_child(_ship)
	else:
		for i in clampi(roundi(RowSettings.number(row(kind), "targets", 3.0, 1.0, 8.0)), 1, 8):
			var beacon := EventBeacon.new()
			beacon.health = RowSettings.number(row(kind), "target_health", 120.0, 1.0, 100000.0)
			beacon.position = _far_spot(rng, area, player)
			add_child(beacon)
			_beacons.append(beacon)


func _far_spot(rng: RandomNumberGenerator, area: Rect2, player: Node2D) -> Vector2:
	var best := area.get_center()
	for attempt in 20:
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		best = p
		if not is_instance_valid(player) or p.distance_to(player.global_position) > 500.0:
			break
	return best


func _process(delta: float) -> void:
	if _finished:
		return
	if _intro_left > 0.0:
		_intro_left -= delta
		return
	_time_left -= delta
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = TICK
		_tick()
	if _finished:
		return
	if kind == "mayday":
		_label.text = tr("MAYDAY: bescherm het vrachtschip  %ds  (schip %d%%)") % [ceili(_time_left), roundi(100.0 * _ship_health / maxf(1.0, RowSettings.number(row(kind), "ship_health", 300.0, 1.0, 100000.0)))]
		if _time_left <= 0.0:
			_end(true)
	else:
		var left: int = _beacons_left()
		_label.text = tr("ZOEK EN VERNIETIG: nog %d bakens  %ds") % [left, ceili(_time_left)]
		if left == 0:
			_end(true)
		elif _time_left <= 0.0:
			_end(false)


func _tick() -> void:
	if kind != "mayday" or not is_instance_valid(_ship):
		return
	var radius: float = RowSettings.number(row(kind), "danger_radius", 260.0, 10.0, 2000.0)
	var near: int = 0
	for node in SpatialGrid.near(get_tree(), &"enemies", _ship.global_position, radius):
		if is_instance_valid(node) and node is Node2D and (node as Node2D).global_position.distance_to(_ship.global_position) <= radius:
			near += 1
	if near > 0:
		_ship_health -= RowSettings.number(row(kind), "dps_per_enemy", 6.0, 0.0, 10000.0) * near * TICK
		_ship.modulate = Color(1.6, 0.8, 0.8)
		if _ship_health <= 0.0:
			Sfx.play("explosion_small", _ship.global_position)
			_ship.queue_free()
			_end(false)
	else:
		_ship.modulate = Color.WHITE


func _beacons_left() -> int:
	var n: int = 0
	for b in _beacons:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			n += 1
	return n


func _end(success: bool) -> void:
	_finished = true
	_label.text = tr("KLUS GELUKT! Beloning gedropt.") if success else tr("KLUS MISLUKT.")
	Sfx.play_ui("event_success" if success else "event_fail")
	if success:
		var at: Vector2 = _ship.global_position if is_instance_valid(_ship) else (Game.active_player.global_position if is_instance_valid(Game.active_player) else RoomBounds.center())
		var reward: Dictionary = RowSettings.cost(RowSettings.raw(row(kind), "reward"))
		var scene: Node = get_tree().current_scene
		for id in reward:
			LootDrops.spawn(scene, at, Vector2.from_angle(randf() * TAU), clampi(int(reward[id]), 1, 200), str(id), LootSplatter.default_settings())
	for b in _beacons:
		if is_instance_valid(b):
			b.queue_free()
	var tween: Tween = create_tween()
	tween.tween_interval(3.0)
	tween.tween_property(_label, "modulate:a", 0.0, 0.8)
	if is_instance_valid(_ship):
		tween.parallel().tween_property(_ship, "modulate:a", 0.0, 0.8)
