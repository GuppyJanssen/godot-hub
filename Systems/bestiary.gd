extends CanvasLayer
class_name Bestiary
## Bestiary – naslagwerk in het hoofdmenu (ronde 32, Daan 13 dec): facties, vijanden, wapens, modules,
## items, ruimte (neutrals), grondstoffen en bazen. Alles staat erin, maar je ziet het pas als je
## het gezien of gevonden hebt (Discovery); de rest is "???".
##
## - Vijanden: naam, beschrijving en stats zodra je die vijand gezien hebt.
## - Facties: beschrijving zodra je een unit van die factie zag. Na het SCANNEN van een wrak van die
##   factie (WreckScanner) komt er meer bij: hoe de factie gemiddeld afwijkt van de andere facties
##   (levens, snelheid, schild, grootte, wapenschade) en de tekst uit de kolom bestiary_scan_text.
## - Teksten komen uit de SSoT (ingame_name, description, bestiary_scan_text). Lore = Maik.
##
## Ontwikkelaarsnotities:
## - Alles wordt pas uitgerekend als je een vak aanklikt (geen werk bij openen).
## - ItemList: werkt met muis, toetsenbord en controller. Esc / B sluit.
## - Vergelijking: gemiddelde van light/medium/heavy van deze factie tegen het gemiddelde van alle
##   facties zonder eigen hybride (één letter). Verschil onder COMPARE_MIN telt als "gemiddeld".

signal closed

const TABS := [
	["faction", "Facties"], ["unit", "Vijanden"], ["weapon", "Wapens"], ["module", "Modules"],
	["item", "Items"], ["neutral", "Ruimte"], ["loot", "Grondstoffen"], ["boss", "Bazen"],
]
const UNIT_TYPES := ["light", "medium", "heavy", "convoy", "tower", "factory", "outpost", "hq"]
const COMPARE_TYPES := ["light", "medium", "heavy"]
const COMPARE_STATS := [["max_health", "levens"], ["speed", "snelheid"], ["max_shield", "schild"], ["size", "grootte"]]
const COMPARE_MIN := 0.05
const UNKNOWN := "???"

var _tab: String = "faction"
var _list: ItemList = null
var _info: RichTextLabel = null
var _ids: Array = []


static func open(parent: Node) -> Bestiary:
	if parent == null or parent.has_node("Bestiary"):
		return null
	var b := Bestiary.new()
	b.name = "Bestiary"
	parent.add_child(b)
	return b


func _ready() -> void:
	layer = 135
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.07, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	root.add_child(MenuUi.title(tr("Bestiary")))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(tabs)
	for t in TABS:
		var b: Button = MenuUi.button(tr(t[1]), _show_tab.bind(t[0]), Vector2(140, 40))
		tabs.add_child(b)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root.add_child(body)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(420, 0)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_font_size_override("font_size", GameSettings.font_px(18))
	_list.item_selected.connect(_on_select)
	body.add_child(_list)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_info.add_theme_font_size_override("normal_font_size", GameSettings.font_px(18))
	_info.add_theme_font_size_override("bold_font_size", GameSettings.font_px(22))
	body.add_child(_info)
	var back: Button = MenuUi.button(tr("Terug"), _close)
	root.add_child(back)
	_show_tab("faction")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()


func _show_tab(tab: String) -> void:
	_tab = tab
	_ids = _entries(tab)
	_list.clear()
	var known_count: int = 0
	for id in _ids:
		var known: bool = Discovery.knows(tab, id)
		if known:
			known_count += 1
		_list.add_item(tr(Discovery.display_name(tab, id)) if known else UNKNOWN)
	_info.text = tr("%d van %d gevonden.") % [known_count, _ids.size()]
	if not _ids.is_empty():
		_list.grab_focus.call_deferred()


## Alle mogelijke ids van een soort, in de volgorde van de sheet.
func _entries(tab: String) -> Array:
	match tab:
		"faction":
			var out: Array = []
			for row in Ssot.get_ids("faction"):
				out.append(str(row).trim_prefix(EnemyStats.FACTION_PREFIX))
			return out
		"unit":
			var out: Array = []
			for row in Ssot.get_ids("faction"):
				var f: String = str(row).trim_prefix(EnemyStats.FACTION_PREFIX)
				if not Discovery.knows("faction", f):
					continue  # Daan 13 dec: ??? alleen bij facties die je al zag
				for u in UNIT_TYPES:
					if EnemyStats.exists(f, u):
						out.append("%s:%s" % [f, u])
			return out
		"weapon":
			return Ssot.get_ids("weapon_base")
		"module":
			return Ssot.get_ids("damage_type")
		"item":
			return Ssot.get_ids("player_item")
		"neutral":
			return Ssot.get_ids("neutral")
		"loot":
			return Ssot.get_ids("loot")
		"boss":
			return [QueenRoom.ID] + Ssot.get_ids("boss")
	return []


func _on_select(index: int) -> void:
	if index < 0 or index >= _ids.size():
		return
	var id: String = str(_ids[index])
	if not Discovery.knows(_tab, id):
		_info.text = "[b]%s[/b]\n\n%s" % [UNKNOWN, tr("Nog niet gevonden.")]
		return
	var lines: Array = ["[b]%s[/b]" % _esc(tr(Discovery.display_name(_tab, id)))]
	match _tab:
		"unit":
			_unit_info(id, lines)
		"faction":
			_faction_info(id, lines)
		_:
			var desc: String = Ssot.get_text(id, "description", "")
			if desc != "":
				lines.append(_esc(tr(desc)))
	_info.text = "\n\n".join(lines)


func _unit_info(id: String, lines: Array) -> void:
	var parts: PackedStringArray = id.split(":")
	if parts.size() != 2:
		return
	var f: String = parts[0]
	var u: String = parts[1]
	var desc: String = Ssot.get_text(EnemyStats.enemy_row(f, u), "description", "")
	if desc == "":
		desc = Ssot.get_text(EnemyStats.unit_row(u), "description", "")
	if desc != "":
		lines.append(_esc(tr(desc)))
	var stats: Array = []
	for s in COMPARE_STATS:
		var v: float = EnemyStats.value(f, u, s[0], 0.0)
		if v > 0.0:
			stats.append("%s: %s" % [tr(s[1]).capitalize(), str(snappedf(v, 0.1))])
	if not stats.is_empty():
		lines.append("\n".join(stats))


func _faction_info(f: String, lines: Array) -> void:
	var row: String = EnemyStats.faction_row(f)
	var desc: String = Ssot.get_text(row, "description", "")
	if desc != "":
		lines.append(_esc(tr(desc)))
	if not Discovery.is_scanned(f):
		lines.append("[i]%s[/i]" % tr("Scan een wrak van deze factie voor meer info."))
		return
	var extra: String = Ssot.get_text(row, "bestiary_scan_text", "")
	if extra != "":
		lines.append(_esc(tr(extra)))
	var compare: Array = []
	for s in COMPARE_STATS:
		var mine: float = _avg(f, s[0])
		var all: float = _avg_all(s[0])
		if mine <= 0.0 or all <= 0.0:
			continue
		var diff: float = mine / all - 1.0
		if absf(diff) < COMPARE_MIN:
			compare.append(tr("Gemiddeld %s") % tr(s[1]))
		else:
			compare.append(tr("%s %d%% %s dan andere facties") % [tr(s[1]).capitalize(), roundi(absf(diff) * 100.0), tr("meer") if diff > 0.0 else tr("minder")])
	for col in ["weapon_damage_factor", "weapon_range_factor", "weapon_fire_interval_factor"]:
		if Ssot.has_value(row, col):
			var factor: float = Ssot.get_number(row, col, 1.0)
			if absf(factor - 1.0) >= COMPARE_MIN:
				compare.append("%s: ×%s" % [tr(col), str(snappedf(factor, 0.01))])
	if not compare.is_empty():
		lines.append("\n".join(compare))


func _avg(f: String, stat: String) -> float:
	var total: float = 0.0
	var n: int = 0
	for u in COMPARE_TYPES:
		if EnemyStats.exists(f, u):
			total += EnemyStats.value(f, u, stat, 0.0)
			n += 1
	return total / n if n > 0 else 0.0


func _avg_all(stat: String) -> float:
	var total: float = 0.0
	var n: int = 0
	for row in Ssot.get_ids("faction"):
		var f: String = str(row).trim_prefix(EnemyStats.FACTION_PREFIX)
		if f.length() != 1:
			continue  # hybrides niet meetellen
		var v: float = _avg(f, stat)
		if v > 0.0:
			total += v
			n += 1
	return total / n if n > 0 else 0.0


## Tekst uit de sheet mag geen bbcode-tags bevatten (anders kan een cel de opmaak breken).
static func _esc(text: String) -> String:
	return text.replace("[", "[lb]")
