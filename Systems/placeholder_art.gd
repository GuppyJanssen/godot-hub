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


## Placeholder-sprites van Claude (5 dec) in Sprites Models/Placeholders/<soort>/<naam>.png, in de
## stijl van Maik. Soorten: Units (<factie>_<light|medium|heavy>), Buildings (factory, tower, hq,
## outpost), Weapons (<wapen-id>), Modules (<damage_type-id>), Items (<item-id>), Loot
## (<grondstof>_<small|chunk|stone>), Neutral. Een echte sprite van Maik (in de sheet of in de scene)
## gaat altijd voor; deze vullen alleen de gaten. Maik kan een bestand gewoon overschrijven.
const PLACEHOLDER_ROOT := "res://Sprites Models/Placeholders/"


## Pad van een placeholder, of "" als die er niet is. Alleen nette namen (letters, cijfers, _).
static func placeholder_path(kind: String, file_name: String) -> String:
	if not kind.is_valid_identifier() or not file_name.is_valid_identifier():
		return ""
	var path: String = PLACEHOLDER_ROOT + kind + "/" + file_name + ".png"
	return path if ResourceLoader.exists(path) else ""


## Zet een ander plaatje op een sprite zonder dat hij groter of kleiner wordt (langste zijde gelijk).
static func swap_keep_size(sprite: Sprite2D, texture: Texture2D) -> void:
	if sprite == null or texture == null:
		return
	var old: Texture2D = sprite.texture
	if old != null and old != texture:
		var old_side: float = maxf(old.get_width(), old.get_height())
		var new_side: float = maxf(texture.get_width(), texture.get_height())
		if old_side > 0.0 and new_side > 0.0:
			sprite.scale *= old_side / new_side
	sprite.texture = texture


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
