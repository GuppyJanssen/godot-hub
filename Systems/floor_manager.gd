class_name FloorManager
## FloorManager – het item "Floor Manager" (item_floor_manager, effect room_magnet; plan neutrals en items).
##
## Werkt meteen bij oppakken, de rest van de run (gaat niet in het itemvak, zoals de vloek Onrust):
## bij binnenkomen van een kamer en zodra de kamer leeg is, vliegen alle pick-ups naar de speler.
##   - Loot (grondstoffen) vliegt helemaal naar je toe en wordt opgepakt (de gewone magneet van loot_drop,
##     maar dan zonder afstandsgrens, VACUUM_SECONDS lang).
##   - Wapens, modules en items vliegen naar een ring om je heen (RING_DISTANCE), netjes naast elkaar,
##     zodat ze niet overlappen en je niet per ongeluk iets ruilt. Oppakken doe je zelf.
##
## SSoT (rij item_floor_manager): item_duration = hoe lang de zuigkracht duurt (leeg = VACUUM_SECONDS).
## Opslaan: RunState.extra["floor_manager"] = true (weg bij een nieuwe run).
##
## Ontwikkelaarsnotities:
## - Alles static, geen autoload. game_room roept on_room_entered() en on_room_cleared() aan.
## - loot_drop vraagt vacuum_active() één keer per frame via zijn gedeelde cache.
## - Winkelwaren (prijs > 0) en de oneindige testkamervoorraad worden niet verplaatst.

const ROW := "item_floor_manager"
const EXTRA_KEY := "floor_manager"
const VACUUM_SECONDS := 4.0
const RING_DISTANCE := 140.0
const RING_STEP := 70.0
const FLY_SECONDS := 0.6
## Na het starten nog eens verzamelen (seconden), voor dingen die net later vallen.
const REGATHER_SECONDS := [0.7, 1.6, 3.0]

static var _vacuum_until_msec: int = 0


static func is_owned() -> bool:
	return bool(RunState.extra.get(EXTRA_KEY, false))


## Oppakken = meteen aan, de rest van de run.
static func activate() -> void:
	RunState.extra[EXTRA_KEY] = true
	Sfx.play_ui("item_use")
	on_room_cleared()


static func vacuum_active() -> bool:
	return Time.get_ticks_msec() < _vacuum_until_msec


static func on_room_entered() -> void:
	if is_owned():
		_start()


static func on_room_cleared() -> void:
	if is_owned():
		_start()


static func _start() -> void:
	var seconds: float = clampf(Ssot.get_number(ROW, "item_duration", VACUUM_SECONDS), 0.5, 30.0)
	_vacuum_until_msec = Time.get_ticks_msec() + int(seconds * 1000.0)
	_gather_pickups()
	# Daan 7 dec: ook werken als de kamer net "unlocked" is. Op dat moment vallen er vaak nog dingen:
	# wapens van een commando, loot uit wrakstukken die nog breken. Daarom nog een paar keer verzamelen
	# binnen de zuigtijd (loot pakt de zuigkracht zelf op zolang vacuum_active() waar is).
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for delay in REGATHER_SECONDS:
		if delay < seconds:
			tree.create_timer(delay, false).timeout.connect(_gather_pickups)


## Wapens, modules en items naar een ring om de speler (niet erop: dan zou je meteen ruilen).
static func _gather_pickups() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var player: Node2D = Game.active_player
	if tree == null or not is_instance_valid(player):
		return
	var list: Array = []
	for node in tree.get_nodes_in_group("weapon_pickups"):
		if not node is Node2D or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if ("price" in node and node.price is Dictionary and not (node.price as Dictionary).is_empty()) \
				or ("endless" in node and bool(node.endless)):
			continue  # winkelwaar of testkamervoorraad blijft liggen
		list.append(node)
	if list.is_empty():
		return
	var room: Vector2 = RoomBounds.size()
	var per_ring: int = 8
	for i in list.size():
		var ring_index: int = int(i / float(per_ring))
		var slot: int = i % per_ring
		var radius: float = RING_DISTANCE + RING_STEP * float(ring_index)
		var target: Vector2 = player.global_position + Vector2.from_angle(TAU * float(slot) / float(per_ring)) * radius
		target = target.clamp(Vector2(60.0, 60.0), room - Vector2(60.0, 60.0))
		var pickup: Node2D = list[i]
		var tween: Tween = pickup.create_tween()
		tween.tween_property(pickup, "global_position", target, FLY_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
