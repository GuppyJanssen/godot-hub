class_name SkillEffects
## SkillEffects – zorgt dat gekochte skills echt iets doen in het spel.
##
## Geen autoload nodig. Dit leest de skill-rijen uit de SSOT en zet per skill
## de juiste aanpassingen in Mods. Een nieuwe skill is dus alleen een nieuwe rij.
##
## Zo leest hij een skill-rij (data_type upgrade_skill in de sheet):
## - Een ingevulde kolom  base_<stat>      = vaste bonus PER LEVEL  (base_speed 2,5 → +2,5 snelheid per level)
## - Een ingevulde kolom  <stat>_modifier  = procent PER LEVEL      (damage_modifier 0,01 → +1% schade per level)
## - Kolom SKILL_KIND_COLUMN               = soort upgrade (wapen, schip, physics...), voor kleur en uitschakelen
## - Lege kolommen doen niets.
## - Kolom MILESTONE_COLUMN (mijlpalen, Daan 26 nov): "stat:level=waarde/level=waarde", bijvoorbeeld
##   "bounce_count:25=1/50=3/75=6/100=999". Die stat krijgt dan niet "per level" maar de waarde van de
##   hoogste behaalde mijlpaal (onder level 25: niets). 999 = zo goed als onbeperkt.
##   Meerdere stats in één cel: scheiden met ; (Daan, 4 dec), bijvoorbeeld voor de golfkanon
##   "bullet_spread:25=10/50=20;knockback_force:25=40/50=80" (breder én sterker).
##
## Voorbeeld, na het laden van de save en na elke aankoop of elk verval:
##   var levels: Dictionary = SkillEffects.effective_levels(gekochte_levels, RunState.run_points)
##   SkillEffects.apply_all(levels)

## Pas aan als de soort-naam of de kolom in jullie sheet anders heet.
const SKILL_TYPE := "upgrade_skill"
const SKILL_KIND_COLUMN := "skill_kind"
const MAX_LEVEL := 100.0
## Met Overcharge (Daan, 29 nov) kan een normale skill tot hier; de skill tree bewaakt wie dat mag.
const OVERCHARGE_MAX_LEVEL := 150.0

## Kolommen die op _modifier eindigen of met base_ beginnen, maar GEEN stat van de speler zijn.
const IGNORED_STATS := ["decay", "decay_per_minute"]

## Een skill-kolom heet soms anders dan de stat die de speler leest. Hier wordt hij omgezet:
## base_shield (skill_shield) telt op bij max_shield, shield_regen_modifier bij shield_regen_amount.
const STAT_ALIASES := {
	"shield": "max_shield",
	"energy": "max_energy",
	"health": "max_health",
	"shield_regen": "shield_regen_amount",
}
## Staat weapon_type op "auto" in een skill-rij, dan maakt die skill op zijn maximale level
## elk wapen full-auto (de stat "full_auto", zie SsotWeapon).
const WEAPON_TYPE_COLUMN := "weapon_type"
const MAX_LEVEL_COLUMN := "fill_levels_amount"
## weapon_type-waarde in een skill-rij → stat die op het maximale level aangaat.
const MAX_LEVEL_EFFECTS := {"auto": "full_auto", "homing": "homing"}
const MILESTONE_COLUMN := "skill_milestones"
## Wapen-skill (Daan, 4 dec): staat er een wapen in deze kolom, dan gelden de stats van de skill
## alleen voor dat wapen. Ze komen in Mods als "<wapen-id>:<stat>" (StatCalc telt ze mee).
const WEAPON_SKILL_COLUMN := "weapon_id"
const WEAPON_SCOPE_SEPARATOR := ":"


## De gekochte levels uit de save, bewaard zodat Hard-verval niet elke seconde de schijf leest.
static var _bought_cache: Dictionary = {}
## Skills met een gevuld keepium-slot (Hard: die lopen tijdens de run langzamer terug).
static var _keepium_cache: Dictionary = {}
## Bewaarde rest-tijd van negatieve deuren (SkillDecay), voor het verval tijdens de run op Hard.
static var _door_carry_cache: Dictionary = {}
## Piloot van deze run (RunState.extra["character"]), gezet in refresh_from_save.
static var _character: String = ""


## Leest de gekochte levels uit de save en de run-punten uit RunState, en zet alles in Mods.
## Roep dit aan bij het begin van elke kamer en na een aankoop of run-punt.
static func refresh_from_save() -> void:
	var meta: MetaProgress = SaveSystem.new().get_loaded_meta_progress()
	_bought_cache = {}
	_character = RunState.run_character()
	_keepium_cache = SkillDecay.keepium_skills(meta)
	_door_carry_cache = {}
	for skill_id in meta.skills_data:
		var entry: Variant = meta.skills_data[skill_id]
		if entry is Dictionary and entry.has("door_carry"):
			_door_carry_cache[skill_id] = float(entry["door_carry"])
		_bought_cache[skill_id] = float(entry.get("level", 0)) if entry is Dictionary else 0.0
	refresh_decay()
	# Omkeer-item: de momentopname van deze run weer in Mods (na Continue, of weg bij een nieuwe run).
	ReverseItem.restore()
	# Monoliet-gaven van deze run (ronde 34).
	Monolith.restore()


## Zet de skills opnieuw in Mods met de levels van nu. Op Hard lopen ze tijdens de run terug
## (SkillDecay); RunState roept dit daarom elke seconde aan.
static func refresh_decay() -> void:
	var bought: Dictionary = _bought_cache
	if RunState.active and SkillDecay.decays_during_run(RunState.difficulty):
		bought = SkillDecay.apply(bought, RunState.run_seconds, 1.0, _keepium_cache, _door_carry_cache)  # keepium: langzamer
	apply_all(effective_levels(bought, RunState.run_points))


## Telt de gekochte levels en de run-punten (run-items) bij elkaar op, tot maximaal 100
## (150 voor een skill die al boven de 100 zit: die is geovercharged).
static func effective_levels(bought: Dictionary, run_points: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for skill_id in bought:
		result[skill_id] = float(bought[skill_id])
	for skill_id in run_points:
		result[skill_id] = float(result.get(skill_id, 0.0)) + float(run_points[skill_id])
	for skill_id in result:
		var cap: float = OVERCHARGE_MAX_LEVEL if float(bought.get(skill_id, 0.0)) > MAX_LEVEL else MAX_LEVEL
		result[skill_id] = clampf(result[skill_id], 0.0, cap)
	return result


## Zet de effecten van alle skills in Mods. Oude skill-effecten worden eerst weggehaald.
## 'levels' is een Dictionary skill_id -> level.
static func apply_all(levels: Dictionary) -> void:
	Mods.remove_sources_starting_with("skill:")
	# Startbuffs van het gekozen personage (Daan, 12 dec): de rij telt als een skill op level 1.
	Mods.remove_sources_starting_with(Characters.SOURCE_PREFIX)
	if Characters.is_valid(_character):
		var bonuses: Dictionary = stat_bonuses(_character, 1.0)
		for stat in bonuses:
			Mods.set_modifier(Characters.SOURCE_PREFIX + _character, stat, float(bonuses[stat][0]), float(bonuses[stat][1]), "character")
	for skill_id in Ssot.get_ids(SKILL_TYPE):
		var level: float = float(levels.get(skill_id, 0.0))
		if level > 0.0:
			apply_one(skill_id, level)


## Zet de effecten van één skill in Mods.
static func apply_one(skill_id: String, level: float) -> void:
	var source: String = "skill:" + skill_id
	Mods.remove_source(source)
	var kind: String = str(Ssot.get_row(skill_id).get(SKILL_KIND_COLUMN, "")).to_lower()
	var weapon_scope: String = Ssot.get_text(skill_id, WEAPON_SKILL_COLUMN, "").strip_edges()
	var bonuses: Dictionary = stat_bonuses(skill_id, level)
	for stat in bonuses:
		var target_stat: String = stat if weapon_scope == "" else weapon_scope + WEAPON_SCOPE_SEPARATOR + stat
		Mods.set_modifier(source, target_stat, float(bonuses[stat][0]), float(bonuses[stat][1]), kind)


## Wat één skill op dit level doet, zonder iets in Mods te zetten: stat → [vaste bonus, procent].
## Gebruikt door apply_one (de speler) en door de rangen van commando's (EnemyRank, Daan 5 dec:
## een commando van rang 2 krijgt de wapen-skill alsof hij op level 50 staat, inclusief mijlpalen).
static func stat_bonuses(skill_id: String, level: float) -> Dictionary:
	var row: Dictionary = Ssot.get_row(skill_id)
	# Eerst verzamelen per stat, zodat base_ en _modifier van dezelfde stat samen één regel worden.
	var flat_per_stat: Dictionary = {}
	var percent_per_stat: Dictionary = {}
	for column in row:
		var column_name: String = column
		if column_name.begins_with("base_"):
			var stat: String = STAT_ALIASES.get(column_name.trim_prefix("base_"), column_name.trim_prefix("base_"))
			if not stat in IGNORED_STATS:
				flat_per_stat[stat] = Ssot.get_number(skill_id, column_name) * level
		elif column_name.ends_with("_modifier"):
			var stat: String = STAT_ALIASES.get(column_name.trim_suffix("_modifier"), column_name.trim_suffix("_modifier"))
			if not stat in IGNORED_STATS:
				percent_per_stat[stat] = Ssot.get_number(skill_id, column_name) * level

	# Mijlpalen gaan voor de waarde per level (meerdere stats gescheiden door ;).
	for milestone in _milestones(Ssot.get_text(skill_id, MILESTONE_COLUMN, ""), level):
		flat_per_stat[milestone[0]] = milestone[1]

	# Speciaal effect op het maximale level, via de kolom weapon_type (geen eigen kolom nodig):
	#   auto   → elk wapen full-auto (stat full_auto)
	#   homing → kogels sturen bij naar het vastgezette doel (stat homing, zie Crosshair/lock-on)
	var max_effect: String = str(row.get(WEAPON_TYPE_COLUMN, "")).strip_edges().to_lower()
	if MAX_LEVEL_EFFECTS.has(max_effect) and level >= Ssot.get_number(skill_id, MAX_LEVEL_COLUMN, MAX_LEVEL):
		flat_per_stat[MAX_LEVEL_EFFECTS[max_effect]] = 1.0

	var out: Dictionary = {}
	for stat in flat_per_stat:
		out[stat] = [float(flat_per_stat[stat]), 0.0]
	for stat in percent_per_stat:
		if out.has(stat):
			out[stat][1] = float(percent_per_stat[stat])
		else:
			out[stat] = [0.0, float(percent_per_stat[stat])]
	return out


## Alle mijlpalen uit een cel: "stat:25=1/50=3;andere_stat:25=10" → [[stat, waarde], [andere_stat, waarde]].
## Hooguit MAX_MILESTONE_STATS stats, zodat een rare cel geen lange lus wordt.
const MAX_MILESTONE_STATS := 8

static func _milestones(text: String, level: float) -> Array:
	var out: Array = []
	for part in text.split(";", false):
		if out.size() >= MAX_MILESTONE_STATS:
			break
		var one: Array = _milestone(part, level)
		if not one.is_empty():
			out.append(one)
	return out


## Leest "stat:25=1/50=3/..." en geeft [stat, waarde bij dit level] terug, of [] als er niets is.
## (Eén stat; staan er meer in de cel, dan telt hier alleen de eerste. Zie _milestones.)
static func _milestone(text: String, level: float) -> Array:
	var clean: String = text.get_slice(";", 0).strip_edges()
	if clean == "" or not ":" in clean:
		return []
	var stat: String = clean.get_slice(":", 0).strip_edges()
	stat = STAT_ALIASES.get(stat, stat)
	if not stat.is_valid_identifier():
		return []
	var value: float = 0.0
	var best_level: float = -1.0
	for part in clean.get_slice(":", 1).split("/", false):
		var pair: PackedStringArray = part.split("=", false)
		if pair.size() != 2:
			continue
		var at: String = pair[0].strip_edges()
		var amount: String = pair[1].strip_edges().replace(",", ".")
		if not at.is_valid_float() or not amount.is_valid_float():
			continue
		var at_level: float = at.to_float()
		if level >= at_level and at_level > best_level:
			best_level = at_level
			value = amount.to_float()
	return [stat, value]


## Hoe vol een skill zit, als trede: 0, 25, 50, 75 of 100.
## Handig voor skills die per trede iets anders doen (zoals de alles-magneet).
static func tier(level: float) -> int:
	if level >= 100.0:
		return 100
	if level >= 75.0:
		return 75
	if level >= 50.0:
		return 50
	if level >= 25.0:
		return 25
	return 0
