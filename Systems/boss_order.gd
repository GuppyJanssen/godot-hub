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
##
## Ronde 34 (eindbaas 4, voorstel Claude, nog bekijken): het VIERDE id in boss_order (boss_final) is de
## eindbaas "alles in één". Hij komt pas als de wereld al op haar grootst is (max_world_triangles) EN je
## daar de hippie al eens versloeg, dus bij boss_wins > wins die nodig zijn voor de grootste wereld.

const DEFAULT := ["x_queen", "boss_candy", "boss_hippie", "boss_final"]
const KNOWN := ["x_queen", "boss_candy", "boss_hippie", "boss_final"]
const FINAL_ID := "boss_final"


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
	var index: int = clampi(LevelManager.world_triangles - 1, 0, mini(list.size(), LevelManager.MAX_TRIANGLES) - 1)
	# Eindbaas 4: pas na de baas van de grootste wereld (ronde 34).
	if list.size() > LevelManager.MAX_TRIANGLES and LevelManager.world_triangles >= LevelManager.MAX_TRIANGLES \
			and beyond_max_wins() > 0:
		index = LevelManager.MAX_TRIANGLES
	return str(list[index])


## Hoeveel bossoverwinningen deze save heeft BOVEN wat nodig is voor de grootste wereld.
## Voorbeeld met base 1, 1 win per driehoek, max 3: nodig 2; boss_wins 3 -> 1 (de hippie is verslagen).
static var _wins_cache: int = 0
static var _wins_key: int = 0


static func beyond_max_wins() -> int:
	# Eén keer per run uit de save lezen (deze functie wordt bij elke kamer een paar keer gevraagd).
	var key: int = hash([RunState.run_seed, LevelManager.world_triangles, RunState.active])
	if key == _wins_key and _wins_key != 0:
		return _wins_cache
	_wins_key = key
	_wins_cache = _read_beyond_max_wins()
	return _wins_cache


static func _read_beyond_max_wins() -> int:
	var meta: MetaProgress = SaveSystem.new().get_loaded_meta_progress()
	var base: int = roundi(Ssot.get_number("world", "base_world_triangles", 1.0))
	var per: int = maxi(1, roundi(Ssot.get_number("world", "wins_per_extra_triangle", 1.0)))
	var most: int = mini(roundi(Ssot.get_number("world", "max_world_triangles", 3.0)), LevelManager.MAX_TRIANGLES)
	return meta.boss_wins - maxi(0, most - base) * per if meta != null else 0


## Is dit de allerlaatste baas (eindbaas 4)? Dan lopen na het verslaan de hele credits.
static func is_last(id: String) -> bool:
	return id == FINAL_ID


## Is deze baas al eens verslagen en dus nu een mini-baas?
static func is_mini_boss(id: String) -> bool:
	var index: int = order().find(id)
	return index >= 0 and index < LevelManager.world_triangles - 1 and final_boss() != id
