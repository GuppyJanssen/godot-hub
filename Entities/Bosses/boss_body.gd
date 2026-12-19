extends CharacterBody2D
class_name BossBody
## BossBody – basis voor bazen en minibosses (Daan 12 dec: hippie-baas, snoepjes-miniboss).
## Levens, geraakt worden (kogels van de speler via take_damage), een healthbalk erboven, contactschade
## en gooien met projectielen. De echte baas (HippieBoss, CandyBoss) erft hiervan.
##
## SSoT: een rij per baas (data_type boss), kolommen:
##   ingame_name, max_health, base_speed, base_damage (schade per projectiel), base_size
##   boss_settings   "sleutel:waarde/..." per baas (zie de baas zelf)
##   cost_unlock-stijl loot: boss_loot, bijv. "olrite 80; metal 40" (verdeeld als losse loot)
##
## Ontwikkelaarsnotities:
## - In groep "enemies" (houdt de uitgang dicht, is een doel voor homing) met faction BOSS_FACTION.
##   Methoden die andere systemen verwachten (emp, blind, external_push) bestaan maar doen weinig: een
##   baas laat zich niet uitschakelen door een flits of EMP.
## - Onthouden: is de baas dood, dan RunState.mark_dead(ring, kamer, name). Levens worden niet bewaard
##   (Daan 6 dec: een baas begint elke keer met volle levens).
## - Projectielen zijn gewone vijandkogels (weapon_output.tscn) met een eigen plaatje:
##   Sprites Models/Placeholders/Bullets/<sprite_id>.png.

const BOSS_FACTION := "boss"
const BULLET_SCENE := "res://Entities/Weapon Output/weapon_output.tscn"
const BAR_WIDTH := 160.0

var faction: String = BOSS_FACTION
var unit_type: String = "boss"
var row: String = ""
var max_health: float = 100.0
var current_health: float = 100.0
var invulnerable: bool = false
var body_radius: float = 50.0
var ring: int = 0
var room: int = 0
var _flash_left: float = 0.0
var _contact_left: float = 0.0
var _sprite: Sprite2D = null
var _dead: bool = false


## Leest de rij en zet de botsvorm. Aanroepen vóór add_child.
func setup_from(row_id: String, radius: float) -> void:
	row = row_id
	body_radius = radius
	max_health = maxf(1.0, Ssot.get_number(row, "max_health", max_health))
	current_health = max_health


func _ready() -> void:
	if RunState.is_dead(ring, room, str(name)):
		queue_free()
		return
	add_to_group("enemies")
	add_to_group("bosses")
	collision_layer = 1
	collision_mask = 0
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)


## Een waarde uit boss_settings van de rij, met een standaard.
func setting(key: String, fallback: float) -> float:
	return row_setting(row, key, fallback)


static func row_setting(row_id: String, key: String, fallback: float) -> float:
	for part in Ssot.get_text(row_id, "boss_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			return clampf(kv[1].strip_edges().to_float(), -100000.0, 100000.0)
	return fallback


func set_texture(path: String, height: float) -> void:
	var tex: Texture2D = PlaceholderArt.load_texture(path) if path != "" else null
	if _sprite == null:
		_sprite = Sprite2D.new()
		add_child(_sprite)
	_sprite.texture = tex
	if tex != null:
		var k: float = height / maxf(1.0, float(tex.get_height()))
		_sprite.scale = Vector2(k, k)


func take_damage(amount: float, _flash: bool = true, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if _dead or amount <= 0.0:
		return
	if invulnerable:
		Sfx.play("hit_shield", global_position)
		on_blocked_hit(amount)
		return
	var lost: float = minf(current_health, amount * damage_factor())
	PlayLog.damage(self, lost, 0.0, DamageCalc.take_hit_by(self), DamageCalc.take_hit_who(self))  # speellog
	current_health = maxf(0.0, current_health - amount * damage_factor())
	_flash_left = 0.08
	Sfx.play("hit_enemy", global_position)
	if current_health <= 0.0:
		_die()


## Voor bazen die tijdelijk meer schade krijgen (slapende hippie).
func damage_factor() -> float:
	return 1.0


## Geraakt terwijl hij niet te raken is (hippie in zijn auto): de auto krijgt het.
func on_blocked_hit(_amount: float) -> void:
	pass


func _die() -> void:
	if _dead:
		return
	_dead = true
	PlayLog.killed(self, DamageCalc.PLAYER_SIDE)  # speellog: bazen sneuvelen door de speler
	RunState.mark_dead(ring, room, str(name))
	Sfx.play("boss_death", global_position)
	_drop_loot()
	on_death()
	queue_free()


func on_death() -> void:
	pass


func _drop_loot() -> void:
	var parent: Node = get_tree().current_scene
	if parent == null:
		return
	var settings: Dictionary = LootSplatter.default_settings()
	PlayLog.loot_source("baas:" + PlayLog._kind_of(self))  # speellog: loot per bron
	for part in Ssot.get_text(row, "boss_loot", "olrite 40").split(";", false):
		var bits: PackedStringArray = part.strip_edges().split(" ", false)
		if bits.size() == 2 and LootResources.exists(bits[0]) and bits[1].is_valid_int():
			LootDrops.spawn(parent, global_position, Vector2.from_angle(randf() * TAU), clampi(bits[1].to_int(), 1, 500), bits[0], settings)
	SkillToken.maybe_drop(parent, global_position, str(name).get_slice("_", 0) if row == "" else row)


## Contactschade: de speler botst ertegen (hooguit eens per CONTACT_INTERVAL).
const CONTACT_INTERVAL := 1.0


func contact_damage(delta: float, amount: float, reach: float) -> void:
	_contact_left -= delta
	var player: Node2D = Game.active_player
	if _contact_left > 0.0 or not is_instance_valid(player) or amount <= 0.0:
		return
	if player.global_position.distance_to(global_position) <= reach:
		_contact_left = CONTACT_INTERVAL
		DeathCause.note(player, DeathCause.name_of(self))
		player.take_damage(DamageCalc.scaled(amount, "physical", player))


## Gooit een projectiel naar 'target'.
func throw(sprite_id: String, target: Vector2, speed: float, damage: float, reach: float, size: float = 0.8) -> void:
	var packed: PackedScene = load(BULLET_SCENE) as PackedScene
	var parent: Node = get_tree().current_scene
	if packed == null or parent == null:
		return
	var bullet = packed.instantiate()
	bullet.from_enemy = true
	bullet.shooter_faction = BOSS_FACTION
	bullet.weapon_id = sprite_id  # eigen plaatje: Placeholders/Bullets/<sprite_id>.png
	bullet.damage = damage
	bullet.shooter_name = DeathCause.name_of(self)
	bullet.shooter_key = PlayLog.key_of(self)  # speellog (ronde 42)
	bullet.size_scale = size
	bullet.speed = speed
	bullet.range_override = reach
	bullet.global_rotation = (target - global_position).angle()
	bullet.global_position = global_position + Vector2.from_angle(bullet.global_rotation) * (body_radius + 10.0)
	parent.add_child(bullet)


## Andere systemen roepen deze aan op alles in "enemies"; een baas laat zich niet uitschakelen.
func emp(_seconds: float) -> void:
	pass


func blind(_seconds: float) -> void:
	pass


func external_push(_push: Vector2) -> void:
	pass


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
	if _sprite != null:
		_sprite.modulate = Color(3, 3, 3) if _flash_left > 0.0 else (Color(0.7, 0.7, 1.0) if invulnerable else Color.WHITE)
	queue_redraw()


func _draw() -> void:
	# Healthbalk boven de baas.
	var top: Vector2 = Vector2(-BAR_WIDTH / 2.0, -body_radius - 28.0)
	draw_rect(Rect2(top, Vector2(BAR_WIDTH, 10)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(top, Vector2(BAR_WIDTH * current_health / maxf(1.0, max_health), 10)),
			Color(0.6, 0.6, 0.9) if invulnerable else Color(0.9, 0.2, 0.2))
	if _sprite == null or _sprite.texture == null:
		draw_circle(Vector2.ZERO, body_radius, Color(0.5, 0.4, 0.3))
