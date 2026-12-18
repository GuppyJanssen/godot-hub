class_name ZonePath
## ZonePath – is er vanaf de onderste deur een weg naar minstens één andere deur (links, rechts of
## boven) zonder door een zone-vlek te vliegen? Ronde 37 (Maik). Gebruikt door
## NeutralPopulator._place_zones bij het neerzetten, één keer per kamer (niet per frame).
##
## Ontwikkelaarsnotities:
## - Grof rooster (path_cell pixels, zone_settings). Een vakje is "dicht" als zijn midden in een vlek ligt.
## - 0-1-zoektocht (deque): stappen door open vakjes kosten 0, door dichte vakjes 1. De goedkoopste weg
##   naar een deur telt het aantal dichte vakjes; × path_cell = hoeveel pixels nevel je door moet.
##   allow_cross = 0: alleen een helemaal vrije weg telt.
## - Deuren: midden van elke rand (zoals de kamers in game_room). Het rooster is maximaal ~32×18.

@warning_ignore_start("integer_division")  # rooster-rekenwerk: hele vakjes zijn bedoeld
static func open(zones: Array, allow_cross: float) -> bool:
	var size: Vector2 = RoomBounds.size()
	var cell: float = clampf(SpaceZone.setting("path_cell"), 30.0, 200.0)
	var w: int = maxi(3, ceili(size.x / cell))
	var h: int = maxi(3, ceili(size.y / cell))
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	for y in h:
		for x in w:
			var p := Vector2((x + 0.5) * cell, (y + 0.5) * cell)
			for z in zones:
				if BlobShape.contains(z["waves"], p - (z["pos"] as Vector2), float(z["radius"])):
					blocked[y * w + x] = 1
					break
	var start: int = (h - 1) * w + w / 2
	var goals: Array = [(h / 2) * w, (h / 2) * w + (w - 1), w / 2]  # links, rechts, boven
	var max_cost: int = floori(maxf(0.0, allow_cross) / cell)
	var cost := PackedInt32Array()
	cost.resize(w * h)
	cost.fill(1 << 30)
	cost[start] = int(blocked[start])
	var queue: Array = [start]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		var c: int = cost[i]
		if c > max_cost:
			continue
		if i in goals:
			return true
		var x: int = i % w
		var y: int = i / w
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var j: int = ny * w + nx
			var nc: int = c + int(blocked[j])
			if nc < cost[j]:
				cost[j] = nc
				if blocked[j] == 0:
					queue.push_front(j)
				else:
					queue.push_back(j)
	return false
