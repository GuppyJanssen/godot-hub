class_name Outposts
## Outposts – hoofdkwartieren (HQ) en outposts in het gebied van een factie (plan 25 nov, archief;
## ronde 34, voorstel Claude, nog bekijken).
##
## - HQ: elke factie haar eigen HQ (Daan 14 dec), in de BOVENSTE ring van haar driehoek. Basisfactie:
##   op haar startplek uit de factie-oorlog (FactionWar.start_offsets), dus 3 per driehoek. Hybride:
##   midden tussen haar twee ouders; zodra hybrides ontstaan zijn er dus even 6, tot de hybrides de
##   ouders hebben uitgeroeid (een HQ staat er alleen zolang zijn factie die kamer bezit). Rond het HQ
##   staan hq_towers torens. Het HQ maakt zelf geen units.
## - Outposts: in elke ring van de driehoek, één per 'every' kamers vanaf de startplek (3 = kamer 3, 6, 9
##   ... van de startplek af), alleen in kamers die de factie nu bezit. Een outpost maakt units (zoals een
##   fabriek) en heeft torens. Hoe dichter bij het HQ (hogere ring, dichter bij de startplek), hoe meer
##   torens en units: van edge_* aan de rand tot near_* bij het HQ, met een kromme 'curve' (2 = kwadraat,
##   "exponentieel naar het HQ toe").
## - Gesloopt HQ: daar komt een hackzone (HqHack).
##
## SSoT rij outposts (data_type settings), special_settings (keuze Claude, nog bekijken):
##   every:3/edge_towers:1/near_towers:5/hq_towers:7/edge_units:2/near_units:6/curve:2/heavy_from:0.5
##
## Ontwikkelaarsnotities:
## - Alles is af te leiden uit de oorlog (seed en start_offsets) en de kamer: niets extra te bewaren.
##   Een kapot gebouw onthoudt zichzelf (RunState.mark_dead op zijn run-id, zoals elke fabriek).
## - Oude saves zonder start_offsets: geen HQ's en outposts (geen fout).
## - Hybrides krijgen HQ en outposts rond hun eigen plek (tussen de ouders). Wild Aliens krijgen niets.

const ROW := "outposts"
const FACTORY_SCENE := "res://Entities/Spawners/factory.tscn"
const SEED_SALT := 0x0B05
const HQ_DOWN_KEY := "hq_down"
const HQ_POS_KEY := "hq_pos"
const HQ_HACKED_KEY := "hq_hacked"


## Wat staat er in deze kamer? {"kind": "hq"/"outpost"/"", "faction": "a", "near": 0..1}
static func kind_at(ring: int, room_index: int) -> Dictionary:
	var none := {"kind": "", "faction": "", "near": 0.0}
	var war: Node = _war()
	if war == null or not bool(war.get("active")) or not Ssot.has_row(ROW):
		return none
	var offsets: Array = war.get("start_offsets") if war.get("start_offsets") is Array else []
	var t: int = LevelManager.triangle_of_ring(ring)
	if t < 0 or t >= offsets.size() or ring <= 0 or ring >= LevelManager.LAYER_WIDTHS.size() - 1:
		return none
	var width: int = int(LevelManager.LAYER_WIDTHS[ring])
	var owner: String = str(war.get_room_owner(ring, room_index))
	var triangles: Array = (war.get_script() as Script).get_script_constant_map().get("TRIANGLES", []) if war.get_script() != null else []
	if t >= triangles.size():
		return none
	var home: float = home_angle(triangles[t], owner)
	if home < 0.0 or width <= 0:
		return none
	var start_angle: float = fmod(float(offsets[t]) + home, 360.0)
	var start_index: int = int(floor(start_angle / 360.0 * width)) % width
	var steps: int = absi(room_index - start_index)
	steps = mini(steps, width - steps)  # rond de ring: de kortste kant
	var step_in_triangle: int = (ring - 1) % LevelManager.RINGS_PER_TRIANGLE  # 0 = onderste ring
	var top: bool = step_in_triangle == LevelManager.RINGS_PER_TRIANGLE - 1
	# Hoe dicht bij het HQ: hoogte in de driehoek en afstand tot de startplek (60 graden = de grens).
	var angle_part: float = 1.0 - clampf(float(steps) / maxf(1.0, width / 6.0), 0.0, 1.0)
	var height_part: float = float(step_in_triangle) / float(LevelManager.RINGS_PER_TRIANGLE - 1)
	var near: float = clampf((angle_part + height_part) * 0.5, 0.0, 1.0)
	if top and steps == 0:
		return {"kind": "hq", "faction": owner, "near": 1.0}
	# Kleine ringen (kleine wereld): minder kamers per factie, dus ook dichter op elkaar (minstens 1 per
	# kant). Zo zijn er ook bij 1 driehoek outposts.
	var every: int = clampi(mini(roundi(RowSettings.number(ROW, "every", 3.0, 1.0, 50.0)), maxi(1, int(width / 6.0))), 1, 50)
	if steps > 0 and steps % every == 0:
		return {"kind": "outpost", "faction": owner, "near": near}
	return none


## Waar het HQ van deze factie ligt, in graden vanaf de draaiing van de driehoek. Basisfactie k: k × 120
## (zijn startplek). Hybride (Daan 14 dec: elke factie zijn eigen HQ, dus met hybrides even 6 per driehoek):
## precies tussen zijn twee ouders, k × 120 + 60 (daar ontstaat hij, aan het front). -1 = geen factie
## van deze driehoek.
static func home_angle(trio: Array, faction: String) -> float:
	var k: int = trio.find(faction)
	if k >= 0:
		return k * 120.0
	for i in trio.size():
		if str(trio[i]) + str(trio[(i + 1) % trio.size()]) == faction:
			return i * 120.0 + 60.0
	return -1.0


## Vanuit RoomPopulator.populate (na de fabrieken): HQ of outpost met torens neerzetten, of de hackzone.
static func place(parent: Node, ring: int, room_index: int, placed: Array[Vector2]) -> void:
	if parent == null or LevelManager.in_test_room:
		return
	# Gesloopt HQ in deze kamer: de hackzone (zolang hij nog niet gehackt is).
	var down: String = str(RunState.get_room_change(ring, room_index, HQ_DOWN_KEY, ""))
	if down != "":
		if not bool(RunState.get_room_change(ring, room_index, HQ_HACKED_KEY, false)):
			var pos: Variant = RunState.get_room_change(ring, room_index, HQ_POS_KEY, [])
			var at: Vector2 = RoomBounds.center()
			if pos is Array and (pos as Array).size() == 2:
				at = Vector2(SaveSystem._safe_float(pos[0]), SaveSystem._safe_float(pos[1]))
			HqHack.spawn(parent, ring, room_index, down, at)
		return
	var info: Dictionary = kind_at(ring, room_index)
	var kind: String = str(info.get("kind", ""))
	if kind == "":
		return
	var faction: String = str(info.get("faction", ""))
	var scene: PackedScene = load(FACTORY_SCENE) as PackedScene
	if scene == null or not EnemyStats.exists(faction, kind):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room_index, SEED_SALT)
	var near: float = float(info.get("near", 0.0))
	var curve: float = pow(near, RowSettings.number(ROW, "curve", 2.0, 0.2, 6.0))
	var area: Rect2 = RoomPopulator._area().grow(-180.0)
	var spot: Vector2 = RoomPopulator._free_spot(rng, placed, area)
	placed.append(spot)
	var building: Node = scene.instantiate()
	building.faction = faction
	building.building_type = kind
	if kind == "outpost":
		var units: int = roundi(lerpf(RowSettings.number(ROW, "edge_units", 2.0, 0.0, 50.0), RowSettings.number(ROW, "near_units", 6.0, 0.0, 50.0), curve))
		building.spawn_unit_type = "heavy" if near >= RowSettings.number(ROW, "heavy_from", 0.5, 0.0, 1.0) and rng.randf() < 0.5 else "light"
		building.total_enemies_to_spawn = maxi(1, units)
	else:
		building.spawn_unit_type = "hq"
		building.total_enemies_to_spawn = 0
		building.spawn_on_start = false
	building.position = spot
	parent.add_child(building)
	var towers: int = roundi(RowSettings.number(ROW, "hq_towers", 7.0, 0.0, 12.0)) if kind == "hq" \
			else roundi(lerpf(RowSettings.number(ROW, "edge_towers", 1.0, 0.0, 12.0), RowSettings.number(ROW, "near_towers", 5.0, 0.0, 12.0), curve))
	RoomPopulator.place_defense_towers(parent, faction, spot, clampi(towers, 0, 12), rng, placed)
	Discovery.note("unit", "%s:%s" % [faction, kind])


## Vanuit EnemySpawner bij het slopen van een HQ: onthouden en meteen de hackzone neerzetten.
static func on_hq_destroyed(building: Node2D, faction: String, ring: int, room_index: int) -> void:
	if building == null or not building.is_inside_tree():
		return
	RunState.set_room_change(ring, room_index, HQ_DOWN_KEY, faction)
	RunState.set_room_change(ring, room_index, HQ_POS_KEY, [building.global_position.x, building.global_position.y])
	var scene: Node = building.get_tree().current_scene
	if scene != null:
		HqHack.spawn(scene, ring, room_index, faction, building.global_position, true)


static func _war() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("FactionWar") if tree != null else null
