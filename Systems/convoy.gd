class_name Convoy
## Convoy – konvooien van facties (Daan, plan-kamers-vullen 5 dec; gebouwd ronde 28, 13 dec).
##
## Een konvooi trekt één keer door de kamer, van de ene rand naar de overkant:
##   - vrachtschepen (unit_type "convoy", stats op tabblad Units rij Convoy): schieten niet, vliegen naar
##     de uitgang. Zijn ze daar, dan zijn ze weg en komen ze niet terug. Kapot = loot plus extra
##     factie-loot (kolommen base_loot_drop, faction_loot_* op de Convoy-rij).
##   - escorte (escort_type, standaard "light"): blijft bij de vracht en laat de speler met rust; schiet
##     wel op andere facties die in de buurt komen.
##   - commando (commando_type, standaard "medium"): valt de speler aan zodra die het konvooi aanvalt.
##   - Val je het konvooi aan (of een andere factie), dan versnelt de vracht (panic_speed, panic_seconds).
##   - Andere facties vallen konvooien vanzelf aan (TargetPicker: andere factie = vijand).
##
## SSoT, rij neutral_convoy (keuze Claude, nog bekijken):
##   neutral_room_chance   kans per kamer (één worp per kamer per run)
##   neutral_min_ring      vanaf welke ring
##   special_settings      "cargo_min:2/cargo_max:3/escort_min:2/escort_max:4/commandos:1/
##                          panic_speed:1.8/panic_seconds:6/spacing:170/escort_type:light/commando_type:medium"
##
## Welke factie: de eigenaar van deze kamer (FactionWar); heeft niemand hem, dan die van een kamer ernaast.
## Geen factie in de buurt (of Wild Aliens) = geen konvooi.
##
## Ontwikkelaarsnotities:
## - Eén worp per kamer per run (RunState room change DONE_KEY): ook als de worp mislukt komt er bij een
##   volgend bezoek geen konvooi meer. Staat het konvooi er nog als je de kamer verlaat, dan wordt het
##   bewaard zoals elke unit (test_body get_run_state bewaart rol, id en uitgang).
## - Het gedrag zelf zit in test_body.gd (_update_convoy, convoy_alarm, _leave_room).
## - Alle getallen begrensd (CLAMPS), zodat een typfout in de sheet geen honderden schepen maakt.

const ROW := "neutral_convoy"
const SEED_CONVOY := 7010
const DONE_KEY := "convoy_done"
const CARGO_TYPE := "convoy"
const ROLES := ["cargo", "escort", "commando"]
const DEFAULTS := {"cargo_min": 2.0, "cargo_max": 3.0, "escort_min": 2.0, "escort_max": 4.0, "commandos": 1.0,
	"panic_speed": 1.8, "panic_seconds": 6.0, "spacing": 170.0}
const CLAMPS := {"cargo_min": [1.0, 6.0], "cargo_max": [1.0, 6.0], "escort_min": [0.0, 8.0], "escort_max": [0.0, 8.0],
	"commandos": [0.0, 4.0], "panic_speed": [1.0, 4.0], "panic_seconds": [0.0, 60.0], "spacing": [60.0, 600.0]}
const TEXT_DEFAULTS := {"escort_type": "light", "commando_type": "medium"}
const EDGE_INSET := 150.0


## Getal uit special_settings (begrensd); ontbreekt het, dan DEFAULTS.
static func setting(key: String) -> float:
	var out: float = float(DEFAULTS.get(key, 0.0))
	var raw: String = _raw(key)
	if raw.is_valid_float():
		out = raw.to_float()
	var limits: Array = CLAMPS.get(key, [0.0, 100000.0])
	return clampf(out, float(limits[0]), float(limits[1]))


## Tekst uit special_settings (alleen nette namen, anders de standaard).
static func text_setting(key: String) -> String:
	var raw: String = _raw(key).to_lower()
	return raw if raw.is_valid_identifier() else str(TEXT_DEFAULTS.get(key, ""))


static func _raw(key: String) -> String:
	for part in Ssot.get_text(ROW, "special_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key:
			return kv[1].strip_edges()
	return ""


## Factie voor het konvooi: eigenaar van deze kamer, anders van de kamer links of rechts ervan.
static func faction_for(ring: int, room: int) -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var war: Node = tree.root.get_node_or_null("FactionWar") if tree != null else null
	if war == null or not war.has_method("get_room_owner"):
		return ""
	var widths: Array = LevelManager.LAYER_WIDTHS
	if ring < 0 or ring >= widths.size():
		return ""
	var width: int = maxi(1, int(widths[ring]))
	for index in [room, posmod(room - 1, width), posmod(room + 1, width)]:
		var holder: String = str(war.get_room_owner(ring, index))
		if holder != "" and holder != NeutralPopulator.WILD_FACTION and EnemyStats.exists(holder, CARGO_TYPE):
			return holder
	return ""


## Zet het konvooi neer (alleen bij de eerste keer in deze kamer, en alleen als de kansworp valt).
## forced = test via F1 (altijd, ook als de kamer al een konvooi had; factie mag dan worden opgegeven).
static func place(parent: Node, ring: int, room: int, forced: bool = false, forced_faction: String = "") -> void:
	if parent == null or not Ssot.has_row(ROW):
		return
	if not forced:
		if not NeutralPopulator.allowed(ROW, ring) or NeutralPopulator.is_safe_room(ring, room):
			return
		if RunState.get_room_change(ring, room, DONE_KEY, false):
			return
		RunState.set_room_change(ring, room, DONE_KEY, true)  # één keer per kamer per run
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_CONVOY)
	if rng.randf() >= clampf(Ssot.get_number(ROW, "neutral_room_chance", 0.0), 0.0, 1.0) and not forced:
		return
	var faction: String = forced_faction if forced_faction != "" else faction_for(ring, room)
	if faction == "" or not EnemyStats.exists(faction, CARGO_TYPE):
		if forced:
			push_warning("Convoy: geen factie met een konvooi in deze kamer of ernaast.")
		return
	var packed: PackedScene = load(NeutralPopulator.UNIT_SCENE) as PackedScene
	if packed == null:
		push_warning("Convoy: %s niet gevonden." % NeutralPopulator.UNIT_SCENE)
		return
	# Route: van een rand naar de overkant (links-rechts of boven-onder), ergens in het midden.
	var area: Rect2 = NeutralPopulator._area().grow(-EDGE_INSET)
	var start: Vector2
	var exit: Vector2
	var across: float = rng.randf_range(0.25, 0.75)
	if rng.randf() < 0.6:
		var y: float = lerpf(area.position.y, area.end.y, across)
		start = Vector2(area.position.x, y)
		exit = Vector2(area.end.x, y)
	else:
		var x: float = lerpf(area.position.x, area.end.x, across)
		start = Vector2(x, area.position.y)
		exit = Vector2(x, area.end.y)
	if rng.randf() < 0.5:
		var swap: Vector2 = start
		start = exit
		exit = swap
	var dir: Vector2 = (exit - start).normalized()
	var side: Vector2 = dir.orthogonal()
	var spacing: float = setting("spacing")
	var convoy_id: String = "%d_%d_%d" % [ring, room, rng.randi() % 100000]
	var cargo_low: int = roundi(setting("cargo_min"))
	var cargo: int = rng.randi_range(cargo_low, maxi(cargo_low, roundi(setting("cargo_max"))))
	var escort_low: int = roundi(setting("escort_min"))
	var escorts: int = rng.randi_range(escort_low, maxi(escort_low, roundi(setting("escort_max"))))
	var commandos: int = roundi(setting("commandos"))
	var index: int = 0
	for i in cargo:
		_spawn(parent, packed, faction, CARGO_TYPE, "cargo", convoy_id, index, start - dir * spacing * i, exit, area)
		index += 1
	var escort_type: String = text_setting("escort_type")
	for i in escorts:
		var along: float = rng.randf_range(-0.5, float(cargo) - 0.5)
		var offset: Vector2 = side * spacing * (0.8 if i % 2 == 0 else -0.8)
		_spawn(parent, packed, faction, escort_type, "escort", convoy_id, index, start - dir * spacing * along + offset, exit, area)
		index += 1
	var commando_type: String = text_setting("commando_type")
	for i in commandos:
		_spawn(parent, packed, faction, commando_type, "commando", convoy_id, index, start + dir * spacing * (0.8 + i * 0.5), exit, area)
		index += 1
	Sfx.play("convoy_arrive", start)


static func _spawn(parent: Node, packed: PackedScene, faction: String, unit_type: String, role: String, convoy_id: String,
		index: int, at: Vector2, exit: Vector2, area: Rect2) -> void:
	if not EnemyStats.exists(faction, unit_type):
		push_warning("Convoy: type '%s' bestaat niet voor factie %s." % [unit_type, faction])
		return
	var unit: Node2D = packed.instantiate() as Node2D
	if unit == null or not unit.has_method("setup_convoy"):
		if unit != null:
			unit.free()
		return
	unit.set("faction", faction)
	unit.set("unit_type", unit_type)
	unit.name = "convoy_%s_%d" % [convoy_id, index]
	unit.position = at.clamp(area.position, area.end)
	unit.call("setup_convoy", convoy_id, role, exit)
	parent.add_child(unit)
