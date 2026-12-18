extends Node2D
class_name WreckScanner
## WreckScanner – wrakken scannen voor de bestiary (ronde 32, Daan 13 dec: "als de wrakken zijn gescand
## dan komt er meer info over de facties bij te staan").
##
## Blijf een paar tellen dicht bij een wrakstuk van een factie: een ringetje om het wrak loopt vol.
## Vol = de factie is gescand (Discovery.scan_faction): de bestiary laat dan zien hoe die factie
## gemiddeld afwijkt (levens, snelheid, schild ...). Elke factie hoeft maar één keer.
##
## SSoT, rij world, kolom wreck_scan_settings ("range:180/time:2", keuze Claude, nog bekijken):
##   range   hoe dichtbij je moet zijn (pixels)
##   time    hoe lang je daar moet blijven (seconden)
##
## Ontwikkelaarsnotities:
## - Kijkt maar CHECK_SECONDS keer per seconde rond, via SpatialGrid (prestaties).
## - Weg van het wrak = de teller loopt langzaam terug (niet meteen 0), zodat een duwtje geen ramp is.
## - top_level: tekent het ringetje op de plek van het wrak, los van de draaiing van het schip.

const ROW := "world"
const COLUMN := "wreck_scan_settings"
const DEFAULTS := {"range": 180.0, "time": 2.0}
const LIMITS := {"range": [30.0, 1000.0], "time": [0.2, 30.0]}
const CHECK_SECONDS := 0.2
const RING_COLOR := Color(0.45, 0.95, 1.0, 0.9)
const DONE_SECONDS := 2.0

var _player: Node2D = null
var _wreck: Node2D = null
var _progress: float = 0.0
var _check_left: float = 0.0
var _done_text: String = ""
var _done_left: float = 0.0


static func attach(player: Node2D) -> void:
	if player == null or player.has_node("WreckScanner"):
		return
	var s := WreckScanner.new()
	s.name = "WreckScanner"
	s._player = player
	player.add_child(s)


static func setting(key: String) -> float:
	var out: float = float(DEFAULTS.get(key, 0.0))
	for part in Ssot.get_text(ROW, COLUMN, "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			out = kv[1].strip_edges().to_float()
	var lim: Array = LIMITS.get(key, [0.0, 100000.0])
	return clampf(out, lim[0], lim[1])


func _ready() -> void:
	top_level = true
	z_index = 40


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		queue_free()
		return
	if _done_left > 0.0:
		_done_left -= delta
		global_position = _player.global_position
		queue_redraw()
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		_pick_wreck()
	if _wreck == null:
		if _progress > 0.0:
			_progress = maxf(0.0, _progress - delta)
			queue_redraw()
		return
	if not is_instance_valid(_wreck) or _wreck.is_queued_for_deletion():
		_wreck = null
		return
	if _wreck.global_position.distance_to(_player.global_position) <= setting("range") + float(_wreck.call("radius")):
		_progress += delta
	else:
		_progress = maxf(0.0, _progress - delta)
	global_position = _wreck.global_position
	if _progress >= setting("time"):
		var faction: String = str(_wreck.get("wreck_faction"))
		if Discovery.scan_faction(faction):
			Sfx.play("wreck_scan", _wreck.global_position)
			_done_text = tr("Gescand: %s (zie bestiary)") % tr(Discovery.display_name("faction", faction))
			_done_left = GameSettings.text_seconds(DONE_SECONDS)
		_wreck = null
		_progress = 0.0
	queue_redraw()


## Het dichtstbijzijnde wrak van een factie die nog niet gescand is.
func _pick_wreck() -> void:
	var reach: float = setting("range") + 200.0
	var best: Node2D = null
	var best_d: float = INF
	for n in SpatialGrid.near(get_tree(), &"neutrals", _player.global_position, reach):
		if not is_instance_valid(n) or not n is NeutralBody or n.kind != "wreck":
			continue
		var faction: String = str(n.wreck_faction)
		if faction == "" or Discovery.is_scanned(faction):
			continue
		var d: float = n.global_position.distance_to(_player.global_position) - n.radius()
		if d < best_d and d <= setting("range"):
			best_d = d
			best = n
	if best != _wreck:
		_wreck = best
		if best == null:
			queue_redraw()


func _draw() -> void:
	if _done_left > 0.0:
		AccessMarks.draw_tag(self, ThemeDB.fallback_font, Vector2(0, -70), _done_text, RING_COLOR)
		return
	if _wreck == null or _progress <= 0.0:
		return
	var r: float = float(_wreck.call("radius")) + 14.0
	var part: float = clampf(_progress / setting("time"), 0.0, 1.0)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(RING_COLOR, 0.25), 2.0)
	draw_arc(Vector2.ZERO, r, -PI / 2.0, -PI / 2.0 + TAU * part, 32, RING_COLOR, 4.0)
