extends Node2D
class_name DropShadow
## DropShadow – uitgerekende schaduw onder een schip, unit of gebouw (Daan, 5 dec).
##
## Tekent het plaatje van zijn eigenaar nog een keer, zwart en half doorzichtig, een stukje verschoven
## in de richting weg van het licht. De schaduw draait mee met het schip maar de verschuiving niet
## (het licht staat stil), dus het voelt alsof het schip boven de achtergrond zweeft.
## Kost bijna niets: één extra plaatje tekenen per object, geen shader of licht-berekening.
##
## ALLEEN BOVEN EEN DICHTBIJ ACHTERGROND (Daan, 5 dec): in de gewone ruimte (de standaard pixel-
## achtergrond met parallax) is er niets om een schaduw op te werpen, dus geen schaduw. Wel boven een
## planeet of nevel die in de achtergrond-afbeelding van de kamer zit (Zuidpool, winkelplaneet, later
## safe rooms en bijzondere kamers). Wolken waar je doorheen vliegt (ionenwolk, corrosive) tellen niet.
## Hoe: game_room.gd geeft het achtergrondplaatje door (set_surface). Daar wordt één keer een klein
## "oppervlak-masker" van gemaakt: het plaatje sterk verkleind (sterren vallen weg) en de helderheid per
## vakje. Donkere ruimte = 0, planeet of nevel = 1, met een zachte overgang aan de rand. De schaduw
## wordt zo sterk als het masker onder het schip.
##
## Gebruik:  DropShadow.attach(node)            (zoekt zelf de zichtbare Sprite2D/AnimatedSprite2D)
##           DropShadow.attach(node, 1.6)       (hoger zwevend = schaduw verder weg; gebouwen 0,4)
##
## SSoT, rij world (leeg = standaard):
##   shadow_offset   afstand van de schaduw in pixels bij hoogte 1 (14; 0 = geen schaduwen)
##   shadow_angle    richting waarin de schaduw valt, in graden (45 = rechtsonder: licht van linksboven)
##   shadow_alpha    hoe donker, 0..1 (0,35)
##   shadow_surface_min / shadow_surface_max   helderheid (0..1) van de achtergrond waar de schaduw
##                   begint / helemaal te zien is (0,08 / 0,16; nog geen kolom in de sheet)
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

## Masker van het huidige achtergrondplaatje (null = gewone ruimte: nergens schaduw).
const MASK_SIZE := Vector2i(96, 54)
const DEFAULT_SURFACE_MIN := 0.08
const DEFAULT_SURFACE_MAX := 0.16
static var _mask: Image = null
static var _mask_rect: Rect2 = Rect2()
static var _mask_cache: Dictionary = {}

var height: float = 1.0
var _source: Node2D = null
var _strength: float = 0.0


## De kamer heeft een eigen achtergrondplaatje op 'rect' (wereldcoördinaten). null = gewone ruimte.
static func set_surface(texture: Texture2D, rect: Rect2) -> void:
	_mask = null
	if texture == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var key: String = texture.resource_path if texture.resource_path != "" else str(texture.get_instance_id())
	if not _mask_cache.has(key):
		_mask_cache[key] = _build_mask(texture)
	_mask = _mask_cache[key]
	_mask_rect = rect


static func clear_surface() -> void:
	_mask = null


static func _build_mask(texture: Texture2D) -> Image:
	var image: Image = texture.get_image()
	if image == null:
		return null
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGB8)
	# Twee keer verkleinen = middelen: losse sterretjes verdwijnen, planeten en nevels blijven.
	image.resize(MASK_SIZE.x * 4, MASK_SIZE.y * 4, Image.INTERPOLATE_BILINEAR)
	image.resize(MASK_SIZE.x, MASK_SIZE.y, Image.INTERPOLATE_BILINEAR)
	return image


## Hoe sterk een schaduw op deze plek is (0 = geen oppervlak eronder, 1 = helemaal).
## Plekken zonder schaduw (Daan, 6 dec): boven een zwart of wit gat hoort geen schaduw, ook als het
## gat voor een planeet ligt. Het gat meldt zich hier aan met zijn zichtbare straal.
static var _dark_zones: Array = []

static func add_dark_zone(node: Node2D, radius: float) -> void:
	if is_instance_valid(node) and radius > 0.0:
		node.set_meta("dark_zone_radius", radius)
		_dark_zones.append(node)


static func _in_dark_zone(world_pos: Vector2) -> bool:
	for i in range(_dark_zones.size() - 1, -1, -1):
		var zone: Variant = _dark_zones[i]
		if not is_instance_valid(zone) or not (zone as Node2D).is_inside_tree():
			_dark_zones.remove_at(i)  # gat weg (andere kamer): opruimen
			continue
		var node: Node2D = zone as Node2D
		if node.global_position.distance_to(world_pos) <= float(node.get_meta("dark_zone_radius", 0.0)):
			return true
	return false


static func surface_at(world_pos: Vector2) -> float:
	if _mask == null:
		return 0.0
	if _in_dark_zone(world_pos):
		return 0.0
	var uv: Vector2 = (world_pos - _mask_rect.position) / _mask_rect.size
	if uv.x < 0.0 or uv.y < 0.0 or uv.x >= 1.0 or uv.y >= 1.0:
		return 0.0
	var c: Color = _mask.get_pixel(int(uv.x * MASK_SIZE.x), int(uv.y * MASK_SIZE.y))
	var low: float = Ssot.get_number("world", "shadow_surface_min", DEFAULT_SURFACE_MIN)
	var high: float = maxf(low + 0.01, Ssot.get_number("world", "shadow_surface_max", DEFAULT_SURFACE_MAX))
	return clampf((c.get_luminance() - low) / (high - low), 0.0, 1.0)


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


## Ronde 41 (Daan: schaduwen hoeven niet zo vaak): bron zoeken, sterkte (achtergrond eronder), richting
## en z maar CHECK keer per seconde. Elke frame alleen de plek/draaiing volgen (goedkoop). Opnieuw tekenen
## alleen als het plaatje van de bron verandert (_look_key); de donkerte zit in self_modulate.
const CHECK := 0.2
var _check_left: float = 0.0
var _offset := Vector2.ZERO
var _last_key: Array = []

func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK * randf_range(0.8, 1.2)
		if not is_instance_valid(_source) or not _source.is_visible_in_tree():
			_find_source()
			if not is_instance_valid(_source):
				visible = false
				return
		_strength = surface_at(_source.global_position)
		visible = _strength > 0.01
		if not visible:
			return
		var angle: float = deg_to_rad(Ssot.get_number("world", "shadow_angle", DEFAULT_ANGLE))
		_offset = Vector2.from_angle(angle) * offset_distance() * height
		self_modulate.a = clampf(Ssot.get_number("world", "shadow_alpha", DEFAULT_ALPHA), 0.0, 1.0) * _strength
		z_index = clampi(_absolute_z(_source) - 1, RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)
	if not visible or not is_instance_valid(_source):
		return
	global_position = _source.global_position + _offset
	global_rotation = _source.global_rotation
	global_scale = _source.global_scale
	var key: Array = _look_key()
	if key != _last_key:
		_last_key = key
		queue_redraw()


## Wat het plaatje van de bron bepaalt (texture, frame, spiegeling). Verandert dit, dan opnieuw tekenen.
func _look_key() -> Array:
	if _source is Sprite2D:
		var s: Sprite2D = _source
		return [s.texture, s.frame, s.flip_h, s.flip_v, s.region_rect, s.offset]
	if _source is AnimatedSprite2D:
		var a: AnimatedSprite2D = _source
		return [a.sprite_frames, a.animation, a.frame, a.flip_h, a.flip_v, a.offset]
	return []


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
				region = Rect2(Vector2(s.frame % s.hframes, int(s.frame / float(s.hframes))) * frame_size, frame_size)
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
	# Ronde 41: donkerte via self_modulate.a (dan hoeft er niet opnieuw getekend te worden als die verandert).
	draw_texture_rect_region(tex, rect, region, Color(0.0, 0.0, 0.02, 1.0))
