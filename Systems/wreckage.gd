class_name Wreckage
## Wreckage – wrakstukken: echte stukken van een kapotte unit of een kapot gebouw (Daan, 5 dec).
##
## Gaat een unit of gebouw kapot, dan wordt zijn eigen plaatje in stukken geknipt. Elk stuk wordt een
## NeutralBody van soort "wreck": het drijft weg met de vaart van de ontploffing, draait, doet schade
## zoals een asteroïde (relatieve botssnelheid), is te duwen, je kunt erachter schuilen en kapotschieten
## levert metal, soms factie-loot en soms een wapen of eenmalig item op. Omdat het het echte plaatje
## is (ook Maiks sprites zodra die er zijn) zie je precies van wie het wrak is, in de factiekleur.
##
## SSoT:
##   world/wreck_pieces   hoeveel stukken per soort, bijv. "light:0/medium:1/heavy:3/building:4"
##                        (leeg = standaard hieronder; 0 = geen wrak)
##   rij neutral_wreck    de neutral-waarden van een wrakstuk (max_health, base_damage, base_speed,
##                        neutral_damage_min_speed, neutral_knockback_resist, neutral_loot_chance,
##                        base_loot_drop, loot_drop_max, loot_drop_type, faction_loot_chance,
##                        neutral_item_chance = kans op een wapen of eenmalig item)
##   white_hole_spawn_table: soort "wreck" = een los wrakstuk van een unit uit deze driehoek.
##
## Ontwikkelaarsnotities:
## - Het knippen: het zichtbare deel van het plaatje (get_used_rect) in een raster van ongeveer
##   evenveel cellen als stukken; lege cellen worden overgeslagen. Elk stuk krijgt in NeutralBody een
##   onregelmatige scherf-vorm (polygoon met UV's), zodat het geen rechthoekje is.
## - Alleen plaatjes binnen het spel (res://, geen ".."); anders de algemene placeholder WRECK_FALLBACK.
## - Maat: elk stuk krijgt een asteroïde-maat (klein/middel/groot, NeutralBody.wreck_size_class),
##   nooit kleiner dan een kleine asteroïde; het stuk plaatje wordt op die maat getekend.
## - Begrensd: nooit meer dan MAX_PIECES per kapotte unit en MAX_WRECKS in de kamer (prestaties).
## - Alles static, geen autoload. Het rasteren cachet per plaatje (_used_rects).

const DEFAULT_PIECES := {"light": 0, "medium": 1, "heavy": 3, "building": 4}
const MAX_PIECES := 8
const MAX_WRECKS := 40
const WRECK_FALLBACK := "res://Sprites Models/Placeholders/Neutral/wreck.png"
## Vaart van de stukken bij het uiteenvallen (pixels/s); bij kleine stukken wat meer.
const BURST_SPEED := Vector2(15.0, 55.0)
## Hoe sterk de richting van het schot/de splatter meetelt (0 = helemaal rondom, 1 = alleen die kant).
const HIT_BIAS := 0.35

static var _used_rects: Dictionary = {}


## Hoeveel stukken voor deze soort (unit_type "light"/"medium"/"heavy", of "building").
static func pieces_for(kind: String) -> int:
	var table: Dictionary = DEFAULT_PIECES.duplicate()
	var text: String = Ssot.get_text("world", "wreck_pieces", "")
	for part in text.split("/", false):
		var pair: PackedStringArray = part.split(":", false)
		if pair.size() == 2 and pair[1].strip_edges().is_valid_int():
			table[pair[0].strip_edges().to_lower()] = pair[1].strip_edges().to_int()
	return clampi(int(table.get(kind.to_lower(), 0)), 0, MAX_PIECES)


## Een unit of gebouw laten uiteenvallen in zijn eigen plaatje. 'source' = de unit/het gebouw (nog in
## de boom), 'kind' = light/medium/heavy/building.
static func shatter(source: Node2D, parent: Node, faction: String, kind: String, hit_dir: Vector2 = Vector2.ZERO) -> void:
	var count: int = pieces_for(kind)
	if count <= 0 or not is_instance_valid(source) or not is_instance_valid(parent):
		return
	var sprite: Sprite2D = _visible_sprite(source)
	if sprite == null or sprite.texture == null:
		return
	var path: String = sprite.texture.resource_path
	if not _safe_path(path):
		return
	var cells: Array = _cells(sprite.texture, path, count)
	# Kleur: de factiekleur (modulate van de unit) × self_modulate. NIET sprite.modulate: daar zit de
	# witte trefferflits (4,4,4) in, en die is net aan bij de dodelijke treffer (6 dec (11): Vanguard-
	# heavy-wrakken waren wit). Voor de zekerheid elke kleurwaarde op hooguit 1.
	var tint: Color = source.modulate * sprite.self_modulate
	tint = Color(minf(tint.r, 1.0), minf(tint.g, 1.0), minf(tint.b, 1.0), clampf(tint.a, 0.0, 1.0))
	var world_scale: float = absf(sprite.global_scale.x)
	var texture_center: Vector2 = Vector2(sprite.texture.get_size()) * 0.5
	for cell in cells:
		if _room_full(source):
			return
		var region: Rect2 = cell
		# Plek van dit stuk in de wereld: waar het in het plaatje zat, gedraaid zoals de unit.
		var local: Vector2 = (region.get_center() - texture_center) * world_scale
		if sprite.centered == false:
			local = region.get_center() * world_scale
		var at: Vector2 = sprite.global_position + local.rotated(sprite.global_rotation)
		# Rondom (Daan, 5 dec), met een kleine voorkeur voor de richting van het laatste schot.
		var around: Vector2 = Vector2.from_angle(randf() * TAU)
		var push: Vector2 = (around + hit_dir.normalized() * HIT_BIAS).normalized()
		if push == Vector2.ZERO:
			push = around
		var velocity: Vector2 = push * randf_range(BURST_SPEED.x, BURST_SPEED.y)
		_spawn_piece(parent, path, region, world_scale, tint, faction, at, velocity, sprite.global_rotation)


## Eén los wrakstuk van een willekeurige unit van 'faction' (wit gat). Geeft het stuk of null.
static func spawn_random(parent: Node, faction: String, at: Vector2, velocity: Vector2) -> Node:
	if not is_instance_valid(parent):
		return null
	var unit_type: String = ["light", "medium", "heavy"].pick_random()
	var path: String = ""
	if faction != "":
		path = EnemyStats.text(faction, unit_type, "animation_idle", "").strip_edges()
		if path == "":
			path = PlaceholderArt.placeholder_path("Units", faction.to_lower() + "_" + unit_type)
	if not _safe_path(path):
		path = WRECK_FALLBACK
	if not _safe_path(path):
		return null
	var texture: Texture2D = load(path) as Texture2D
	if texture == null:
		return null
	var cells: Array = _cells(texture, path, 3)
	if cells.is_empty():
		return null
	var tint: Color = EnemyStats.color(faction) if faction != "" else Color.WHITE
	# Units zijn in het spel ongeveer 64 px; schaal het plaatje daarop.
	var world_scale: float = 64.0 / maxf(1.0, maxf(texture.get_width(), texture.get_height()))
	return _spawn_piece(parent, path, cells.pick_random(), world_scale, tint, faction, at, velocity, randf() * TAU)


static func _spawn_piece(parent: Node, path: String, region: Rect2, world_scale: float, tint: Color,
		faction: String, at: Vector2, velocity: Vector2, angle: float) -> Node:
	var packed: PackedScene = load(NeutralBody.SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var body := packed.instantiate() as NeutralBody
	if body == null:
		return null
	body.setup_wreck(path, region, world_scale, tint, faction, randi(), angle)
	body.name = "wreck_%d" % randi()
	body.position = at
	body.velocity = velocity
	parent.add_child.call_deferred(body)
	return body


static func _room_full(source: Node) -> bool:
	if not source.is_inside_tree():
		return true
	var count: int = 0
	for node in source.get_tree().get_nodes_in_group("neutrals"):
		if node is NeutralBody and node.kind == "wreck":
			count += 1
	return count >= MAX_WRECKS


static func _visible_sprite(source: Node) -> Sprite2D:
	for child in source.find_children("*", "Sprite2D", true, false):
		var s: Sprite2D = child as Sprite2D
		if s.visible and s.texture != null and not s.region_enabled and s.hframes == 1 and s.vframes == 1:
			return s
	return null


## Rasters het zichtbare deel van het plaatje in ongeveer 'count' cellen; lege cellen vallen weg.
static func _cells(texture: Texture2D, path: String, count: int) -> Array:
	var used: Rect2 = _used_rect(texture, path)
	if used.size.x < 2.0 or used.size.y < 2.0:
		return []
	var cols: int = maxi(1, roundi(sqrt(count * used.size.x / used.size.y)))
	var rows: int = maxi(1, ceili(float(count) / cols))
	var image: Image = texture.get_image()
	if image != null and image.is_compressed():
		image.decompress()
	var out: Array = []
	var cell_size := Vector2(used.size.x / cols, used.size.y / rows)
	for y in rows:
		for x in cols:
			var cell := Rect2(used.position + cell_size * Vector2(x, y), cell_size)
			if image != null and image.get_region(Rect2i(cell)).is_invisible():
				continue
			out.append(cell)
	out.shuffle()
	return out.slice(0, count)


static func _used_rect(texture: Texture2D, path: String) -> Rect2:
	if _used_rects.has(path):
		return _used_rects[path]
	var image: Image = texture.get_image()
	var rect := Rect2(Vector2.ZERO, texture.get_size())
	if image != null:
		if image.is_compressed():
			image.decompress()
		rect = Rect2(image.get_used_rect())
	_used_rects[path] = rect
	return rect


static func _safe_path(path: String) -> bool:
	return path.begins_with("res://") and not path.contains("..") and ResourceLoader.exists(path)
