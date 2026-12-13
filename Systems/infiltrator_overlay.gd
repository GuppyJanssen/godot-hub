extends Node2D
class_name InfiltratorOverlay
## InfiltratorOverlay – de skill Infiltrator (idee Daan 3 dec, goedgekeurde mijlpalen 4 dec; gebouwd ronde 29).
## Binnen een cirkel om het schip zie je de levens (en het schild) van vijanden en gebouwen als balkjes.
##
## Waarden komen uit de skill-rij skill_infiltrator (SSoT, kolom skill_milestones), als stats in Mods:
##   infiltrator_range       straal van de cirkel in pixels (0 = skill niet gekocht: niets tekenen)
##   factory_units_visible   25: hoeveel units een fabriek nog maakt (FactoryIndicator, bestond al)
##   infiltrator_info        50: zwaktes en weerstanden onder het balkje (damage_type_modifier van de vijand)
##   infiltrator_sight       75: de zichtcirkel van vijanden (behavior_scan_radius)
## Nog niet gebouwd (staat in Open punten 11): stealth bij wrakken, inhoud van wrakken zien.
##
## Ontwikkelaarsnotities:
## - Kind van de speler met top_level = true: tekent in wereldcoördinaten, beweegt niet mee met het schip.
## - Prestaties: de lijst met doelen wordt maar elke REFRESH seconden opnieuw gemaakt; tekenen elke frame.
## - Verstopte units (in een stofwolk, modulate.a laag) worden niet getoond: de skill mag stof niet omzeilen.
## - Alles begrensd: straal max MAX_RANGE, hooguit MAX_TARGETS balkjes tegelijk.

const RANGE_STAT := "infiltrator_range"
const INFO_STAT := "infiltrator_info"
const SIGHT_STAT := "infiltrator_sight"
const MAX_RANGE := 4000.0
const MAX_TARGETS := 60
const REFRESH := 0.15
const BAR_SIZE := Vector2(64, 7)
const SHIELD_COLOR := Color(0.4, 0.8, 1.0)
const FONT_SIZE := 13

var _player: Node2D = null
var _targets: Array = []
var _refresh_left: float = 0.0


static func attach(player: Node2D) -> void:
	if player == null or player.has_node("InfiltratorOverlay"):
		return
	var overlay := InfiltratorOverlay.new()
	overlay.name = "InfiltratorOverlay"
	overlay._player = player
	player.add_child(overlay)


func _ready() -> void:
	top_level = true
	z_index = 60
	global_position = Vector2.ZERO


func _process(delta: float) -> void:
	var reach: float = clampf(Mods.flat_total(RANGE_STAT), 0.0, MAX_RANGE)
	if reach <= 0.0 or not is_instance_valid(_player):
		if not _targets.is_empty():
			_targets.clear()
			queue_redraw()
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = REFRESH
		_collect(reach)
	global_position = Vector2.ZERO
	queue_redraw()


func _collect(reach: float) -> void:
	_targets.clear()
	var origin: Vector2 = _player.global_position
	for group in ["enemies", "factories"]:
		for node in get_tree().get_nodes_in_group(group):
			if _targets.size() >= MAX_TARGETS:
				return
			if not node is Node2D or not is_instance_valid(node) or _targets.has(node):
				continue
			var n: Node2D = node
			if not n.is_visible_in_tree() or n.modulate.a < 0.3:
				continue  # verstopt (stofwolk): niet verraden
			if n.global_position.distance_to(origin) > reach:
				continue
			if _health(n).y > 0.0:
				_targets.append(n)


## (levens, max) van een unit of gebouw; (0, 0) als het onbekend is.
static func _health(n: Node) -> Vector2:
	if "current_health" in n and "max_health" in n:
		return Vector2(float(n.get("current_health")), float(n.get("max_health")))
	if "spawner_current_health" in n and "spawner_max_health" in n:
		return Vector2(float(n.get("spawner_current_health")), float(n.get("spawner_max_health")))
	return Vector2.ZERO


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var info: bool = Mods.flat_total(INFO_STAT) > 0.0
	var sight: bool = Mods.flat_total(SIGHT_STAT) > 0.0
	for node in _targets:
		if not is_instance_valid(node):
			continue
		var n: Node2D = node
		var hp: Vector2 = _health(n)
		if hp.y <= 0.0:
			continue
		var frac: float = clampf(hp.x / hp.y, 0.0, 1.0)
		var radius_raw: Variant = n.get("body_radius")
		var radius: float = float(radius_raw) if radius_raw is float else 40.0
		var top: Vector2 = n.global_position + Vector2(-BAR_SIZE.x * 0.5, -radius - 18.0)
		draw_rect(Rect2(top, BAR_SIZE), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top, Vector2(BAR_SIZE.x * frac, BAR_SIZE.y)), Color(1.0 - frac, 0.25 + 0.65 * frac, 0.25))
		var shield: Variant = n.get("shield")
		if shield is EnemyShield and (shield as EnemyShield).max_value > 0.0:
			var s: EnemyShield = shield
			var sfrac: float = clampf(s.current / s.max_value, 0.0, 1.0)
			draw_rect(Rect2(top - Vector2(0, 5), Vector2(BAR_SIZE.x * sfrac, 3)), SHIELD_COLOR)
		if sight and "scan_radius" in n:
			var scan: float = clampf(float(n.get("scan_radius")), 0.0, MAX_RANGE)
			if scan > 0.0:
				draw_arc(n.global_position, scan, 0.0, TAU, 48, Color(1.0, 0.8, 0.3, 0.25), 2.0)
		if info:
			var text: String = _weakness_text(n)
			if text != "":
				draw_string(font, top + Vector2(0, BAR_SIZE.y + 13.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(1, 1, 1, 0.85))


## "zwak: acid · sterk: heat" uit damage_type_modifier van de vijand (factie of eigen rij).
static func _weakness_text(n: Node) -> String:
	if not "faction" in n or not "unit_type" in n:
		return ""
	var table: String = EnemyStats.text(str(n.get("faction")), str(n.get("unit_type")), "damage_type_modifier", "")
	var weak: Array = []
	var strong: Array = []
	for part in table.split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() != 2 or not kv[1].strip_edges().is_valid_float():
			continue
		var f: float = kv[1].strip_edges().to_float()
		if f > 1.0:
			weak.append(kv[0].strip_edges())
		elif f < 1.0:
			strong.append(kv[0].strip_edges())
	var parts: Array = []
	if not weak.is_empty():
		parts.append(TranslationServer.translate("zwak") + ": " + ", ".join(weak))
	if not strong.is_empty():
		parts.append(TranslationServer.translate("sterk") + ": " + ", ".join(strong))
	return " · ".join(parts)
