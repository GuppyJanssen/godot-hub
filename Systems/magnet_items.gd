class_name MagnetItems
## MagnetItems – de vier magneet-items (plan neutrals en items, deel 2; gebouwd 7 dec).
##
## Oppakken door eroverheen te vliegen (zoals elk item op de grond). Ze gaan NIET in het itemvak: ze werken
## meteen en de rest van de run, net als Floor Manager. Twee keer dezelfde = twee keer zo sterk.
##   resource_magnet  (positief)  alle loot in de kamer vliegt naar je toe; je gewone loot-magneet wordt
##                                 ook sterker (base_magnet_radius erbij, magnet_speed_modifier erbij).
##   enemy_magnet     (negatief)  trekt alle vijanden in de kamer naar je toe.
##   danger_magnet    (negatief)  buigt vijandelijke kogels naar je toe, alleen binnen het bereik.
##   neutral_magnet   (gemengd)   trekt asteroïden, kometen, wrakstukken en mijnen naar je toe, binnen het
##                                 bereik. Mijnen ook (Daan 7 dec: "bepaalde magneten moeten mijnen aantrekken"
##                                 - keuze Claude, nog bekijken: dat deze dat is). Mijnen gaan niet af door het trekken.
##
## Kracht hangt af van het magneetlevel van de speler (plan): alles × (jouw magnet_speed / basis magnet_speed),
## dus de skill Tractor Beam maakt ook deze items sterker.
##
## SSoT, per magneetrij (leeg = standaard hieronder):
##   base_magnet_radius      bereik bovenop jouw eigen magneetbereik (150)
##   magnet_speed_modifier   resource_magnet: extra trekkracht voor loot (3 = +300%)
##   base_magnet_speed       trekkracht (pixels/s²) voor vijanden, kogels (graden/s bocht) en neutrals
##   drop_weight / rarity_tier  dropkans (ItemDrops)
##
## Opslaan: RunState.extra["magnets"] = {id: aantal}. Weg bij een nieuwe run.
##
## Ontwikkelaarsnotities:
## - Alles static. Player roept tick() aan in _physics_process; hier wordt maar TICK keer per seconde gerekend.
## - Alleen eigen groepen: "enemies", "projectiles" (from_enemy), "neutrals" en "mines". Verliefde vijanden en
##   lokdoelen zitten niet in "enemies" en worden dus niet getrokken.
## - Veilig tegen rare sheetwaarden: alles met clampf.

const IDS := ["resource_magnet", "enemy_magnet", "danger_magnet", "neutral_magnet"]
const EXTRA_KEY := "magnets"
const TICK := 0.05
const MAX_STACK := 5
const DEFAULT_RADIUS_BONUS := 150.0
const DEFAULT_PULL := {"enemy_magnet": 260.0, "danger_magnet": 120.0, "neutral_magnet": 220.0}
const PLAYER_ROW := "player_base"

static var _tick_left: float = 0.0


static func is_magnet(id: String) -> bool:
	return IDS.has(id)


static func owned() -> Dictionary:
	var raw: Variant = RunState.extra.get(EXTRA_KEY, {})
	var out: Dictionary = {}
	if raw is Dictionary:
		for id in IDS:
			var n: int = clampi(int((raw as Dictionary).get(id, 0)), 0, MAX_STACK)
			if n > 0:
				out[id] = n
	return out


static func count(id: String) -> int:
	return int(owned().get(id, 0))


## Opgepakt: meteen aan, de rest van de run.
static func activate(id: String) -> void:
	if not is_magnet(id):
		return
	var list: Dictionary = owned()
	list[id] = mini(MAX_STACK, int(list.get(id, 0)) + 1)
	RunState.extra[EXTRA_KEY] = list
	Sfx.play_ui("magnet_pickup")
	ItemSlots.touch()


## Voor loot_drop: hoeveel bereik erbij en met welke factor de trekkracht omhoog gaat.
static func loot_radius_bonus() -> float:
	var n: int = count("resource_magnet")
	if n <= 0:
		return 0.0
	return clampf(Ssot.get_number("resource_magnet", "base_magnet_radius", DEFAULT_RADIUS_BONUS), 0.0, 5000.0) * n


static func loot_speed_factor() -> float:
	var n: int = count("resource_magnet")
	if n <= 0:
		return 1.0
	return 1.0 + clampf(Ssot.get_number("resource_magnet", "magnet_speed_modifier", 3.0), 0.0, 20.0) * n


## Alle loot in de kamer naar je toe (zoals Floor Manager, maar altijd).
static func vacuum_active() -> bool:
	return count("resource_magnet") > 0


## Elk physics-frame vanuit de speler.
static func tick(player: Node2D, delta: float) -> void:
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = TICK
	var list: Dictionary = owned()
	if list.is_empty() or not is_instance_valid(player) or player.get_tree() == null:
		return
	var tree: SceneTree = player.get_tree()
	var level: float = _level_factor()
	var own_reach: float = StatCalc.player_value(PLAYER_ROW, "magnet_radius", 150.0)
	if list.has("enemy_magnet"):
		var pull: float = _pull("enemy_magnet") * level * list["enemy_magnet"] * TICK
		for node in tree.get_nodes_in_group("enemies"):
			if node is Node2D and is_instance_valid(node) and node.has_method("apply_knockback"):
				var dir: Vector2 = player.global_position - (node as Node2D).global_position
				if dir.length() > 40.0:
					node.apply_knockback(dir.normalized() * pull)
	if list.has("danger_magnet"):
		var reach: float = own_reach + _radius_bonus("danger_magnet")
		var turn: float = deg_to_rad(_pull("danger_magnet") * level * list["danger_magnet"]) * TICK
		for bullet in tree.get_nodes_in_group("projectiles"):
			if not bullet is Node2D or not is_instance_valid(bullet) or not bool(bullet.get("from_enemy")):
				continue
			var offset: Vector2 = player.global_position - (bullet as Node2D).global_position
			if offset.length() <= reach:
				var b: Node2D = bullet as Node2D
				b.global_rotation = rotate_toward(b.global_rotation, offset.angle(), turn)
	if list.has("neutral_magnet"):
		var reach_n: float = own_reach + _radius_bonus("neutral_magnet")
		var pull_n: float = _pull("neutral_magnet") * level * list["neutral_magnet"] * TICK
		for node in tree.get_nodes_in_group("neutrals"):
			if not node is Node2D or not is_instance_valid(node):
				continue
			var dir_n: Vector2 = player.global_position - (node as Node2D).global_position
			if dir_n.length() > reach_n or dir_n.length() < 30.0:
				continue
			if node.has_method("push_without_trigger"):
				node.push_without_trigger(dir_n.normalized() * pull_n)  # mijn: trekken laat hem niet afgaan
			elif node.has_method("apply_knockback"):
				node.apply_knockback(dir_n.normalized() * pull_n)


static func _pull(id: String) -> float:
	return clampf(Ssot.get_number(id, "base_magnet_speed", float(DEFAULT_PULL.get(id, 200.0))), 0.0, 5000.0)


static func _radius_bonus(id: String) -> float:
	return clampf(Ssot.get_number(id, "base_magnet_radius", DEFAULT_RADIUS_BONUS), 0.0, 5000.0)


## Jouw magneetlevel: magnet_speed met skills / magnet_speed zonder skills (1 = geen Tractor Beam).
static func _level_factor() -> float:
	var base: float = maxf(1.0, Ssot.get_number(PLAYER_ROW, "base_magnet_speed", 550.0))
	return clampf(StatCalc.player_value(PLAYER_ROW, "magnet_speed", base) / base, 0.25, 10.0)
