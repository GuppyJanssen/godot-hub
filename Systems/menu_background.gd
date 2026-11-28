class_name MenuBackground
extends CanvasLayer
## MenuBackground – placeholder-achtergrond voor het hoofdmenu en het game-over-scherm.
## Een CanvasLayer achter de menu-nodes met één ColorRect en een shader (menu_background.gdshader).
## Later te vervangen door een echt plaatje van Maik: zet dan een pad in de SSOT-kolom
## menu_background op de rij world; leeg of onvindbaar = deze shader.
##
## Gebruik: MenuBackground.create(self) in _ready() van een menu.
##
## Ontwikkelaarsnotities:
## - layer = -10, dus altijd achter de menu-Control (laag 0) en de HUD (100).
## - mouse_filter IGNORE: de achtergrond pakt nooit klikken of aanrakingen af.

const SHADER_PATH := "res://Systems/menu_background.gdshader"


static func create(parent: Node) -> MenuBackground:
	if parent == null:
		return null
	var layer_node := MenuBackground.new()
	layer_node.name = "MenuBackground"
	layer_node.layer = -10
	var image_path: String = Ssot.get_text("world", "menu_background", "").strip_edges()
	var art: Control = null
	if image_path != "" and PlaceholderArt.is_safe_image_path(image_path) and ResourceLoader.exists(image_path):
		var tex_rect := TextureRect.new()
		tex_rect.texture = PlaceholderArt.load_texture(image_path)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art = tex_rect
	else:
		var rect := ColorRect.new()
		var shader: Shader = load(SHADER_PATH) as Shader
		if shader != null:
			var mat := ShaderMaterial.new()
			mat.shader = shader
			rect.material = mat
		else:
			rect.color = Color(0.02, 0.02, 0.04)
		art = rect
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_node.add_child(art)
	parent.add_child(layer_node)
	return layer_node
