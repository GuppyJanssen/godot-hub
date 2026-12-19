extends CanvasLayer
class_name ChoicePanel
## ChoicePanel – een venster midden in beeld dat het spel pauzeert en een paar keuzes geeft
## (ronde 34: monoliet, thuisterminal met ruilbeurs en items vrijspelen).
##
## Gebruik:
##   ChoicePanel.open(parent, "Titel", "Uitleg", [
##       {"text": "Knoptekst", "info": "kleine tekst eronder", "enabled": true, "on_pick": callable},
##   ], "Sluiten")
## on_pick krijgt geen argumenten. Na een keuze sluit het venster, tenzij "keep_open": true in de optie
## (dan wordt on_pick aangeroepen en blijft het venster staan; handig voor kopen in een winkel).
##
## Bediening: muis/touch klikken, toetsenbord/controller met focus (pijltjes/D-pad, Enter/kruisje),
## Esc/rondje sluit. Werkt tijdens de pauze (process_mode ALWAYS).
##
## Ontwikkelaarsnotities:
## - Pauzeert met get_tree().paused en zet het bij sluiten alleen terug als HIJ het aanzette.
## - Esc wordt hier opgevangen (_input), zodat het pauzemenu niet tegelijk opengaat.
## - Er kan er maar één tegelijk open zijn (naam "ChoicePanel" op de huidige scène).

const BACKDROP := Color(0.02, 0.02, 0.05, 0.85)
const WIDTH := 640.0
## Ronde 44 (Daan 19 dec: "Items vrijspelen" viel onder het scherm): de knoppen staan in een lijst die
## scrollt (muiswiel, sleepbalk; met toetsenbord/controller scrollt hij mee met de focus). Titel, uitleg en
## de sluitknop blijven altijd in beeld. Ruimte voor de rest van het venster in pixels (layout).
const MAX_OPTIONS := 60
const FRAME_SPACE := 300.0
var _scroll: ScrollContainer = null
var _list: VBoxContainer = null

var _options: Array = []
var _closing: bool = false
var _paused_by_me: bool = false
var _box: VBoxContainer = null
var _title: String = ""
var _info: String = ""
var _close_text: String = "Sluiten"
var on_closed: Callable


static func open(parent: Node, title_text: String, info_text: String, options: Array, close_text: String = "Sluiten") -> ChoicePanel:
	if parent == null or not parent.is_inside_tree():
		return null
	var scene: Node = parent.get_tree().current_scene
	if scene == null or scene.get_node_or_null("ChoicePanel") != null:
		return null
	var panel := ChoicePanel.new()
	panel.name = "ChoicePanel"
	panel.layer = 45
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel._title = title_text
	panel._info = info_text
	panel._options = options.slice(0, MAX_OPTIONS)
	panel._close_text = close_text
	scene.add_child(panel)
	return panel


func _ready() -> void:
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	var dim := ColorRect.new()
	dim.color = BACKDROP
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_box = MenuUi.centered_column(self, WIDTH, layer + 1)
	_box.process_mode = Node.PROCESS_MODE_ALWAYS
	_rebuild()
	Sfx.play_ui("ui_pause")


## Opnieuw opbouwen (na een aankoop kunnen prijzen of knoppen veranderen).
func refresh(options: Array, info_text: String = "") -> void:
	_options = options.slice(0, MAX_OPTIONS)
	if info_text != "":
		_info = info_text
	_rebuild()


func _rebuild() -> void:
	for child in _box.get_children():
		child.queue_free()
	_box.add_child(MenuUi.title(_title))
	if _info != "":
		_box.add_child(MenuUi.label(_info, 18))
	_box.add_child(MenuUi.spacer(8))
	var first: Button = null
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.process_mode = Node.PROCESS_MODE_ALWAYS
	_box.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	_scroll.add_child(_list)
	for i in _options.size():
		var option: Variant = _options[i]
		if not option is Dictionary:
			continue
		var b: Button = MenuUi.button(str(option.get("text", "?")), _pick.bind(i), Vector2(WIDTH - 40.0, 46))
		b.disabled = option.get("enabled", true) == false
		_list.add_child(b)
		var info: String = str(option.get("info", ""))
		if info != "":
			_list.add_child(MenuUi.label(info, 16))
		if first == null and not b.disabled:
			first = b
	_fit_scroll.call_deferred()
	_box.add_child(MenuUi.spacer(8))
	var close_button: Button = MenuUi.button(_close_text, close)
	_box.add_child(close_button)
	(first if first != null else close_button).call_deferred("grab_focus")


## Zo hoog als de lijst, maar nooit hoger dan het scherm min de rest van het venster.
func _fit_scroll() -> void:
	if not is_instance_valid(_scroll) or not is_instance_valid(_list):
		return
	var room: float = maxf(120.0, get_viewport().get_visible_rect().size.y - FRAME_SPACE)
	_scroll.custom_minimum_size = Vector2(WIDTH - 20.0, minf(_list.get_combined_minimum_size().y, room))


func _pick(index: int) -> void:
	if _closing or index < 0 or index >= _options.size():
		return
	var option: Dictionary = _options[index]
	if option.get("enabled", true) == false:
		Sfx.play_ui("ui_error")
		return
	var action: Variant = option.get("on_pick", null)
	var keep: bool = option.get("keep_open", false) == true
	if not keep:
		close()
	Sfx.play_ui("ui_click")
	if action is Callable and (action as Callable).is_valid():
		(action as Callable).call()


func close() -> void:
	if _closing:
		return
	_closing = true
	name = "ChoicePanel_closed"  # een nieuw venster mag meteen open
	if _paused_by_me and is_inside_tree():
		get_tree().paused = false
	if on_closed.is_valid():
		on_closed.call()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
