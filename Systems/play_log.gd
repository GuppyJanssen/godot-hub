extends Node
class_name PlayLog
## PlayLog – het speellog (testwerkwijze, Daan 19 dec 2026).
##
## Terwijl Daan speelt (of Claude via computer use), schrijft het spel mee wat er gebeurt, zodat Claude
## kan zien waar het hapert, welke fouten er komen en hoe de balans echt uitpakt. Alleen in debug-builds
## (in de editor en in een debug-export); in een gewone export bestaat dit object niet en doen alle
## aanroepen niets.
##
## Wat er in het log komt (één JSON-object per regel, bestand *.jsonl):
##   session   begin van een sessie: Godot-versie, CSV-controlecode, schermgrootte
##   run_start / run_end   seed, piloot, moeilijkheid, duur, run-buit per grondstof, gewonnen of niet
##   (DPS-regels hebben ook dps_busy: schade gedeeld door de seconden waarin echt geraakt werd)
##   room      per kamer bij het verlaten: tijd in de kamer, tijd tot leeg, schade gekregen (per bron),
##             doden per vijandsoort (aantal en hoe snel ze stierven), schade per seconde (DPS) per
##             aanvaller tegen elk doel (speler of factie), loot gevallen per bron en opgepakt, FPS,
##             frametijd, laadtijd, het hoogste aantal objecten en het aantal fouten/waarschuwingen
##   framedrop een frame dat veel trager was dan normaal: wanneer, welke kamer, hoeveel objecten,
##             physics- en scripttijd en wat er net gebeurde
##   skill_buy gekochte skill-levels: van/tot, wat het kostte en wat het er per stat bij gaf
##   death     waar en waardoor de speler doodging
##   error / warning   Godot-fouten en -waarschuwingen (met script en regel); herhalingen worden geteld
## Elke regel heeft "god": true/false. Runs met God Mode of in de testkamer tellen niet mee voor balancing.
##
## Waar: in de editor in de projectmap Logs/speellog/ (die ziet Claude via de gekoppelde map; staat in
## .gitignore en heeft een .gdignore), anders in user://speellog/. Eén bestand per sessie.
##
## Ontwikkelaarsnotities
## - Prestaties (werkafspraak 13 en 18 dec): de haken doen alleen een paar Dictionary-optellingen. Tellen
##   van objecten gebeurt twee keer per seconde met get_node_count_in_group (geen groep aflopen).
##   Naar schijf schrijven gebeurt nooit midden in een gevecht: regels gaan in een buffer en worden
##   weggeschreven bij het verlaten van een kamer, bij het einde van een run en bij afsluiten.
## - Veiligheid: vaste bestandsnamen (datum en tijd), geen invoer van buiten in paden, alleen JSON.
##   Grenzen aan bestandsgrootte, aantal bestanden, buffer en aantal gevolgde objecten.
## - De Godot-logger (ErrorCatcher) kan vanuit andere threads aangeroepen worden: die zet alleen iets in
##   een lijst achter een Mutex; _process haalt het eruit.
## - Drempels hieronder zijn keuze Claude (nog bekijken). Het is een testgereedschap, geen spelwaarde,
##   daarom staan ze niet in de SSoT.

# ---------------------------------------------------------------- instellingen (keuze Claude)
const DIR_EDITOR := "res://Logs/speellog"
const DIR_USER := "user://speellog"
const MAX_FILES := 40                     # oudste logbestanden gaan weg als het er meer worden
const MAX_FILE_BYTES := 16 * 1024 * 1024  # groter = stoppen met schrijven (regel "log_full")
const MAX_BUFFER := 5000                  # regels in het geheugen voor het wegschrijven
const SAMPLE_SECONDS := 0.5               # objecten tellen en FPS bijhouden
const LOAD_SECONDS := 1.0                 # eerste seconde in een kamer = laden, geen framedrops
const DROP_MIN_MS := 50.0                 # trager dan dit (onder 20 FPS) kan een framedrop zijn ...
const DROP_FACTOR := 2.5                  # ... als het ook 2,5× zo traag is als gemiddeld
const DROP_GAP := 0.25                    # niet vaker dan dit een framedrop-regel
const MAX_DROPS_PER_ROOM := 60
const RECENT_SECONDS := 1.5               # "wat er net gebeurde" bij een framedrop
const MAX_RECENT := 16
const MAX_TRACKED := 4000                 # gevolgde aanvaller/doel-paren per kamer
const MAX_ERRORS_PER_ROOM := 200
const MIN_DPS_SECONDS := 1.0              # kortste tijd waarover DPS gerekend wordt
const TEXT_MAX := 300
## Groepen die geteld worden (bestaan al in het spel).
const COUNT_GROUPS := ["projectiles", "enemies", "targets", "neutrals", "loot", "player_allies"]

static var _inst: PlayLog = null

var _path: String = ""
var _buffer: PackedStringArray = PackedStringArray()
var _full: bool = false
var _session_start: int = 0

# Lopende kamer
var _room: Dictionary = {}
var _room_open: bool = false
var _room_node: Node = null
var _room_started: float = 0.0
var _room_seconds: float = 0.0
var _hits: Dictionary = {}         # "aanvaller|id|doel" -> [schade, eerste, laatste]
var _first_hit: Dictionary = {}    # instance-id van het doel -> tijd van de eerste treffer
var _errors_seen: Dictionary = {}  # tekst -> aantal in deze kamer

# FPS en framedrops
var _ema_ms: float = 16.7
var _sample_left: float = 0.0
var _fps_sum: float = 0.0
var _fps_n: int = 0
var _last_drop: float = -100.0
var _recent: Array = []            # [tijd, tekst]

# Fouten uit de Godot-logger (andere thread mogelijk)
var _catcher: ErrorCatcher = null
var _error_mutex: Mutex = Mutex.new()
var _pending_errors: Array = []

var _was_god: bool = false


# ================================================================ opstarten

func _ready() -> void:
	# Maar één speellog tegelijk (een tweede zou het eerste bij weggaan uitzetten).
	if not OS.is_debug_build() or _inst != null:
		queue_free()
		return
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_session_start = Time.get_ticks_msec()
	_open_file()
	_catcher = ErrorCatcher.new()
	_catcher.owner_log = self
	OS.add_logger(_catcher)
	_was_god = Game.debug_is_invincible
	# Game staat vóór Ssot in de autoload-lijst: de CSV-code is er pas een frame later.
	_write_session.call_deferred()


func _write_session() -> void:
	write({"t": "session", "godot": Engine.get_version_info().get("string", ""),
			"csv_code": Ssot.csv_code, "screen": str(DisplayServer.window_get_size()),
			"os": OS.get_name(), "editor": OS.has_feature("editor")})
	flush()


func _exit_tree() -> void:
	if _inst == self:
		_close_room()
		flush()
		if _catcher != null:
			OS.remove_logger(_catcher)
		_inst = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_close_room()
		flush()


## Staat het log aan? (Alleen in debug-builds, en niet uitgezet in het F1-menu.)
static func on() -> bool:
	return _inst != null and _inst.enabled


var enabled: bool = true


## F1: log aan/uit (niet bewaard; na een herstart staat het weer aan).
static func toggle() -> void:
	if _inst == null:
		return
	if _inst.enabled:
		_inst._close_room()
		_inst.flush()
	_inst.enabled = not _inst.enabled


## Map met de logbestanden (voor de F1-knop "Speellog-map openen").
static func folder() -> String:
	if _inst == null or _inst._path == "":
		return ""
	return _inst._path.get_base_dir()


func _open_file() -> void:
	var dir: String = ProjectSettings.globalize_path(DIR_EDITOR) if OS.has_feature("editor") else ProjectSettings.globalize_path(DIR_USER)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		dir = ProjectSettings.globalize_path(DIR_USER)
		DirAccess.make_dir_recursive_absolute(dir)
	if OS.has_feature("editor"):
		# Godot hoeft deze map niet te importeren.
		var ignore: String = dir.path_join(".gdignore")
		if not FileAccess.file_exists(ignore):
			var f: FileAccess = FileAccess.open(ignore, FileAccess.WRITE)
			if f != null:
				f.close()
	_prune_old_files(dir)
	var stamp: String = Time.get_datetime_string_from_system(false, false).replace(":", "-").replace("T", "_")
	_path = dir.path_join("speellog_%s.jsonl" % stamp)


func _prune_old_files(dir: String) -> void:
	var files: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("speellog_") and f.ends_with(".jsonl"):
			files.append(f)
	files.sort()  # namen beginnen met datum en tijd, dus oud eerst
	while files.size() >= MAX_FILES:
		DirAccess.remove_absolute(dir.path_join(str(files.pop_front())))


# ================================================================ schrijven

## Voegt een regel toe aan de buffer (nog niet naar schijf). Voegt tijd, kamer en god-vlag toe.
func write(entry: Dictionary) -> void:
	if _full or not enabled:
		return
	entry["time"] = snappedf((Time.get_ticks_msec() - _session_start) / 1000.0, 0.01)
	entry["run_s"] = snappedf(RunState.run_seconds, 0.1)
	if not entry.has("ring"):
		entry["ring"] = LevelManager.current_layer
		entry["room"] = LevelManager.current_room_index
	entry["god"] = bool(entry.get("god", false)) or Game.debug_is_invincible or LevelManager.in_test_room
	if _buffer.size() >= MAX_BUFFER:
		return  # te veel in één keer; de kamerregel komt later toch
	_buffer.append(JSON.stringify(entry))


## Schrijft de buffer naar het bestand. Alleen op rustige momenten aanroepen (kamerwissel, einde run).
func flush() -> void:
	if _buffer.is_empty() or _path == "" or _full:
		return
	var file: FileAccess = null
	if FileAccess.file_exists(_path):
		file = FileAccess.open(_path, FileAccess.READ_WRITE)
		if file != null:
			file.seek_end()
	else:
		file = FileAccess.open(_path, FileAccess.WRITE)
	if file == null:
		_buffer.clear()
		return
	if file.get_length() > MAX_FILE_BYTES:
		file.store_line(JSON.stringify({"t": "log_full", "max_bytes": MAX_FILE_BYTES}))
		_full = true
	else:
		for line in _buffer:
			file.store_line(line)
	file.close()
	_buffer.clear()


static func _short(text: String) -> String:
	return text.left(TEXT_MAX)


# ================================================================ elke frame: FPS en framedrops

func _process(delta: float) -> void:
	_drain_errors()
	if not enabled:
		return
	if Game.debug_is_invincible != _was_god:
		_was_god = Game.debug_is_invincible
		note_event("god mode " + ("aan" if _was_god else "uit"))
		if _room_open:
			_room["god"] = true  # deze kamer telt niet mee voor balancing
	if not _room_open or get_tree().paused:
		return
	var ms: float = delta * 1000.0
	_room_seconds += delta
	var perf: Dictionary = _room["perf"]
	if _room_seconds <= LOAD_SECONDS:
		perf["load_ms"] = maxf(float(perf["load_ms"]), ms)
		return
	perf["frames"] = int(perf["frames"]) + 1
	perf["ms_sum"] = float(perf["ms_sum"]) + ms
	perf["ms_max"] = maxf(float(perf["ms_max"]), ms)
	if ms > maxf(DROP_MIN_MS, _ema_ms * DROP_FACTOR):
		_framedrop(ms)
	_ema_ms = lerpf(_ema_ms, minf(ms, 100.0), 0.05)
	_sample_left -= delta
	if _sample_left <= 0.0:
		_sample_left = SAMPLE_SECONDS
		var fps: float = Engine.get_frames_per_second()
		_fps_sum += fps
		_fps_n += 1
		perf["fps_min"] = minf(float(perf["fps_min"]), fps)
		var peak: Dictionary = perf["max"]
		var counts: Dictionary = _counts()
		for key in counts:
			peak[key] = maxi(int(peak.get(key, 0)), int(counts[key]))


func _counts() -> Dictionary:
	var out: Dictionary = {}
	var tree: SceneTree = get_tree()
	for group in COUNT_GROUPS:
		out[group] = tree.get_node_count_in_group(group)
	out["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	return out


func _framedrop(ms: float) -> void:
	var perf: Dictionary = _room["perf"]
	perf["drops"] = int(perf["drops"]) + 1
	var now: float = _now()
	if now - _last_drop < DROP_GAP or int(perf["drops"]) > MAX_DROPS_PER_ROOM:
		return
	_last_drop = now
	var recent: Array = []
	for item in _recent:
		if now - float(item[0]) <= RECENT_SECONDS:
			recent.append("%.1fs geleden: %s" % [now - float(item[0]), item[1]])
	write({"t": "framedrop", "frame_ms": snappedf(ms, 0.1), "normal_ms": snappedf(_ema_ms, 0.1),
			"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1),
			"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1),
			"counts": _counts(), "recent": recent})


## Iets dat net gebeurde (voor de framedrop-regel): dood, ontploffing, loot, kamer ...
static func note_event(text: String) -> void:
	if not on():
		return
	var r: Array = _inst._recent
	r.append([_now(), _short(text)])
	if r.size() > MAX_RECENT:
		r.pop_front()


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# ================================================================ kamers

## game_room roept dit aan als de kamer klaarstaat. Sluit de vorige kamer af (als dat nog niet gebeurde).
static func room_entered(room_node: Node) -> void:
	if not on():
		return
	var me: PlayLog = _inst
	me._close_room()
	me._room_open = true
	me._room_node = room_node
	me._room_started = _now()
	me._room_seconds = 0.0
	me._hits.clear()
	me._first_hit.clear()
	me._errors_seen.clear()
	me._fps_sum = 0.0
	me._fps_n = 0
	me._sample_left = 0.0
	me._room = {"t": "room", "ring": LevelManager.current_layer, "room": LevelManager.current_room_index,
			"test_room": LevelManager.in_test_room, "arena": LevelManager.in_arena,
			"god": Game.debug_is_invincible or LevelManager.in_test_room,
			"difficulty": RunState.difficulty, "cleared_after": -1.0,
			"player": {"health_lost": 0, "shield_lost": 0, "hits": 0, "by_source": {}},
			"kills": {}, "loot_dropped": {}, "loot_picked": {}, "errors": 0, "warnings": 0,
			"perf": {"frames": 0, "ms_sum": 0.0, "ms_max": 0.0, "load_ms": 0.0, "fps_min": 9999.0, "drops": 0, "max": {}}}
	note_event("kamer %d/%d binnen" % [LevelManager.current_layer, LevelManager.current_room_index])
	if is_instance_valid(room_node) and not room_node.tree_exiting.is_connected(me._on_room_exiting):
		room_node.tree_exiting.connect(me._on_room_exiting)


func _on_room_exiting() -> void:
	_close_room()
	flush()  # kamerwissel = rustig moment om te schrijven


## game_room: de kamer is net leeggeschoten.
static func room_cleared() -> void:
	if on() and _inst._room_open and float(_inst._room["cleared_after"]) < 0.0:
		_inst._room["cleared_after"] = snappedf(_now() - _inst._room_started, 0.1)


func _close_room() -> void:
	if not _room_open:
		return
	_room_open = false
	_room_node = null
	var room: Dictionary = _room
	room["seconds"] = snappedf(_now() - _room_started, 0.1)
	var perf: Dictionary = room["perf"]
	var frames: int = int(perf["frames"])
	perf["frame_ms_avg"] = snappedf(float(perf["ms_sum"]) / frames, 0.01) if frames > 0 else 0.0
	perf["frame_ms_max"] = snappedf(float(perf["ms_max"]), 0.1)
	perf["load_ms"] = snappedf(float(perf["load_ms"]), 0.1)
	perf["fps_avg"] = snappedf(_fps_sum / _fps_n, 0.1) if _fps_n > 0 else 0.0
	perf["fps_min"] = 0.0 if float(perf["fps_min"]) > 9000.0 else snappedf(float(perf["fps_min"]), 0.1)
	perf.erase("ms_sum")
	perf.erase("ms_max")
	# Kills: gemiddelde tijd tot de dood.
	for key in room["kills"]:
		var k: Dictionary = room["kills"][key]
		k["ttk_avg"] = snappedf(float(k["ttk_sum"]) / maxi(1, int(k["timed"])), 0.01)
		k.erase("ttk_sum")
	room["dps"] = _dps_table()
	for text in _errors_seen:
		if int(_errors_seen[text]) > 1:
			write({"t": "repeats", "text": text, "count": int(_errors_seen[text])})
	write(room)  # ring/room van deze kamer staan er al in (de LevelManager kan al verder zijn)
	_hits.clear()
	_first_hit.clear()


## DPS per aanvaller tegen elk doel: alle schade gedeeld door de tijd dat elke losse aanvaller
## (van eerste tot laatste treffer, minstens MIN_DPS_SECONDS) bezig was. Zo telt het per unit.
func _dps_table() -> Array:
	var sums: Dictionary = {}  # "aanvaller|doel" -> [schade, seconden, units, bezige seconden]
	for key in _hits:
		var parts: PackedStringArray = str(key).split("|")
		var h: Array = _hits[key]
		var group_key: String = parts[0] + "|" + parts[2]
		var s: Array = sums.get(group_key, [0.0, 0.0, 0, 0])
		s[0] = float(s[0]) + float(h[0])
		s[1] = float(s[1]) + maxf(MIN_DPS_SECONDS, float(h[2]) - float(h[1]))
		s[2] = int(s[2]) + 1
		s[3] = int(s[3]) + int(h[3])
		sums[group_key] = s
	var out: Array = []
	for group_key in sums:
		var parts: PackedStringArray = str(group_key).split("|")
		var s: Array = sums[group_key]
		out.append({"attacker": parts[0], "target": parts[1], "damage": roundi(float(s[0])),
				"units": int(s[2]), "seconds": snappedf(float(s[1]), 0.1),
				"dps": snappedf(float(s[0]) / maxf(0.01, float(s[1])), 0.1),
				# Ronde 45: schade per seconde waarin echt geraakt werd (eerlijker voor de speler, die ook
				# rondvliegt). "dps" = van eerste tot laatste treffer, "dps_busy" = alleen de bezige seconden.
				"busy_seconds": int(s[3]),
				"dps_busy": snappedf(float(s[0]) / maxf(1.0, float(s[3])), 0.1)})
	return out


# ================================================================ schade en doden

## Sleutel van een aanvaller voor DamageCalc.mark_attacker: "<factie>_<type>#<id>" (bijv. "b_heavy#1234").
## Leeg als het log uit staat (dan kost het niets).
## Ronde 43 (crash in de arena): de parameter is bewust zonder type. Een schutter die al opgeruimd is
## (bijv. de unit achter een golfkanon-golf) gaf bij een getypeerde parameter een fout vóórdat
## is_instance_valid kon kijken.
static func key_of(node) -> String:
	if not on() or node == null or not is_instance_valid(node) or not node is Object:
		return ""
	return "%s#%d" % [_kind_of(node), (node as Object).get_instance_id()]


## Sleutel voor de speler met zijn wapen: "player:<wapen-id>#<id>".
static func player_key(weapon_id: String) -> String:
	if not on():
		return ""
	var id: int = Game.active_player.get_instance_id() if is_instance_valid(Game.active_player) else 0
	return "player:%s#%d" % [weapon_id if weapon_id != "" else "?", id]


## "a_light", "b_factory", "boss_hippie", "player" ...
static func _kind_of(node: Object) -> String:
	if node == Game.active_player:
		return "player"
	if node is BossBody:
		return str(node.row) if str(node.row) != "" else "boss"
	var faction: String = str(node.get("faction")) if "faction" in node else ""
	var unit: String = ""
	if "unit_type" in node:
		unit = str(node.get("unit_type"))
	elif "building_type" in node:
		unit = str(node.get("building_type"))
	if faction == "" and unit == "":
		return str(node.get("name")) if "name" in node else "?"
	return "%s_%s" % [faction if faction != "" else "?", unit if unit != "" else "?"]


## Elke take_damage van unit, gebouw, baas of speler meldt hier de schade die ECHT aankwam
## (na schild en weerstanden; 'shield' = wat het schild opving).
## side = DamageCalc.take_hit_by (factie, "player" of "" = neutraal); who = DamageCalc.take_hit_who.
static func damage(target: Node, health_lost: float, shield_lost: float, side: String, who: String) -> void:
	if not on() or not _inst._room_open or not is_instance_valid(target):
		return
	var me: PlayLog = _inst
	var total: float = maxf(0.0, health_lost) + maxf(0.0, shield_lost)
	if total <= 0.0:
		return
	var now: float = _now()
	var attacker: String = who.get_slice("#", 0) if who != "" else (side if side != "" else "neutraal")
	var attacker_id: String = who.get_slice("#", 1) if who.contains("#") else "0"
	var target_kind: String
	if target == Game.active_player:
		target_kind = "player"
		var p: Dictionary = me._room["player"]
		p["health_lost"] = int(p["health_lost"]) + roundi(health_lost)
		p["shield_lost"] = int(p["shield_lost"]) + roundi(shield_lost)
		p["hits"] = int(p["hits"]) + 1
		# Bron in leesbare tekst (dezelfde als op het death screen).
		var source: String = DeathCause.last()
		if source == "":
			source = attacker
		source = _short(source)
		p["by_source"][source] = int(p["by_source"].get(source, 0)) + roundi(total)
	else:
		target_kind = DamageCalc.stats_faction_of(target)
		if target_kind == "":
			target_kind = _kind_of(target)
		var tid: int = target.get_instance_id()
		if not me._first_hit.has(tid) and me._first_hit.size() < MAX_TRACKED:
			me._first_hit[tid] = now
	var key: String = "%s|%s|%s" % [attacker, attacker_id, target_kind]
	var h: Variant = me._hits.get(key)
	var second: int = floori(now)
	if h == null:
		if me._hits.size() >= MAX_TRACKED:
			return
		me._hits[key] = [total, now, now, 1, second]
	else:
		h[0] = float(h[0]) + total
		h[2] = now
		# Ronde 45: "bezige seconden" = seconden waarin hij echt raakte (rondvliegen telt niet mee).
		if int(h[4]) != second:
			h[3] = int(h[3]) + 1
			h[4] = second


## Een unit, gebouw of baas is dood. killer = de kant die de laatste treffer gaf ("player", factie, "").
static func killed(node: Node, killer: String) -> void:
	if not on() or not _inst._room_open or not is_instance_valid(node):
		return
	var me: PlayLog = _inst
	var kind: String = _kind_of(node)
	var kills: Dictionary = me._room["kills"]
	var k: Dictionary = kills.get(kind, {"n": 0, "timed": 0, "ttk_sum": 0.0, "ttk_max": 0.0, "by": {}})
	k["n"] = int(k["n"]) + 1
	var tid: int = node.get_instance_id()
	if me._first_hit.has(tid):
		var ttk: float = _now() - float(me._first_hit[tid])
		me._first_hit.erase(tid)
		k["timed"] = int(k["timed"]) + 1
		k["ttk_sum"] = float(k["ttk_sum"]) + ttk
		k["ttk_max"] = snappedf(maxf(float(k["ttk_max"]), ttk), 0.01)
	var by: String = killer if killer != "" else "neutraal"
	k["by"][by] = int(k["by"].get(by, 0)) + 1
	kills[kind] = k
	note_event("dood: " + kind)


# ================================================================ loot

static var _loot_source: String = ""
static var _loot_source_frame: int = -1


## Wie de loot laat vallen die zo komt (in hetzelfde frame): "unit:a_light", "gebouw:b_factory", "baas:..."
static func loot_source(source: String) -> void:
	if not on():
		return
	_loot_source = _short(source)
	_loot_source_frame = Engine.get_process_frames()


## LootDrops.spawn: er vallen 'count' blokjes van 'resource'.
static func loot_dropped(resource: String, count: int) -> void:
	if not on() or not _inst._room_open or count <= 0:
		return
	var source: String = _loot_source if _loot_source_frame == Engine.get_process_frames() else "overig"
	var table: Dictionary = _inst._room["loot_dropped"]
	var per: Dictionary = table.get(source, {})
	per[resource] = int(per.get(resource, 0)) + count
	table[source] = per


## RunState.add_loot: de speler pakte loot op.
static func loot_picked(resource: String, amount: int) -> void:
	if not on() or not _inst._room_open or amount <= 0:
		return
	var table: Dictionary = _inst._room["loot_picked"]
	table[resource] = int(table.get(resource, 0)) + amount


# ================================================================ run, dood en skills

static func run_started() -> void:
	if not on():
		return
	_inst.write({"t": "run_start", "seed": RunState.run_seed, "difficulty": RunState.difficulty,
			"character": RunState.run_character(), "triangles": LevelManager.world_triangles})
	_inst.flush()


static var _won: bool = false
static var _end_loot: Dictionary = {}


## Player._finish_run: zo eindigt de run (gewonnen of niet) en dit is de buit, vlak voordat de buit
## naar de kluis gaat en RunState.end_run alles wist.
static func set_result(won: bool, loot: Dictionary) -> void:
	_won = won
	_end_loot = loot.duplicate()


## RunState.end_run: de run is voorbij.
static func run_ended(final_loot: Dictionary, seconds: float) -> void:
	if not on():
		return
	var won: bool = _won
	if final_loot.is_empty():
		final_loot = _end_loot
	_won = false
	_end_loot = {}
	_inst._close_room()
	_inst.write({"t": "run_end", "won": won, "seconds": snappedf(seconds, 0.1), "loot": final_loot,
			"rooms_cleared": RunState.cleared_room_count()})
	_inst.flush()


static func player_died(cause: String, at: Vector2) -> void:
	if not on():
		return
	if _inst._room_open:
		_inst._room["died"] = true
	_inst.write({"t": "death", "cause": _short(cause), "x": roundi(at.x), "y": roundi(at.y)})


## skill_tree._try_buy: 'qty' levels gekocht. Geeft per stat wat erbij kwam (SkillEffects.stat_bonuses
## voor en na: [vast, procent]) en wat het kostte.
static func skill_bought(skill_id: String, from_level: float, to_level: float, cost: Dictionary) -> void:
	if not on():
		return
	var before: Dictionary = SkillEffects.stat_bonuses(skill_id, from_level)
	var after: Dictionary = SkillEffects.stat_bonuses(skill_id, to_level)
	var gain: Dictionary = {}
	for stat in after:
		var a: Array = after[stat]
		var b: Array = before.get(stat, [0.0, 0.0])
		var flat: float = float(a[0]) - float(b[0])
		var pct: float = float(a[1]) - float(b[1])
		if not is_zero_approx(flat) or not is_zero_approx(pct):
			gain[stat] = {"flat": snappedf(flat, 0.0001), "percent": snappedf(pct, 0.0001)}
	_inst.write({"t": "skill_buy", "skill": skill_id, "from": from_level, "to": to_level,
			"cost": cost, "gain": gain})
	note_event("skill gekocht: " + skill_id)


# ================================================================ Godot-fouten en -waarschuwingen

func _add_error(kind: String, text: String, where: String) -> void:
	_error_mutex.lock()
	if _pending_errors.size() < MAX_ERRORS_PER_ROOM:
		_pending_errors.append([kind, text, where])
	_error_mutex.unlock()


func _drain_errors() -> void:
	if _pending_errors.is_empty():
		return
	_error_mutex.lock()
	var items: Array = _pending_errors.duplicate()
	_pending_errors.clear()
	_error_mutex.unlock()
	if not enabled:
		return
	for item in items:
		var text: String = _short(str(item[1]))
		var count: int = int(_errors_seen.get(text, 0)) + 1
		if _errors_seen.size() < MAX_ERRORS_PER_ROOM or _errors_seen.has(text):
			_errors_seen[text] = count
		if _room_open:
			var field: String = "warnings" if item[0] == "warning" else "errors"
			_room[field] = int(_room[field]) + 1
		if count == 1:
			write({"t": item[0], "text": text, "where": _short(str(item[2]))})
			note_event("%s: %s" % [item[0], text.left(60)])


## Vangt alles wat Godot als fout of waarschuwing meldt (push_error, push_warning, script- en
## engine-fouten). Draait mogelijk op een andere thread: alleen doorgeven, niets anders aanraken.
class ErrorCatcher extends Logger:
	var owner_log: PlayLog = null

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if owner_log == null:
			return
		var text: String = rationale if rationale != "" else code
		var where: String = "%s:%d (%s)" % [file, line, function]
		# Bij push_error/push_warning staat de plek in het script in de backtrace.
		for bt in script_backtraces:
			if bt != null and bt.get_frame_count() > 0:
				where = "%s:%d (%s)" % [bt.get_frame_file(0), bt.get_frame_line(0), bt.get_frame_function(0)]
				break
		owner_log._add_error("warning" if error_type == ERROR_TYPE_WARNING else "error", text, where)

	func _log_message(_message: String, _error: bool) -> void:
		pass  # gewone print()-regels horen niet in het log
