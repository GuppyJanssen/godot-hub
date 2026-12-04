extends AnimatedSprite2D
## Het schip van de speler: stilstaan, vliegen (burst), weinig HP (lampjes), ontploffen en een schaduw.
##
## Developer notes
## - Plaatjes uit de SSOT-rij player_base (pad naar een PNG, alleen res://):
##     animation_move  = vliegen (burst). Frame 1 = zonder vlammen (stilstaan), de rest herhaalt.
##     animation_idle  = stilstaan (optioneel). Leeg = frame 1 van animation_move.
##     animation_death = ontploffen, speelt één keer.
##     animation_low_health = lampjes bij weinig HP (onder low_health_fraction, kolom in Health).
##   Lege cel = de standaard hieronder (Maiks sprites in Player/Sprites).
## - Een sheet heeft alle frames naast elkaar op één rij. Aantal frames en snelheid staan in de
##   bestandsnaam: player_burst_6f_10fps.png = 6 frames, 10 per seconde. Zonder "_6f" = 1 frame.
##   Past de breedte niet precies op het aantal frames, dan wordt het hele plaatje 1 frame (met waarschuwing).
## - Weinig HP: van Maiks low-HP-sheet worden alleen de pixels gebruikt die afwijken van zijn eerste
##   frame (de lampjes). Die liggen als losse laag over het schip, zodat de vlammen gewoon blijven.
##   Maakt Maik een nieuwe low-HP-sheet, dan werkt dat vanzelf (wordt bij het starten uitgerekend).
## - Schaduw: dezelfde frames, zwart en half doorzichtig, verschoven naar rechtsonder op het scherm
##   (ook als het schip draait). Staat uit tot er planeten/nevels zijn: set_shadow(true).
## - Pixel art: texture_filter = Nearest, anders wordt het wazig.
## - Wat nog niet uit de SSOT komt (beeld, geen balans): SHADOW_OFFSET, SHADOW_COLOR.

const ROW := "player_base"
const DEFAULT_MOVE := "res://Player/Sprites/player_burst_6f_10fps.png"
const DEFAULT_DEATH := "res://Player/Sprites/player_death_6f_8fps.png"
const DEFAULT_LOW_HEALTH := "res://Player/Sprites/player_lowhp_6f_4fps.png"
## Snelheid als de bestandsnaam er niets over zegt.
const DEFAULT_FPS := 8.0
## Veiligheidsgrenzen tegen een verkeerde bestandsnaam (bijvoorbeeld "_9999f").
const MAX_FRAMES := 64
const MAX_FPS := 60.0
## Schaduw: verschuiving op het scherm (pixels) en kleur.
const SHADOW_OFFSET := Vector2(10.0, 14.0)
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.4)

const ANIM_IDLE := "idle"
const ANIM_FLY := "fly"
const ANIM_DEATH := "death"
const ANIM_LIGHTS := "lights"

var _lights: AnimatedSprite2D = null
var _shadow: AnimatedSprite2D = null
var _dying: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_frames = _build_frames()
	animation = ANIM_IDLE
	frame = 0
	_build_shadow()
	_build_lights()


## Elk frame vanuit de speler: vliegt hij (gas geven) en hoeveel HP heeft hij (0..1)?
## low_threshold: onder deze fractie gaan de lampjes knipperen.
func update_state(thrusting: bool, health_fraction: float, low_threshold: float) -> void:
	if _dying:
		return
	var wanted: String = ANIM_FLY if thrusting and sprite_frames.has_animation(ANIM_FLY) else ANIM_IDLE
	if animation != wanted or not is_playing():
		play(wanted)
	if _lights != null:
		var low: bool = health_fraction > 0.0 and health_fraction <= low_threshold
		_lights.visible = low
		if low and not _lights.is_playing():
			_lights.play(ANIM_LIGHTS)
		elif not low and _lights.is_playing():
			_lights.stop()


## Speelt de ontploffing. Geeft terug hoe lang die duurt (seconden), 0 zonder death-animatie.
func play_death() -> float:
	_dying = true
	if _lights != null:
		_lights.stop()
		_lights.visible = false
	if not sprite_frames.has_animation(ANIM_DEATH):
		return 0.0
	play(ANIM_DEATH)
	var fps: float = maxf(1.0, sprite_frames.get_animation_speed(ANIM_DEATH))
	return sprite_frames.get_frame_count(ANIM_DEATH) / fps


## Schaduw aan (boven een planeet of nevel) of uit (gewone ruimte).
func set_shadow(on: bool) -> void:
	if _shadow != null:
		_shadow.visible = on


func _process(_delta: float) -> void:
	if _shadow == null or not _shadow.visible:
		return
	# Zelfde beeld als het schip, en altijd dezelfde kant op het scherm verschoven.
	if _shadow.animation != animation:
		_shadow.animation = animation
	_shadow.frame = frame
	_shadow.position = SHADOW_OFFSET.rotated(-global_rotation) / global_scale.abs().maxf(0.001)


# ---------------------------------------------------------------- opbouwen

func _build_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")

	var move_path: String = _ssot_path("animation_move", DEFAULT_MOVE)
	var move_tex: Texture2D = _load_texture(move_path)
	var move_info: Vector2 = _sheet_info(move_path, move_tex)
	var move_count: int = int(move_info.x)

	# Stilstaan: eigen plaatje uit de SSOT, anders frame 1 van de burst.
	var idle_path: String = _ssot_path("animation_idle", "")
	var idle_tex: Texture2D = _load_texture(idle_path) if idle_path != "" else null
	if idle_tex != null:
		var idle_info: Vector2 = _sheet_info(idle_path, idle_tex)
		_add_animation(frames, ANIM_IDLE, idle_tex, int(idle_info.x), 0, int(idle_info.x), idle_info.y, true)
	elif move_tex != null:
		_add_animation(frames, ANIM_IDLE, move_tex, move_count, 0, 1, move_info.y, true)
	else:
		frames.add_animation(ANIM_IDLE)  # leeg: dan zie je niets, maar het spel loopt door

	# Vliegen: frame 2 t/m het laatste. Heeft de sheet maar 1 frame, dan dat frame.
	if move_tex != null:
		var first: int = 1 if move_count > 1 else 0
		_add_animation(frames, ANIM_FLY, move_tex, move_count, first, move_count, move_info.y, true)

	var death_path: String = _ssot_path("animation_death", DEFAULT_DEATH)
	var death_tex: Texture2D = _load_texture(death_path)
	if death_tex != null:
		var death_info: Vector2 = _sheet_info(death_path, death_tex)
		_add_animation(frames, ANIM_DEATH, death_tex, int(death_info.x), 0, int(death_info.x), death_info.y, false)
	return frames


func _build_shadow() -> void:
	_shadow = AnimatedSprite2D.new()
	_shadow.name = "Shadow"
	_shadow.sprite_frames = sprite_frames
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow.self_modulate = SHADOW_COLOR
	# Zwart maken: modulate vermenigvuldigt, dus een zwarte kleur maakt elk pixel zwart.
	_shadow.show_behind_parent = true
	_shadow.visible = false
	_shadow.centered = centered
	_shadow.offset = offset
	add_child(_shadow)


## De lampjes van weinig HP als losse laag: alleen de pixels die verschillen van frame 1.
func _build_lights() -> void:
	var path: String = _ssot_path("animation_low_health", DEFAULT_LOW_HEALTH)
	var tex: Texture2D = _load_texture(path)
	if tex == null:
		return
	var info: Vector2 = _sheet_info(path, tex)
	var count: int = int(info.x)
	var image: Image = tex.get_image()
	if image == null or image.is_empty():
		return
	if image.is_compressed():
		image = image.duplicate()
		if image.decompress() != OK:
			return
	image.convert(Image.FORMAT_RGBA8)
	var fw: int = floori(image.get_width() / float(count))
	var fh: int = image.get_height()
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation(ANIM_LIGHTS)
	frames.set_animation_loop(ANIM_LIGHTS, true)
	frames.set_animation_speed(ANIM_LIGHTS, info.y)
	for i in range(count):
		var diff := Image.create_empty(fw, fh, false, Image.FORMAT_RGBA8)
		for y in range(fh):
			for x in range(fw):
				var c: Color = image.get_pixel(i * fw + x, y)
				if c != image.get_pixel(x, y):
					diff.set_pixel(x, y, c)
		frames.add_frame(ANIM_LIGHTS, ImageTexture.create_from_image(diff))
	_lights = AnimatedSprite2D.new()
	_lights.name = "LowHealthLights"
	_lights.sprite_frames = frames
	_lights.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lights.centered = centered
	_lights.offset = offset
	_lights.visible = false
	add_child(_lights)


func _add_animation(frames: SpriteFrames, anim: String, tex: Texture2D, count: int, first_frame: int, end_frame: int, fps: float, loop: bool) -> void:
	frames.add_animation(anim)
	frames.set_animation_loop(anim, loop)
	frames.set_animation_speed(anim, fps)
	var fw: float = tex.get_width() / float(count)
	for i in range(first_frame, mini(end_frame, count)):
		var piece := AtlasTexture.new()
		piece.atlas = tex
		piece.region = Rect2(i * fw, 0.0, fw, tex.get_height())
		frames.add_frame(anim, piece)


# ---------------------------------------------------------------- hulp

## Pad uit de SSOT, of de standaard als de cel leeg is.
static func _ssot_path(column: String, fallback: String) -> String:
	var value: String = str(Ssot.get_text(ROW, column, "")).strip_edges()
	return value if value != "" else fallback


## Alleen plaatjes uit het project zelf (res://). De sheet schrijft soms "Res://".
static func _load_texture(path: String) -> Texture2D:
	if path.length() < 7 or not path.to_lower().begins_with("res://"):
		if path != "":
			push_warning("PlayerSprite: '%s' is geen res://-pad, overgeslagen." % path)
		return null
	var clean: String = "res://" + path.substr(6)
	if not ResourceLoader.exists(clean):
		push_warning("PlayerSprite: plaatje '%s' niet gevonden." % clean)
		return null
	var tex := load(clean) as Texture2D
	if tex == null:
		push_warning("PlayerSprite: '%s' is geen plaatje." % clean)
	return tex


## (aantal frames, fps) uit de bestandsnaam, bijvoorbeeld "_6f_10fps".
static func _sheet_info(path: String, tex: Texture2D) -> Vector2:
	var count: int = 1
	var fps: float = DEFAULT_FPS
	var name_part: String = path.get_file().to_lower()
	var rx := RegEx.new()
	if rx.compile("_(\\d+)f(?:_|\\.|$)") == OK:
		var m := rx.search(name_part)
		if m != null:
			count = clampi(m.get_string(1).to_int(), 1, MAX_FRAMES)
	if rx.compile("_(\\d+(?:\\.\\d+)?)fps") == OK:
		var m2 := rx.search(name_part)
		if m2 != null:
			fps = clampf(m2.get_string(1).to_float(), 0.1, MAX_FPS)
	if tex != null and tex.get_width() % count != 0:
		push_warning("PlayerSprite: breedte van '%s' past niet op %d frames; gebruikt als 1 frame." % [path, count])
		count = 1
	return Vector2(count, fps)
