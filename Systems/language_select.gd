extends Control
## LanguageSelect – eerste scherm bij de allereerste start (Daan, 5 dec): kies je taal.
## Daarna: slotkeuze (pre_menu), bij een leeg slot de moeilijkheid, dan het hoofdmenu.
## De keuze wordt onthouden (GameSettings) en kan later in Instellingen veranderd worden.

const NEXT_SCENE := "res://Systems/pre_menu.tscn"


func _ready() -> void:
	MenuBackground.create(self)
	MenuBackground.add_title(self)
	var box: VBoxContainer = MenuUi.centered_column(self)
	box.add_child(MenuUi.spacer(120))
	# Bewust in beide talen: er is nog niets gekozen.
	box.add_child(MenuUi.title("Kies je taal  /  Choose your language"))
	box.add_child(MenuUi.spacer(16))
	var first: Button = null
	for code in GameSettings.LANGUAGES:
		var b: Button = MenuUi.button(Translations.language_name(code), _choose.bind(code))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		box.add_child(b)
		if first == null:
			first = b
	if first != null:
		first.call_deferred("grab_focus")


func _choose(code: String) -> void:
	GameSettings.set_value("language", code)
	get_tree().change_scene_to_file(NEXT_SCENE)
