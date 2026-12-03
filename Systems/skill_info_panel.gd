class_name SkillInfoPanel
extends PanelContainer
## SkillInfoPanel – het infovak naast de muis in de skill tree (Daan, 3 dec: mooier en duidelijker).
##
## Vaste indeling, altijd in dezelfde volgorde:
##   1. Kop: naam, level "37 / 100" en een balk; daaronder soort en tier.
##   2. Omschrijving (tekst uit de SSOT).
##   3. Vak STATUS: OP SLOT / VRIJ TE SPELEN / TE KOOP / MAXIMUM, met de reden(en) in woorden.
##   4. Vak KOSTEN: vrijspelen (eenmalig), per level en de koopstap onder elkaar. Per grondstof een
##      gekleurd blokje + aantal + wat je hebt; tekort staat er in woorden bij (niet alleen in kleur).
##   5. Vak KEEPIUM-SLOT (alleen bij ontdekte skills).
##   6. Vak EXTRA (negatieve deur, overcharge), alleen als het geldt.
##   7. Onderaan: wat een klik nu doet, de laatste melding, en "Vastgezet" als een skill geselecteerd is.
##
## Gebruik: panel.show_info(data, meta). Welke sleutels data heeft: zie show_info().
##
## Ontwikkelaarsnotities:
## - Dit script tekent alleen; alle regels (wat op slot is, prijzen) komen uit skill_tree.gd.
## - De inhoud wordt bij elke show_info opnieuw opgebouwd. Dat gebeurt alleen bij hover/klik,
##   niet elk frame, dus dat is goedkoop genoeg en houdt de code simpel.
## - Kleuren zijn een aanvulling: elke staat heeft ook een woord (toegankelijk voor kleurenblinden).

const WIDTH := 360.0
const BG_COLOR := Color(0.06, 0.07, 0.10, 0.96)
const SECTION_BG := Color(1, 1, 1, 0.04)
const TEXT := Color(0.92, 0.93, 0.95)
const MUTED := Color(0.62, 0.65, 0.70)
const BAD := Color(0.95, 0.38, 0.35)
const WARN := Color(0.98, 0.74, 0.30)
const OK := Color(0.45, 0.88, 0.52)
const INFO := Color(0.55, 0.75, 1.0)
const TONES := {"bad": BAD, "warn": WARN, "ok": OK, "info": INFO}
const KEEPIUM_COLOR := Color(0.75, 0.25, 0.70)

var _box: VBoxContainer = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 0)
	visible = false
	z_index = 10
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_set_frame(MUTED)


## data (alles optioneel behalve title):
##   title, level, max_level, discovered (bool), kind_text, accent (Color), description,
##   status_tone ("bad"/"warn"/"ok"/"info"), status_title, status_lines (Array[String]),
##   unlock_cost (Dictionary, leeg = gratis), unlock_needed (bool: nog niet vrijgespeeld),
##   per_point (Dictionary), room (int: levels tot het maximum),
##   step (int), step_qty (int), step_cost (Dictionary), step_missing (String grondstof-id),
##   keepium (Dictionary {filled, cost, auto}; leeg = vak niet tonen),
##   extra_lines (Array[String]), hint (String), message (String), pinned (bool)
func show_info(data: Dictionary, meta: MetaProgress) -> void:
	if _box == null:
		return
	# Eerst weghalen, dan pas vrijgeven: anders telt de oude inhoud nog mee bij reset_size().
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var accent: Color = data.get("accent", MUTED)
	_set_frame(accent)

	# 1. Kop
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _label(str(data.get("title", "")), 20, TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var discovered: bool = bool(data.get("discovered", false))
	var max_level: int = maxi(1, int(data.get("max_level", 100)))
	var level: int = clampi(int(data.get("level", 0)), 0, max_level)
	if discovered:
		head.add_child(_label("%d / %d" % [level, max_level], 18, accent, false))
	_box.add_child(head)
	if discovered:
		var bar := ProgressBar.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		bar.max_value = max_level
		bar.value = level
		var fill := StyleBoxFlat.new()
		fill.bg_color = accent
		fill.set_corner_radius_all(3)
		var track := StyleBoxFlat.new()
		track.bg_color = Color(1, 1, 1, 0.10)
		track.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", track)
		_box.add_child(bar)
	var kind_text: String = str(data.get("kind_text", ""))
	if kind_text != "":
		_box.add_child(_label(kind_text, 13, MUTED))

	# 2. Omschrijving
	var description: String = str(data.get("description", "")).strip_edges()
	if description != "":
		_box.add_child(_label(description, 15, TEXT))

	# 3. Status
	var tone: String = str(data.get("status_tone", "info"))
	var tone_color: Color = TONES.get(tone, INFO)
	var status := _section("STATUS", tone_color)
	status.add_child(_label(str(data.get("status_title", "")), 16, tone_color))
	for line in data.get("status_lines", []):
		status.add_child(_label("• " + str(line), 14, TEXT))

	# 4. Kosten
	var costs := _section("KOSTEN", MUTED)
	var unlock_needed: bool = bool(data.get("unlock_needed", false))
	var unlock_cost: Dictionary = data.get("unlock_cost", {})
	if unlock_needed:
		_cost_row(costs, "Vrijspelen (eenmalig)", unlock_cost, meta)
	else:
		_text_row(costs, "Vrijspelen (eenmalig)", "betaald" if not unlock_cost.is_empty() else "niet nodig", MUTED)
	_cost_row(costs, "Per level", data.get("per_point", {}), meta)
	var room: int = int(data.get("room", 0))
	var step: int = int(data.get("step", 1))
	if room <= 0:
		_text_row(costs, "Koopstap ×%d" % step, "maximum bereikt", MUTED)
	elif unlock_needed:
		_text_row(costs, "Koopstap ×%d" % step, "eerst vrijspelen", MUTED)
	elif int(data.get("step_qty", 0)) > 0:
		_cost_row(costs, "Koopstap ×%d: +%d" % [step, int(data["step_qty"])], data.get("step_cost", {}), meta)
	else:
		var missing: String = str(data.get("step_missing", ""))
		_text_row(costs, "Koopstap ×%d" % step,
				"te weinig %s" % LootResources.display_name(missing) if missing != "" else "nu niet te koop", BAD)
	costs.add_child(_label("Stap wisselen: Q / E of L1 / R1 (×1, ×10, ×25, ×50)", 12, MUTED))

	# 5. Keepium-slot
	var keep: Dictionary = data.get("keepium", {})
	if not keep.is_empty():
		var slot := _section("KEEPIUM-SLOT", KEEPIUM_COLOR)
		var filled: bool = bool(keep.get("filled", false))
		_text_row(slot, "Slot", "gevuld" if filled else "leeg", KEEPIUM_COLOR if filled else MUTED)
		_text_row(slot, "Prijs", "%d Keepium per run" % int(keep.get("cost", 1)), TEXT)
		_text_row(slot, "Auto-vullen", "aan" if bool(keep.get("auto", false)) else "uit", TEXT)
		slot.add_child(_label("Normal: loopt na de run niet terug. Hard: loopt langzamer terug.", 13, MUTED))
		slot.add_child(_label("Slot: K, Shift+klik of driehoek. Auto: L, Ctrl+klik of vierkantje.", 12, MUTED))

	# 6. Extra (deur, overcharge)
	var extra: Array = data.get("extra_lines", [])
	if not extra.is_empty():
		var extra_box := _section("EXTRA", INFO)
		for line in extra:
			extra_box.add_child(_label(str(line), 14, TEXT))

	# 7. Klik en melding (en of het vak vastgezet is)
	var hint: String = str(data.get("hint", ""))
	if hint != "":
		_box.add_child(_label(hint, 14, accent if tone != "bad" else MUTED))
	var message: String = str(data.get("message", ""))
	if message != "":
		_box.add_child(_label(message, 14, WARN))
	if bool(data.get("pinned", false)):
		_box.add_child(_label("Vastgezet. Klik op de achtergrond of druk Esc om los te laten.", 12, MUTED))

	visible = true
	reset_size()
	_shrink_after_layout()


## Labels met regelafbreking worden bij het opbouwen gemeten alsof ze heel smal zijn (dus heel hoog);
## pas nadat Godot de breedte heeft uitgedeeld klopt hun hoogte. Daarom één frame later nog een keer
## krimpen naar de echte maat. Gebeurt alleen na show_info, niet elk frame.
func _shrink_after_layout() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		reset_size()


## Zet het paneel naast de muis, maar altijd binnen het scherm.
func place_near(mouse: Vector2, screen: Vector2) -> void:
	var gap := Vector2(24, 24)
	var pos: Vector2 = mouse + gap
	if pos.x + size.x > screen.x - 8.0:
		pos.x = mouse.x - gap.x - size.x
	if pos.y + size.y > screen.y - 8.0:
		pos.y = screen.y - 8.0 - size.y
	position = Vector2(maxf(8.0, pos.x), maxf(8.0, pos.y))


# ---------------------------------------------------------------- bouwstenen

func _set_frame(accent: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = BG_COLOR
	style.border_color = accent
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(14)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 8
	add_theme_stylebox_override("panel", style)


## wrap = false voor korte waarden rechts in een rij (een afbrekend label zonder breedte zou letter
## voor letter afbreken).
func _label(text: String, font_size: int, color: Color, wrap: bool = true) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Een vak met een kopje. Geeft de VBox terug waar de regels in komen.
func _section(heading: String, color: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = SECTION_BG
	style.border_color = Color(color, 0.6)
	style.border_width_left = 3
	style.set_corner_radius_all(5)
	style.set_content_margin_all(8)
	style.content_margin_left = 10
	panel.add_theme_stylebox_override("panel", style)
	var inner := VBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", 4)
	inner.add_child(_label(heading, 12, color))
	panel.add_child(inner)
	_box.add_child(panel)
	return inner


## Regel "naam ...... waarde".
func _text_row(parent: Control, name_text: String, value: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := _label(name_text, 14, MUTED)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right := _label(value, 14, color, false)
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(right)
	parent.add_child(row)


## Kopje met daaronder per grondstof: blokje in de grondstofkleur, aantal, naam en wat je hebt.
func _cost_row(parent: Control, name_text: String, cost: Dictionary, meta: MetaProgress) -> void:
	if CostText.is_invalid(cost):
		_text_row(parent, name_text, "fout in de prijs (sheet)", BAD)
		return
	if cost.is_empty():
		_text_row(parent, name_text, "gratis", OK)
		return
	parent.add_child(_label(name_text, 14, MUTED))
	for id in cost:
		var need: int = int(cost[id])
		var have: int = meta.get_amount(str(id)) if meta != null else 0
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		var dot := ColorRect.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.color = LootResources.color(str(id))
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var amount := _label("%d %s" % [need, LootResources.display_name(str(id))], 14, TEXT)
		amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(amount)
		var enough: bool = have >= need
		var have_text: String = "je hebt %d" % have if enough else "je hebt %d (tekort %d)" % [have, need - have]
		var have_label := _label(have_text, 13, OK if enough else BAD, false)
		have_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(have_label)
		parent.add_child(row)
