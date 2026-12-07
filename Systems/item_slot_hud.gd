extends Control
class_name ItemSlotHud
## ItemSlotHud – het itemvak in beeld, rechtsboven onder de loot-lijst (Daan 7 dec (18): midden onderin zat
## het schip er precies achter als je van onderen een kamer binnenkwam). Zie ItemSlots.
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
## - Boven de vakken (7 dec): kleine iconen van wat de hele run werkt (Floor Manager, vloek Onrust,
##   magneet-items met "×2" als je er meer hebt). Die zitten niet in een vak en gebruik je niet zelf.

const SLOT_SIZE := 72.0
const GAP := 10.0
const MARGIN := Vector2(40.0, 40.0)
const ICON_PADDING := 10.0
## Rij met run-iconen boven de vakken.
const PASSIVE_SIZE := 28.0
const PASSIVE_ROW := 36.0

var _seen_revision: int = -1
var _seen_hint: String = ""
var _textures: Dictionary = {}
var _timer_redraw: float = 0.0
## De loot-lijst (CurrencyContainer) waaronder het vak staat; zet de HUD. Zonder: rechtsboven.
var follow: Control = null
## Ruimte tussen de loot-lijst en het vak (pixels, alleen uiterlijk).
const BELOW_LOOT_GAP := 16.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)  # plek zelf uitrekenen in _process (onder de loot-lijst)


func _process(delta: float) -> void:
	var in_run: bool = is_instance_valid(Game.active_player)
	visible = in_run
	if not in_run:
		return
	var count: int = ItemSlots.slot_count()
	var passive_count: int = _passive().size()
	var width: float = maxf(count * SLOT_SIZE + (count - 1) * GAP, passive_count * (PASSIVE_SIZE + 6.0))
	var wanted := Vector2(width, SLOT_SIZE + 52.0 + PASSIVE_ROW)
	var screen: Vector2 = get_viewport_rect().size
	var top: float = MARGIN.y
	if is_instance_valid(follow) and follow.visible:
		top = follow.global_position.y + follow.size.y + BELOW_LOOT_GAP
	var wanted_pos := Vector2(screen.x - MARGIN.x - wanted.x, top)
	if size != wanted or position != wanted_pos:
		size = wanted
		position = wanted_pos
		queue_redraw()
	# Magneten lopen af: één keer per seconde de resterende tijd opnieuw tekenen.
	if not MagnetItems.owned().is_empty():
		_timer_redraw -= delta
		if _timer_redraw <= 0.0:
			_timer_redraw = 1.0
			queue_redraw()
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
	# Run-iconen bovenaan (rechts uitgelijnd, zoals het vak).
	var passive: Array = _passive()
	for i in passive.size():
		var pid: String = str(passive[i][0])
		var row_width: float = passive.size() * (PASSIVE_SIZE + 6.0) - 6.0
		var spot := Rect2(Vector2((size.x - row_width) * 0.5 + i * (PASSIVE_SIZE + 6.0), 0.0), Vector2(PASSIVE_SIZE, PASSIVE_SIZE))
		draw_rect(spot, Color(0.05, 0.07, 0.12, 0.6))
		var ptex: Texture2D = _texture(pid)
		if ptex != null:
			draw_texture_rect(ptex, spot.grow(-3.0), false)
		if int(passive[i][1]) > 1:
			draw_string(font, spot.end + Vector2(-14.0, -2.0), "×" + str(passive[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
		if MagnetItems.is_magnet(pid):
			var left: int = ceili(MagnetItems.seconds_left(pid))
			draw_string(font, spot.position + Vector2(1.0, 10.0), "%d:%02d" % [int(left / 60.0), left % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.9))
	# Toets boven de vakken, gecentreerd.
	var hint_width: float = font.get_string_size(_seen_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, Vector2((size.x - hint_width) * 0.5, PASSIVE_ROW + 16), _seen_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.8))
	for i in list.size():
		var id: String = str(list[i])
		var slots_width: float = list.size() * SLOT_SIZE + (list.size() - 1) * GAP
		var box := Rect2(Vector2((size.x - slots_width) * 0.5 + i * (SLOT_SIZE + GAP), PASSIVE_ROW + 24.0), Vector2(SLOT_SIZE, SLOT_SIZE))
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


## Wat de hele run werkt: [[id, aantal], ...].
func _passive() -> Array:
	var out: Array = []
	if FloorManager.is_owned():
		out.append([FloorManager.ROW, 1])
	if CurseTeleport.is_active():
		out.append([CurseTeleport.ROW, 1])
	var magnets: Dictionary = MagnetItems.owned()
	for id in magnets:
		out.append([id, magnets[id]])
	return out


func _texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var tex: Texture2D = null
	var path: String = PlaceholderArt.placeholder_path("Items", id)
	if path != "" and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_textures[id] = tex
	return tex
