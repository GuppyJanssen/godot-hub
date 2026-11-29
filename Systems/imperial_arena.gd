extends Node2D
class_name ImperialArena
## ImperialArena – testkamer onder de testkamer (alleen bereikbaar met God Mode): twee facties vechten
## tegen elkaar, zodat je kunt zien wie wint en of de balans klopt (Daan, 29 nov).
##
## Bediening (werkt met toetsenbord, controller en touch, want je vliegt er alleen overheen):
##   - Vlak links (geel):  vlieg erover = volgende factie voor de Yellow corner.
##   - Vlak rechts (blauw): vlieg erover = volgende factie voor de Blue corner.
##   - Vlak midden (groen): vlieg erover = gevecht (opnieuw) starten. Oude units verdwijnen eerst.
##   - Vlak eronder (rood): vlieg erover = stop/reset. Alle units weg, tellers op 0 (Daan, 29 nov).
## Bovenaan staat hoeveel units per team nog leven, en wie gewonnen heeft.
##
## Uit de SSoT (rij world):
##   arena_team   welke units per team, als "type:aantal/type:aantal" (standaard "light:4/heavy:1").
##                Onbekende types of aantallen kleiner dan 1 worden overgeslagen; max ARENA_MAX_PER_TYPE.
##
## Ontwikkelaarsnotities:
## - De units zijn gewone vijanden (test_body.tscn, passive = false). Ze zoeken zelf een doel van een
##   andere factie (TargetPicker), dus hier zit geen eigen gevechtslogica. Ze kunnen ook de speler
##   aanvallen; met God Mode doet dat niets.
## - Niets wordt bewaard: LevelManager.in_test_room staat aan, dus game_room maakt geen momentopname.
## - De indeling is gemaakt voor 1920 × 1080; in een grotere kamer staat hij in het midden (zoals TestRoom).

const ENEMY_SCENE := "res://Entities/Objects/test_body.tscn"
const SETTINGS_ROW := "world"
const DEFAULT_TEAM := "light:4/heavy:1"
## Bescherming tegen een typfout in de sheet (bijv. "light:400").
const ARENA_MAX_PER_TYPE := 20
const LEFT_START := Vector2(560, 600)
const RIGHT_START := Vector2(1360, 600)
const UNIT_SPACING := 90.0
const PAD_SIZE := Vector2(220, 90)
const LEFT_PAD := Vector2(360, 260)
const START_PAD := Vector2(960, 260)
const RIGHT_PAD := Vector2(1560, 260)
## Stop/reset onder de startknop, tussen de twee teams in (die beginnen op y = 600).
const STOP_PAD := Vector2(960, 400)
## Namen en kleuren van de twee kanten (Daan, 29 nov: rood werd geel = Yellow corner).
const LEFT_NAME := "Yellow corner"
const RIGHT_NAME := "Blue corner"
const LEFT_COLOR := Color(0.9, 0.8, 0.2, 0.5)
const RIGHT_COLOR := Color(0.3, 0.4, 0.9, 0.5)

var _factions: Array = []
var _left_index: int = 0
var _right_index: int = 1
var _alive: Dictionary = {"left": 0, "right": 0}
var _units: Array = []
var _running: bool = false
## Telt per gevecht op; units van een vorig gevecht tellen niet meer mee als ze verdwijnen.
var _round: int = 0
var _left_label: Label
var _right_label: Label
var _start_label: Label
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
	_right_label = _make_pad(RIGHT_PAD, RIGHT_COLOR, _next_right)
	var stop_label: Label = _make_pad(STOP_PAD, Color(0.85, 0.25, 0.25, 0.5), _stop_fight)
	stop_label.text = "Stop / reset\n(vlieg erover)"
	_score_label = Label.new()
	_score_label.position = Vector2(560, 110)
	_score_label.size = Vector2(800, 60)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_score_label)
	GameCamera.fit_world_label(_score_label)
	_update_labels()


## Welke units per team, uit de SSoT. Geeft [[type, aantal], ...].
func _team() -> Array:
	var text: String = Ssot.get_text(SETTINGS_ROW, "arena_team", DEFAULT_TEAM).strip_edges()
	if text == "":
		text = DEFAULT_TEAM
	var team: Array = []
	for part in text.split("/", false):
		var bits: PackedStringArray = part.split(":")
		if bits.size() != 2:
			push_warning("ImperialArena: arena_team-deel '%s' overgeslagen (verwacht type:aantal)." % part)
			continue
		var unit_type: String = bits[0].strip_edges().to_lower()
		var count: int = clampi(bits[1].strip_edges().to_int(), 0, ARENA_MAX_PER_TYPE)
		if count < 1 or not Ssot.has_row(EnemyStats.unit_row(unit_type)) or TestEnemyRespawner.is_building_type(unit_type):
			push_warning("ImperialArena: unit '%s' overgeslagen (onbekend, gebouw of aantal 0)." % unit_type)
			continue
		team.append([unit_type, count])
	return team


func _start_fight() -> void:
	_clear_units()
	var team: Array = _team()
	_spawn_team(_factions[_left_index], team, LEFT_START, "left")
	_spawn_team(_factions[_right_index], team, RIGHT_START, "right")
	_running = true
	_update_labels()


## Stop/reset: alle units weg, tellers op 0, geen winnaar. De gekozen facties blijven staan.
func _stop_fight() -> void:
	_clear_units()
	_running = false
	_update_labels()


## Haalt alle units van het lopende gevecht weg. _round gaat eerst omhoog, zodat hun
## tree_exited (_on_unit_gone) niet meer meetelt en er geen "Winnaar" verschijnt.
func _clear_units() -> void:
	_round += 1
	for unit in _units:
		if is_instance_valid(unit):
			unit.queue_free()
	_units.clear()
	_alive = {"left": 0, "right": 0}


func _spawn_team(faction: String, team: Array, start: Vector2, side: String) -> void:
	var scene: PackedScene = load(ENEMY_SCENE)
	if scene == null:
		push_error("ImperialArena: vijand-scene niet gevonden.")
		return
	var k: int = 0
	for entry in team:
		for n in int(entry[1]):
			var unit: Node = scene.instantiate()
			unit.faction = faction
			unit.unit_type = str(entry[0])
			unit.passive = false
			unit.name = "Arena_%s_%s_%d_%d" % [side, entry[0], k, get_instance_id()]
			# Een blok van 4 breed, per team.
			unit.position = start + Vector2((k % 4 - 1.5) * UNIT_SPACING, floorf(k / 4.0) * UNIT_SPACING)
			unit.tree_exited.connect(_on_unit_gone.bind(side, _round))
			_units.append(unit)
			_alive[side] += 1
			# Uitgesteld: dit kan midden in een physics-stap gebeuren (vlak aangeraakt).
			add_child.call_deferred(unit)
			k += 1


func _on_unit_gone(side: String, fight_round: int) -> void:
	if fight_round != _round or not is_inside_tree() or is_queued_for_deletion():
		return
	_alive[side] = maxi(0, int(_alive[side]) - 1)
	_update_labels()


func _next_left() -> void:
	_left_index = (_left_index + 1) % _factions.size()
	_update_labels()


func _next_right() -> void:
	_right_index = (_right_index + 1) % _factions.size()
	_update_labels()


func _faction_name(index: int) -> String:
	var faction: String = _factions[index]
	return Ssot.get_text(EnemyStats.faction_row(faction), "ingame_name", faction)


func _update_labels() -> void:
	_left_label.text = "%s: %s\n(vlieg erover: volgende)" % [LEFT_NAME, _faction_name(_left_index)]
	_right_label.text = "%s: %s\n(vlieg erover: volgende)" % [RIGHT_NAME, _faction_name(_right_index)]
	_start_label.text = "Imperial Arena\n(vlieg erover: start)"
	var left_name: String = _faction_name(_left_index)
	var right_name: String = _faction_name(_right_index)
	var text: String = "%s (%s): %d levend   —   %s (%s): %d levend" % [
		LEFT_NAME, left_name, _alive["left"], RIGHT_NAME, right_name, _alive["right"]]
	if _running and (_alive["left"] == 0 or _alive["right"] == 0):
		_running = false
		if _alive["left"] == _alive["right"]:
			text += "\nGelijkspel"
		else:
			text += "\nWinnaar: %s" % ("%s (%s)" % [LEFT_NAME, left_name] if _alive["left"] > 0 else "%s (%s)" % [RIGHT_NAME, right_name])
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
