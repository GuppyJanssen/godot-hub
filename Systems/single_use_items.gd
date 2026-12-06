class_name SingleUseItems
## SingleUseItems – de effecten van de nieuwe eenmalige items (Daan, 6 dec).
##
## Een eenmalig item ligt in het itemvak (ItemSlots) en zet je in met "Item gebruiken" (Q / R1).
## Chaos en Omkeer hebben hun eigen script (ChaosItem, ReverseItem); de rest staat hier.
##
## Items (rij-id = SSoT-rij met data_type player_item):
##   item_star           Nova-ster: tijdelijk onkwetsbaar (zoals de ster van Mario). Het schip
##                       knippert in regenboogkleuren. Duur: item_duration (standaard 8 s).
##   item_repair         Reparatiekit: romp (HP) helemaal vol.
##   item_shield_charge  Schildlading: schild meteen helemaal vol.
##   item_energy_cell    Energiecel: energy helemaal vol.
##   item_event_horizon  Event horizon: een klein zwart gat op de plek van het vizier, dat na
##                       item_duration (standaard 6 s) weer verdwijnt. Formaat: base_size (0.5).
##                       Trekt alles naar binnen, ook jou: niet te dichtbij neerzetten.
##
## Nieuw item toevoegen: id in HANDLED en ItemSlots.SINGLE_USE, een tak in use(), een rij in de SSoT
## (data_type player_item, ingame_name, description, eventueel cost_unlock = te koop in de winkel),
## een placeholder in Sprites Models/Placeholders/Items/<id>.png en zo nodig een geluid.
##
## Ontwikkelaarsnotities:
## - Alles static, geen autoload. use() doet niets als er geen speler is (bijv. in de skill tree).
## - Getallen uit de SSoT met een veilige grens (clampf), zodat een typfout in de sheet niets kapot maakt.
## - Het tijdelijke zwarte gat is NIET saveable: verlaat je de kamer, dan is het weg (net als bij
##   pauze + Continue). Dat is bewust: het is een effect, geen deel van de kamer.

const HANDLED := ["item_star", "item_repair", "item_shield_charge", "item_energy_cell", "item_event_horizon"]
const DEFAULT_STAR_SECONDS := 8.0
const DEFAULT_HORIZON_SECONDS := 6.0
const DEFAULT_HORIZON_SIZE := 0.5
## Het zwarte gat komt minstens zo ver van het schip (pixels), anders zit je er meteen in.
const HORIZON_MIN_DISTANCE := 320.0
const BLACK_HOLE_SCENE := "res://Entities/Neutrals/black_hole.tscn"


static func handles(id: String) -> bool:
	return HANDLED.has(id)


## Zet het effect in. false = kon niet (geen speler); het item is dan al wel uit het vak.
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
			if player.has_method("refill"):
				player.refill(true, false, false)
		"item_shield_charge":
			if player.has_method("refill"):
				player.refill(false, true, false)
		"item_energy_cell":
			if player.has_method("refill"):
				player.refill(false, false, true)
		"item_event_horizon":
			_spawn_event_horizon(player)
		_:
			return false
	return true


static func _duration(id: String, fallback: float) -> float:
	return clampf(Ssot.get_number(id, "item_duration", fallback), 0.5, 60.0)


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
