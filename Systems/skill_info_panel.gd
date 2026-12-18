class_name SkillInfoPanel
extends PanelContainer
## SkillInfoPanel – het infovak naast de muis in de skill tree (Daan, 3 dec: mooier en duidelijker).
##
## Twee standen (Daan, 3 dec): COMPACT (standaard, voor ervaren spelers) en UITGEBREID.
## Wisselen: knop "Meer info" (als het vak vastgezet is), Tab, of Select op de controller.
## De keuze wordt per save onthouden (MetaProgress.skill_info_expanded, via skill_tree.gd).
##
## Compact: kop, omschrijving, status op één regel (+ reden als hij op slot zit), kosten als blokjes
## (vrijspelen / per level / koopstap; rood getal = te weinig, met wat je hebt erbij), keepium als
## vakje (vol/leeg) met een AUTO-label voor auto-vullen.
##
## Uitgebreid, vaste indeling, altijd in dezelfde volgorde:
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
## Handigheidjes (Daan, 3 dec; gebouwd 4 dec). Werken alleen als het vak VASTGEZET is (geselecteerde
## skill), anders loopt het vak met de muis mee en kun je er niet op klikken:
##   - keepium-vakje aanklikken = vullen / leeg maken (zelfde als K, Shift+klik, driehoek)
##   - AUTO aanklikken = auto-vullen aan/uit (zelfde als L, Ctrl+klik, vierkantje)
##   - kostenblokjes of de levelbalk aanklikken = één koopstap kopen (of vrijspelen), zelfde als
##     nog een keer op de skill klikken
##   - knop "Koopstap ×10 ▸" = volgende koopstap (rond: na ×50 weer ×1), naast Q/E en L1/R1
## Met de controller: muisje met de linker stick erop, kruisje = klikken (PadMenu).
## Het vak voert zelf niets uit: het stuurt action_requested("keepium" / "keepium_auto" / "buy" /
## "step_next") en skill_tree.gd doet de rest (dezelfde functies als de toetsen).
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
## Breedtes voor tekst die afbreekt (pixels). Moeten passen bij WIDTH en de marges in _set_frame
## (14 links en rechts) en _section (10 links, 8 rechts).
const INNER_W := WIDTH - 28.0
const SECTION_W := INNER_W - 18.0
## Titel naast "100 / 100".
const TITLE_W := INNER_W - 95.0

var _box: VBoxContainer = null
## Uitgebreide stand aan/uit. Zet hem met set_expanded(); skill_tree.gd bewaart hem in de save.
var expanded: bool = false
var _last_data: Dictionary = {}
var _last_meta: MetaProgress = null

## De speler heeft de stand gewisseld (knop). skill_tree.gd slaat dat op.
signal expanded_toggled(is_expanded: bool)
## Er is op een handigheidje in het vak geklikt: "keepium", "keepium_auto", "buy" of "step_next".
signal action_requested(action: String)

## Licht oplichten van iets klikbaars onder de muis.
const HOVER_TINT := Color(1.25, 1.25, 1.25)
## Is het vak nu vastgezet (dan zijn de handigheidjes klikbaar)? Wordt in show_info gezet.
var _pinned: bool = false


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
	_last_data = data
	_last_meta = meta
	_pinned = bool(data.get("pinned", 0.0))
	# Vastgezet: het hele vak vangt klikken op, zodat een klik naast een knopje de selectie niet
	# weghaalt. Niet vastgezet: klikken gaan door naar de boom (het vak volgt dan de muis).
	mouse_filter = Control.MOUSE_FILTER_STOP if _pinned else Control.MOUSE_FILTER_IGNORE
	# Eerst weghalen, dan pas vrijgeven: anders telt de oude inhoud nog mee bij reset_size().
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var accent: Color = data.get("accent", MUTED)
	_set_frame(accent)

	# 1. Kop
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _label(str(data.get("title", "")), 20, TEXT, TITLE_W)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var discovered: bool = bool(data.get("discovered", 0.0))
	var max_level: int = maxi(1, int(data.get("max_level", 100)))
	var level: int = clampi(int(data.get("level", 0)), 0, max_level)
	if discovered:
		head.add_child(_label("%d / %d" % [level, max_level], 18, accent, 0.0))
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
		if int(data.get("room", 0)) > 0:
			_make_clickable(bar, "buy", tr("Klik: één koopstap kopen"))
	var kind_text: String = str(data.get("kind_text", ""))
	if kind_text != "" and expanded:
		_box.add_child(_label(kind_text, 13, MUTED, INNER_W))

	# 2. Omschrijving
	var description: String = str(data.get("description", "")).strip_edges()
	if description != "":
		_box.add_child(_label(description, 15, TEXT, INNER_W))

	if expanded:
		_build_details(data, meta)
	else:
		_build_compact(data, meta)

	# 7. Klik en melding (en of het vak vastgezet is)
	var tone: String = str(data.get("status_tone", "info"))
	var hint: String = str(data.get("hint", ""))
	if hint != "":
		_box.add_child(_label(hint, 14, accent if tone != "bad" else MUTED, INNER_W))
	var message: String = str(data.get("message", ""))
	if message != "":
		_box.add_child(_label(message, 14, WARN, INNER_W))
	var pinned: bool = bool(data.get("pinned", 0.0))
	if pinned and expanded:
		_box.add_child(_label(tr("Vastgezet. Klik op de achtergrond of druk Esc om los te laten."), 12, MUTED, INNER_W))
	# Wisselknop. Alleen aan te klikken als het vak vastgezet is (anders loopt het met de muis mee);
	# Tab of Select werkt altijd.
	var toggle := Button.new()
	toggle.text = (tr("Minder info") if expanded else tr("Meer info")) + "  (Tab)"
	toggle.flat = true
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.add_theme_font_size_override("font_size", GameSettings.font_px(12))
	toggle.add_theme_color_override("font_color", MUTED)
	toggle.add_theme_color_override("font_hover_color", TEXT)
	toggle.mouse_filter = Control.MOUSE_FILTER_STOP if pinned else Control.MOUSE_FILTER_IGNORE
	toggle.pressed.connect(_on_toggle_pressed)
	_box.add_child(toggle)

	visible = true
	reset_size()
	_shrink_after_layout()


## Uitgebreid aan/uit en opnieuw opbouwen met de laatste gegevens.
func set_expanded(value: bool) -> void:
	if expanded == value:
		return
	expanded = value
	if visible and not _last_data.is_empty():
		show_info(_last_data, _last_meta)


func _on_toggle_pressed() -> void:
	set_expanded(not expanded)
	expanded_toggled.emit(expanded)


## Uitgebreide stand: de vakken STATUS, KOSTEN, KEEPIUM-SLOT en EXTRA met alle uitleg.
func _build_details(data: Dictionary, meta: MetaProgress) -> void:
	# 3. Status
	var tone: String = str(data.get("status_tone", "info"))
	var tone_color: Color = TONES.get(tone, INFO)
	var status := _section(tr("STATUS"), tone_color)
	status.add_child(_label(str(data.get("status_title", "")), 16, tone_color, SECTION_W))
	for line in data.get("status_lines", []):
		status.add_child(_label("• " + str(line), 14, TEXT, SECTION_W))

	# 4. Kosten (het hele vak aanklikken = één koopstap, zoals nog een keer op de skill klikken)
	var costs := _section(tr("KOSTEN"), MUTED)
	if unlock_needed_or_room(data):
		_make_clickable(costs.get_parent() as Control, "buy",
				tr("Klik: vrijspelen") if bool(data.get("unlock_needed", 0.0)) else tr("Klik: één koopstap kopen"))
	var unlock_needed: bool = bool(data.get("unlock_needed", 0.0))
	var unlock_cost: Dictionary = data.get("unlock_cost", {})
	if unlock_needed:
		_cost_row(costs, tr("Vrijspelen (eenmalig)"), unlock_cost, meta)
	else:
		_text_row(costs, tr("Vrijspelen (eenmalig)"), tr("betaald") if not unlock_cost.is_empty() else tr("niet nodig"), MUTED)
	_cost_row(costs, tr("Per level"), data.get("per_point", {}), meta)
	# Ronde 38: duurder na elke mijlpaal; laat zien wanneer en hoeveel.
	if str(data.get("per_point_note", "")) != "":
		_text_row(costs, "", str(data["per_point_note"]), MUTED)
	var room: int = int(data.get("room", 0))
	var step: int = int(data.get("step", 1))
	if room <= 0:
		_text_row(costs, tr("Koopstap ×%d") % step, tr("maximum bereikt"), MUTED)
	elif unlock_needed:
		_text_row(costs, tr("Koopstap ×%d") % step, tr("eerst vrijspelen"), MUTED)
	elif int(data.get("step_qty", 0)) > 0:
		_cost_row(costs, tr("Koopstap ×%d: +%d") % [step, int(data["step_qty"])], data.get("step_cost", {}), meta)
	else:
		var missing: String = str(data.get("step_missing", ""))
		_text_row(costs, tr("Koopstap ×%d") % step,
				tr("te weinig %s") % LootResources.display_name(missing) if missing != "" else tr("nu niet te koop"), BAD)
	if room > 0 and not unlock_needed:
		costs.add_child(_step_button(step))
	costs.add_child(_label(tr("Stap wisselen: de knop, Q / E of L1 / R1 (×1, ×10, ×25, ×50)"), 12, MUTED, SECTION_W))

	# 5. Keepium-slot
	var keep: Dictionary = data.get("keepium", {})
	if not keep.is_empty():
		var slot := _section(tr("KEEPIUM-SLOT"), KEEPIUM_COLOR)
		var filled: bool = bool(keep.get("filled", 0.0))
		_make_clickable(_text_row(slot, tr("Slot"), tr("gevuld") if filled else tr("leeg"), KEEPIUM_COLOR if filled else MUTED),
				"keepium", tr("Klik: slot leeg maken") if filled else tr("Klik: slot vullen"))
		_text_row(slot, tr("Prijs"), tr("%d Keepium per run") % int(keep.get("cost", 1)), TEXT)
		_make_clickable(_text_row(slot, tr("Auto-vullen"), tr("aan") if bool(keep.get("auto", 0.0)) else tr("uit"), TEXT),
				"keepium_auto", tr("Klik: auto-vullen aan/uit"))
		slot.add_child(_label(tr("Normal: loopt na de run niet terug. Hard: loopt langzamer terug."), 13, MUTED, SECTION_W))
		slot.add_child(_label(tr("Slot: aanklikken, K, Shift+klik of driehoek. Auto: aanklikken, L, Ctrl+klik of vierkantje."), 12, MUTED, SECTION_W))

	# 6. Extra (deur, overcharge)
	var extra: Array = data.get("extra_lines", [])
	if not extra.is_empty():
		var extra_box := _section(tr("EXTRA"), INFO)
		for line in extra:
			extra_box.add_child(_label(str(line), 14, TEXT, SECTION_W))


## Compacte stand: alleen wat een ervaren speler nodig heeft.
func _build_compact(data: Dictionary, meta: MetaProgress) -> void:
	# Status op één regel; zit hij op slot, dan de eerste reden erbij (anders snap je de klik niet).
	var tone_color: Color = TONES.get(str(data.get("status_tone", "info")), INFO)
	var lines: Array = data.get("status_lines", [])
	var status_text: String = str(data.get("status_title", ""))
	if str(data.get("status_tone", "")) == "bad" and not lines.is_empty():
		status_text += ": " + str(lines[0])
	_box.add_child(_label(status_text, 14, tone_color, INNER_W))

	var unlock_needed: bool = bool(data.get("unlock_needed", 0.0))
	var can_click: bool = unlock_needed_or_room(data)
	var tip: String = tr("Klik: vrijspelen") if unlock_needed else tr("Klik: één koopstap kopen")
	if unlock_needed:
		_make_clickable(_compact_cost_row(tr("Vrijspelen"), data.get("unlock_cost", {}), meta), "buy", tip)
	var per_level: HBoxContainer = _compact_cost_row(tr("Per level"), data.get("per_point", {}), meta)
	if str(data.get("per_point_note", "")) != "":
		_compact_text_row("", str(data["per_point_note"]), MUTED)
	if can_click:
		_make_clickable(per_level, "buy", tip)
	var step: int = int(data.get("step", 1))
	if not unlock_needed and int(data.get("room", 0)) > 0:
		if int(data.get("step_qty", 0)) > 0:
			_make_clickable(_compact_cost_row("×%d  (+%d)" % [step, int(data["step_qty"])], data.get("step_cost", {}), meta), "buy", tip)
		else:
			_compact_text_row("×%d" % step, tr("te weinig loot"), BAD)
		_box.add_child(_step_button(step))

	var keep: Dictionary = data.get("keepium", {})
	if not keep.is_empty():
		var row := _compact_row(tr("Keepium"))
		# Vakje + woord samen één klikvlak (vullen / leeg maken).
		var slot_click := HBoxContainer.new()
		slot_click.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_click.add_theme_constant_override("separation", 6)
		row.add_child(slot_click)
		var box := Panel.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.custom_minimum_size = Vector2(16, 16)
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var filled: bool = bool(keep.get("filled", 0.0))
		var box_style := StyleBoxFlat.new()
		box_style.bg_color = KEEPIUM_COLOR if filled else Color(0, 0, 0, 0)
		box_style.border_color = KEEPIUM_COLOR
		box_style.set_border_width_all(2)
		box_style.set_corner_radius_all(3)
		box.add_theme_stylebox_override("panel", box_style)
		slot_click.add_child(box)
		# Woord naast het vakje, zodat het ook zonder kleur te lezen is.
		slot_click.add_child(_label(tr("vol") if filled else tr("leeg"), 13, MUTED, 0.0))
		_make_clickable(slot_click, "keepium", tr("Keepium-slot gevuld. Klik: leeg maken (K / driehoek)") if filled \
				else tr("Keepium-slot leeg. Klik: vullen (K / driehoek)"))
		var auto_on: bool = bool(keep.get("auto", 0.0))
		var tag := _label(tr("AUTO"), 11, TEXT if auto_on else Color(MUTED, 0.5), 0.0)
		var tag_style := StyleBoxFlat.new()
		tag_style.bg_color = Color(KEEPIUM_COLOR, 0.8) if auto_on else Color(0, 0, 0, 0)
		tag_style.border_color = KEEPIUM_COLOR if auto_on else Color(MUTED, 0.4)
		tag_style.set_border_width_all(1)
		tag_style.set_corner_radius_all(3)
		tag_style.content_margin_left = 4
		tag_style.content_margin_right = 4
		tag.add_theme_stylebox_override("normal", tag_style)
		row.add_child(tag)
		_make_clickable(tag, "keepium_auto", tr("Auto-vullen %s. Klik: aan/uit (L / vierkantje)") % (tr("aan") if auto_on else tr("uit")))


## Rij met een vast-breed kopje links; geeft de rij terug.
func _compact_row(name_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	var left := _label(name_text, 13, MUTED, 0.0)
	left.custom_minimum_size = Vector2(96, 0)
	row.add_child(left)
	_box.add_child(row)
	return row


func _compact_text_row(name_text: String, value: String, color: Color) -> HBoxContainer:
	var row := _compact_row(name_text)
	row.add_child(_label(value, 13, color, 0.0))
	return row


## Kosten als blokjes naast elkaar: [kleur] aantal. Te weinig = rood, met "(heb x)" erbij.
## Geeft de rij terug (om hem klikbaar te maken).
func _compact_cost_row(name_text: String, cost: Dictionary, meta: MetaProgress) -> HBoxContainer:
	if CostText.is_invalid(cost):
		return _compact_text_row(name_text, tr("fout in de prijs"), BAD)
	if cost.is_empty():
		return _compact_text_row(name_text, "gratis", OK)
	var row := _compact_row(name_text)
	var chips := HFlowContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.add_theme_constant_override("h_separation", 10)
	for id in cost:
		var need: int = int(cost[id])
		var have: int = meta.get_amount(str(id)) if meta != null else 0
		var chip := HBoxContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_constant_override("separation", 4)
		chip.tooltip_text = LootResources.display_name(str(id))
		var dot := ColorRect.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.color = LootResources.color(str(id))
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.add_child(dot)
		var enough: bool = have >= need
		chip.add_child(_label(str(need) if enough else "%d (heb %d)" % [need, have], 14, TEXT if enough else BAD, 0.0))
		chips.add_child(chip)
	row.add_child(chips)
	return row


## Vangnet: één frame later nog een keer krimpen naar de echte maat (de labels krijgen hun breedte
## al bij het maken, zie _label, dus normaal verandert hier niets). Alleen na show_info, niet elk frame.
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


## wrap_width = 0: één regel, niet afbreken (korte waarden en kopjes).
## wrap_width > 0: tekst afbreken op die breedte (INNER_W in het vak, SECTION_W in een vakje).
func _label(text: String, font_size: int, color: Color, wrap_width: float = 0.0) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap_width > 0.0 else TextServer.AUTOWRAP_OFF
	# Eerst de lettergrootte, dan pas de breedte: de hoogte wordt met de juiste letter uitgerekend.
	label.add_theme_font_size_override("font_size", GameSettings.font_px(font_size))
	label.add_theme_color_override("font_color", color)
	if wrap_width > 0.0:
		# Meteen de echte breedte geven: dan rekent Godot de hoogte van de afgebroken tekst direct
		# goed uit (anders meet hij eerst met breedte 0 en wordt het vak één frame heel hoog).
		label.custom_minimum_size = Vector2(wrap_width, 0)
		label.size = Vector2(wrap_width, 0)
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


## Regel "naam ...... waarde". Geeft de rij terug (om hem klikbaar te maken).
func _text_row(parent: Control, name_text: String, value: String, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := _label(name_text, 14, MUTED)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right := _label(value, 14, color, 0.0)
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(right)
	parent.add_child(row)
	return row


## Kopje met daaronder per grondstof: blokje in de grondstofkleur, aantal, naam en wat je hebt.
func _cost_row(parent: Control, name_text: String, cost: Dictionary, meta: MetaProgress) -> void:
	if CostText.is_invalid(cost):
		_text_row(parent, name_text, tr("fout in de prijs (sheet)"), BAD)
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
		var have_label := _label(have_text, 13, OK if enough else BAD, 0.0)
		have_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(have_label)
		parent.add_child(row)


# ---------------------------------------------------------------- handigheidjes (klikbaar)

## Is er iets te kopen of vrij te spelen (anders heeft klikken op de kosten geen zin)?
func unlock_needed_or_room(data: Dictionary) -> bool:
	return bool(data.get("unlock_needed", 0.0)) or int(data.get("room", 0)) > 0


## Maakt een stukje van het vak klikbaar, maar alleen als het vak vastgezet is. Kinderen moeten
## MOUSE_FILTER_IGNORE hebben (labels en blokjes hier hebben dat al), dan krijgt dit stuk de klik.
func _make_clickable(target: Control, action: String, tip: String) -> void:
	if target == null or not _pinned:
		return
	target.mouse_filter = Control.MOUSE_FILTER_STOP
	target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	target.tooltip_text = tip
	target.mouse_entered.connect(func() -> void: target.modulate = HOVER_TINT)
	target.mouse_exited.connect(func() -> void: target.modulate = Color.WHITE)
	target.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			target.accept_event()
			_request(action))


## Knop met de huidige koopstap; klikken = volgende stap. Niet vastgezet: alleen ter info.
func _step_button(step: int) -> Button:
	var button := Button.new()
	button.text = "Koopstap ×%d  ▸" % step
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", GameSettings.font_px(13))
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.tooltip_text = tr("Volgende koopstap (×1, ×10, ×25, ×50). Ook Q / E of L1 / R1.")
	button.mouse_filter = Control.MOUSE_FILTER_STOP if _pinned else Control.MOUSE_FILTER_IGNORE
	button.pressed.connect(func() -> void: _request("step_next"))
	return button


## Pas na deze klik uitvoeren: skill_tree.gd bouwt het vak opnieuw op, en dat mag niet gebeuren
## terwijl Godot nog met de klik op een knopje in dit vak bezig is.
func _request(action: String) -> void:
	# Uitgesteld uitzenden met een Callable (geen emit_signal-tekst), zodat Godot ziet dat het signaal
	# gebruikt wordt (anders de waarschuwing "declared but never explicitly used").
	action_requested.emit.call_deferred(action)
