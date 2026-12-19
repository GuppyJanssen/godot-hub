class_name SpatialGrid
## SpatialGrid – snel "wat is er in de buurt?" zonder elke keer de hele groep af te lopen (ronde 32,
## Daan 13 dec: prestaties hebben prioriteit).
##
## Gebruik:  for node in SpatialGrid.near(get_tree(), &"projectiles", global_position, 40.0): ...
## Je krijgt KANDIDATEN terug (alles in de vakjes rond die plek). Doe zelf nog de echte afstandscheck,
## en controleer is_instance_valid / is_queued_for_deletion, net als bij get_nodes_in_group.
##
## Ontwikkelaarsnotities:
## - Per groep wordt het rooster hoogstens één keer per physics-frame opgebouwd (lui: pas bij de eerste
##   vraag in dat frame). Daarna kost een vraag alleen de paar vakjes eromheen. Zo wordt "elke kogel
##   kijkt naar alle kogels" (N×N) ongeveer N×(een paar).
## - Posities komen van het begin van de opbouw. Wat daarna in hetzelfde frame beweegt kan iets
##   verschoven zijn; daarom telt near() er altijd MARGIN bij op. Nieuwe nodes die in dit frame zijn
##   gemaakt zitten er pas het volgende frame in (één frame vertraging, niet te zien).
## - CELL is een layout-constante (geen spelwaarde), dus mag in de code staan.
## - Bij een heel grote straal (meer dan MAX_CELLS vakjes) geeft hij gewoon de hele groep terug:
##   dan is het rooster geen winst.

const CELL := 160.0
const MARGIN := 48.0
const MAX_CELLS := 256

static var _built_frame: Dictionary = {}  # groep -> physics-frame van de laatste opbouw
static var _cells: Dictionary = {}        # groep -> {Vector2i: Array[Node2D]}
static var _all: Dictionary = {}          # groep -> Array (hele groep van die opbouw)


static func near(tree: SceneTree, group: StringName, at: Vector2, radius: float) -> Array:
	if tree == null:
		return []
	var frame: int = Engine.get_physics_frames()
	if int(_built_frame.get(group, -1)) != frame:
		_build(tree, group)
		_built_frame[group] = frame
	var r: float = maxf(0.0, radius) + MARGIN
	var lo := Vector2i(floori((at.x - r) / CELL), floori((at.y - r) / CELL))
	var hi := Vector2i(floori((at.x + r) / CELL), floori((at.y + r) / CELL))
	if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) > MAX_CELLS:
		return _all.get(group, [])
	var cells: Dictionary = _cells.get(group, {})
	var out: Array = []
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var bucket = cells.get(Vector2i(x, y))
			if bucket != null:
				out.append_array(bucket)
	return out


## Ronde 45: kandidaten uit meerdere groepen tegelijk (bijv. targets + enemies + neutrals voor een
## ontploffing), zonder dubbelen en zonder al opgeruimde nodes. Doe zelf nog de echte afstandscheck.
static func near_groups(tree: SceneTree, groups: Array, at: Vector2, radius: float) -> Array:
	var seen: Dictionary = {}
	var out: Array = []
	for group in groups:
		for node in near(tree, StringName(group), at, radius):
			if not is_instance_valid(node) or seen.has(node) or (node as Node).is_queued_for_deletion():
				continue
			seen[node] = true
			out.append(node)
	return out


static func _build(tree: SceneTree, group: StringName) -> void:
	var cells: Dictionary = {}
	var all: Array = tree.get_nodes_in_group(group)
	for node in all:
		if not is_instance_valid(node) or not node is Node2D:
			continue
		var p: Vector2 = (node as Node2D).global_position
		var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		var bucket = cells.get(key)
		if bucket == null:
			cells[key] = [node]
		else:
			bucket.append(node)
	_cells[group] = cells
	_all[group] = all
