extends Control
## DeathScreen – het game-over-scherm na de dood van de speler (Player._die()).
##
## Toont hoe lang de run duurde, tot welke ring je kwam en welke buit naar de kluis ging.
## Knoppen: Nieuwe run, Skill tree, Hoofdmenu. De focus staat standaard op Skill tree, zodat Enter,
## spatie of kruisje je meteen naar de skill tree brengt. Nieuwe run vraagt eerst een tweede druk,
## met een herinnering om je skills en keepium-slots aan te vullen (Daan, 28 nov).
##
## Bediening:
## - Muis en touch: tikken/klikken op een knop.
## - Controller/toetsenbord: de eerste knop krijgt focus; D-pad/pijltjes wisselen, kruisje/Enter kiest.
##   Rondje/Escape (ui_cancel) = Hoofdmenu. De linker stick bestuurt het muisje via PadMenu.
##
## Ontwikkelaarsnotities:
## - Op het moment dat dit scherm opent is de run al afgesloten: buit gestort, verval verrekend
##   (RunState.end_run), save gewist. Dit scherm leest alleen Game.get_meta("last_run_summary").
## - Ontbreekt de samenvatting (bijv. scène los gestart in de editor), dan staan er nullen.
## - "Nieuwe run" doet hetzelfde als New Run in het hoofdmenu, maar zonder seed-veld (willekeurig)
##   en met de moeilijkheid van de run die net eindigde.

const MAIN_MENU := "res://Systems/main_menu.tscn"
const SKILL_TREE := "res://Systems/SkillTree.tscn"
const GAME_ROOM := "res://World/Levels/game_room.tscn"
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]

var _summary: Dictionary = {}
var _leaving: bool = false
## Nieuwe run is één keer ingedrukt: de herinnering staat in beeld, nog een keer = starten.
var _new_run_armed: bool = false
var _reminder: Label = null
var _new_run_button: Button = null


func _ready() -> void:
	MenuBackground.create(self)
	Sfx.play_music("game_over", 0.3)  # korte stinger, herhaalt niet (loop false in Sfx.MUSIC)
	var raw: Variant = Game.get_meta("last_run_summary", {}) if is_instance_valid(Game) else {}
	_summary = raw if raw is Dictionary else {}
	_build_ui()
	# Na de run: wat je voor het eerst vond of vrijspeelde (ronde 32, Daan 13 dec).
	NewFindsPopup.show_if_new.call_deferred(self)


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(520, 0)
	center.add_child(box)

	var won: bool = bool(_summary.get("won", false))
	var title := _label("BAAS VERSLAGEN!" if won else "SCHIP VERNIETIGD", 52,
			Color(0.5, 1.0, 0.6) if won else Color(1.0, 0.35, 0.3))
	box.add_child(title)
	box.add_child(_label(_stats_text(), 22, Color(0.85, 0.85, 0.9)))
	box.add_child(_label(_loot_text(), 20, Color(0.75, 0.9, 0.75)))
	# Samenvatting (Daan 12 dec): waardoor je doodging en hoeveel skillpunten er terugliepen.
	if won:
		box.add_child(_label(tr("Bossoverwinningen: %d. De wereld wordt groter.") % SaveSystem.new().get_loaded_meta_progress().boss_wins, 20, Color(0.7, 1.0, 0.75)))
	else:
		box.add_child(_label(tr("Gedood door: %s") % str(_summary.get("cause", "?")).left(80), 20, Color(1.0, 0.7, 0.6)))
	box.add_child(_label(_decay_text(), 20, Color(0.85, 0.8, 1.0)))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	box.add_child(spacer)

	_reminder = _label("Vergeet niet je skills aan te vullen in de skill tree (en je keepium-slots).\nDruk nog een keer op Nieuwe run om toch te starten.", 20, Color(1.0, 0.85, 0.3))
	_reminder.visible = false
	box.add_child(_reminder)
	_new_run_button = _button(box, "Nieuwe run", _on_new_run)
	var tree_button := _button(box, "Skill tree", _go.bind(SKILL_TREE))
	_button(box, "Hoofdmenu", _go.bind(MAIN_MENU))
	tree_button.grab_focus()


func _label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", GameSettings.font_px(font_size))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 6)
	return lbl


func _button(parent: Node, text: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(320, 56)  # groot genoeg voor touch
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", GameSettings.font_px(24))
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn


func _stats_text() -> String:
	var seconds: int = maxi(0, int(float(_summary.get("seconds", 0.0))))
	var diff: int = clampi(int(_summary.get("difficulty", 1)), 0, DIFFICULTY_NAMES.size() - 1)
	return tr("Tijd: %d:%02d   ·   Ring: %d   ·   %s") % [floori(seconds / 60.0), seconds % 60,
			int(_summary.get("ring", 0)), DIFFICULTY_NAMES[diff]]


func _loot_text() -> String:
	var loot: Variant = _summary.get("loot", {})
	if not loot is Dictionary or loot.is_empty():
		return "Geen buit meegenomen."
	var parts: PackedStringArray = []
	for id in LootResources.ids():  # vaste SSOT-volgorde
		var amount: int = int(loot.get(id, 0))
		if amount > 0:
			parts.append("%s +%d" % [LootResources.display_name(id), amount])
	return tr("Naar de kluis: ") + ", ".join(parts) if not parts.is_empty() else tr("Geen buit meegenomen.")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go(MAIN_MENU)


func _on_new_run() -> void:
	if _leaving:
		return
	if not _new_run_armed:
		_new_run_armed = true
		_reminder.visible = true
		_new_run_button.text = "Toch nieuwe run starten"
		return
	CharacterPicker.open(self, _start_after_pick)


func _start_after_pick(character_id: String) -> void:
	if _leaving:
		return
	RunState.start_new_run(clampi(int(_summary.get("difficulty", 1)), 0, 2), -1, character_id)
	if is_instance_valid(Game):
		Game.should_load_run = false
	if is_instance_valid(LevelManager):
		LevelManager.reset_manager_for_new_run()
	_go(GAME_ROOM)


## Eén scènewissel tegelijk (dubbelklik of klik + controller in hetzelfde frame).
func _go(path: String) -> void:
	if _leaving:
		return
	_leaving = true
	if is_instance_valid(Game):
		Game.remove_meta("last_run_summary")
	get_tree().change_scene_to_file(path)


## Ronde 43 (Daan 19 dec): hoe lang de run duurde, hoeveel skills terugliepen (en hoeveel beschermd waren
## met keepium) en hoeveel punten samen. Bijvoorbeeld:
## "Run duur: 5 min 12 s · Teruggelopen skills: 4 (1 beschermd) · Totaal 21 punten omlaag"
func _decay_text() -> String:
	var seconds: int = maxi(0, roundi(SkillDecay.last_seconds))
	var duration: String = tr("%d min %d s") % [floori(seconds / 60.0), seconds % 60]
	var skills: String = str(SkillDecay.last_affected)
	if SkillDecay.last_protected > 0:
		skills += " " + tr("(%d beschermd)") % SkillDecay.last_protected
	return tr("Run duur: %s   ·   Teruggelopen skills: %s   ·   Totaal %d punten omlaag") % [
			duration, skills, roundi(SkillDecay.last_lost)]
