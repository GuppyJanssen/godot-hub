extends Node2D
class_name AccessMarks
## AccessMarks – letters naast kleuren, voor spelers die kleuren slecht uit elkaar houden (ronde 32,
## Daan 13 dec: toegankelijkheid doorvoeren). Aan/uit: Instellingen > "Letters bij facties en elementen"
## (GameSettings.colorblind()).
##
## - Facties: een label met de eerste twee letters van de factienaam (SSoT ingame_name) boven elke unit.
## - Elementen: ElementFx tekent een letter per actief element (element_letter).
##
## Ontwikkelaarsnotities:
## - attach(unit) mag altijd aangeroepen worden: zonder de instelling doet het node niets en tekent
##   niets (het kijkt elke halve seconde of de instelling aan staat, dus aan/uit werkt meteen).
## - top_level: het label draait niet mee met de unit en volgt alleen de positie.
## - Letters komen uit de vertaling (tr), dus ook in het Engels kloppen ze.

const NODE_NAME := "AccessMarks"
const CHECK_SECONDS := 0.5
const OFFSET := Vector2(0, -18)

var target: Node2D = null
var _text: String = ""
var _color: Color = Color.WHITE
var _on: bool = false
var _check_left: float = 0.0


static func attach(unit: Node2D) -> void:
	if unit == null or unit.has_node(NODE_NAME):
		return
	var m := AccessMarks.new()
	m.name = NODE_NAME
	m.target = unit
	unit.add_child(m)


## Eén letter (of twee) per element, vertaalbaar.
static func element_letter(element: String) -> String:
	match element:
		"heat": return tr_static("HI")
		"cold": return tr_static("KO")
		"electric": return tr_static("EL")
		"acid": return tr_static("ZU")
		"radiation": return tr_static("ST")
		"magnetic": return tr_static("MA")
		"laser": return tr_static("LA")
		"gravity": return tr_static("ZW")
		"phasing": return tr_static("FA")
		"light": return tr_static("LI")
	return element.left(2).to_upper()


static func tr_static(text: String) -> String:
	return TranslationServer.translate(text)


## Klein donker vakje met letters erin (goed leesbaar op elke achtergrond).
static func draw_tag(canvas: CanvasItem, font: Font, at: Vector2, text: String, color: Color) -> void:
	if font == null or text == "":
		return
	var size: int = GameSettings.font_px(12)
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 6.0
	canvas.draw_rect(Rect2(at - Vector2(w * 0.5, size * 0.9), Vector2(w, size * 1.2)), Color(0, 0, 0, 0.65))
	canvas.draw_string(font, at - Vector2(w * 0.5 - 3.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _ready() -> void:
	top_level = true
	z_index = 45


func _process(delta: float) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		queue_free()
		return
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		var on: bool = GameSettings.colorblind()
		var text: String = _faction_text() if on else ""
		if on != _on or text != _text:
			_on = on
			_text = text
			queue_redraw()
	if _on:
		var r: Variant = target.get("body_radius")
		global_position = target.global_position + Vector2(0, -(float(r) if r != null else 30.0)) + OFFSET


func _faction_text() -> String:
	var faction: String = str(target.get("faction")) if target.get("faction") != null else ""
	if faction == "":
		return ""
	var name_text: String = Ssot.get_text(EnemyStats.faction_row(faction), "ingame_name", faction)
	if faction.length() == 2 and not Ssot.has_value(EnemyStats.faction_row(faction), EnemyStats.COLOR_COLUMN):
		_color = EnemyStats.color(faction.substr(0, 1)).lerp(EnemyStats.color(faction.substr(1, 1)), 0.5)  # hybride
	else:
		_color = EnemyStats.color(faction)
	_color = _color.lightened(0.3)
	return tr(name_text).left(2).to_upper()


func _draw() -> void:
	if _on and _text != "":
		draw_tag(self, ThemeDB.fallback_font, Vector2.ZERO, _text, _color)
