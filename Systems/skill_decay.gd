class_name SkillDecay
## SkillDecay – het verval van skills, per moeilijkheid.
##
## Geen autoload nodig. Deze functies rekenen alleen; ze slaan zelf niets op.
##
## - Easy  : skills lopen niet terug.
## - Normal: skills lopen pas NA de run terug, op basis van hoe lang de run duurde.
## - Hard  : skills lopen TIJDENS de run terug.
##
## KEEPIUM-SLOT (Daan, 28 nov): in de skill tree kun je per skill een keepium uitgeven
## (MetaProgress.skills_data[id]["keepium"] = true). Effect, eenmalig voor de volgende run:
## - Normal: die skill loopt na de run NIET terug.
## - Hard  : die skill loopt tijdens de run langzamer terug (keer keepium_decay_factor op player_base).
## - Easy  : nog geen effect; het slot blijft dan gevuld staan.
## Na een run op Normal of Hard is het slot weer leeg (het keepium is gebruikt), behalve met
## auto-vullen (skills_data[id]["keepium_auto"] = true): dan wordt het meteen opnieuw gevuld zolang
## er genoeg keepium in de kluis zit.
##
## NEGATIEVE SKILL-DEUREN (Daan, 29 nov): skills met skill_is_door = 1 in de SSOT.
## - Vol bij door_points_normal (50) op Easy en Normal, door_points_hard (100) op Hard (player_base).
## - Lopen in stappen terug: door_decay_step (10) punten per door_decay_interval (10) minuten.
##   De rest-tijd (minder dan een stap) wordt per deur bewaard in skills_data[id]["door_carry"],
##   zodat ook veel korte runs samen een stap kosten.
## - Wanneer: tijdens de run op Hard, na de run op Normal EN Easy (op Easy lopen gewone skills niet terug).
##
## Formule uit het ontwerp: levels per seconde = (decay_per_minute × decay_modifier) / 60
## Let op: decay_modifier is hier een vermenigvuldiger (1 = neutraal, 60 = 1 level per seconde).
##
## Voorbeeld, aan het eind van een run op Normal:
##   if SkillDecay.decays_after_run(RunState.difficulty):
##       levels = SkillDecay.apply(levels, RunState.run_seconds)
##
## Voorbeeld, tijdens een run op Hard (in _process van de speler of de kamer):
##   if SkillDecay.decays_during_run(RunState.difficulty):
##       levels = SkillDecay.apply(levels, delta)

enum Difficulty { EASY, NORMAL, HARD }

## Waarden als de SSOT niets zegt.
const DEFAULT_DECAY_PER_MINUTE := 1.0
const DEFAULT_DECAY_MODIFIER := 1.0
## Id van de rij met algemene instellingen in de SSOT, als die er is.
const SETTINGS_ROW := "player_base"


static func decays_during_run(difficulty: int) -> bool:
	return difficulty == Difficulty.HARD


static func decays_after_run(difficulty: int) -> bool:
	return difficulty == Difficulty.NORMAL


## Deuren lopen na de run terug op Easy en Normal (op Hard tijdens de run).
static func door_decays_after_run(difficulty: int) -> bool:
	return difficulty != Difficulty.HARD


static func is_door(skill_id: String) -> bool:
	return Ssot.get_number(skill_id, "skill_is_door", 0.0) >= 1.0


## Bij hoeveel punten een deur vol is (Easy/Normal 50, Hard 100).
static func door_full_points(difficulty: int) -> int:
	var column: String = "door_points_hard" if difficulty == Difficulty.HARD else "door_points_normal"
	return maxi(1, roundi(Ssot.get_number(SETTINGS_ROW, column, 100.0 if difficulty == Difficulty.HARD else 50.0)))


static func door_interval_seconds() -> float:
	return maxf(1.0, Ssot.get_number(SETTINGS_ROW, "door_decay_interval", 10.0)) * 60.0


## Hoeveel punten een deur verliest in 'seconds' (alleen hele stappen).
static func door_loss(seconds: float) -> float:
	var steps: float = floorf(maxf(seconds, 0.0) / door_interval_seconds())
	return steps * maxf(0.0, Ssot.get_number(SETTINGS_ROW, "door_decay_step", 10.0))


## Hoeveel levels één skill per seconde verliest.
## Kijkt eerst naar de rij van de skill zelf, daarna naar de algemene rij, daarna naar de standaard.
static func levels_per_second(skill_id: String) -> float:
	var per_minute: float = _number(skill_id, "decay_per_minute",
			_number(SETTINGS_ROW, "decay_per_minute", DEFAULT_DECAY_PER_MINUTE))
	var modifier: float = Ssot.get_number(skill_id, "decay_modifier",
			Ssot.get_number(SETTINGS_ROW, "decay_modifier", DEFAULT_DECAY_MODIFIER))
	return (per_minute * modifier) / 60.0


## Getal uit de SSOT; de kolom mag base_<naam> of <naam> heten (in de sheet: base_decay_per_minute).
static func _number(row_id: String, column: String, fallback: float) -> float:
	if Ssot.has_value(row_id, "base_" + column):
		return Ssot.get_number(row_id, "base_" + column, fallback)
	return Ssot.get_number(row_id, column, fallback)


## Laat alle skills 'seconds' seconden vervallen en geeft de nieuwe levels terug.
## 'levels' is een Dictionary skill_id -> level (mag een kommagetal zijn).
## 'extra_multiplier' is voor effecten als de parasiet (2.0 = twee keer zo snel).
## 'slowed': skill_id -> true voor skills met een gevuld keepium-slot (Hard: langzamer verval).
## 'door_carry': skill_id -> bewaarde rest-seconden van een deur (zie bovenaan).
static func apply(levels: Dictionary, seconds: float, extra_multiplier: float = 1.0, slowed: Dictionary = {}, door_carry: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {}
	var keep_factor: float = keepium_decay_factor()
	for skill_id in levels:
		var level: float = float(levels[skill_id])
		var factor: float = keep_factor if slowed.has(skill_id) else 1.0
		var lost: float
		if is_door(skill_id):
			lost = door_loss(seconds * extra_multiplier + float(door_carry.get(skill_id, 0.0))) * factor
		else:
			lost = levels_per_second(skill_id) * seconds * extra_multiplier * factor
		result[skill_id] = maxf(0.0, level - lost)
	return result


## Na de run (dood, opgeven, nieuwe run): de skills in de save lopen terug met de speeltijd van
## de run. Op Normal gebeurt dat alleen nu; op Hard liep het tijdens de run al (in Mods) en wordt het
## hier vastgelegd. Op Easy gebeurt niets. Geeft true terug als er iets veranderd is.
## Hoeveel skillpunten er bij het laatste persist_after_run samen terugliepen (death screen, 12 dec).
static var last_lost: float = 0.0
## Ronde 43 (Daan 19 dec), voor de samenvatting op het death screen: hoeveel skills echt terugliepen,
## hoeveel er beschermd waren (keepium) en hoe lang de run duurde (seconden).
static var last_affected: int = 0
static var last_protected: int = 0
static var last_seconds: float = 0.0


static func persist_after_run(seconds: float, difficulty: int) -> bool:
	last_lost = 0.0
	last_affected = 0
	last_protected = 0
	last_seconds = maxf(0.0, seconds)
	if seconds <= 0.0:
		return false
	var skills_decay: bool = decays_after_run(difficulty) or decays_during_run(difficulty)
	var save_system: SaveSystem = SaveSystem.new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress()
	var levels: Dictionary = {}
	var carry: Dictionary = {}
	var kept: Dictionary = keepium_skills(meta) if skills_decay else {}
	for skill_id in meta.skills_data:
		var entry: Variant = meta.skills_data[skill_id]
		if not entry is Dictionary:
			continue
		var door: bool = is_door(skill_id)
		# Easy: alleen deuren lopen terug. Normal: een skill met keepium loopt na deze run niet terug.
		if not door and not skills_decay:
			continue
		if decays_after_run(difficulty) and kept.has(skill_id):
			if float(entry.get("level", 0.0)) > 0.0:
				last_protected += 1
			continue
		levels[skill_id] = float(entry.get("level", 0.0))
		if door:
			# Rest-tijd onder een hele stap bewaren voor de volgende run.
			var total: float = seconds + float(entry.get("door_carry", 0.0))
			carry[skill_id] = float(entry.get("door_carry", 0.0))
			entry["door_carry"] = snappedf(fmod(total, door_interval_seconds()), 0.1)
	if levels.is_empty() and kept.is_empty():
		save_system.save_meta_progress(meta)
		return false
	var decayed: Dictionary = apply(levels, seconds, 1.0, kept, carry)
	for skill_id in decayed:
		var lost: float = maxf(0.0, float(levels.get(skill_id, 0.0)) - float(decayed[skill_id]))
		last_lost += lost
		if lost > 0.001:
			last_affected += 1
		# Kommagetal bewaren (3 decimalen), anders gaat een half level verval verloren.
		meta.skills_data[skill_id]["level"] = snappedf(decayed[skill_id], 0.001)
	# Het keepium is gebruikt: de slots zijn weer leeg. Auto-vullen: meteen opnieuw, als het past.
	for skill_id in kept:
		meta.skills_data[skill_id].erase("keepium")
	for skill_id in meta.skills_data:
		var entry: Variant = meta.skills_data[skill_id]
		if entry is Dictionary and bool(entry.get("keepium_auto", false)) and not entry.has("keepium"):
			if meta.try_spend("keepium", keepium_cost(skill_id)):
				entry["keepium"] = true
	save_system.save_meta_progress(meta)
	return true


## Skills met een gevuld keepium-slot: skill_id -> true.
static func keepium_skills(meta: MetaProgress) -> Dictionary:
	var out: Dictionary = {}
	if meta == null:
		return out
	for skill_id in meta.skills_data:
		var entry: Variant = meta.skills_data[skill_id]
		if entry is Dictionary and bool(entry.get("keepium", false)):
			out[skill_id] = true
	return out


## Hard: hoeveel sneller/langzamer een skill met keepium terugloopt (0.5 = half zo snel). SSOT
## player_base, kolom keepium_decay_factor.
static func keepium_decay_factor() -> float:
	return clampf(Ssot.get_number(SETTINGS_ROW, "keepium_decay_factor", 0.5), 0.0, 1.0)


## Hoeveel keepium een slot kost: kolom keepium_slot op de skill-rij, anders op player_base, anders 1.
static func keepium_cost(skill_id: String) -> int:
	return maxi(0, roundi(Ssot.get_number(skill_id, "keepium_slot", Ssot.get_number(SETTINGS_ROW, "keepium_slot", 1.0))))


## Hoeveel seconden het duurt tot deze skill op 0 staat. Handig voor een tekst in de skill tree.
static func seconds_until_empty(skill_id: String, level: float) -> float:
	var per_second: float = levels_per_second(skill_id)
	if per_second <= 0.0:
		return INF
	return level / per_second
