extends Control
## CreditsScreen – credits na het verslaan van een baas (archief: "na boss 1-3 beginnen de credits en
## worden onderbroken doordat de wereld groeit; na boss 4 lopen ze door"). Ronde 34, voorstel Claude.
##
## - Na baas 1-3 (kort): de namen schuiven short_seconds omhoog, dan "De wereld groeit..." en daarna
##   het eindscherm (death_screen: buit, tijd, knoppen Nieuwe run / Skill tree / Hoofdmenu).
## - Na eindbaas 4 (lang): de credits lopen helemaal door (full_seconds), dan "Bedankt voor het spelen!".
## - Overslaan: Enter/spatie/kruisje of Esc/rondje, of klikken/tikken.
##
## SSoT rij credits (data_type settings):
##   ingame_name        titel bovenaan (werktitel van het spel)
##   description        de namen: "Rol: Naam; Rol: Naam; ..." (Daan/Maik vullen aan)
##   special_settings   "short_seconds:8/full_seconds:45/grow_seconds:2.5" (keuze Claude, nog bekijken)
##
## Ronde 37 (Daan): na baas 1-3 breken de credits eerder af en lijkt het mis te gaan: ruis, gekraak en
##   trillende letters (glitch_seconds), kort zwart (black_seconds), daarna "De wereld is gegroeid".
##   special_settings ook: glitch_seconds:1.4/black_seconds:0.8 (keuze Claude, nog bekijken).
##   Toegankelijkheid: hoe fel de ruis flitst volgt GameSettings.flash() (0 = geen flitsen, alleen trillen).
##   Geluid: credits_glitch (placeholder; Karel).
##
## Ontwikkelaarsnotities:
## - Of het lang of kort is, zet Player.win_run in Game-meta "credits_full" (true/false).
## - De run is al afgesloten als dit scherm opent (buit gestort, save weg); hier gebeurt niets meer
##   met de save. Daarom kan overslaan altijd.

const ROW := "credits"
const NEXT_SCENE := "res://Systems/death_screen.tscn"
const SCROLL_TOP := -40.0

var _full: bool = false
var _scroll: VBoxContainer = null
var _speed: float = 60.0
var _left: float = 8.0
var _ending: bool = false
var _leaving: bool = false
var _end_label: Label = null
var _phase: String = "scroll"  # scroll -> glitch -> black -> grown (kort) | scroll -> ending (lang)
var _noise: Control = null
var _black: ColorRect = null
var _base_x: float = 0.0


func _ready() -> void:
	MenuBackground.create(self)
	_full = is_instance_valid(Game) and Game.get_meta("credits_full", false) == true
	if is_instance_valid(Game):
		Game.remove_meta("credits_full")
	Sfx.play_music("credits", 0.5)
	_left = RowSettings.number(ROW, "full_seconds" if _full else "short_seconds", 45.0 if _full else 4.0, 1.0, 300.0)
	_build()


func _build() -> void:
	_scroll = VBoxContainer.new()
	_scroll.custom_minimum_size = Vector2(900, 0)
	_scroll.add_theme_constant_override("separation", 18)
	add_child(_scroll)
	var view: Vector2 = get_viewport_rect().size
	_scroll.position = Vector2((view.x - 900.0) / 2.0, view.y + 20.0)
	_scroll.add_child(_line(Ssot.get_text(ROW, "ingame_name", "Last Sojourner"), 54, Color(0.95, 0.9, 0.6)))
	_scroll.add_child(_line("", 20, Color.WHITE))
	for part in Ssot.get_text(ROW, "description", "Code en ontwerp: Daan; Lore en sprites: Maik; Muziek en geluid: Karel").split(";", false):
		var bits: PackedStringArray = part.split(":", false, 1)
		if bits.size() == 2:
			_scroll.add_child(_line(bits[0].strip_edges().left(60), 22, Color(0.7, 0.75, 0.9)))
			_scroll.add_child(_line(bits[1].strip_edges().left(80), 34, Color.WHITE))
		elif part.strip_edges() != "":
			_scroll.add_child(_line(part.strip_edges().left(80), 30, Color.WHITE))
		_scroll.add_child(_line("", 10, Color.WHITE))
	_scroll.add_child(_line("LJV studios", 28, Color(0.6, 0.9, 1.0)))
	# Snelheid: in de beschikbare tijd van onder naar (bij kort: half) boven.
	var travel: float = view.y * (1.6 if _full else 0.9)
	_speed = travel / maxf(1.0, _left)
	var hint := _line(tr("Enter / kruisje: overslaan"), 16, Color(0.6, 0.6, 0.7))
	hint.position = Vector2(20, view.y - 40)
	add_child(hint)


func _line(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = tr(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(900, 0)
	l.add_theme_font_size_override("font_size", GameSettings.font_px(font_size))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _process(delta: float) -> void:
	if _leaving:
		return
	if _phase == "glitch":
		_left -= delta
		_glitch_frame()
		if _left <= 0.0:
			_start_black()
		return
	if _phase == "black":
		_left -= delta
		if _left <= 0.0:
			_start_ending()
		return
	if not _ending:
		_scroll.position.y -= _speed * delta
		_left -= delta
		if _left <= 0.0:
			if _full:
				_start_ending()
			else:
				_start_glitch()
	else:
		_left -= delta
		if _left <= 0.0:
			_go_next()


## Ronde 37: de credits haperen (kort, na baas 1-3).
func _start_glitch() -> void:
	_phase = "glitch"
	_left = RowSettings.number(ROW, "glitch_seconds", 1.4, 0.2, 10.0)
	_base_x = _scroll.position.x
	_noise = Control.new()
	_noise.set_anchors_preset(Control.PRESET_FULL_RECT)
	_noise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noise.draw.connect(_draw_noise)
	add_child(_noise)
	Sfx.play_ui("credits_glitch")


func _glitch_frame() -> void:
	# Trillende letters: elke regel een eigen schokje, soms even weg of verkleurd.
	_scroll.position.x = _base_x + randf_range(-14.0, 14.0)
	for child in _scroll.get_children():
		if child is Label:
			(child as Label).position.x = randf_range(-10.0, 10.0)
			(child as Label).modulate.a = 0.15 if randf() < 0.15 else 1.0
	if _noise != null:
		_noise.queue_redraw()


func _draw_noise() -> void:
	# Ruis: grijze streepjes en blokjes. Hoe fel volgt de flits-instelling.
	var strength: float = clampf(GameSettings.flash(), 0.0, 1.0)
	if strength <= 0.0:
		return
	var view: Vector2 = get_viewport_rect().size
	for i in 70:
		var y: float = randf() * view.y
		var c: float = randf_range(0.3, 1.0)
		_noise.draw_rect(Rect2(randf() * view.x * 0.6, y, randf_range(40.0, view.x * 0.5), randf_range(1.0, 4.0)), Color(c, c, c, 0.35 * strength))
	for i in 30:
		var c2: float = randf()
		_noise.draw_rect(Rect2(randf() * view.x, randf() * view.y, 8, 8), Color(c2, c2, c2, 0.5 * strength))


## Ronde 37: kort helemaal zwart, dan pas de tekst.
func _start_black() -> void:
	_phase = "black"
	_left = RowSettings.number(ROW, "black_seconds", 0.8, 0.1, 10.0)
	if _noise != null:
		_noise.queue_free()
		_noise = null
	_scroll.visible = false
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)


## Kort: "De wereld is gegroeid" (de credits worden onderbroken). Lang: "Bedankt voor het spelen!".
func _start_ending() -> void:
	_ending = true
	_phase = "ending"
	_left = RowSettings.number(ROW, "grow_seconds", 2.5, 0.5, 20.0)
	var tween: Tween = create_tween()
	tween.tween_property(_scroll, "modulate:a", 0.0, 0.6)
	_end_label = _line("Bedankt voor het spelen!" if _full else "De wereld is gegroeid", 46, Color(0.6, 1.0, 0.7))
	_end_label.position = Vector2((get_viewport_rect().size.x - 900.0) / 2.0, get_viewport_rect().size.y / 2.0 - 40.0)
	add_child(_end_label)
	if not _full:
		_end_label.modulate.a = 0.0
		create_tween().tween_property(_end_label, "modulate:a", 1.0, 0.8)
	if not _full:
		Sfx.play_ui("world_grow")
		GameCamera.shake(0.3 * GameSettings.flash())


func _unhandled_input(event: InputEvent) -> void:
	var skip: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") \
			or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if skip:
		get_viewport().set_input_as_handled()
		_go_next()


func _go_next() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().call_deferred("change_scene_to_file", NEXT_SCENE)
