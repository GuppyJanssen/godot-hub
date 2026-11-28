class_name PlaceholderArt
## PlaceholderArt – plaatjes laden met het Godot-icoon als placeholder (Daan, 28 nov).
##
## Ontbreekt een plaatje (leeg pad, verkeerd pad, nog niet geïmporteerd), dan krijg je het
## Godot-icoon. Zo zie je in het spel meteen waar nog een sprite moet komen.
##
## Gebruik:
##   sprite.texture = PlaceholderArt.load_texture(pad)
##
## Ontwikkelaarsnotities:
## - Alleen paden binnen het spel (res://, zonder ".."), en alleen plaatjes: een save of de sheet kan
##   zo nooit iets anders laten laden.
## - Elke melding over een ontbrekend plaatje maar één keer (anders loopt de console vol).

const ICON_PATH := "res://icon.svg"
const IMAGE_EXTENSIONS := [".png", ".jpg", ".jpeg", ".webp", ".svg"]

static var _cache: Dictionary = {}
static var _warned: Dictionary = {}


## Het plaatje op 'path', of het Godot-icoon als het er niet is.
static func load_texture(path: String) -> Texture2D:
	var clean: String = path.strip_edges()
	if _cache.has(clean):
		return _cache[clean]
	var texture: Texture2D = null
	if is_safe_image_path(clean) and ResourceLoader.exists(clean):
		texture = load(clean) as Texture2D
	if texture == null:
		if clean != "" and not _warned.has(clean):
			_warned[clean] = true
			push_warning("Plaatje '%s' niet gevonden: placeholder (Godot-icoon) gebruikt." % clean)
		texture = icon()
	_cache[clean] = texture
	return texture


static func icon() -> Texture2D:
	return load(ICON_PATH) as Texture2D


static func is_safe_image_path(path: String) -> bool:
	if not path.begins_with("res://") or ".." in path:
		return false
	var lower: String = path.to_lower()
	for extension in IMAGE_EXTENSIONS:
		if lower.ends_with(extension):
			return true
	return false
