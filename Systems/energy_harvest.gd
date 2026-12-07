class_name EnergyHarvest
## EnergyHarvest – de skill Energy-oogst (skill_energy_harvest; besloten 28-29 nov, gebouwd 7 dec).
##
## Energy is schaars. Met deze skill haal je energy uit wat je kapotmaakt en later uit de ruimte zelf.
## Alles komt uit de mijlpalen van de skill (kolom skill_milestones van skill_energy_harvest), als stats:
##   energy_harvest_building  energy per gebouw (fabriek, toren, HQ) dat JIJ sloopt       (vanaf level 1)
##   energy_harvest_wind      zonnewind: energy per seconde zolang je snel vliegt          (25)
##                            (keuze Claude, nog bekijken: "zonnewind" = vangen tijdens het vliegen;
##                            hoe sneller, hoe meer, vanaf WIND_MIN_SPEED)
##   energy_harvest_neutral   energy per asteroïde of komeet die JIJ kapotschiet             (50)
##   (75 = alles 2x: dat staat gewoon als hogere waarden in de mijlpalen)
##   energy_regen             lage passieve recharge (bestaande stat van player_base)      (100)
## Testwaarden in de sheet: building:1=10/75=20; wind:25=1/75=2; neutral:50=3/75=6; energy_regen:100=0.5.
##
## Ontwikkelaarsnotities:
## - Alles static. Gebouwen (basic_spawner) en neutrals (neutral_body) melden zelf on_destroyed() als
##   de laatste treffer van de speler kwam (DamageCalc.take_hit_by). Player roept tick() aan voor de wind.
## - Energy gaat via Player.add_energy_points (met een teller voor halve punten).
## - Kleine groene "+energy"-flits: Sfx "energy_harvest" (placeholder).

const PLAYER_ROW := "player_base"
const WIND_MIN_SPEED := 150.0

static func _value(stat: String) -> float:
	return maxf(0.0, StatCalc.player_value(PLAYER_ROW, stat, 0.0))


## Iets is kapot gegaan door de speler. kind = "building" of "neutral".
static func on_destroyed(kind: String, at: Vector2) -> void:
	var stat: String = "energy_harvest_building" if kind == "building" else "energy_harvest_neutral"
	var amount: float = clampf(_value(stat), 0.0, 10000.0)
	var player: Node = Game.active_player
	if amount <= 0.0 or not is_instance_valid(player) or not player.has_method("add_energy_points"):
		return
	if player.add_energy_points(amount) > 0:
		Sfx.play("energy_harvest", at)


## Zonnewind: elk physics-frame vanuit de speler.
## De wind-stat wordt maar elke CACHE_SECONDS opnieuw opgezocht (prestaties: dit loopt elk frame).
const CACHE_SECONDS := 0.5
static var _wind_cache: float = 0.0
static var _cache_left: float = 0.0

static func tick(player: Node, speed: float, max_speed: float, delta: float) -> void:
	_cache_left -= delta
	if _cache_left <= 0.0:
		_cache_left = CACHE_SECONDS
		_wind_cache = _value("energy_harvest_wind")
	if speed < WIND_MIN_SPEED:
		return
	var wind: float = _wind_cache
	if wind <= 0.0:
		return
	var share: float = clampf(speed / maxf(max_speed, 1.0), 0.0, 1.5)
	player.add_energy_points(wind * share * delta)
