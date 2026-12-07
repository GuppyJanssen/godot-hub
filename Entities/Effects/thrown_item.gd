extends Node2D
class_name ThrownItem
## ThrownItem – een eenmalig item dat je eerst wegschiet en dat pas bij het vizier afgaat (Daan, 7 dec).
##
## Gebruikt door de flitsgranaat (vliegt snel) en de Event Horizon (vliegt traag, "als een slome vuurpijl",
## zodat je nog even weg kunt komen). Onderweg zie je het plaatje van het item draaien met een gloeiend
## spoortje; bij aankomst roept hij on_arrive(positie) aan en verdwijnt hij.
##
## Gebruik:
##   ThrownItem.launch(player, "item_flashbang", doel, snelheid, Callable(...))
##
## Ontwikkelaarsnotities:
## - Niet saveable: verlaat je de kamer of pauzeer je met "terug naar hoofdmenu", dan is hij weg (net als
##   het tijdelijke zwarte gat zelf). Een gewone pauze stopt hem gewoon (_process pauzeert mee).
## - Vliegt in een rechte lijn naar het punt waar het vizier stond bij het gooien (zoals de kogels).
## - Botst nergens tegen: zo kun je hem over een asteroïde heen gooien. Wel binnen de kamer (RoomBounds).
## - Snelheid komt van de aanroeper (kolom base_speed van de itemrij), hier alleen een veilige grens.

const MIN_SPEED := 60.0
const MAX_SPEED := 3000.0
const ICON_SIZE := 28.0
const TRAIL_POINTS := 10

var item_id: String = ""
var speed: float = 300.0
var target: Vector2 = Vector2.ZERO
var on_arrive: Callable = Callable()

var _texture: Texture2D = null
var _trail: PackedVector2Array = PackedVector2Array()
var _spin: float = 0.0


static func launch(from: Node2D, id: String, to: Vector2, fly_speed: float, arrive: Callable) -> ThrownItem:
	if not is_instance_valid(from) or from.get_tree() == null:
		return null
	var scene: Node = from.get_tree().current_scene
	if scene == null:
		return null
	var thrown := ThrownItem.new()
	thrown.item_id = id
	thrown.speed = clampf(fly_speed, MIN_SPEED, MAX_SPEED)
	var room: Vector2 = RoomBounds.size()
	thrown.target = to.clamp(Vector2.ZERO, room)
	thrown.on_arrive = arrive
	scene.add_child(thrown)
	thrown.global_position = from.global_position
	Sfx.play("item_throw", from.global_position)
	return thrown


func _ready() -> void:
	z_index = 15
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var path: String = PlaceholderArt.placeholder_path("Items", item_id)
	if path != "":
		_texture = load(path) as Texture2D


func _process(delta: float) -> void:
	_spin += delta * 6.0
	_trail.append(global_position)
	if _trail.size() > TRAIL_POINTS:
		_trail.remove_at(0)
	var to_target: Vector2 = target - global_position
	var step: float = speed * delta
	if to_target.length() <= step:
		global_position = target
		_arrive()
		return
	global_position += to_target.normalized() * step
	queue_redraw()


func _arrive() -> void:
	set_process(false)
	if on_arrive.is_valid():
		on_arrive.call(global_position)
	queue_free()


func _draw() -> void:
	# Spoortje: van zwak naar fel, in lokale coördinaten.
	for i in range(1, _trail.size()):
		var a: float = float(i) / float(_trail.size())
		draw_line(to_local(_trail[i - 1]), to_local(_trail[i]), Color(1.0, 0.85, 0.5, 0.5 * a), 3.0 * a + 1.0)
	draw_circle(Vector2.ZERO, ICON_SIZE * 0.45, Color(1.0, 0.9, 0.6, 0.25))
	if _texture != null:
		var side: float = maxf(1.0, maxf(_texture.get_width(), _texture.get_height()))
		var draw_size: Vector2 = _texture.get_size() * (ICON_SIZE / side)
		draw_set_transform(Vector2.ZERO, _spin, Vector2.ONE)
		draw_texture_rect(_texture, Rect2(-draw_size * 0.5, draw_size), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, ICON_SIZE * 0.25, Color(1, 1, 1))
