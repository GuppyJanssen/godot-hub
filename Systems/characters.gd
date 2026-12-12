class_name Characters
## Characters – de personages die je kiest bij een nieuw spel (Daan, 12 dec).
## Voor nu: Daan, Maik, Thomas en Karel (placeholders; uiterlijk en buffs later).
##
## SSoT: één rij per personage, data_type "character", entry_id "character_<naam>".
##   ingame_name     naam in het keuzemenu
##   description     korte uitleg in het keuzemenu
##   base_<stat> / <stat>_modifier   startbuffs, net als een skill op level 1 (zie SkillEffects).
##                   Bijvoorbeeld fire_rate_modifier -0.1 = 10% sneller schieten.
##   weapon_id       startwapen: dat krijg je bij elke run extra (eerste lege vak), met oneindige kogels.
## Buffs en wapens zijn "keuze Claude, nog bekijken".
##
## Ontwikkelaarsnotities:
## - Keuze per run (CharacterPicker): RunState.extra["character"]. Leeg of onbekend = geen buffs.
## - Mods-bron "character:<id>", gezet in SkillEffects.apply_all (wordt dus ook na verval/aankoop
##   opnieuw gezet).
## - Geen rijen in de SSoT? Dan slaat het keuzemenu zichzelf over (CharacterSelect).

const DATA_TYPE := "character"
const SOURCE_PREFIX := "character:"
## Startwapen: de bestaande kolom weapon_id (bij skills: voor welk wapen de skill geldt).
const WEAPON_COLUMN := "weapon_id"


## Alle personages uit de SSoT, in de volgorde van de sheet.
static func ids() -> Array:
	return Ssot.get_ids(DATA_TYPE)


static func is_valid(character_id: String) -> bool:
	return character_id != "" and ids().has(character_id)


## Het startwapen van een personage ("" = geen of onbekend wapen).
static func start_weapon(character_id: String) -> String:
	if not is_valid(character_id):
		return ""
	var weapon: String = Ssot.get_text(character_id, WEAPON_COLUMN, "").strip_edges()
	if weapon == "" or not Ssot.has_row(weapon):
		if weapon != "":
			push_warning("Characters: start_weapon '%s' van %s staat niet in de SSoT." % [weapon, character_id])
		return ""
	return weapon
