extends CanvasLayer
class_name SkillTreeTutorial
## SkillTreeTutorial – uitlegvak in de skill tree over hoe skills teruglopen (Daan, 12 dec).
## Verschijnt één keer per save (MetaProgress.planet_texts_seen krijgt "skilltree"), midden in beeld.
## Wegklikken met de knop, Enter of de bevestigknop op de controller. Meerdere vakken: "||" in de tekst.
##
## SSoT (rij world):
##   skilltree_tutorial_text   de tekst. "\n" = nieuwe regel, "||" = volgend vak. Leeg = geen uitleg.
##                             Ontbreekt de kolom, dan DEFAULT_TEXT (keuze Claude, nog bekijken).
##
## Ontwikkelaarsnotities:
## - Volgt de instelling "Tekstvakken op planeten" (StartMessage.texts_enabled): uit = geen uitleg.
## - F1 > Planeetteksten opnieuw (StartMessage.reset_seen) maakt planet_texts_seen leeg, dus dan komt
##   deze uitleg ook terug.
## - Geen eigen saveveld nodig: hergebruikt planet_texts_seen met sleutel SEEN_KEY.
## - Zolang het vak open is, slikt het alle klikken en toetsen, zodat je niet per ongeluk iets koopt.

const SEEN_KEY := "skilltree"
const COLUMN := "skilltree_tutorial_text"
const MAX_TEXT_LENGTH := 2000
const DEFAULT_TEXT := "Skills lopen terug!\n\nOp Normal verliezen je skills na elke run punten, afhankelijk van hoe lang de run duurde. Op Hard gebeurt dat al tijdens de run. Op Easy lopen gewone skills niet terug.||Keepium: zet een keepium in het ruitje rechtsboven een skill. Op Normal loopt die skill dan na de volgende run niet terug, op Hard loopt hij langzamer terug.||Deuren (zeshoeken) lopen op elke moeilijkheid terug, in stappen. Zakt een skill naar 0, dan zie je de skills erachter ook niet meer."

var _pages: PackedStringArray = []
var _page: int = 0
var _label: Label = null
var _button: Button = null
var _never: CheckBox = null


## Laat de uitleg zien als dat in deze save nog niet gebeurd is.
static func show_once(parent: Node) -> void:
	if parent == null or not StartMessage.texts_enabled():
		return
	var meta: MetaProgress = StartMessage._load_meta()
	if meta.planet_texts_seen.has(SEEN_KEY) or parent.get_node_or_null("SkillTreeTutorial") != null:
		return
	var tutorial := SkillTreeTutorial.new()
	tutorial.name = "SkillTreeTutorial"
	tutorial.layer = 50
	parent.add_child(tutorial)


func _ready() -> void:
	var text: String = DEFAULT_TEXT
	if Ssot.get_columns().has(COLUMN):
		text = Ssot.get_text("world", COLUMN, "").replace("\\n", "\n").left(MAX_TEXT_LENGTH)
	_pages = StartMessage._split_pages(text)
	if _pages.is_empty():
		queue_free()
		return
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.12, 0.95)
	style.border_color = Color(0.6, 0.65, 0.9, 0.9)
	style.set_border_width_all(2)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(640, 0)
	_label.add_theme_font_size_override("font_size", GameSettings.font_px(22))
	box.add_child(_label)
	# Ronde 37 (Daan en Maik): vinkje om de uitleg niet meer te tonen (staat standaard aan).
	_never = CheckBox.new()
	_never.text = tr("Niet meer tonen")
	_never.button_pressed = true
	_never.focus_mode = Control.FOCUS_ALL
	_never.add_theme_font_size_override("font_size", GameSettings.font_px(18))
	box.add_child(_never)
	_button = Button.new()
	_button.focus_mode = Control.FOCUS_ALL
	_button.pressed.connect(_next)
	box.add_child(_button)
	_show(0)
	_button.call_deferred("grab_focus")


func _show(index: int) -> void:
	_page = clampi(index, 0, _pages.size() - 1)
	_label.text = _pages[_page]
	var last: bool = _page >= _pages.size() - 1
	_button.text = tr("Begrepen") if last else tr("Volgende") + "  (%d/%d)" % [_page + 1, _pages.size()]


func _next() -> void:
	if _page < _pages.size() - 1:
		_show(_page + 1)
		return
	if _never == null or _never.button_pressed:
		var meta: MetaProgress = StartMessage._load_meta()
		if not meta.planet_texts_seen.has(SEEN_KEY):
			meta.planet_texts_seen.append(SEEN_KEY)
			var save_system = load("res://Systems/SaveSystem.gd").new()
			save_system.save_meta_progress(meta)
		# Ronde 37 (de echte oorzaak van "komt elke keer terug"): de skill tree heeft zijn eigen kopie van
		# de save (current_meta) en schreef die bij de eerste aankoop terug, zonder deze sleutel. Dus ook
		# daar bijschrijven.
		var host: Node = get_parent()
		if host != null and "current_meta" in host and host.current_meta is MetaProgress \
				and not host.current_meta.planet_texts_seen.has(SEEN_KEY):
			host.current_meta.planet_texts_seen.append(SEEN_KEY)
	queue_free()


## Klikken op de knop gaan gewoon door (de knop is een Control); al het andere stopt hier, zodat de
## boom eronder niets krijgt. Enter / bevestigknop = volgende.
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton):
		return
	if event is InputEventMouseButton and _button != null and _button.get_global_rect().has_point(event.position):
		return
	if event is InputEventMouseButton and _never != null and _never.get_global_rect().has_point(event.position):
		return
	if event.is_pressed() and not event.is_echo() and event.is_action("ui_accept"):
		_next()
	get_viewport().set_input_as_handled()
