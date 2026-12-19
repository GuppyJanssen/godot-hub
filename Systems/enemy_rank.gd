class_name EnemyRank
## EnemyRank – rangen voor commando's (Daan, 5 dec).
##
## Een commando (een unit met een wapen) kan een rang hebben, te zien aan chevrons boven hem:
##   rang 0 = gewoon, geen chevron
##   rang 1 = 1 chevron  → zijn wapen werkt alsof de wapen-skill op level 25 staat
##   rang 2 = 2 chevrons → level 50
##   rang 3 = 3 chevrons → level 75
##   rang 4 = elite (ster) → level 100, met alle mijlpalen tot 100
## "Alsof de wapen-skill op dat level staat" = precies wat de speler met die skill krijgt: de
## procenten per level (bijvoorbeeld +1% schade per level) én de mijlpalen (SkillEffects.stat_bonuses).
## Een wapen zonder wapen-skill (bijv. een vijandwapen dat niet in de boom staat) krijgt dus niets extra.
##
## Kans (SSoT, rij world):
##   rank_chance          kans op minstens rang 1 (0.1 = 10%)
##   rank_chance_falloff  elke rang hoger is zoveel keer zo zeldzaam (0.3 → rang 2 = 3%, rang 3 = 0,9% ...)
##   rank_levels          welk skill-level hoort bij rang 1/2/3/elite ("25/50/75/100")
##
## Ontwikkelaarsnotities:
## - Geen autoload: alles static. De rang wordt één keer gekozen als de commando zijn wapen krijgt
##   (test_body._load_weapon) en bewaard in de kamer-momentopname, zodat hij na laden gelijk blijft.
## - Begrensd op MAX_RANK, zodat een aangepaste save geen rang 50 kan geven.

const MAX_RANK := 4
const DEFAULT_CHANCE := 0.1
const DEFAULT_FALLOFF := 0.3
const DEFAULT_LEVELS := [25.0, 50.0, 75.0, 100.0]


## Ronde 44 (Daan 19 dec): alleen commando's (unit_type medium) krijgen een rang en dus chevrons.
const RANK_UNIT_TYPE := "medium"


static func can_have_rank(unit_type: String) -> bool:
	return unit_type == RANK_UNIT_TYPE


## Kiest een rang: eerst de kans op rang 1, daarna per stap de kleinere kans op de volgende.
static func roll() -> int:
	var chance: float = clampf(Ssot.get_number("world", "rank_chance", DEFAULT_CHANCE), 0.0, 1.0)
	var falloff: float = clampf(Ssot.get_number("world", "rank_chance_falloff", DEFAULT_FALLOFF), 0.0, 1.0)
	var rank: int = 0
	while rank < MAX_RANK and randf() < chance:
		rank += 1
		chance = falloff  # elke volgende stap: de kleinere kans
	return rank


## Het skill-level dat bij een rang hoort (0 = geen rang).
static func level_of(rank: int) -> float:
	if rank <= 0:
		return 0.0
	var levels: Array = DEFAULT_LEVELS.duplicate()
	var text: String = Ssot.get_text("world", "rank_levels", "").strip_edges()
	if text != "":
		var parsed: Array = []
		for part in text.split("/", false):
			var clean: String = part.strip_edges().replace(",", ".")
			if clean.is_valid_float():
				parsed.append(clampf(clean.to_float(), 0.0, 150.0))
		if parsed.size() >= MAX_RANK:
			levels = parsed
	return float(levels[clampi(rank, 1, MAX_RANK) - 1])


## Wat de rang doet met dit wapen: stat → [vaste bonus, procent] (leeg = niets).
static func bonuses(weapon_id: String, rank: int) -> Dictionary:
	if rank <= 0 or weapon_id == "":
		return {}
	var skills: Dictionary = WeaponUnlocks.weapon_skills()
	if not skills.has(weapon_id):
		return {}
	return SkillEffects.stat_bonuses(str(skills[weapon_id]), level_of(rank))


## Naam voor in beeld (testkamer, F1).
static func label(rank: int) -> String:
	match clampi(rank, 0, MAX_RANK):
		1:
			return "rang 1"
		2:
			return "rang 2"
		3:
			return "rang 3"
		4:
			return "elite"
	return ""
