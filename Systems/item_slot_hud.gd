extends Control
class_name ItemSlotHud
## ItemSlotHud – het itemvak in beeld, rechtsonder (Daan, 5 dec). Zie ItemSlots.
##
## Per vak: een vierkant met het plaatje van het item (Placeholders/Items/<id>.png of Maiks eigen
## sprite), de naam eronder en de toets erboven ("Q / R3", volgt de ingestelde toets).
## Indrukken van "Item gebruiken" zet het eerste gevulde vak in.
##
## Ontwikkelaarsnotities:
## - Wordt door de HUD aangemaakt (hud.gd); alleen zichtbaar als er een speler is (in een run).
## - Tekent zichzelf met _draw (geen scène nodig). Hertekent alleen als ItemSlots.revision() verandert
##   of de toets/taal anders is.
## - Muis gaat er dwars doorheen (MOUSE_FILTER_IGNORE), zodat schieten niet wordt geblokkeerd.

const SLOT_SIZE := 72.0
const GAP := 10.0
const MARGIN := Vector2(40.0, 40.0)
const ICON_PADDING := 10.0

var _seen_revision: int = -1
var _seen_hint: String = ""
var _textures: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func _process(_delta: float) -> void:
	var in_run: bool = is_instance_valid(Game.active_player)
	visible = in_run
	if not in_run:
		return
	var count: int = ItemSlots.slot_count()
	var wanted := Vector2(count * SLOT_SIZE + (count - 1) * GAP, SLOT_SIZE + 52.0)
	if size != wanted:
		size = wanted
		position = get_viewport_rect().size - MARGIN - wanted
	var hint: String = KeyBindings.hint(InputDevice.USE_ITEM)
	if ItemSlots.revision() != _seen_revision or hint != _seen_hint:
		_seen_revision = ItemSlots.revision()
		_seen_hint = hint
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_tree().paused or not InputMap.has_action(InputDevice.USE_ITEM):
		return
	if event.is_action_pressed(InputDevice.USE_ITEM) and not event.is_echo():
		if ItemSlots.use():
			get_viewport().set_input_as_handled()
			queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var list: Array = ItemSlots.slots()
	draw_string(font, Vector2(0, 16), _seen_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.8))
	for i in list.size():
		var id: String = str(list[i])
		var box := Rect2(Vector2(i * (SLOT_SIZE + GAP), 24.0), Vector2(SLOT_SIZE, SLOT_SIZE))
		draw_rect(box, Color(0.05, 0.07, 0.12, 0.7))
		draw_rect(box, Color(0.7, 0.8, 1.0, 0.9 if id != "" else 0.35), false, 2.0)
		if id == "":
			continue
		var tex: Texture2D = _texture(id)
		if tex != null:
			draw_texture_rect(tex, box.grow(-ICON_PADDING), false)
		var label: String = ItemSlots.display_name(id)
		# Naam onder het vak, gecentreerd. Niet afkappen op de vakbreedte (6 dec (11): "Rode laarzen"
		# werd "Rode laarz"); wel binnen het scherm houden, want het vak staat rechtsonder.
		var text_width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var x: float = box.get_center().x - text_width * 0.5
		var screen_right: float = get_viewport_rect().size.x - global_position.x - 4.0
		x = clampf(x, -global_position.x + 4.0, maxf(-global_position.x + 4.0, screen_right - text_width))
		draw_string(font, Vector2(x, box.end.y + 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


func _texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var tex: Texture2D = null
	var path: String = PlaceholderArt.placeholder_path("Items", id)
	if path != "" and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_textures[id] = tex
	return tex
