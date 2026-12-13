extends CanvasLayer
class_name FpsCounter
## FpsCounter – FPS linksboven als Instellingen > "FPS tonen" aan staat (GameSettings show_fps).
## Game (autoload) maakt er één aan; hij blijft tussen scènes bestaan. Alleen uiterlijk.

var _label: Label = null
var _left: float = 0.0


func _ready() -> void:
	layer = 140
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(8, 4)
	_label.add_theme_font_size_override("font_size", GameSettings.font_px(14))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.25
	var on: bool = bool(GameSettings.get_value("show_fps"))
	_label.visible = on
	if on:
		_label.text = "FPS %d" % Engine.get_frames_per_second()
