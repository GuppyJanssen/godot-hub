extends Node2D
class_name RoomEvents
## RoomEvents – "incoming transmission": een getimede klus in een kamer met een factie (archief; ronde 34,
## uitgebreid in ronde 35, Daan 14 dec: "meerdere verschillende maydays en search and destroy missies,
## maar met betrekking tot de ring waar je de transmission krijgt"). Voorstel Claude, nog bekijken.
##
## Soorten (gedrag, special_settings "kind:..."), elk een eigen SSoT-rij event_*:
##   protect    Mayday: vrachtschip ligt stil; vijanden in de buurt beschadigen het. Houd het 'seconds' heel.
##   escort     Mayday: schip vliegt van de ene rand naar de andere; het moet heel aankomen.
##   pod        Mayday: reddingscapsule drijft rond; blijf 'hold' seconden dichtbij om hem binnen te halen.
##   beacons    Zoek en vernietig: sloop de zendbakens van de factie hier.
##   commando   Zoek en vernietig: schakel de gemarkeerde commando's van de factie hier uit.
##   factories  Zoek en vernietig: sloop alle fabrieken in deze kamer (alleen als er fabrieken zijn).
##
## Betrekking op de ring (keuze Claude):
##   - De vijand is de factie die deze kamer bezit; de tekst noemt die factie en het ringnummer.
##   - Het schip in nood is van een andere factie uit dezelfde driehoek (of "vrije handelaars").
##   - Hoe hoger de ring, hoe zwaarder en hoe meer beloning: factor 1 + per_ring × (ring - 1), hooguit
##     max_scale (aantal doelen, levens van doelen, schade aan het schip, beloning).
##   - Beloning: de loot uit 'reward' × factor, plus factie-loot van de vijand.
##   - Nooit twee keer achter elkaar dezelfde soort (RunState.extra["last_event"]).
##
## SSoT:
##   rij events (data_type settings): "chance:0.08/min_ring:1/per_ring:0.15/max_scale:3/intro:5"
##   rijen event_* (data_type event): ingame_name = titel, description = de transmissietekst met
##     {enemy} {ally} {ring} {count} {seconds}, neutral_room_chance = gewicht, neutral_min_ring,
##     special_settings = "kind:protect/seconds:45/..." (zie de rijen).
##
## Ontwikkelaarsnotities:
## - Eén worp per kamer per run (RunState room change "event_done"); verlaat je de kamer, dan is de klus
##   voorbij (niet bewaard).
## - Kijkt elke TICK seconden (timer), zoekwerk via SpatialGrid; geen per-frame-groepen.
## - Bericht en klok op een eigen CanvasLayer (GameSettings.font_px); de doelen hebben een ring en
##   tekst (kleur is nooit de enige informatie).

const SETTINGS_ROW := "events"
const TYPE := "event"
const DONE_KEY := "event_done"
const LAST_KEY := "last_event"
const SEED_EVENT := 7041
const TICK := 0.5
const UNIT_SCENE := "res://Entities/Objects/test_body.tscn"

var row: String = ""
var kind: String = ""
var ring: int = 0
var room: int = 0
var enemy: String = ""
var ally_name: String = ""
var _scale: float = 1.0
var _time_left: float = 60.0
var _intro_left: float = 5.0
var _tick_left: float = 0.0
var _finished: bool = false
var _started: bool = false
var _ship: Node2D = null
var _ship_health: float = 300.0
var _ship_max: float = 300.0
var _ship_goal: Vector2 = Vector2.ZERO
var _hold: float = 0.0
var _targets: Array = []
var _layer: CanvasLayer = null
var _label: Label = null
var _pointer: HazardPointer = null
const ALLY_COLOR := Color(0.4, 1.0, 0.6)
const ENEMY_COLOR := Color(1.0, 0.35, 0.25)


## Vanuit NeutralPopulator.populate. forced_row = F1-test (een event_*-rij of een soort zoals "mayday").
static func maybe_start(parent: Node, at_ring: int, at_room: int, forced_row: String = "") -> void:
	if parent == null or parent.get_node_or_null("RoomEvent") != null:
		return
	var chosen: String = ""
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(at_ring, at_room, SEED_EVENT)
	if forced_row != "":
		chosen = forced_row if _valid_row(forced_row) else _pick(rng, at_ring, forced_row)
	else:
		if bool(RunState.get_room_change(at_ring, at_room, DONE_KEY, false)) or NeutralPopulator.is_safe_room(at_ring, at_room):
			return
		RunState.set_room_change(at_ring, at_room, DONE_KEY, true)
		if RunState.is_cleared(at_ring, at_room) or str(RunState.get_room_change(at_ring, at_room, "pop_owner", "")) == "":
			return  # alleen in kamers waar een factie zit
		if at_ring < roundi(RowSettings.number(SETTINGS_ROW, "min_ring", 1.0, 0.0, 99.0)):
			return
		if rng.randf() >= RowSettings.number(SETTINGS_ROW, "chance", 0.08, 0.0, 1.0):
			return
		chosen = _pick(rng, at_ring, "")
	if chosen == "":
		return
	RunState.extra[LAST_KEY] = chosen
	var event := RoomEvents.new()
	event.name = "RoomEvent"
	event.row = chosen
	event.kind = RowSettings.text(chosen, "kind", "protect")
	event.ring = at_ring
	event.room = at_room
	parent.add_child(event)


static func _valid_row(id: String) -> bool:
	return Ssot.has_row(id) and Ssot.get_text(id, "data_type", "") == TYPE


## Gewogen keuze uit de event-rijen die in deze ring mogen; niet dezelfde als de vorige.
## filter "mayday" / "search_destroy" = alleen die groep (F1).
static func _pick(rng: RandomNumberGenerator, at_ring: int, filter: String) -> String:
	var options: Array = []
	var last: String = str(RunState.extra.get(LAST_KEY, ""))
	for id in Ssot.get_ids(TYPE):
		var k: String = RowSettings.text(id, "kind", "")
		var group: String = "mayday" if k in ["protect", "escort", "pod"] else "search_destroy"
		if filter != "" and group != filter:
			continue
		if at_ring < roundi(Ssot.get_number(id, "neutral_min_ring", 1.0)) or (id == last and filter == ""):
			continue
		options.append([id, clampf(Ssot.get_number(id, "neutral_room_chance", 1.0), 0.0, 1000.0)])
	var pick: Variant = ItemDrops.pick_weighted(options, rng)
	return str(pick) if pick != null else ""


func _ready() -> void:
	enemy = str(RunState.get_room_change(ring, room, "pop_owner", ""))
	if enemy == "":
		var war: Node = get_node_or_null("/root/FactionWar")
		enemy = str(war.get_room_owner(ring, room)) if war != null else ""
	ally_name = _ally_name()
	var per_ring: float = RowSettings.number(SETTINGS_ROW, "per_ring", 0.15, 0.0, 5.0)
	_scale = minf(1.0 + per_ring * maxf(0.0, float(ring - 1)), RowSettings.number(SETTINGS_ROW, "max_scale", 3.0, 1.0, 20.0))
	_time_left = RowSettings.number(row, "seconds", 45.0, 5.0, 600.0)
	_intro_left = RowSettings.number(SETTINGS_ROW, "intro", 5.0, 1.0, 20.0)
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_label.position = Vector2(0, 80)
	_label.add_theme_font_size_override("font_size", GameSettings.font_px(24))
	_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.8))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 7)
	_layer.add_child(_label)
	_label.text = tr("INCOMING TRANSMISSION") + "\n" + _message()
	Sfx.play_ui("transmission")
	Discovery.note("neutral", row)


func _faction_name(f: String) -> String:
	return Ssot.get_text(EnemyStats.faction_row(f), "ingame_name", f.to_upper()) if f != "" else tr("onbekenden")


## Een andere factie uit dezelfde driehoek als het schip in nood; anders vrije handelaars.
func _ally_name() -> String:
	var war: Node = get_node_or_null("/root/FactionWar")
	var t: int = LevelManager.triangle_of_ring(ring)
	var triangles: Array = (war.get_script() as Script).get_script_constant_map().get("TRIANGLES", []) if war != null and war.get_script() != null else []
	if t >= 0 and t < triangles.size():
		var options: Array = []
		for f in triangles[t]:
			if not str(enemy).contains(str(f)):
				options.append(str(f))
		if not options.is_empty():
			return _faction_name(str(options[posmod(RunState.room_seed(ring, room, 3), options.size())]))
	return tr("vrije handelaars")


func _count() -> int:
	return clampi(roundi(RowSettings.number(row, "targets", 3.0, 1.0, 12.0) * _scale), 1, 12)


func _message() -> String:
	var text: String = tr(Ssot.get_text(row, "description", "Help!")).left(300)
	return text.replace("{enemy}", _faction_name(enemy)).replace("{ally}", ally_name).replace("{ring}", str(ring)) \
			.replace("{count}", str(_count())).replace("{seconds}", str(roundi(_time_left)))


## Doel aanwijzen (ronde 36, Daan: "niet duidelijk waar de units waren"): ring + tekst om het doel en een
## pijltje aan de schermrand zolang het buiten beeld is.
func _point_at(node: Node2D, color: Color, text: String, mark_radius: float = 56.0) -> void:
	if not is_instance_valid(node):
		return
	if _pointer == null:
		_pointer = HazardPointer.new()
		_pointer.name = "EventPointer"
		add_child(_pointer)
	_pointer.track(node, color, text)
	var mark := EventMark.new()
	mark.color = color
	mark.label = text
	mark.radius = mark_radius
	node.add_child(mark)


func _setup() -> void:
	_started = true
	var area: Rect2 = Rect2(Vector2(300, 260), RoomBounds.size() - Vector2(600, 520))
	var player: Node2D = Game.active_player
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_EVENT + 1)
	match kind:
		"protect", "escort", "pod":
			_ship_max = RowSettings.number(row, "ship_health", 300.0, 1.0, 100000.0)
			_ship_health = _ship_max
			_ship = Sprite2D.new()
			var path: String = PlaceholderArt.placeholder_path("Neutral", "rescue_pod" if kind == "pod" else "mayday_ship")
			if path != "":
				(_ship as Sprite2D).texture = load(path) as Texture2D
			_ship.z_index = 1
			add_child(_ship)
			if kind == "escort":
				var y: float = rng.randf_range(area.position.y, area.end.y)
				var from_left: bool = rng.randf() < 0.5
				_ship.position = Vector2(area.position.x if from_left else area.end.x, y)
				_ship_goal = Vector2(area.end.x if from_left else area.position.x, rng.randf_range(area.position.y, area.end.y))
				(_ship as Sprite2D).flip_h = not from_left
			else:
				_ship.position = _far_spot(rng, area, player)
				_ship_goal = _far_spot(rng, area, player)
			_point_at(_ship, ALLY_COLOR, tr("CAPSULE") if kind == "pod" else tr("SCHIP"), 95.0)
			if kind == "escort":
				var goal := Node2D.new()
				goal.position = _ship_goal
				add_child(goal)
				_point_at(goal, ALLY_COLOR, tr("BESTEMMING"), 70.0)
		"beacons":
			for i in _count():
				var beacon := EventBeacon.new()
				beacon.health = RowSettings.number(row, "target_health", 120.0, 1.0, 100000.0) * _scale
				beacon.tint = EnemyStats.color(enemy) if enemy != "" else Color.WHITE
				beacon.position = _far_spot(rng, area, player)
				add_child(beacon)
				_targets.append(beacon)
				_point_at(beacon, ENEMY_COLOR, tr("BAKEN"))
		"commando":
			var packed: PackedScene = load(UNIT_SCENE) as PackedScene
			if packed == null or enemy == "" or not EnemyStats.exists(enemy, "medium"):
				_end(false, true)
				return
			for i in _count():
				var unit: Node2D = packed.instantiate() as Node2D
				unit.set("faction", enemy)
				unit.set("unit_type", "medium")
				unit.name = "EventTarget_%d_%d_%d" % [ring, room, i]
				unit.position = _far_spot(rng, area, player)
				get_tree().current_scene.add_child(unit)
				_targets.append(unit)
				_point_at(unit, ENEMY_COLOR, tr("DOELWIT"))
		"factories":
			for node in get_tree().get_nodes_in_group("factories"):
				if node is EnemySpawner and not node.is_destroyed and node.produces_units():
					_targets.append(node)
					_point_at(node, ENEMY_COLOR, tr("FABRIEK"), 90.0)
			if _targets.is_empty():
				_end(false, true)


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
		if _intro_left <= 0.0:
			_setup()
		return
	if not _started or _finished:
		return
	_time_left -= delta
	if kind == "escort" and is_instance_valid(_ship):
		_ship.position = _ship.position.move_toward(_ship_goal, RowSettings.number(row, "speed", 90.0, 10.0, 600.0) * delta)
	elif kind == "pod" and is_instance_valid(_ship):
		_ship.position = _ship.position.move_toward(_ship_goal, 25.0 * delta)
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = TICK
		_tick()
	if _finished:
		return
	_update_text()


func _update_text() -> void:
	var t: int = maxi(0, ceili(_time_left))
	var ship: int = roundi(100.0 * _ship_health / maxf(1.0, _ship_max))
	match kind:
		"protect":
			_label.text = tr("MAYDAY: bescherm het schip van %s  %ds  (schip %d%%)") % [ally_name, t, ship]
			if _time_left <= 0.0:
				_end(true)
		"escort":
			_label.text = tr("MAYDAY: begeleid het schip van %s naar de rand  %ds  (schip %d%%)") % [ally_name, t, ship]
			if is_instance_valid(_ship) and _ship.position.distance_to(_ship_goal) < 8.0:
				_end(true)
			elif _time_left <= 0.0:
				_end(false)
		"pod":
			var need: float = RowSettings.number(row, "hold", 6.0, 1.0, 120.0)
			_label.text = tr("MAYDAY: blijf bij de reddingscapsule  %d%%  %ds  (capsule %d%%)") % [roundi(100.0 * _hold / need), t, ship]
			if _hold >= need:
				_end(true)
			elif _time_left <= 0.0:
				_end(false)
		_:
			var left: int = _targets_left()
			var what: String = {"beacons": tr("bakens"), "commando": tr("commando's"), "factories": tr("fabrieken")}.get(kind, "")
			_label.text = tr("ZOEK EN VERNIETIG (%s): nog %d %s  %ds") % [_faction_name(enemy), left, what, t]
			if left == 0:
				_end(true)
			elif _time_left <= 0.0:
				_end(false)


func _tick() -> void:
	if not kind in ["protect", "escort", "pod"] or not is_instance_valid(_ship):
		return
	if kind == "pod":
		var player: Node2D = Game.active_player
		if is_instance_valid(player) and player.global_position.distance_to(_ship.global_position) <= RowSettings.number(row, "tow_radius", 160.0, 20.0, 1000.0):
			_hold += TICK
	var radius: float = RowSettings.number(row, "danger_radius", 260.0, 10.0, 2000.0)
	var near: int = 0
	for node in SpatialGrid.near(get_tree(), &"enemies", _ship.global_position, radius):
		if is_instance_valid(node) and node is Node2D and (node as Node2D).global_position.distance_to(_ship.global_position) <= radius:
			near += 1
	if near > 0:
		_ship_health -= RowSettings.number(row, "dps_per_enemy", 6.0, 0.0, 10000.0) * _scale * near * TICK
		_ship.modulate = Color(1.6, 0.8, 0.8)
		if _ship_health <= 0.0:
			Sfx.play("explosion_small", _ship.global_position)
			_ship.queue_free()
			_end(false)
	else:
		_ship.modulate = Color.WHITE


func _targets_left() -> int:
	var n: int = 0
	for t in _targets:
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			continue
		if t is EnemySpawner and (t as EnemySpawner).is_destroyed:
			continue
		if t.get("current_health") != null and float(t.get("current_health")) <= 0.0:
			continue
		n += 1
	return n


## silent = de klus kon niet beginnen (bijv. geen fabrieken): het bericht verdwijnt zonder mislukt.
func _end(success: bool, silent: bool = false) -> void:
	_finished = true
	if is_instance_valid(_pointer):
		_pointer.queue_free()
	for t in _targets + [_ship] + get_children():
		if is_instance_valid(t) and t is Node:
			for child in (t as Node).get_children():
				if child is EventMark:
					child.queue_free()
	if silent:
		queue_free()
		return
	_label.text = tr("KLUS GELUKT! Beloning gedropt.") if success else tr("KLUS MISLUKT.")
	Sfx.play_ui("event_success" if success else "event_fail")
	if success:
		_reward()
	for b in _targets:
		if is_instance_valid(b) and b is EventBeacon:
			b.queue_free()
	var tween: Tween = create_tween()
	tween.tween_interval(GameSettings.text_seconds(3.0))
	tween.tween_property(_label, "modulate:a", 0.0, 0.8)
	if is_instance_valid(_ship):
		tween.parallel().tween_property(_ship, "modulate:a", 0.0, 0.8)


func _reward() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var at: Vector2 = _ship.global_position if is_instance_valid(_ship) else (Game.active_player.global_position if is_instance_valid(Game.active_player) else RoomBounds.center())
	var reward: Dictionary = RowSettings.cost(RowSettings.raw(row, "reward"))
	for id in reward:
		PlayLog.loot_source("event")  # speellog: loot per bron (ronde 42)
		LootDrops.spawn(scene, at, Vector2.from_angle(randf() * TAU), clampi(roundi(int(reward[id]) * _scale), 1, 300), str(id), LootSplatter.default_settings())
	if enemy != "":
		PlayLog.loot_source("event")  # speellog: loot per bron (ronde 42)
		LootDrops.spawn_faction_loot(scene, at, Vector2.from_angle(randf() * TAU), enemy, "heavy", LootDrops.splatter_settings(enemy, "heavy"))
