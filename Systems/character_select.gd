extends Control
## CharacterSelect – personage kiezen bij een nieuw spel (Daan, 12 dec).
## Komt na de moeilijkheid (DifficultySelect). De keuze staat daarna vast in dit slot
## (MetaProgress.character); de startbuffs en het startwapen staan in de SSoT (zie Characters).
##
## Ontwikkelaarsnotities:
## - Geen character-rijen in de SSoT: meteen door naar het hoofdmenu (geen leeg scherm).
## - De uitleg onder elke knop komt uit description van de rij, ingekort tot MAX_DESCRIPTION tekens.

const NEXT_SCENE := "res://Systems/main_menu.tscn"
const MAX_DESCRIPTION := 200


func _ready() -> void:
	var ids: Array = Characters.ids()
	if ids.is_empty():
		push_warning("CharacterSelect: geen personages (data_type character) in de SSoT.")
		get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)
		return
	MenuBackground.create(self)
	MenuBackground.add_title(self)
	var box: VBoxContainer = MenuUi.centered_column(self, 620.0)
	box.add_child(MenuUi.spacer(80))
	box.add_child(MenuUi.title("Kies je piloot"))
	box.add_child(MenuUi.label("Dit kan daarna alleen nog veranderen met een nieuw spel."))
	box.add_child(MenuUi.spacer(12))
	var first: Button = null
	for character_id in ids:
		var b: Button = MenuUi.button(Ssot.get_text(character_id, "ingame_name", character_id), _choose.bind(character_id))
		box.add_child(b)
		var info: String = Ssot.get_text(character_id, "description", "").left(MAX_DESCRIPTION)
		if info != "":
			box.add_child(MenuUi.label(info, 17))
		if first == null:
			first = b
	if first != null:
		first.call_deferred("grab_focus")


func _choose(character_id: String) -> void:
	if not Characters.is_valid(character_id):
		return
	var save_system := SaveSystem.new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress()
	meta.character = character_id
	save_system.save_meta_progress(meta)
	get_tree().change_scene_to_file(NEXT_SCENE)
