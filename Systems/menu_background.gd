class_name MenuBackground
extends CanvasLayer
## MenuBackground – achtergrond van het titelscherm (hoofdmenu) en het game-over-scherm (Daan, 29 nov).
##
## Wat je ziet: de gewone kamer-achtergrond (SpaceBackground), een zwart gat achterin, asteroïden die
## langzaam rondzweven en tegen elkaar en de randen botsen, en af en toe een komeet met een staart.
## Op het titelscherm komt daar de titel "Last Sojourner" bij en onderin "Lemmers en Janssen productions"
## (MenuBackground.add_title).
## Later te vervangen door een echt plaatje van Maik: zet een pad in de SSOT-kolom menu_background op de
## rij world; leeg of onvindbaar = deze bewegende ruimte.
##
## Gebruik: MenuBackground.create(self) in _ready() van een menu; MenuBackground.add_title(self) erbij
## voor het titelscherm.
##
## Ontwikkelaarsnotities:
## - layer = -10 (achtergrond) en -5 (titel): altijd achter de menu-knoppen (laag 0) en de HUD (100).
## - Alles heeft mouse_filter IGNORE: de achtergrond pakt nooit klikken of aanrakingen af.
## - Geen physics: de asteroïden botsen met een eenvoudige eigen berekening (MenuSpace), zodat het menu
##   niets van de spelwereld (groepen, saves, factie-oorlog) raakt.

const TITLE_TEXT := "LAST SOJOURNER"
const FOOTER_TEXT := "Lemmers en Janssen productions"
## Mooie letters zonder eigen lettertype-bestand: het eerste dat op de computer staat wordt gebruikt.
const TITLE_FONTS := ["Orbitron", "Audiowide", "Bahnschrift", "Segoe UI Black", "Arial Black", "Impact"]


static func create(parent: Node) -> MenuBackground:
	if parent == null:
		return null
	var layer_node := MenuBackground.new()
	layer_node.name = "MenuBackground"
	layer_node.layer = -10
	var image_path: String = Ssot.get_text("world", "menu_background", "").strip_edges()
	if image_path != "" and PlaceholderArt.is_safe_image_path(image_path) and ResourceLoader.exists(image_path):
		var tex_rect := TextureRect.new()
		tex_rect.texture = PlaceholderArt.load_texture(image_path)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer_node.add_child(tex_rect)
	else:
		layer_node.add_child(MenuSpace.new())
	parent.add_child(layer_node)
	return layer_node


## Titel bovenin en de makers onderin (alleen het titelscherm).
static func add_title(parent: Node) -> void:
	if parent == null:
		return
	var layer_node := CanvasLayer.new()
	layer_node.name = "MenuTitle"
	layer_node.layer = -5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_node.add_child(root)

	var font := SystemFont.new()
	font.font_names = PackedStringArray(TITLE_FONTS)
	font.font_weight = 800
	var spaced := FontVariation.new()
	spaced.base_font = font
	spaced.spacing_glyph = 6

	var title := Label.new()
	title.text = TITLE_TEXT
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 40.0
	title.offset_bottom = 180.0
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_settings := LabelSettings.new()
	title_settings.font = spaced
	title_settings.font_size = 88
	title_settings.font_color = Color(0.93, 0.9, 1.0)
	title_settings.outline_size = 10
	title_settings.outline_color = Color(0.25, 0.1, 0.45)
	title_settings.shadow_size = 18
	title_settings.shadow_color = Color(0.55, 0.3, 1.0, 0.45)
	title_settings.shadow_offset = Vector2.ZERO
	title.label_settings = title_settings
	root.add_child(title)

	var footer := Label.new()
	footer.text = FOOTER_TEXT
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -56.0
	footer.offset_bottom = -20.0
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var footer_settings := LabelSettings.new()
	footer_settings.font = font
	footer_settings.font_size = 22
	footer_settings.font_color = Color(0.8, 0.8, 0.88, 0.85)
	footer_settings.outline_size = 4
	footer_settings.outline_color = Color(0, 0, 0, 0.8)
	footer.label_settings = footer_settings
	root.add_child(footer)
	parent.add_child(layer_node)
