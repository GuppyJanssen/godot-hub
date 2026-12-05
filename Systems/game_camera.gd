extends Camera2D
class_name GameCamera
## GameCamera – de camera tijdens een run.
##
## Wat hij doet:
## - Het schip staat altijd in het midden van het beeld (Daan, 26 nov: vooruitkijken was geen fijn
##   spelen, experiment gestopt; de oude versie staat in git, commit e0aa78e).
## - Komt nooit buiten de kamer (limit_* = de kamerranden). Aan de rand schuift het schip uit het midden.
##
## SSOT, rij world (leeg = de standaard hieronder):
##   camera_zoom       1 = ware grootte, 2 = twee keer ingezoomd (je ziet een kwart).
##
## SCHERMSCHUDDEN (Daan, 5 dec): alleen bij zware schade aan de speler of een explosie in de kamer.
## Rij world (leeg = standaard hieronder):
##   screen_shake_max_offset     hoeveel pixels het beeld maximaal opzij schiet (18)
##   screen_shake_decay          hoe snel het schudden wegebt, per seconde (1,8)
##   screen_shake_heavy_damage   vanaf dit deel van max_health per treffer telt schade als zwaar (0,15)
##   screen_shake_damage         sterkte bij zware schade, 0..1 (0,6); meer schade = iets meer
##   screen_shake_explosion      sterkte bij een explosie met straal 120, 0..1 (0,3); groter = meer
## De speler kan het in Instellingen zachter of uit zetten (GameSettings "screen_shake", 0..1).
##
## Ontwikkelaarsnotities:
## - top_level: de camera draait niet mee met het schip; hij zet zijn eigen positie.
## - Werkt samen met RoomBounds.size() (world_room_width/height), zodat de kamer groter kan.

const SETTINGS_ROW := "world"
const DEFAULTS := {
	"camera_zoom": 1.0,
	"screen_shake_max_offset": 18.0,
	"screen_shake_decay": 1.8,
	"screen_shake_heavy_damage": 0.15,
	"screen_shake_damage": 0.6,
	"screen_shake_explosion": 0.3,
}
## Straal waarbij een explosie precies screen_shake_explosion sterk is.
const REFERENCE_EXPLOSION_RADIUS := 120.0
const MAX_SHAKE_OFFSET := 80.0

## "Trauma" 0..1: elke schok telt erbij op, het ebt vanzelf weg. Het beeld schudt met trauma²,
## zodat kleine schokken zacht blijven en grote echt voelbaar zijn.
static var _trauma: float = 0.0


func _ready() -> void:
	top_level = true
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	apply_settings()
	make_current()
	_snap_to_target()


## Leest zoom en kamergrenzen opnieuw (bijvoorbeeld na een wissel in het F1-menu).
func apply_settings() -> void:
	var z: float = current_zoom()
	zoom = Vector2(z, z)
	var room: Vector2 = RoomBounds.size()
	limit_left = 0
	limit_top = 0
	limit_right = int(room.x)
	limit_bottom = int(room.y)


func _physics_process(delta: float) -> void:
	snap()
	_apply_shake(delta)


## Een schok toevoegen (0..1). Werkt ook als er (nog) geen camera is: dan gebeurt er niets zichtbaars.
static func shake(amount: float) -> void:
	if is_nan(amount) or amount <= 0.0:
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Speler geraakt: alleen zware treffers (deel van max_health ≥ screen_shake_heavy_damage) schudden.
static func shake_for_player_damage(damage: float, max_health: float) -> void:
	if max_health <= 0.0 or damage <= 0.0:
		return
	var heavy: float = clampf(_setting("screen_shake_heavy_damage"), 0.0, 1.0)
	var part: float = damage / max_health
	if part < heavy:
		return
	# Twee keer de drempel = anderhalf keer zo sterk (afgetopt).
	var extra: float = clampf(part / maxf(heavy, 0.01), 1.0, 2.0)
	shake(clampf(_setting("screen_shake_damage"), 0.0, 1.0) * (0.5 + 0.5 * extra))


## Een explosie in de kamer: sterkte schaalt met de straal.
static func shake_for_explosion(radius: float) -> void:
	if radius <= 0.0:
		return
	var size: float = clampf(radius / REFERENCE_EXPLOSION_RADIUS, 0.25, 3.0)
	shake(clampf(_setting("screen_shake_explosion"), 0.0, 1.0) * size)


func _apply_shake(delta: float) -> void:
	if _trauma <= 0.0:
		if offset != Vector2.ZERO:
			offset = Vector2.ZERO
		return
	_trauma = maxf(0.0, _trauma - maxf(0.1, _setting("screen_shake_decay")) * delta)
	var user: float = clampf(float(GameSettings.get_value("screen_shake")), 0.0, 1.0)
	var power: float = _trauma * _trauma * user
	var max_offset: float = clampf(_setting("screen_shake_max_offset"), 0.0, MAX_SHAKE_OFFSET)
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * max_offset * power


func _exit_tree() -> void:
	_trauma = 0.0


func _snap_to_target() -> void:
	snap()


## Zet de camera meteen op het schip, zonder afvlakken (na een kamerwissel of teleport), zodat de
## achtergrond niet "verschiet" doordat de camera vanaf het midden van de kamer komt aanglijden.
func snap() -> void:
	var player: Node2D = get_parent() as Node2D
	if is_instance_valid(player):
		global_position = player.global_position
	reset_smoothing()


## De zoom van de camera (camera_zoom uit de SSOT).
## F1 "Zoomtest": zo ver uitgezoomd dat de hele kamer in beeld is. De kamer en alles erin blijven
## even groot; alleen de camera kijkt van verder weg.
static func current_zoom() -> float:
	var normal: float = clampf(_setting("camera_zoom"), 0.05, 4.0)
	if not Game.debug_zoom_overview:
		return clampf(normal, 0.25, 4.0)
	var view: Vector2 = Vector2(1920.0, 1080.0)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		view = tree.root.get_visible_rect().size
	var room: Vector2 = RoomBounds.size()
	return minf(normal, minf(view.x / room.x, view.y / room.y))


## Tekst en lijnen in de wereld (naambordjes, vizier) blijven even groot op het scherm,
## hoe ver de camera ook is uitgezoomd: vermenigvuldig hun maat hiermee.
static func ui_scale() -> float:
	return 1.0 / current_zoom()


## Een Label in de wereld leesbaar houden bij elke zoom: schalen rond zijn midden.
static func fit_world_label(label: Label) -> void:
	if label == null:
		return
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE * ui_scale()


static func _setting(setting_name: String) -> float:
	return Ssot.get_number(SETTINGS_ROW, setting_name, float(DEFAULTS[setting_name]))
