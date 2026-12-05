extends Control
## DifficultySelect – moeilijkheid kiezen bij een nieuw spel (Daan, 5 dec).
## Komt na de slotkeuze als het slot nog leeg is. De keuze staat daarna vast in dit slot
## (MetaProgress.difficulty); veranderen kan alleen met een nieuw spel (een leeg slot).
## Wat de standen doen, staat in SkillDecay (verval van skills).

const NEXT_SCENE := "res://Systems/main_menu.tscn"
const NAMES := ["Easy", "Normal", "Hard"]
const DESCRIPTIONS := [
	"Skills lopen nooit terug.",
	"Skills lopen na elke run een stukje terug.",
	"Skills lopen al tijdens de run terug.",
]


func _ready() -> void:
	MenuBackground.create(self)
	MenuBackground.add_title(self)
	var box: VBoxContainer = MenuUi.centered_column(self, 620.0)
	box.add_child(MenuUi.spacer(100))
	box.add_child(MenuUi.title("Kies de moeilijkheid"))
	box.add_child(MenuUi.label("Dit kan daarna alleen nog veranderen met een nieuw spel."))
	box.add_child(MenuUi.spacer(12))
	var focus: Button = null
	for i in NAMES.size():
		var b: Button = MenuUi.button(NAMES[i], _choose.bind(i))
		box.add_child(b)
		box.add_child(MenuUi.label(DESCRIPTIONS[i], 17))
		if i == 1:
			focus = b
	if focus != null:
		focus.call_deferred("grab_focus")


func _choose(difficulty: int) -> void:
	var save_system := SaveSystem.new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress()
	meta.difficulty = clampi(difficulty, 0, 2)
	save_system.save_meta_progress(meta)
	print("MOEILIJKHEID: ", NAMES[meta.difficulty], " voor ", Game.active_save_slot)
	get_tree().change_scene_to_file(NEXT_SCENE)
