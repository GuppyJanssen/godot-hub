extends Node2D
class_name TowerTurret
## TowerTurret – de draaiende loop op een toren (ronde 38, Daan: "de torens moeten gaan werken").
## De toren (EnemySpawner, building_type "tower") ziet al rond (_watch, elke 0,5 s) en geeft hier zijn
## doel door (aim_at). De loop draait daar met base_rotation_speed (tabblad Units, unit_tower) naartoe.
## - Gewone facties: schieten met een wapen uit de weapon_pool van de factie, alleen als de loop wijst
##   (fire_cone) en het doel binnen bereik is. Vuurtempo en magazijn zoals bij units (EnemyGun).
## - Facties in unit_tower/special_settings mark_factions (keuze Claude: "a" = Vanguard): niet schieten,
##   maar de speler markeren voor de spores (EnemyGun.mark), te zien als een dunne rode straal.
## Instellingen unit_tower/special_settings (keuze Claude, nog bekijken): mark_factions:a / turret_length:1.1
##
## Ontwikkelaarsnotities:
## - Per frame alleen draaien en tekenen; geen groepsscans (het doel komt van de toren).
## - Getekend door de code; sprite voor Maik: Buildings/tower_turret.png (loop naar rechts) vervangt de tekening.
## - Kapotte toren: de toren verwijdert de loop niet; is_destroyed stopt alles.

const ROW := "unit_tower"

var tower: EnemySpawner = null
var radius: float = 40.0
var _target: Node2D = null
var _target_pos: Vector2 = Vector2.ZERO
var _has_target: bool = false
var _weapon: SsotWeapon = null
var _cooldown: float = 1.0
var _marker: bool = false
var _mark_line: float = 0.0
var _texture: Texture2D = null


func _ready() -> void:
	z_index = 3
	if tower == null:
		queue_free()
		return
	var markers: String = RowSettings.text(ROW, "mark_factions", "a")
	_marker = tower.faction in markers.split("+", false)
	if not _marker:
		var id: String = EnemyGun.pick_weapon(tower.faction, "tower")
		if id != "":
			_weapon = SsotWeapon.from_ssot(id, false, {})
			EnemyGun.apply_faction_factors(_weapon, tower.faction, "tower")
	var path: String = PlaceholderArt.placeholder_path("Buildings", "tower_turret")
	if path != "":
		_texture = PlaceholderArt.load_texture(path)


## Doel van de toren (speler of vijandige unit). null = geen doel meer.
func aim_at(target: Node2D) -> void:
	_target = target
	_has_target = is_instance_valid(target)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(tower) or tower.is_destroyed or get_tree().paused:
		return
	_mark_line = maxf(0.0, _mark_line - delta)
	if _has_target and not is_instance_valid(_target):
		_has_target = false
	if _has_target:
		_target_pos = _target.global_position
		var want: float = (_target_pos - global_position).angle()
		var speed: float = clampf(EnemyStats.value(tower.faction, "tower", "base_rotation_speed", 2.0), 0.1, 20.0)
		global_rotation = rotate_toward(global_rotation, want, speed * delta)
	queue_redraw()
	if not _has_target:
		return
	var to: Vector2 = _target_pos - global_position
	if not EnemyGun.in_fire_cone(global_rotation, to):
		return
	if _marker:
		if _target == Game.active_player:
			EnemyGun.mark(tower.faction)
			_mark_line = 0.2
		return
	if _weapon == null:
		return
	_cooldown -= delta
	if _cooldown > 0.0 or to.length() > _weapon.weapon_range * EnemyGun.fire_reach():
		return
	_cooldown = EnemyGun.fire_interval(_weapon, tower.faction, "tower")
	EnemyGun.fire(tower, _weapon, _target_pos, radius * RowSettings.number(ROW, "turret_length", 1.1, 0.2, 3.0) + 8.0)


func _draw() -> void:
	var length: float = radius * RowSettings.number(ROW, "turret_length", 1.1, 0.2, 3.0)
	if _texture != null:
		draw_texture(_texture, Vector2(0, -_texture.get_size().y / 2.0))
	else:
		draw_rect(Rect2(0, -radius * 0.14, length, radius * 0.28), Color(0.25, 0.27, 0.3))
		draw_rect(Rect2(length * 0.8, -radius * 0.18, length * 0.2, radius * 0.36), EnemyStats.color(tower.faction) if is_instance_valid(tower) else Color.WHITE)
		draw_circle(Vector2.ZERO, radius * 0.32, Color(0.32, 0.34, 0.38))
	if _mark_line > 0.0 and _has_target:
		# Markeerstraal (Vanguard): dun en rood, plus stippen (niet alleen kleur).
		var end: Vector2 = to_local(_target_pos)
		draw_line(Vector2.ZERO, end, Color(1, 0.2, 0.2, 0.6), 2.0)
		draw_circle(end, 6.0, Color(1, 0.2, 0.2, 0.8))
