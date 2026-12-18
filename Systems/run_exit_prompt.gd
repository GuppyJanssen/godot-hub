extends CanvasLayer
class_name RunExitPrompt
## RunExitPrompt – na het verslaan van de baas (ronde 37, Daan): een knop onderin beeld "Run afsluiten".
## Zo kun je eerst de buit oppakken; de knop roept Player.complete_win aan (credits, buit naar de kluis).
##
## Ontwikkelaarsnotities:
## - Bediening: muisklik, Enter (ui_accept) of de bevestigknop op de controller (de knop krijgt focus).
##   Geen pauze: de kamer loopt gewoon door.
## - Tekst via tr(); lettergrootte via GameSettings.font_px. Eén tegelijk (naam "RunExitPrompt").
## - Placeholder-geluid: ui_click (bestaat al).

var _player: Node = null


static func show_for(player: Node) -> void:
	if player == null or not player.is_inside_tree():
		return
	var root: Node = player.get_tree().current_scene
	if root == null or root.get_node_or_null("RunExitPrompt") != null:
		return
	var prompt := RunExitPrompt.new()
	prompt.name = "RunExitPrompt"
	prompt.layer = 40
	prompt._player = player
	root.add_child(prompt)


func _ready() -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = tr("De baas is verslagen! Pak de buit en sluit dan de run af.")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", GameSettings.font_px(22))
	box.add_child(label)
	var button := Button.new()
	button.text = tr("Run afsluiten")
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", GameSettings.font_px(24))
	button.custom_minimum_size = Vector2(280, 56)
	button.pressed.connect(_on_pressed)
	box.add_child(button)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Alleen met de controller meteen focus: met het toetsenbord zou spatie (ui_accept) per ongeluk afsluiten.
	if InputDevice.using_pad():
		button.call_deferred("grab_focus")


func _on_pressed() -> void:
	Sfx.play_ui("ui_click")
	if is_instance_valid(_player) and _player.has_method("complete_win"):
		_player.complete_win()
	queue_free()
