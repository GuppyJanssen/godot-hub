extends StaticBody2D
class_name IceBlock
## IceBlock – een blok ijs van een kou-unit (Daan 12 dec: "ijsbarrière"). Houdt kogels tegen (laag 2,
## zoals asteroïden), is kapot te schieten en smelt na een tijdje. Vlieg je er vlak langs, dan word je
## afgeremd. Units van dezelfde factie hebben er geen last van.
## Instellingen: world/element_movement ice_hp, ice_life, ice_radius, ice_drag (keuze Claude).
## Ontwikkelaarsnotities: niet bewaard (smelt toch); plaatje Placeholders/Neutral/ice_block.png.

var owner_faction: String = ""
var _hp: float = 30.0
var _life: float = 12.0
var _radius: float = 26.0
var _texture: Texture2D = null


func _ready() -> void:
	add_to_group("neutrals")
	collision_layer = 2
	collision_mask = 0
	_hp = ice_setting("ice_hp", 30.0)
	_life = ice_setting("ice_life", 12.0)
	_radius = ice_setting("ice_radius", 26.0)
	var circle := CircleShape2D.new()
	circle.radius = _radius
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "ice_block"))
	Sfx.play("ice_block", global_position)
	_let_owners_pass()


## Daan 13 dec: kou-units van de eigen factie vliegen door hun eigen ijs heen (anders bouwen ze zichzelf in).
## Elke seconde opnieuw, voor units die later in de kamer komen. Prestaties: alleen de groep enemies.
var _pass_left: float = 1.0

func _let_owners_pass() -> void:
	if owner_faction == "" or not is_inside_tree():
		return
	for unit in get_tree().get_nodes_in_group("enemies"):
		if unit is PhysicsBody2D and is_instance_valid(unit) and "faction" in unit and str(unit.faction) == owner_faction:
			(unit as PhysicsBody2D).add_collision_exception_with(self)


## Waarde uit world/element_movement (zelfde cel als het gedrag van de kou-units).
static func ice_setting(key: String, fallback: float) -> float:
	for part in Ssot.get_text("world", "element_movement", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			return clampf(kv[1].strip_edges().to_float(), 0.0, 10000.0)
	return fallback


func take_damage(amount: float, _flash: bool = true, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	_hp -= maxf(0.0, amount)
	if _hp <= 0.0:
		Sfx.play("ice_break", global_position)
		queue_free()


func _physics_process(delta: float) -> void:
	_pass_left -= delta
	if _pass_left <= 0.0:
		_pass_left = 1.0
		_let_owners_pass()
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and "velocity" in player and player.global_position.distance_to(global_position) < _radius + 50.0:
		player.velocity = player.velocity.move_toward(Vector2.ZERO, ice_setting("ice_drag", 1500.0) * delta)
	queue_redraw()


func _draw() -> void:
	var fade: float = clampf(_life / 2.0, 0.2, 1.0)
	if _texture != null:
		var k: float = _radius * 2.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5, Color(1, 1, 1, fade))
	else:
		draw_rect(Rect2(-Vector2(_radius, _radius), Vector2(_radius, _radius) * 2.0), Color(0.7, 0.9, 1.0, 0.7 * fade))
		draw_rect(Rect2(-Vector2(_radius, _radius), Vector2(_radius, _radius) * 2.0), Color(1, 1, 1, fade), false, 2.0)
