extends Node
class_name CurseTeleport
## CurseTeleport – vervloekt item "Onrust" (item_curse_drift, Daan 6 dec).
##
## Wie het oppakt is vervloekt voor de rest van de run: elke kamer waar je item_duration seconden
## (standaard 60) in blijft, zet je daarna in een willekeurige kamer. De laatste item_power seconden
## (standaard 5) piept het elke seconde als waarschuwing. Het item gaat niet in het itemvak: de vloek
## begint meteen (ItemSlots.add).
##
## Willekeurige kamer = elke kamer van de huidige wereld, behalve de thuisplaneet en de boss room.
## Je komt binnen aan een willekeurige rand.
##
## Opslaan: RunState.extra["curse_drift"] = true (weg bij een nieuwe run). De klok begint in elke
## kamer opnieuw en loopt alleen als het spel niet op pauze staat. Niet in de testkamer of arena.
##
## Ontwikkelaarsnotities:
## - game_room roept attach() aan in _ready; de node hangt aan de kamer en verdwijnt met de kamer.
## - Teleporteren zoals F1 en de rode laarzen: eerst de kamer bewaren (_save_before_transition).
## - Er is (nog) geen manier om de vloek op te heffen: open vraag in open-punten.

const ROW := "item_curse_drift"
const EXTRA_KEY := "curse_drift"
const DEFAULT_SECONDS := 60.0
const DEFAULT_WARNING := 5.0
const ROOM_SCENE := "res://World/Levels/game_room.tscn"
const DIRECTIONS := ["up", "down", "left", "right"]

var _left: float = DEFAULT_SECONDS
var _warning: float = DEFAULT_WARNING
var _next_beep: int = -1
var _done: bool = false


static func is_active() -> bool:
	return bool(RunState.extra.get(EXTRA_KEY, false))


## Item opgepakt: de vloek gaat in (en de klok begint in deze kamer).
static func activate(room: Node) -> void:
	RunState.extra[EXTRA_KEY] = true
	Sfx.play_ui("curse_beep")
	print("VLOEK: Onrust actief, elke ", _seconds(), " s naar een willekeurige kamer.")
	attach(room)


## In elke kamer: klok starten als de vloek actief is.
static func attach(room: Node) -> void:
	if room == null or not is_active() or LevelManager.in_test_room:
		return
	if room.get_node_or_null("CurseTeleport") != null:
		return
	var node := CurseTeleport.new()
	node.name = "CurseTeleport"
	room.add_child(node)


static func _seconds() -> float:
	return clampf(Ssot.get_number(ROW, "item_duration", DEFAULT_SECONDS), 5.0, 600.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_left = _seconds()
	_warning = clampf(Ssot.get_number(ROW, "item_power", DEFAULT_WARNING), 0.0, _left)


func _process(delta: float) -> void:
	if _done:
		return
	_left -= delta
	# Laatste seconden: elke hele seconde een piep.
	if _left <= _warning:
		var whole: int = ceili(_left)
		if whole != _next_beep and whole > 0:
			_next_beep = whole
			Sfx.play_ui("curse_beep")
	if _left <= 0.0:
		_done = true
		_teleport()


func _teleport() -> void:
	var widths: Array = LevelManager.LAYER_WIDTHS
	if widths.size() < 3 or not is_instance_valid(Game.active_player):
		return
	var tree: SceneTree = get_tree()
	var current: Node = tree.current_scene
	if current != null and current.has_method("_save_before_transition"):
		current.call("_save_before_transition")
	var ring: int = randi_range(1, widths.size() - 2)  # geen thuisplaneet (0) en geen boss room (laatste)
	var room: int = randi_range(0, maxi(0, int(widths[ring]) - 1))
	LevelManager.current_layer = ring
	LevelManager.current_room_index = room
	LevelManager.set_meta("coming_from", DIRECTIONS.pick_random())
	LevelManager.set_meta("player_exit_x", RoomBounds.center().x)
	LevelManager.set_meta("player_exit_y", RoomBounds.center().y)
	Sfx.play_ui("teleport_home")
	print("VLOEK: naar ring ", ring, " kamer ", room)
	tree.call_deferred("change_scene_to_file", ROOM_SCENE)
