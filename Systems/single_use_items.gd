class_name SingleUseItems
## SingleUseItems – de effecten van de nieuwe eenmalige items (Daan, 6 dec).
##
## Een eenmalig item ligt in het itemvak (ItemSlots) en zet je in met "Item gebruiken" (Q / R1).
## Chaos en Omkeer hebben hun eigen script (ChaosItem, ReverseItem); de rest staat hier.
##
## Items (rij-id = SSoT-rij met data_type player_item):
##   item_star           Nova: tijdelijk onkwetsbaar (zoals de ster van Mario). Het schip knippert
##                       in regenboogkleuren. Duur: item_duration (standaard 8 s).
##   item_repair         Reparatiekit: item_power deel van je romp (HP) terug (standaard 0.25 = 25%).
##   item_shield_charge  Schildlading: item_power deel van je schild terug (0.25).
##   item_energy_cell    Energiecel: item_power deel van je energy terug (0.25).
##   item_event_horizon  Event horizon: vliegt traag naar het vizier (base_speed, 7 dec) en wordt daar een klein zwart gat, dat na
##                       item_duration (standaard 6 s) weer verdwijnt. Formaat: base_size (0.5).
##                       Trekt alles naar binnen, ook jou: niet te dichtbij neerzetten.
##   item_home           Rode laarzen ("no place like home"): meteen terug naar de thuisplaneet.
##                       Je komt binnen alsof je van boven terugvliegt, dus het schip wordt daar
##                       helemaal gerepareerd (zoals altijd op de thuisplaneet). Gebruik je ze OP de
##                       thuisplaneet, dan brengen ze je naar de boss room (Daan, 6 dec: ze zijn zeldzaam).
##                       Niet in de testkamer/arena (dan blijft het item in het vak).
##
##   item_invisibility   Sluier: item_duration (8) s onzichtbaar; vijanden en torens zien je niet
##                       (Player.make_hidden). Het schip is half doorzichtig. Toch te spotten als een
##                       vijand dichterbij komt dan item_power (150 px) of vlak nadat je schoot
##                       (Player.is_hidden_from, Daan 6 dec).
##   item_flashbang      Flitsgranaat: vliegt naar het vizier (base_speed, 7 dec) en klapt daar; alle vijanden binnen base_explosion_radius (450) zien
##                       item_duration (4) s niemand: jou niet en ook andere units niet (test_body.blind).
##                       Jij ziet zelf even een wit scherm (FLASH_SCREEN_SECONDS, Daan 6 dec).
##   item_love_potion    Liefdesdrankje: vijanden binnen base_explosion_radius (350) helpen je tot ze
##                       dood zijn (test_body.charm). Roze flits. Geen gebouwen.
##   item_boss_jump      Sprongpoort: meteen naar de boss room (Daan, 6 dec). Niet in de testkamer en
##                       niet als je er al bent. De boss begint altijd weer met volle levens.
##   item_time_dilation  Tijddilatatie (7 dec): een veld rond je schip waarin vijanden en vijandkogels trager
##                       gaan (TimeField; item_power = snelheid, item_duration, base_explosion_radius).
##   item_cleanse        Zuivering: haalt alle vloeken weg (CurseTeleport.clear_all). Zonder vloek
##                       blijft hij in het vak.
##
## Nieuw item toevoegen: id in HANDLED en ItemSlots.SINGLE_USE, een tak in use() (en zo nodig in
## can_use()), een rij in de SSoT (data_type player_item, ingame_name, description, eventueel
## cost_unlock = te koop in de winkel), een placeholder in Sprites Models/Placeholders/Items/<id>.png
## en zo nodig een geluid.
##
## Ontwikkelaarsnotities:
## - Alles static, geen autoload. use() doet niets als er geen speler is (bijv. in de skill tree).
## - Getallen uit de SSoT met een veilige grens (clampf), zodat een typfout in de sheet niets kapot maakt.
## - Het tijdelijke zwarte gat is NIET saveable: verlaat je de kamer, dan is het weg (net als bij
##   pauze + Continue). Dat is bewust: het is een effect, geen deel van de kamer.
## - can_use() wordt gevraagd VOORDAT het item uit het vak gaat (ItemSlots.use), zodat een item dat
##   nu niets kan doen niet verloren gaat.

const HANDLED := ["item_star", "item_repair", "item_shield_charge", "item_energy_cell", "item_event_horizon", "item_home",
	"item_invisibility", "item_flashbang", "item_cleanse", "item_love_potion", "item_boss_jump", "item_time_dilation"]
const DEFAULT_LOVE_RADIUS := 350.0
## Hoe lang jouw eigen scherm wit is na een flitsgranaat (kort, je moet nog kunnen spelen).
const FLASH_SCREEN_SECONDS := 1.2
const DEFAULT_HIDE_SECONDS := 8.0
const DEFAULT_FLASH_SECONDS := 4.0
const DEFAULT_FLASH_RADIUS := 450.0
const DEFAULT_STAR_SECONDS := 8.0
const DEFAULT_HORIZON_SECONDS := 6.0
const DEFAULT_HORIZON_SIZE := 0.5
## Vliegsnelheid (pixels/s) als de kolom base_speed leeg is: Event Horizon traag, flitsgranaat vlot.
const DEFAULT_HORIZON_SPEED := 220.0
const DEFAULT_FLASH_SPEED := 900.0
## Reparatiekit, schildlading, energiecel: standaard 25% van de balk (Daan, 6 dec).
const DEFAULT_RESTORE_FRACTION := 0.25
## Het zwarte gat komt minstens zo ver van het schip (pixels), anders zit je er meteen in.
const HORIZON_MIN_DISTANCE := 320.0
const BLACK_HOLE_SCENE := "res://Entities/Neutrals/black_hole.tscn"
const ROOM_SCENE := "res://World/Levels/game_room.tscn"


static func handles(id: String) -> bool:
	return HANDLED.has(id)


## Kan dit item nu iets doen? false = het blijft in het vak (met een foutgeluidje).
static func can_use(id: String) -> bool:
	if id == "item_home":
		return RunState.active and not LevelManager.in_test_room and is_instance_valid(Game.active_player)
	if id == "item_cleanse":
		return CurseTeleport.any_curse()
	if id == "item_boss_jump":
		return RunState.active and not LevelManager.in_test_room and is_instance_valid(Game.active_player) \
				and LevelManager.current_layer != LevelManager.LAYER_WIDTHS.size() - 1
	return true


## Zet het effect in. false = kon niet (geen speler).
static func use(id: String) -> bool:
	var player: Node2D = Game.active_player
	if not is_instance_valid(player):
		push_warning("SingleUseItems: geen speler, '%s' niet gebruikt." % id)
		return false
	match id:
		"item_star":
			if player.has_method("make_invulnerable"):
				player.make_invulnerable(_duration(id, DEFAULT_STAR_SECONDS))
		"item_repair":
			if player.has_method("restore"):
				player.restore(_power(id), 0.0, 0.0)
		"item_shield_charge":
			if player.has_method("restore"):
				player.restore(0.0, _power(id), 0.0)
		"item_energy_cell":
			if player.has_method("restore"):
				player.restore(0.0, 0.0, _power(id))
		"item_event_horizon":
			_spawn_event_horizon(player)
		"item_home":
			_go_home(player)
		"item_boss_jump":
			_travel(player, true)
		"item_love_potion":
			_love_potion(player)
		"item_invisibility":
			if player.has_method("make_hidden"):
				player.make_hidden(_duration(id, DEFAULT_HIDE_SECONDS))
		"item_flashbang":
			_flashbang(player)
		"item_time_dilation":
			TimeField.spawn(player)  # veld waarin vijanden en vijandkogels trager gaan (7 dec)
			Sfx.play_ui("item_use")
		"item_cleanse":
			CurseTeleport.clear_all()
			Sfx.play_ui("cleanse")
		_:
			return false
	return true


static func _duration(id: String, fallback: float) -> float:
	return clampf(Ssot.get_number(id, "item_duration", fallback), 0.5, 60.0)


## Hoeveel van de balk terugkomt (0..1). Kolom item_power, leeg = 25%.
static func _power(id: String) -> float:
	return clampf(Ssot.get_number(id, "item_power", DEFAULT_RESTORE_FRACTION), 0.0, 1.0)


static func _spawn_event_horizon(player: Node2D) -> void:
	var at: Vector2 = player.global_position + Vector2.RIGHT.rotated(player.global_rotation) * HORIZON_MIN_DISTANCE
	var crosshair: Variant = player.get("crosshair")
	if crosshair != null and is_instance_valid(crosshair) and crosshair.has_method("aim_point"):
		at = crosshair.aim_point()
	var offset: Vector2 = at - player.global_position
	if offset.length() < HORIZON_MIN_DISTANCE:
		var direction: Vector2 = offset.normalized() if offset.length() > 1.0 else Vector2.RIGHT.rotated(player.global_rotation)
		at = player.global_position + direction * HORIZON_MIN_DISTANCE
	# Daan 7 dec: hij vliegt eerst langzaam naar het vizier, als een slome vuurpijl, zodat je nog even
	# weg kunt komen. Snelheid = kolom base_speed van item_event_horizon (leeg = DEFAULT_HORIZON_SPEED).
	var speed: float = Ssot.get_number("item_event_horizon", "base_speed", DEFAULT_HORIZON_SPEED)
	ThrownItem.launch(player, "item_event_horizon", at, speed, func(pos: Vector2) -> void: _open_event_horizon(pos))


## Het zwarte gat zelf, op de plek waar de vuurpijl aankwam.
static func _open_event_horizon(at: Vector2) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var scene: Node = tree.current_scene if tree != null else null
	var packed: PackedScene = load(BLACK_HOLE_SCENE) as PackedScene
	if scene == null or packed == null:
		push_warning("SingleUseItems: zwart gat niet te maken.")
		return
	var hole: Node2D = packed.instantiate() as Node2D
	if hole == null:
		return
	var size: float = clampf(Ssot.get_number("item_event_horizon", "base_size", DEFAULT_HORIZON_SIZE), 0.1, 3.0)
	if hole.has_method("setup"):
		hole.setup(size, false, 1.0)
	hole.name = "EventHorizon"
	scene.add_child(hole)
	hole.global_position = at
	# Na de duur krimpt hij weg en verdwijnt hij. De timer pauzeert mee met het spel.
	var seconds: float = _duration("item_event_horizon", DEFAULT_HORIZON_SECONDS)
	var tween: Tween = hole.create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(hole, "modulate:a", 0.0, 0.5)
	tween.tween_callback(hole.queue_free)


## Flitsgranaat (Daan 7 dec: een afstandsding): hij vliegt naar het vizier en klapt daar. Vijanden binnen
## de straal zien item_duration seconden niemand. Je eigen scherm wordt alleen wit als jij ook in de straal
## zit (hoe dichterbij, hoe witter). Snelheid = kolom base_speed van item_flashbang (leeg = DEFAULT_FLASH_SPEED).
static func _flashbang(player: Node2D) -> void:
	var at: Vector2 = player.global_position + Vector2.RIGHT.rotated(player.global_rotation) * HORIZON_MIN_DISTANCE
	var crosshair: Variant = player.get("crosshair")
	if crosshair != null and is_instance_valid(crosshair) and crosshair.has_method("aim_point"):
		at = crosshair.aim_point()
	var speed: float = Ssot.get_number("item_flashbang", "base_speed", DEFAULT_FLASH_SPEED)
	ThrownItem.launch(player, "item_flashbang", at, speed, func(pos: Vector2) -> void: _flashbang_burst(pos))


static func _flashbang_burst(at: Vector2) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var radius: float = clampf(Ssot.get_number("item_flashbang", "base_explosion_radius", DEFAULT_FLASH_RADIUS), 50.0, 2000.0)
	var seconds: float = _duration("item_flashbang", DEFAULT_FLASH_SECONDS)
	Sfx.play("flashbang", at)
	var flash_script: Script = load("res://Entities/Effects/explosion_flash.gd")
	if flash_script != null:
		var flash := Node2D.new()
		flash.set_script(flash_script)
		flash.set("radius", radius)
		tree.current_scene.add_child(flash)
		flash.global_position = at
	for enemy in tree.get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and enemy.has_method("blind") \
				and (enemy as Node2D).global_position.distance_to(at) <= radius:
			enemy.blind(seconds)
	var player: Node2D = Game.active_player
	if is_instance_valid(player):
		var closeness: float = 1.0 - player.global_position.distance_to(at) / radius
		if closeness > 0.0:
			_white_screen(player, clampf(0.35 + closeness, 0.0, 0.9))


## Een wit scherm dat snel wegtrekt (alleen beeld; pauzeert niet).
static func _white_screen(player: Node2D, strength: float = 0.9) -> void:
	var scene: Node = player.get_tree().current_scene
	if scene == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 90
	var rect := ColorRect.new()
	rect.color = Color(1, 1, 1, strength)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	scene.add_child(layer)
	var tween: Tween = rect.create_tween()
	# Duur: kolom item_side_seconds van item_flashbang (7 dec), leeg = FLASH_SCREEN_SECONDS.
	var seconds: float = clampf(Ssot.get_number("item_flashbang", "item_side_seconds", FLASH_SCREEN_SECONDS), 0.1, 5.0)
	tween.tween_property(rect, "color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.tween_callback(layer.queue_free)


## Liefdesdrankje: roze flits; vijanden (units, geen gebouwen) in de straal worden je bondgenoot.
static func _love_potion(player: Node2D) -> void:
	var radius: float = clampf(Ssot.get_number("item_love_potion", "base_explosion_radius", DEFAULT_LOVE_RADIUS), 50.0, 2000.0)
	Sfx.play("love_potion", player.global_position)
	var flash_script: Script = load("res://Entities/Effects/explosion_flash.gd")
	var scene: Node = player.get_tree().current_scene
	if flash_script != null and scene != null:
		var flash := Node2D.new()
		flash.set_script(flash_script)
		flash.set("radius", radius)
		flash.modulate = Color(1.0, 0.45, 0.8)
		scene.add_child(flash)
		flash.global_position = player.global_position
	var count: int = 0
	for enemy in player.get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and enemy.has_method("charm") \
				and (enemy as Node2D).global_position.distance_to(player.global_position) <= radius:
			if enemy.charm():
				count += 1
	print("ITEM: liefdesdrankje, ", count, " vijanden helpen je nu.")


## Rode laarzen: huidige kamer bewaren en naar de thuisplaneet (ring 0, kamer 0). We komen binnen
## als "van boven" (coming_from = up): game_room zet je dan aan de bovenrand en repareert het schip.
## Al op de thuisplaneet: naar de boss room (laatste ring), binnenkomen aan de onderrand.
static func _go_home(player: Node2D) -> void:
	_travel(player, LevelManager.current_layer == 0)


## Naar de thuisplaneet (to_boss = false) of de boss room (true). Gedeeld door rode laarzen en sprongpoort.
static func _travel(player: Node2D, to_boss: bool) -> void:
	var tree: SceneTree = player.get_tree()
	var current: Node = tree.current_scene
	if current != null and current.has_method("_save_before_transition"):
		current.call("_save_before_transition")
	Sfx.play_ui("teleport_home")
	LevelManager.in_test_room = false
	LevelManager.in_arena = false
	LevelManager.current_layer = LevelManager.LAYER_WIDTHS.size() - 1 if to_boss else 0
	LevelManager.current_room_index = 0
	LevelManager.set_meta("coming_from", "down" if to_boss else "up")
	LevelManager.set_meta("player_exit_x", RoomBounds.center().x)
	print("ITEM: teleport naar ", "de boss room." if to_boss else "de thuisplaneet.")
	tree.call_deferred("change_scene_to_file", ROOM_SCENE)
