extends Control
class_name AlarmBar
## AlarmBar – klein alarmbalkje bovenin het scherm (Daan, 6 dec), onder de locatie.
##
## Alleen zichtbaar als er in deze kamer een vijand alarm heeft:
##   - helemaal rood en "ALARM" = een vijand ziet je nu (of een blinde jager zit je achterna);
##   - het balkje loopt leeg zolang niemand je ziet; leeg = ze vergeten het alarm (world/alarm_forget_time).
## Werkt samen met de Sluier: onzichtbaar loopt het balkje leeg, schieten of te dichtbij komen vult het weer.
##
## Ontwikkelaarsnotities:
## - Leest test_body.alarm_level() van alle vijanden in de groep "enemies" (hoogste telt), CHECK_SECONDS
##   keer per seconde in plaats van elk frame (rekenwerk).
## - Tekent zichzelf (_draw), geen scene nodig. Wordt in hud.gd aangemaakt.
## - Plek (Daan, 6 dec (11)): net onder de tekst van de kamerinformatie ("LOCATIE: ring 1 kamer 0").
##   `follow` = het LocationLabel van de HUD; het balkje rekent elke controle de plek opnieuw uit
##   vanaf de onderkant van de tekst zelf (niet van het hele label), zodat het ook klopt bij een
##   andere resolutie of schaal. Zonder label: oude vaste plek bovenin het midden.

const CHECK_SECONDS := 0.2
const BAR_SIZE := Vector2(240.0, 8.0)
const TOP := 62.0
const GAP_UNDER_TEXT := 4.0
const COLOR_SEEN := Color(1.0, 0.2, 0.15)
const COLOR_SEARCH := Color(1.0, 0.65, 0.2)

var _level: float = -1.0
var _check_left: float = 0.0
var _label: Label = null
## Het label waar het balkje onder hoort (LocationLabel uit hud.tscn).
var follow: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	size = Vector2(BAR_SIZE.x, 30.0)
	position = Vector2(-BAR_SIZE.x * 0.5, TOP)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(BAR_SIZE.x, 16.0)
	_label.position = Vector2(0.0, BAR_SIZE.y + 2.0)
	_label.add_theme_font_size_override("font_size", GameSettings.font_px(12))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_SECONDS
	_follow_label()
	var best: float = -1.0
	if is_inside_tree() and is_instance_valid(Game.active_player) and not LevelManager.in_test_room:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.has_method("alarm_level"):
				best = maxf(best, float(enemy.alarm_level()))
	if not is_equal_approx(best, _level):
		_level = best
		visible = _level >= 0.0
		if visible:
			_label.text = TranslationServer.translate("ALARM") if _level >= 1.0 else TranslationServer.translate("ZOEKEN...")
			_label.modulate = COLOR_SEEN if _level >= 1.0 else COLOR_SEARCH
		queue_redraw()


## Zet het balkje gecentreerd net onder de tekst van `follow`.
func _follow_label() -> void:
	if not is_instance_valid(follow) or not follow.is_visible_in_tree():
		return
	var rect: Rect2 = follow.get_global_rect()
	var font: Font = follow.get_theme_font("font")
	var font_size: int = follow.get_theme_font_size("font_size")
	var text_height: float = rect.size.y
	if font != null:
		text_height = font.get_string_size(follow.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).y
	# Verticaal gecentreerde tekst: onderkant tekst = midden label + halve teksthoogte.
	var text_bottom: float = rect.position.y + rect.size.y * 0.5 + text_height * 0.5
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	global_position = Vector2(rect.position.x + rect.size.x * 0.5 - BAR_SIZE.x * 0.5, text_bottom + GAP_UNDER_TEXT)


func _draw() -> void:
	if _level < 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, BAR_SIZE), Color(0, 0, 0, 0.6))
	var color: Color = COLOR_SEEN if _level >= 1.0 else COLOR_SEARCH
	draw_rect(Rect2(Vector2.ZERO, Vector2(BAR_SIZE.x * clampf(_level, 0.0, 1.0), BAR_SIZE.y)), color)
	draw_rect(Rect2(Vector2.ZERO, BAR_SIZE), Color(1, 1, 1, 0.35), false, 1.0)
