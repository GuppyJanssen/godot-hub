class_name WeaponUnlocks
## WeaponUnlocks – welke wapens je mag meenemen, en je loadout (Daan, 4 dec 2026).
##
## Regels:
## - Een wapen met een wapen-skill (skill-rij met kolom weapon_id, bijvoorbeeld skill_weapon_shotgun)
##   mag mee zodra die skill in de skill tree is vrijgespeeld (of ontdekt, of geen vrijspeelprijs heeft)
##   EN nu minstens één punt heeft (verval naar 0 = niet meer mee; Daan 6 dec).
## - Een wapen zonder wapen-skill is altijd vrij.
## - Het pistool (STARTER_WEAPON) is de root van de skill tree (skill_weapon_pistol, Daan 5 dec): altijd
##   vrijgespeeld, je raakt hem nooit kwijt (alleen zijn levels lopen terug). Je mag hem wel thuislaten
##   als je genoeg andere wapens hebt.
## - Een wapen dat je in een run vindt, verandert hier niets aan (Daan: "niets"); dat blijft alleen
##   in die run, zoals voorheen.
## - Loadout: 4 vakken (boven, rechts, onder, links), vrij te kiezen, leeg mag, maar minstens één
##   vak heeft een wapen. Meenemen is gratis. Kiezen hoeft pas bij meer dan 4 vrijgespeelde wapens;
##   met 4 of minder gaan ze allemaal mee.
##
## Ontwikkelaarsnotities:
## - Geen autoload: alles static. De loadout staat in de save (MetaProgress.loadout).
## - Alles wordt gecontroleerd (bestaat het wapen in de SSoT, is het vrij), zodat een aangepaste
##   save nooit een wapen kan meegeven dat je niet hebt.

const SKILL_TYPE := "upgrade_skill"
const WEAPON_COLUMN := "weapon_id"
const SLOT_COUNT := 4
const STARTER_WEAPON := "weapon_pistol"


## wapen-id → skill-id van zijn wapen-skill. Wapens zonder skill staan er niet in.
static func weapon_skills() -> Dictionary:
	var out: Dictionary = {}
	for skill_id in Ssot.get_ids(SKILL_TYPE):
		var weapon_id: String = Ssot.get_text(skill_id, WEAPON_COLUMN, "").strip_edges()
		if weapon_id != "" and Ssot.has_row(weapon_id):
			out[weapon_id] = skill_id
	return out


## Het wapen waar deze skill bij hoort ("" = geen wapen-skill).
static func weapon_of_skill(skill_id: String) -> String:
	var weapon_id: String = Ssot.get_text(skill_id, WEAPON_COLUMN, "").strip_edges()
	return weapon_id if weapon_id != "" and Ssot.has_row(weapon_id) else ""


static func is_unlocked(weapon_id: String, meta: MetaProgress) -> bool:
	if weapon_id == "" or not Ssot.has_row(weapon_id):
		return false
	if weapon_id == STARTER_WEAPON:
		return true  # root van de skill tree: altijd vrij
	var skills: Dictionary = weapon_skills()
	if not skills.has(weapon_id):
		return true  # geen wapen-skill: altijd vrij (pistool)
	var skill_id: String = skills[weapon_id]
	if meta == null:
		return false
	# Het wapen moet NU punten hebben (Daan, 6 dec): een wapen dat ooit gekocht is maar door verval
	# terug op 0 staat, mag niet meer mee tot je er weer een punt in zet.
	if skill_level(meta, skill_id) <= 0.0:
		return false
	return meta.unlocked_skills.has(skill_id) or meta.discovered_skills.has(skill_id) \
			or CostText.unlock(skill_id).is_empty()


## Het gekochte level van een skill in deze save (0 = niets, ook na verval).
static func skill_level(meta: MetaProgress, skill_id: String) -> float:
	if meta == null:
		return 0.0
	var entry: Variant = meta.skills_data.get(skill_id, null)
	if entry is Dictionary:
		return float((entry as Dictionary).get("level", 0.0))
	return 0.0


## Alle wapens die je mag meenemen: eerst het startwapen, dan in de volgorde van de sheet.
static func unlocked_weapons(meta: MetaProgress) -> Array:
	var out: Array = []
	if Ssot.has_row(STARTER_WEAPON):
		out.append(STARTER_WEAPON)
	for weapon_id in Ssot.get_ids("weapon_base"):
		if weapon_id != STARTER_WEAPON and is_unlocked(weapon_id, meta):
			out.append(weapon_id)
	return out


## Moet de speler kiezen? Alleen bij meer vrijgespeelde wapens dan vakken.
static func needs_choice(meta: MetaProgress) -> bool:
	return unlocked_weapons(meta).size() > SLOT_COUNT


## De vier vakken voor een nieuwe run. Ongeldige of dubbele wapens vallen weg; is alles leeg,
## dan het startwapen in vak 0.
static func start_slots(meta: MetaProgress) -> Array:
	var unlocked: Array = unlocked_weapons(meta)
	var slots: Array = ["", "", "", ""]
	if unlocked.size() <= SLOT_COUNT:
		for i in unlocked.size():
			slots[i] = unlocked[i]
	elif meta != null:
		var used: Dictionary = {}
		for i in mini(meta.loadout.size(), SLOT_COUNT):
			var weapon_id: String = str(meta.loadout[i])
			if weapon_id != "" and unlocked.has(weapon_id) and not used.has(weapon_id):
				slots[i] = weapon_id
				used[weapon_id] = true
	if slots.all(func(w: Variant) -> bool: return str(w) == ""):
		slots[0] = STARTER_WEAPON if Ssot.has_row(STARTER_WEAPON) else (unlocked[0] if not unlocked.is_empty() else "")
	return slots


## Volgend (+1) of vorig (-1) wapen voor één vak: rond door "leeg" en alle vrijgespeelde wapens
## die niet al in een ander vak zitten. Past meta.loadout aan; opslaan doet de aanroeper.
static func cycle_slot(meta: MetaProgress, slot: int, direction: int) -> void:
	if meta == null or slot < 0 or slot >= SLOT_COUNT:
		return
	while meta.loadout.size() < SLOT_COUNT:
		meta.loadout.append("")
	var current_slots: Array = start_slots(meta)
	var options: Array = [""]
	for weapon_id in unlocked_weapons(meta):
		if weapon_id == str(current_slots[slot]) or not current_slots.has(weapon_id):
			options.append(weapon_id)
	var index: int = maxi(0, options.find(str(current_slots[slot])))
	index = posmod(index + (1 if direction >= 0 else -1), options.size())
	for i in SLOT_COUNT:
		meta.loadout[i] = current_slots[i]
	meta.loadout[slot] = options[index]
	# Nooit alles leeg: dan het eerstvolgende wapen.
	if meta.loadout.all(func(w: Variant) -> bool: return str(w) == "") and options.size() > 1:
		meta.loadout[slot] = options[1]
