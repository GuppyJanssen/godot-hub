class_name SpriteFit
## SpriteFit – maakt de botsvormen van een object passend bij zijn sprite.
##
## Zo kloppen de hitboxen altijd met wat je ziet, ook als Maik een nieuwe sprite met een andere maat
## aanlevert: de vorm wordt bij het starten uitgerekend uit de sprite (textuur × schaal × draaiing).
## Alleen het zichtbare deel telt: doorzichtige randen en zachte gloed (zoals om de kogel) niet.
##
## Gebruik (in _ready, vóór het object geschaald wordt met base_size):
##   var radius: float = SpriteFit.fit(self)   # -1 als er geen sprite is (dan blijft alles zoals het was)
##
## Wat er gebeurt:
## - De eerste Sprite2D of AnimatedSprite2D direct onder het object bepaalt de maat
##   (bij een animatie: het frame dat op dat moment getoond wordt).
## - Elke CollisionShape2D direct onder het object, en onder een Area2D direct onder het object
##   (bijvoorbeeld "HitBox"), krijgt een vorm van die maat, op de plek van de sprite.
##   Rechthoek = de sprite, cirkel = de kleinste kant, capsule = de sprite in de lengte.
## - Zichtbaar = pixels die minstens half dekkend zijn (SOLID_ALPHA). Per textuur één keer uitgerekend.
## - SHRINK maakt de vorm daarna nog iets kleiner dan de tekening (randjes en puntjes tellen niet).
##
## Ontwikkelaarsnotities:
## - Vormen worden NIET in de scene aangepast (die worden gedeeld door alle exemplaren), maar per
##   maat één keer gemaakt en hergebruikt (_cache). Dat scheelt werk bij veel kogels.
## - Transformaties tussen object en vorm (rare schalen/draaiingen uit de editor) worden opgeruimd,
##   zodat de vorm precies de berekende maat heeft.

## Deel van de sprite dat als raakbaar telt (0.85 = 85%).
const SHRINK := 0.85
## Vanaf deze dekking (0..1) telt een pixel als zichtbaar. Gloed eromheen is doorzichtiger.
const SOLID_ALPHA := 0.5
## Grote plaatjes worden met grotere stappen bekeken (max. ongeveer 128 × 128 metingen per textuur).
const MAX_SAMPLES := 128

static var _cache: Dictionary = {}
## textuur (instance id) -> Rect2 van het zichtbare deel, in pixels van de textuur.
static var _solid_cache: Dictionary = {}


## Past de botsvormen aan. Geeft de straal terug (gemiddelde halve maat), of -1 zonder sprite.
static func fit(root: Node2D, shrink: float = SHRINK) -> float:
	var sprite: Node2D = _first_sprite(root)
	var texture: Texture2D = _texture_of(sprite)
	if texture == null:
		return -1.0
	var full: Rect2 = _rect_of(sprite, texture)
	var solid: Rect2 = _solid_rect(sprite, texture, full)
	var visual: Vector2 = _rotated_size(solid.size * sprite.scale.abs(), sprite.rotation) * shrink
	if visual.x <= 0.0 or visual.y <= 0.0:
		return -1.0
	# Zit het zichtbare deel niet precies in het midden van het plaatje, dan schuift de vorm mee.
	var shift: Vector2 = ((full.position + solid.position + solid.size / 2.0) * sprite.scale).rotated(sprite.rotation)
	for shape_node in _shape_nodes(root):
		_apply(shape_node, visual, sprite.position + shift)
	return (visual.x + visual.y) / 4.0


## De textuur die nu getoond wordt. AnimatedSprite2D: het huidige frame van de huidige animatie
## (de speler meet zo zijn eerste frame; alle frames van een sheet zijn even groot).
static func _texture_of(sprite: Node2D) -> Texture2D:
	if sprite is Sprite2D:
		return (sprite as Sprite2D).texture
	if sprite is AnimatedSprite2D:
		var anim := sprite as AnimatedSprite2D
		var frames: SpriteFrames = anim.sprite_frames
		if frames == null or not frames.has_animation(anim.animation):
			return null
		if anim.frame < 0 or anim.frame >= frames.get_frame_count(anim.animation):
			return null
		return frames.get_frame_texture(anim.animation, anim.frame)
	return null


## Rechthoek van het plaatje in de eigen ruimte van de sprite (zoals Sprite2D.get_rect()).
static func _rect_of(sprite: Node2D, texture: Texture2D) -> Rect2:
	if sprite is Sprite2D:
		return (sprite as Sprite2D).get_rect()
	var anim := sprite as AnimatedSprite2D
	var size: Vector2 = texture.get_size()
	var top_left: Vector2 = anim.offset - (size / 2.0 if anim.centered else Vector2.ZERO)
	return Rect2(top_left, size)


## Het zichtbare deel van de sprite (ten opzichte van de linkerbovenhoek van de rechthoek).
## Bij een Sprite2D met sheet (hframes/vframes) of region: het hele frame, want dan is meten per frame
## niet zinvol. Een AnimatedSprite2D heeft per frame een eigen (atlas)textuur: die wordt wel gemeten.
static func _solid_rect(sprite: Node2D, texture: Texture2D, full_rect: Rect2) -> Rect2:
	var full := Rect2(Vector2.ZERO, full_rect.size)
	if sprite is Sprite2D:
		var plain := sprite as Sprite2D
		if plain.region_enabled or plain.hframes * plain.vframes > 1:
			return full
	var key: int = texture.get_instance_id()
	if _solid_cache.has(key):
		return _solid_cache[key]
	var found: Rect2 = full
	var image: Image = _image_of(texture)
	if image != null and not image.is_empty():
		found = _scan_solid(image, full)
	_solid_cache[key] = found
	return found


## Pixels van een textuur, ontcomprimeerd. Bij een AtlasTexture alleen het eigen stukje.
static func _image_of(texture: Texture2D) -> Image:
	var source: Texture2D = texture
	var region := Rect2i()
	if texture is AtlasTexture:
		var atlas_tex := texture as AtlasTexture
		if atlas_tex.atlas == null:
			return null
		source = atlas_tex.atlas
		region = Rect2i(atlas_tex.region)
	var image: Image = source.get_image()
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image = image.duplicate()
		if image.decompress() != OK:
			return null
	if region.size.x > 0 and region.size.y > 0:
		region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		if region.size.x <= 0 or region.size.y <= 0:
			return null
		image = image.get_region(region)
	return image


static func _scan_solid(image: Image, fallback: Rect2) -> Rect2:
	var w: int = image.get_width()
	var h: int = image.get_height()
	var step: int = maxi(1, ceili(float(maxi(w, h)) / MAX_SAMPLES))
	var min_p := Vector2i(w, h)
	var max_p := Vector2i(-1, -1)
	for y in range(0, h, step):
		for x in range(0, w, step):
			if image.get_pixel(x, y).a >= SOLID_ALPHA:
				min_p = Vector2i(mini(min_p.x, x), mini(min_p.y, y))
				max_p = Vector2i(maxi(max_p.x, x), maxi(max_p.y, y))
	if max_p.x < 0:
		return fallback  # helemaal doorzichtig: dan maar het hele plaatje
	var end := Vector2i(mini(w, max_p.x + step), mini(h, max_p.y + step))
	# Schalen naar get_rect() (zelfde maat als de textuur, tenzij Godot hem anders toont).
	var k: Vector2 = fallback.size / Vector2(w, h)
	return Rect2(Vector2(min_p) * k, Vector2(end - min_p) * k)


## De eerste Sprite2D of AnimatedSprite2D direct onder het object.
static func _first_sprite(root: Node) -> Node2D:
	for child in root.get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			return child
	return null


## Alle CollisionShape2D's direct onder het object en onder een Area2D direct onder het object.
static func _shape_nodes(root: Node) -> Array:
	var found: Array = []
	for child in root.get_children():
		if child is CollisionShape2D:
			found.append(child)
		elif child is Area2D:
			var area: Area2D = child
			area.position = Vector2.ZERO
			area.rotation = 0.0
			area.scale = Vector2.ONE
			for grandchild in area.get_children():
				if grandchild is CollisionShape2D:
					found.append(grandchild)
	return found


## De omhullende rechthoek van een gedraaide rechthoek.
static func _rotated_size(size: Vector2, angle: float) -> Vector2:
	var c: float = absf(cos(angle))
	var s: float = absf(sin(angle))
	return Vector2(size.x * c + size.y * s, size.x * s + size.y * c)


static func _apply(node: CollisionShape2D, visual: Vector2, at: Vector2) -> void:
	node.position = at
	node.scale = Vector2.ONE
	node.rotation = 0.0
	var old: Shape2D = node.shape
	var kind: String = "rect"
	if old is CircleShape2D:
		kind = "circle"
	elif old is CapsuleShape2D:
		kind = "capsule"
	var key: String = "%s_%d_%d" % [kind, roundi(visual.x), roundi(visual.y)]
	if not _cache.has(key):
		_cache[key] = _make_shape(kind, visual)
	node.shape = _cache[key]
	# Een capsule ligt standaard rechtop; is de sprite breder dan hoog, dan draaien.
	if kind == "capsule" and visual.x > visual.y:
		node.rotation = PI / 2.0


static func _make_shape(kind: String, visual: Vector2) -> Shape2D:
	match kind:
		"circle":
			var circle := CircleShape2D.new()
			circle.radius = minf(visual.x, visual.y) / 2.0
			return circle
		"capsule":
			var capsule := CapsuleShape2D.new()
			capsule.radius = minf(visual.x, visual.y) / 2.0
			capsule.height = maxf(visual.x, visual.y)
			return capsule
		_:
			var rect := RectangleShape2D.new()
			rect.size = visual
			return rect
