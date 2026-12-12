extends CanvasLayer
class_name CharacterPicker
## CharacterPicker – piloot kiezen bij ELKE nieuwe run (Daan, 12 dec: per run anders te kiezen).
## Een venster over het hoofdmenu of het game-over-scherm. Na de keuze roept het 'on_chosen' aan met
## het entry_id van het personage; daar start de aanroeper de run.
##
## Ontwikkelaarsnotities:
## - De laatste keuze staat in MetaProgress.character (alleen om die knop meteen te selecteren) en in
##   RunState.extra["character"] (geldt voor deze run; gaat mee in de run-save, dus ook na Continue).
## - Geen character-rijen in de SSoT: meteen on_chosen("") (geen leeg venster).
## - Terug (Esc / rondje) sluit het venster zonder een run te starten.

const MAX_DESCRIPTION := 200
var on_chosen: Callable
var _closing: bool = false


## Opent het venster boven 'parent'. 'done' krijgt het gekozen entry_id.
static func open(parent: Node, done: Callable) -> void:
	if parent == null or parent.get_node_or_null("CharacterPicker") != null:
		return
	if Characters.ids().is_empty():
		done.call("")
		return
	var picker := CharacterPicker.new()
	picker.name = "CharacterPicker"
	picker.layer = 40
	picker.on_chosen = done
	parent.add_child(picker)


## Daan (12 dec): het venster lag ónder het menu (MenuUi maakt een eigen laag 1) en je zag er doorheen.
## Nu: een (bijna) dichte achtergrond op deze laag en de knoppen op een laag erboven.
const BACKDROP := Color(0.02, 0.02, 0.05, 0.96)


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = BACKDROP
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # klikken gaan niet door naar het menu eronder
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box: VBoxContainer = MenuUi.centered_column(self, 620.0, layer + 1)
	box.add_child(MenuUi.spacer(60))
	box.add_child(MenuUi.title("Kies je piloot"))
	box.add_child(MenuUi.label("Elke run kun je opnieuw kiezen."))
	box.add_child(MenuUi.spacer(10))
	var last: String = SaveSystem.new().get_loaded_meta_progress().character
	var focus: Button = null
	for character_id in Characters.ids():
		var b: Button = MenuUi.button(Ssot.get_text(character_id, "ingame_name", character_id), _choose.bind(character_id))
		box.add_child(b)
		var info: String = Ssot.get_text(character_id, "description", "").left(MAX_DESCRIPTION)
		if info != "":
			box.add_child(MenuUi.label(info, 17))
		if focus == null or character_id == last:
			focus = b
	box.add_child(MenuUi.spacer(10))
	box.add_child(MenuUi.button("Terug", _close))
	if focus != null:
		focus.call_deferred("grab_focus")


func _choose(character_id: String) -> void:
	if _closing or not Characters.is_valid(character_id):
		return
	_closing = true
	var save_system := SaveSystem.new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress()
	meta.character = character_id
	save_system.save_meta_progress(meta)
	var done: Callable = on_chosen
	queue_free()
	if done.is_valid():
		done.call(character_id)


func _close() -> void:
	_closing = true
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
