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
##   item_event_horizon  Event horizon: een klein zwart gat op de plek van het vizier, dat na
##                       item_duration (standaard 6 s) weer verdwijnt. Formaat: base_size (0.5).
##                       Trekt alles naar binnen, ook jou: niet te dichtbij neerzetten.
##   item_home           Rode laarzen ("no place like home"): meteen terug naar de thuisplaneet.
##                       Je komt binnen alsof je van boven terugvliegt, dus het schip wordt daar
##                       helemaal gerepareerd (zoals altijd op de thuisplaneet). Gebruik je ze OP de
##                       thuisplaneet, dan brengen ze je naar de boss room (Daan, 6 dec: ze zijn zeldzaam).
##                       Niet in de testkamer/arena (dan blijft het item in het vak).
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

const HANDLED := ["item_star", "item_repair", "item_shield_charge", "item_energy_cell", "item_event_horizon", "item_home"]
const DEFAULT_STAR_SECONDS := 8.0
const DEFAULT_HORIZON_SECONDS := 6.0
const DEFAULT_HORIZON_SIZE := 0.5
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
		_:
			return false
	return true


static func _duration(id: String, fallback: float) -> float:
	return clampf(Ssot.get_number(id, "item_duration", fallback), 0.5, 60.0)


## Hoeveel van de balk terugkomt (0..1). Kolom item_power, leeg = 25%.
static func _power(id: String) -> float:
	return clampf(Ssot.get_number(id, "item_power", DEFAULT_RESTORE_FRACTION), 0.0, 1.0)


static func _spawn_event_horizon(player: Node2D) -> void:
	var scene: Node = player.get_tree().current_scene
	var packed: PackedScene = load(BLACK_HOLE_SCENE) as PackedScene
	if scene == null or packed == null:
		push_warning("SingleUseItems: zwart gat niet te maken.")
		return
	var at: Vector2 = player.global_position + Vector2.RIGHT.rotated(player.global_rotation) * HORIZON_MIN_DISTANCE
	var crosshair: Variant = player.get("crosshair")
	if crosshair != null and is_instance_valid(crosshair) and crosshair.has_method("aim_point"):
		at = crosshair.aim_point()
	var offset: Vector2 = at - player.global_position
	if offset.length() < HORIZON_MIN_DISTANCE:
		var direction: Vector2 = offset.normalized() if offset.length() > 1.0 else Vector2.RIGHT.rotated(player.global_rotation)
		at = player.global_position + direction * HORIZON_MIN_DISTANCE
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


## Rode laarzen: huidige kamer bewaren en naar de thuisplaneet (ring 0, kamer 0). We komen binnen
## als "van boven" (coming_from = up): game_room zet je dan aan de bovenrand en repareert het schip.
## Al op de thuisplaneet: naar de boss room (laatste ring), binnenkomen aan de onderrand.
static func _go_home(player: Node2D) -> void:
	var to_boss: bool = LevelManager.current_layer == 0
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
	print("ITEM: rode laarzen, naar ", "de boss room." if to_boss else "de thuisplaneet.")
	tree.call_deferred("change_scene_to_file", ROOM_SCENE)
