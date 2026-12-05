extends Node2D
class_name DropShadow
## DropShadow – uitgerekende schaduw onder een schip, unit of gebouw (Daan, 5 dec).
##
## Tekent het plaatje van zijn eigenaar nog een keer, zwart en half doorzichtig, een stukje verschoven
## in de richting weg van het licht. De schaduw draait mee met het schip maar de verschuiving niet
## (het licht staat stil), dus het voelt alsof het schip boven de achtergrond zweeft.
## Kost bijna niets: één extra plaatje tekenen per object, geen shader of licht-berekening.
##
## Gebruik:  DropShadow.attach(node)            (zoekt zelf de zichtbare Sprite2D/AnimatedSprite2D)
##           DropShadow.attach(node, 1.6)       (hoger zwevend = schaduw verder weg; gebouwen 0,4)
##
## SSoT, rij world (leeg = standaard):
##   shadow_offset   afstand van de schaduw in pixels bij hoogte 1 (14; 0 = geen schaduwen)
##   shadow_angle    richting waarin de schaduw valt, in graden (45 = rechtsonder: licht van linksboven)
##   shadow_alpha    hoe donker, 0..1 (0,35)
##
## Ontwikkelaarsnotities:
## - top_level: eigen positie/draaiing in de wereld; z_index één lager dan de eigenaar.
## - Volgt elk frame de huidige texture en het frame van de sprite (ook AnimatedSprite2D), en
##   flip_h/flip_v. Een witte flits of factiekleur op de sprite verandert de schaduw niet.
## - Verdwijnt vanzelf met de eigenaar (het is een kind ervan).

const DEFAULT_OFFSET := 14.0
const DEFAULT_ANGLE := 45.0
const DEFAULT_ALPHA := 0.35
const MAX_OFFSET := 200.0

var height: float = 1.0
var _source: Node2D = null


## Schaduw toevoegen aan 'owner_node'. Geeft de schaduw, of null als er niets te tekenen is of
## schaduwen uit staan (shadow_offset 0).
static func attach(owner_node: Node2D, new_height: float = 1.0) -> DropShadow:
	if not is_instance_valid(owner_node) or offset_distance() <= 0.0:
		return null
	var existing: Node = owner_node.get_node_or_null("DropShadow")
	if existing is DropShadow:
		(existing as DropShadow).height = new_height
		return existing
	var shadow := DropShadow.new()
	shadow.name = "DropShadow"
	shadow.height = new_height
	owner_node.add_child(shadow)
	return shadow


static func offset_distance() -> float:
	return clampf(Ssot.get_number("world", "shadow_offset", DEFAULT_OFFSET), 0.0, MAX_OFFSET)


func _ready() -> void:
	top_level = true
	z_as_relative = false
	_find_source()


func _find_source() -> void:
	_source = null
	var owner_node: Node = get_parent()
	if owner_node == null:
		return
	for child in owner_node.find_children("*", "", true, false):
		if child == self:
			continue
		if (child is Sprite2D or child is AnimatedSprite2D) and child.visible:
			_source = child
			return


func _process(_delta: float) -> void:
	if not is_instance_valid(_source) or not _source.is_visible_in_tree():
		_find_source()
		if not is_instance_valid(_source):
			visible = false
			return
	visible = true
	var angle: float = deg_to_rad(Ssot.get_number("world", "shadow_angle", DEFAULT_ANGLE))
	global_position = _source.global_position + Vector2.from_angle(angle) * offset_distance() * height
	global_rotation = _source.global_rotation
	global_scale = _source.global_scale
	z_index = clampi(_absolute_z(_source) - 1, RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)
	queue_redraw()


## De echte z van een node (z_index opgeteld zolang z_as_relative aan staat).
static func _absolute_z(node: Node) -> int:
	var z: int = 0
	var current: Node = node
	while current is CanvasItem:
		z += (current as CanvasItem).z_index
		if not (current as CanvasItem).z_as_relative:
			break
		current = current.get_parent()
	return z


func _draw() -> void:
	if not is_instance_valid(_source):
		return
	var tex: Texture2D = null
	var centered: bool = true
	var draw_offset: Vector2 = Vector2.ZERO
	var flip_h: bool = false
	var flip_v: bool = false
	var region := Rect2()
	if _source is Sprite2D:
		var s: Sprite2D = _source
		tex = s.texture
		centered = s.centered
		draw_offset = s.offset
		flip_h = s.flip_h
		flip_v = s.flip_v
		if tex != null:
			region = s.get_rect()
			region = Rect2(Vector2.ZERO, region.size)
			if s.region_enabled:
				region = s.region_rect
			elif s.hframes > 1 or s.vframes > 1:
				var frame_size: Vector2 = tex.get_size() / Vector2(s.hframes, s.vframes)
				region = Rect2(Vector2(s.frame % s.hframes, s.frame / s.hframes) * frame_size, frame_size)
	elif _source is AnimatedSprite2D:
		var a: AnimatedSprite2D = _source
		if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation):
			tex = a.sprite_frames.get_frame_texture(a.animation, a.frame)
		centered = a.centered
		draw_offset = a.offset
		flip_h = a.flip_h
		flip_v = a.flip_v
		if tex != null:
			region = Rect2(Vector2.ZERO, tex.get_size())
	if tex == null or region.size.x <= 0.0:
		return
	var rect := Rect2(draw_offset - (region.size * 0.5 if centered else Vector2.ZERO), region.size)
	if flip_h:
		rect.size.x = -rect.size.x
		rect.position.x += region.size.x
	if flip_v:
		rect.size.y = -rect.size.y
		rect.position.y += region.size.y
	var alpha: float = clampf(Ssot.get_number("world", "shadow_alpha", DEFAULT_ALPHA), 0.0, 1.0)
	draw_texture_rect_region(tex, rect, region, Color(0.0, 0.0, 0.02, alpha))
