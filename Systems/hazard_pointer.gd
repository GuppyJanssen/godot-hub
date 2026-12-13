extends CanvasLayer
class_name HazardPointer
## HazardPointer – pijltjes aan de rand van het scherm naar de grote gevaren in de kamer (Daan 13 dec:
## "een icoontje/pijltje voor waar in een kamer de bijzondere gevaren zoals pulsars en red giants zitten").
## Altijd aan (keuze Claude, nog bekijken; kan later een mijlpaal van een skill worden, bijv. Vooruitzien).
## Een pijltje verschijnt alleen als het gevaar buiten beeld is. Kleur + vorm + naam, zodat het ook zonder
## kleur te lezen is. Plaatje: Placeholders/UI/hazard_arrow.png (wijst naar rechts); geen plaatje = getekend.
## Ontwikkelaarsnotities: één laag per kamer (SpecialRooms.place maakt hem), elk frame alleen een paar
## doelen omrekenen met de canvas-transform van de viewport (goedkoop).

const MARGIN := 48.0
const SIZE := 22.0

var _targets: Array = []   # [Node2D, Color, String]
var _view: Control = null
var _texture: Texture2D = null


func _ready() -> void:
	layer = 5
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_arrows)
	add_child(_view)
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("UI", "hazard_arrow"))


func track(node: Node2D, color: Color, label: String) -> void:
	if is_instance_valid(node):
		_targets.append([node, color, label])


func _process(_delta: float) -> void:
	if _view != null:
		_view.queue_redraw()


func _draw_arrows() -> void:
	var rect: Rect2 = _view.get_viewport_rect()
	var to_screen: Transform2D = _view.get_viewport().get_canvas_transform()
	var center: Vector2 = rect.size * 0.5
	var font: Font = ThemeDB.fallback_font
	for entry in _targets:
		var node: Variant = entry[0]
		if not is_instance_valid(node):
			continue
		var p: Vector2 = to_screen * (node as Node2D).global_position
		if rect.grow(-MARGIN * 0.5).has_point(p):
			continue  # in beeld: geen pijltje nodig
		var dir: Vector2 = (p - center).normalized()
		var inner: Rect2 = rect.grow(-MARGIN)
		# Snijpunt van de lijn midden→doel met de binnenrand.
		var tx: float = (inner.size.x * 0.5) / maxf(0.001, absf(dir.x))
		var ty: float = (inner.size.y * 0.5) / maxf(0.001, absf(dir.y))
		var at: Vector2 = center + dir * minf(tx, ty)
		var color: Color = entry[1]
		if _texture != null:
			_view.draw_set_transform(at, dir.angle(), Vector2.ONE * (SIZE * 2.0 / maxf(1.0, float(_texture.get_width()))))
			_view.draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5, color)
			_view.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var tip: Vector2 = at + dir * SIZE
			var side: Vector2 = dir.orthogonal() * SIZE * 0.6
			_view.draw_colored_polygon(PackedVector2Array([tip, at - dir * SIZE * 0.4 + side, at - dir * SIZE * 0.4 - side]), color)
		_view.draw_string(font, at - dir * SIZE * 1.6 - Vector2(60, -6), str(entry[2]), HORIZONTAL_ALIGNMENT_CENTER, 120, 16, color)
