extends CanvasLayer
class_name NewFindsPopup
## NewFindsPopup – venster "Nieuw gevonden" na een run en in het hoofdmenu (ronde 32, Daan 13 dec):
## alles wat je voor het eerst zag, vond of vrijspeelde sinds de vorige keer. Na sluiten is de lijst leeg.
##
## Gebruik: NewFindsPopup.show_if_new(self)   (doet niets als er niets nieuws is)
##
## Ontwikkelaarsnotities:
## - Leest Discovery.pending(); bij sluiten Discovery.clear_pending() (die schrijft ook naar schijf).
## - Lange lijsten scrollen (ScrollContainer), gegroepeerd per soort, in de volgorde van GROUP_ORDER.
## - Toegankelijk: sluiten met Esc, Enter, de knop of de controller (ui_cancel / ui_accept); lettergrootte
##   volgt de tekstgrootte-instelling (MenuUi gebruikt GameSettings.font_px).

signal closed

const GROUP_ORDER := ["unlock", "weapon", "module", "item", "loot", "faction", "scan", "unit", "boss", "neutral"]
const GROUP_TITLES := {
	"unlock": "Vrijgespeeld", "weapon": "Wapens", "module": "Modules", "item": "Items", "loot": "Grondstoffen",
	"faction": "Facties", "scan": "Factie-info (wrak gescand)", "unit": "Vijanden", "boss": "Bazen",
	"neutral": "Ruimte",
}

var _list: Array = []


static func show_if_new(parent: Node) -> NewFindsPopup:
	if parent == null or parent.has_node("NewFindsPopup"):
		return null
	var list: Array = Discovery.pending()
	if list.is_empty():
		return null
	var popup := NewFindsPopup.new()
	popup.name = "NewFindsPopup"
	popup._list = list
	parent.add_child(popup)
	return popup


func _ready() -> void:
	layer = 140
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(MenuUi.title(tr("Nieuw gevonden")))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_box)
	var groups: Dictionary = {}
	for pair in _list:
		groups.get_or_add(str(pair[0]), []).append(str(pair[1]))
	for cat in GROUP_ORDER:
		if not groups.has(cat):
			continue
		list_box.add_child(MenuUi.label(tr(GROUP_TITLES.get(cat, cat)), MenuUi.FONT_SIZE, MenuUi.TEXT_COLOR))
		for id in groups[cat]:
			var name_cat: String = "faction" if cat == "scan" else ("neutral" if cat == "neutral" else cat)
			list_box.add_child(MenuUi.label("• " + tr(Discovery.display_name(name_cat, id)), 18))
	list_box.add_child(MenuUi.label(tr("Alles staat in de bestiary (hoofdmenu)."), 16))
	var ok: Button = MenuUi.button(tr("Oké"), _close)
	box.add_child(ok)
	ok.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	Discovery.clear_pending()
	closed.emit()
	queue_free()
