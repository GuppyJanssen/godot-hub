class_name CombatSkills
## CombatSkills – kleine gevechtsskills uit de plannen van 29 nov en de ideeën van 3 dec (gebouwd 7 dec).
## Alle waarden komen uit de mijlpalen van de skill (kolom skill_milestones) als stats; leeg/0 = doet niets.
##
## Life steal (skill_life_steal, passief; Daan 3 dec: alleen heal per kill):
##   life_steal_per_kill        levens terug per vijand die JIJ doodt
## Roodverschuiving / blauwverschuiving (skill_redshift / skill_blueshift, tegenpolen):
##   redshift_bonus             extra schade op het einde van het bereik (0.5 = +50% op max bereik)
##   blueshift_bonus            extra schade vlak bij je schip (0.5 = +50% bij de loop, 0 op max bereik)
## Albedo / zwarte straler (skill_albedo / skill_blackbody, tegenpolen):
##   albedo_chance              kans dat een vijandkogel die jou raakt terugkaatst (en dan van jou is)
##   blackbody_chance           kans dat een vijandkogel die jou raakt wordt opgeslokt...
##   blackbody_energy           ...en zoveel energy geeft (per kogel)
## Zwaartekracht-immuniteit (skill_gravity_immunity):
##   gravity_resist             0..1: zoveel minder trekken zwarte en witte gaten aan jou (1 = helemaal niet)
##   gravity_core_immune        1 = ook de kern van een zwart gat doet je niets (mijlpaal 150)
## Heat build-up: zie Player._update_heat (stats heat_buildup_seconds en heat_burst_count).
##
## Ontwikkelaarsnotities:
## - Alles static; stats via StatCalc.player_value op player_base (skills tellen op via Mods).
## - Kansen met randf(); geen seed nodig (gevecht, geen wereldopbouw).

const PLAYER_ROW := "player_base"


static func stat(name: String) -> float:
	return maxf(0.0, StatCalc.player_value(PLAYER_ROW, name, 0.0))


## Een vijand is dood en de laatste treffer kwam van de speler.
static func on_enemy_killed_by_player() -> void:
	var heal: float = stat("life_steal_per_kill")
	var player: Node = Game.active_player
	if heal > 0.0 and is_instance_valid(player) and player.has_method("heal_points"):
		player.heal_points(heal)


## Schadefactor voor een kogel van de speler: t = afgelegd / bereik (0 = net weg, 1 = op het einde).
static func shift_factor(t: float) -> float:
	var red: float = stat("redshift_bonus")
	var blue: float = stat("blueshift_bonus")
	if red <= 0.0 and blue <= 0.0:
		return 1.0
	var x: float = clampf(t, 0.0, 1.0)
	return 1.0 + red * x + blue * (1.0 - x)


## Wat gebeurt er met een vijandkogel die de speler raakt? "" = gewoon schade, "reflect" of "absorb".
static func incoming_bullet() -> String:
	var albedo: float = clampf(stat("albedo_chance"), 0.0, 1.0)
	if albedo > 0.0 and randf() < albedo:
		return "reflect"
	var black: float = clampf(stat("blackbody_chance"), 0.0, 1.0)
	if black > 0.0 and randf() < black:
		return "absorb"
	return ""


static func gravity_factor() -> float:
	return 1.0 - clampf(stat("gravity_resist"), 0.0, 1.0)


static func core_immune() -> bool:
	return stat("gravity_core_immune") >= 1.0
