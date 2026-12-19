extends Node2D
class_name ImperialArena
## ImperialArena – testkamer onder de testkamer (alleen bereikbaar met God Mode): twee facties vechten
## tegen elkaar, zodat je kunt zien wie wint en of de balans klopt (Daan, 29 nov).
##
## Bediening (werkt met toetsenbord, controller en touch, want je vliegt er alleen overheen).
## De vlakken staan bovenin, waar je binnenkomt; de teams staan onderin, zodat ze je niet meteen
## aanvallen (Daan, 29 nov):
##   - Geel vlak:   volgende factie voor de Yellow corner (links).
##   - Groen vlak:  gevecht (opnieuw) starten. Alles van het vorige gevecht verdwijnt eerst.
##   - Rood vlak:   stop/reset. Alles weg, tellers op 0, geen winnaar.
##   - Blauw vlak:  volgende factie voor de Blue corner (rechts).
##   - Paars vlak (eronder): gebouwen aan/uit. Aan = elk team krijgt ook gebouwen (fabrieken maken
##     tijdens het gevecht units bij). Geldt vanaf de volgende start.
## Bovenaan staat hoeveel er per team nog leeft (units en gebouwen), en wie gewonnen heeft.
##
## Uit de SSoT (rij world):
##   arena_team       units per team, als "type:aantal/type:aantal" (standaard "light:4/heavy:1").
##   arena_buildings  gebouwen per team als de knop aan staat, zelfde vorm (standaard "factory:1").
##                    Alleen types met base_speed 0 (TestEnemyRespawner.is_building_type).
##   Onbekende types of aantallen kleiner dan 1 worden overgeslagen; max ARENA_MAX_PER_TYPE.
##
## Ontwikkelaarsnotities:
## - De units zijn gewone vijanden (test_body.tscn, passive = false); gebouwen gewone fabrieken
##   (factory.tscn, passive = false). Ze zoeken zelf een doel van een andere factie (TargetPicker),
##   dus hier zit geen eigen gevechtslogica. Ze kunnen ook de speler aanvallen; met God Mode doet dat niets.
## - Tellen: elke COUNT_SECONDS alle "targets" per factie (behalve de speler). Zo tellen ook de units
##   die een fabriek tijdens het gevecht maakt mee. Twee keer dezelfde factie = geen winnaar.
## - Niets wordt bewaard: LevelManager.in_test_room staat aan, dus game_room maakt geen momentopname
##   en RunState.mark_dead/is_dead doen niets (anders zou een arena-fabriek een echte "dood" maken).
## - De indeling is gemaakt voor 1920 × 1080; in een grotere kamer staat hij in het midden (zoals TestRoom).

const ENEMY_SCENE := "res://Entities/Objects/test_body.tscn"
const FACTORY_SCENE := "res://Entities/Spawners/factory.tscn"
const SETTINGS_ROW := "world"
const DEFAULT_TEAM := "light:4/heavy:1"
const DEFAULT_BUILDINGS := "factory:1"
## Bescherming tegen een typfout in de sheet (bijv. "light:400").
const ARENA_MAX_PER_TYPE := 20
const COUNT_SECONDS := 0.25
## Teams onderin; de vlakken bovenin (je komt binnen aan de bovenkant).
const LEFT_START := Vector2(520, 720)
const RIGHT_START := Vector2(1400, 720)
const UNIT_SPACING := 90.0
const LEFT_BUILDINGS := Vector2(200, 900)
const RIGHT_BUILDINGS := Vector2(1720, 900)
const BUILDING_SPACING := 220.0
const PAD_SIZE := Vector2(220, 90)
const PAD_ROW_Y := 130.0
const LEFT_PAD := Vector2(360, PAD_ROW_Y)
const START_PAD := Vector2(760, PAD_ROW_Y)
const STOP_PAD := Vector2(1160, PAD_ROW_Y)
const RIGHT_PAD := Vector2(1560, PAD_ROW_Y)
const BUILDINGS_PAD := Vector2(960, 245)
## Namen en kleuren van de twee kanten (Daan, 29 nov: rood werd geel = Yellow corner).
const LEFT_NAME := "Yellow corner"
const RIGHT_NAME := "Blue corner"
const LEFT_COLOR := Color(0.9, 0.8, 0.2, 0.5)
const RIGHT_COLOR := Color(0.3, 0.4, 0.9, 0.5)

var _factions: Array = []
var _left_index: int = 0
var _right_index: int = 1
var _alive: Dictionary = {"left": 0, "right": 0}
var _running: bool = false
## Pas een winnaar als beide teams na de start echt in de kamer stonden (ze komen uitgesteld binnen).
var _seen_both: bool = false
var _winner_text: String = ""
var _buildings_on: bool = false
var _count_left: float = 0.0
var _left_label: Label
var _right_label: Label
var _start_label: Label
var _buildings_label: Label
var _score_label: Label


static func build(parent: Node) -> void:
	var arena: ImperialArena = ImperialArena.new()
	arena.position = (RoomBounds.size() - RoomBounds.BASE_SIZE) / 2.0
	parent.add_child(arena)


func _ready() -> void:
	for f in TestRoom.FACTIONS:
		if EnemyStats.exists(str(f), "light"):
			_factions.append(str(f))
	if _factions.is_empty():
		_factions.append("a")
	_right_index = mini(1, _factions.size() - 1)
	_left_label = _make_pad(LEFT_PAD, LEFT_COLOR, _next_left)
	_start_label = _make_pad(START_PAD, Color(0.3, 0.8, 0.4, 0.5), _start_fight)
	_start_label.text = "Imperial Arena\n(vlieg erover: start)"
	var stop_label: Label = _make_pad(STOP_PAD, Color(0.85, 0.25, 0.25, 0.5), _stop_fight)
	stop_label.text = "Stop / reset\n(vlieg erover)"
	_right_label = _make_pad(RIGHT_PAD, RIGHT_COLOR, _next_right)
	_buildings_label = _make_pad(BUILDINGS_PAD, Color(0.6, 0.35, 0.85, 0.5), _toggle_buildings)
	_score_label = Label.new()
	_score_label.position = Vector2(460, 310)
	_score_label.size = Vector2(1000, 60)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_score_label)
	GameCamera.fit_world_label(_score_label)
	_update_labels()


func _process(delta: float) -> void:
	_count_left -= delta
	if _count_left > 0.0:
		return
	_count_left = COUNT_SECONDS
	_recount()


## Leest "type:aantal/type:aantal" uit de SSoT. Geeft [[type, aantal], ...].
## 'buildings' = true: alleen gebouwen; false: alleen units die bewegen.
func _parse_team(column: String, fallback: String, buildings: bool) -> Array:
	var text: String = Ssot.get_text(SETTINGS_ROW, column, fallback).strip_edges()
	if text == "":
		text = fallback
	var team: Array = []
	for part in text.split("/", false):
		var bits: PackedStringArray = part.split(":")
		if bits.size() != 2:
			push_warning("ImperialArena: %s-deel '%s' overgeslagen (verwacht type:aantal)." % [column, part])
			continue
		var unit_type: String = bits[0].strip_edges().to_lower()
		var count: int = clampi(bits[1].strip_edges().to_int(), 0, ARENA_MAX_PER_TYPE)
		var known: bool = unit_type == "factory" or Ssot.has_row(EnemyStats.unit_row(unit_type))
		if count < 1 or not known or TestEnemyRespawner.is_building_type(unit_type) != buildings:
			push_warning("ImperialArena: %s '%s' overgeslagen (onbekend, verkeerde soort of aantal 0)." % [column, unit_type])
			continue
		team.append([unit_type, count])
	return team


func _start_fight() -> void:
	_clear_arena()
	var team: Array = _parse_team("arena_team", DEFAULT_TEAM, false)
	_spawn_units(_factions[_left_index], team, LEFT_START, "left")
	_spawn_units(_factions[_right_index], team, RIGHT_START, "right")
	if _buildings_on:
		var buildings: Array = _parse_team("arena_buildings", DEFAULT_BUILDINGS, true)
		_spawn_buildings(_factions[_left_index], buildings, LEFT_BUILDINGS, 1.0, "left")
		_spawn_buildings(_factions[_right_index], buildings, RIGHT_BUILDINGS, -1.0, "right")
	_running = true
	_update_labels()


## Stop/reset: alles weg, tellers op 0, geen winnaar. De gekozen facties blijven staan.
func _stop_fight() -> void:
	_clear_arena()
	_update_labels()


## Haalt alles van het gevecht weg: units, gebouwen en wat de fabrieken gemaakt hebben.
## In de arena is alles in de groep "targets" van een gevecht (de speler niet).
func _clear_arena() -> void:
	for node in get_tree().get_nodes_in_group("targets"):
		if node != Game.active_player and is_instance_valid(node) and not node.is_queued_for_deletion():
			node.queue_free()
	_running = false
	_seen_both = false
	_winner_text = ""
	_alive = {"left": 0, "right": 0}


func _spawn_units(faction: String, team: Array, start: Vector2, side: String) -> void:
	var scene: PackedScene = load(ENEMY_SCENE)
	if scene == null:
		push_error("ImperialArena: vijand-scene niet gevonden.")
		return
	var k: int = 0
	for entry in team:
		var amount: int = int(entry[1])
		# Ronde 44 (Daan 19 dec): Vanguard-grunts zijn eigenlijk levende kogels (kamikaze); daar moeten er meer
		# van zijn. special_settings op de factie-rij: arena_light_factor (leeg = 1). Alleen voor light.
		if str(entry[0]) == "light":
			amount = clampi(roundi(amount * RowSettings.number(EnemyStats.faction_row(faction), "arena_light_factor", 1.0, 0.0, 10.0)), 0, ARENA_MAX_PER_TYPE)
		for n in amount:
			var unit: Node = scene.instantiate()
			unit.faction = faction
			unit.unit_type = str(entry[0])
			unit.passive = false
			unit.name = "Arena_%s_%s_%d_%d" % [side, entry[0], k, get_instance_id()]
			# Een blok van 4 breed, per team.
			unit.position = start + Vector2((k % 4 - 1.5) * UNIT_SPACING, floorf(k / 4.0) * UNIT_SPACING)
			# Uitgesteld: dit kan midden in een physics-stap gebeuren (vlak aangeraakt).
			add_child.call_deferred(unit)
			k += 1


## Gebouwen naast elkaar vanaf 'start'; 'step' = 1 naar rechts, -1 naar links (naar het midden toe).
func _spawn_buildings(faction: String, buildings: Array, start: Vector2, step: float, side: String) -> void:
	var scene: PackedScene = load(FACTORY_SCENE)
	if scene == null:
		push_error("ImperialArena: fabriek-scene niet gevonden.")
		return
	var k: int = 0
	for entry in buildings:
		for n in int(entry[1]):
			var building: Node = scene.instantiate()
			building.faction = faction
			building.building_type = str(entry[0])
			building.spawn_unit_type = "light"
			building.passive = false
			building.name = "ArenaBuilding_%s_%s_%d_%d" % [side, entry[0], k, get_instance_id()]
			building.position = start + Vector2(step * k * BUILDING_SPACING, 0.0)
			add_child.call_deferred(building)
			k += 1


## Telt per factie wat er nog leeft (units, gebouwen en door fabrieken gemaakte units).
func _recount() -> void:
	if not _running and _winner_text == "":
		return
	var counts: Dictionary = {}
	for node in get_tree().get_nodes_in_group("targets"):
		if node == Game.active_player or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if not "faction" in node or node.get("is_destroyed") == true:
			continue
		var f: String = str(node.faction)
		counts[f] = int(counts.get(f, 0)) + 1
	_alive["left"] = int(counts.get(_factions[_left_index], 0))
	_alive["right"] = int(counts.get(_factions[_right_index], 0))
	if _running:
		if _alive["left"] > 0 and _alive["right"] > 0:
			_seen_both = true
		elif _seen_both and _left_index != _right_index:
			_running = false
			if _alive["left"] == _alive["right"]:
				_winner_text = "Gelijkspel"
			else:
				var left_won: bool = _alive["left"] > 0
				_winner_text = "Winnaar: %s (%s)" % [LEFT_NAME if left_won else RIGHT_NAME,
					_faction_name(_left_index if left_won else _right_index)]
	_update_labels()


func _next_left() -> void:
	_left_index = (_left_index + 1) % _factions.size()
	_update_labels()


func _next_right() -> void:
	_right_index = (_right_index + 1) % _factions.size()
	_update_labels()


func _toggle_buildings() -> void:
	_buildings_on = not _buildings_on
	_update_labels()


func _faction_name(index: int) -> String:
	var faction: String = _factions[index]
	return Ssot.get_text(EnemyStats.faction_row(faction), "ingame_name", faction)


func _update_labels() -> void:
	var left_name: String = _faction_name(_left_index)
	var right_name: String = _faction_name(_right_index)
	_left_label.text = "%s: %s\n(vlieg erover: volgende)" % [LEFT_NAME, left_name]
	_right_label.text = "%s: %s\n(vlieg erover: volgende)" % [RIGHT_NAME, right_name]
	_buildings_label.text = "Gebouwen: %s\n(vlieg erover: wissel)" % ("AAN" if _buildings_on else "UIT")
	var text: String = "%s (%s): %d levend   —   %s (%s): %d levend" % [
		LEFT_NAME, left_name, _alive["left"], RIGHT_NAME, right_name, _alive["right"]]
	if _left_index == _right_index:
		text += "\nZelfde factie: kies een andere voor een gevecht"
	elif _winner_text != "":
		text += "\n" + _winner_text
	_score_label.text = text


## Een vlak met tekst; erover vliegen roept 'action' aan. Geeft het label terug.
func _make_pad(at: Vector2, color: Color, action: Callable) -> Label:
	var pad: Area2D = Area2D.new()
	pad.position = at
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = PAD_SIZE
	shape.shape = rect
	pad.add_child(shape)
	var visual: ColorRect = ColorRect.new()
	visual.position = -PAD_SIZE / 2.0
	visual.size = PAD_SIZE
	visual.color = color
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(visual)
	var label: Label = Label.new()
	label.position = -PAD_SIZE / 2.0
	label.size = PAD_SIZE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pad.add_child(label)
	GameCamera.fit_world_label(label)
	# De speler botst via zijn Area2D (groep "player"), net als in TestRoom.
	pad.area_entered.connect(func(area: Area2D) -> void:
		if area.is_in_group("player") and area.get_parent() == Game.active_player:
			action.call())
	pad.body_entered.connect(func(body: Node2D) -> void:
		if body == Game.active_player:
			action.call())
	add_child(pad)
	return label
