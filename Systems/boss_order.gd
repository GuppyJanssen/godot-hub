class_name BossOrder
## BossOrder – welke baas in de boss room staat (Daan 13 dec):
##   wereld met 1 driehoek  -> de alien-koningin is de baas
##   2 driehoeken           -> het rode snoepje is de baas (de koningin is nu een mini-baas)
##   3 driehoeken           -> de hippie is de baas (koningin en snoepje zijn mini-bazen)
## Een baas wordt pas een mini-baas (eigen kamer ergens in de wereld) nadat je hem als baas versloeg.
##
## SSoT world.boss_order: "x_queen/boss_candy/boss_hippie" (volgorde van de driehoeken).
##   x_queen = Wild Aliens-koningin (unit, tabblad Units rij enemy_x_queen); boss_* = rij van een baas.
## SSoT world.queen_rooms_per_run: hoeveel koninginnekamers per run zodra ze mini-baas is (1).
##
## Ontwikkelaarsnotities:
## - De wereldgrootte (LevelManager.world_triangles) groeit met de bossoverwinningen, dus "hoeveel
##   driehoeken" = "hoeveel bazen je al versloeg + 1". Daarom hangt alles hier aan world_triangles.
## - Onbekende id's in de sheet worden overgeslagen; een lege of kapotte lijst = DEFAULT.

const DEFAULT := ["x_queen", "boss_candy", "boss_hippie"]
const KNOWN := ["x_queen", "boss_candy", "boss_hippie"]


static func order() -> Array:
	var out: Array = []
	for part in Ssot.get_text("world", "boss_order", "").split("/", false):
		var id: String = part.strip_edges()
		if id in KNOWN and not id in out:
			out.append(id)
	return out if not out.is_empty() else DEFAULT.duplicate()


## De baas in de boss room van deze wereld.
static func final_boss() -> String:
	var list: Array = order()
	return str(list[clampi(LevelManager.world_triangles - 1, 0, list.size() - 1)])


## Is deze baas al eens verslagen en dus nu een mini-baas?
static func is_mini_boss(id: String) -> bool:
	var index: int = order().find(id)
	return index >= 0 and index < LevelManager.world_triangles - 1 and final_boss() != id
