extends Resource
class_name MetaProgress

# --- DE KLUIS: grondstoffen en currencies die je houdt na een run ---
## id uit de SSOT (olrite, metal, biomass ...) -> aantal. Zie LootResources.
@export var resources: Dictionary = {}

# --- UNIVERSELE DATA-DRIVEN UPGRADELIJST ---
# BINGO: Hierin slaan we ALLES dynamic op!
# Structuur op de harde schijf wordt: {"skill_id_uit_csv": actueel_level_getal}
# Dit is oneindig uitbreidbaar via de Google Spreadsheet zonder dit script ooit aan te passen!
@export var skills_data: Dictionary = {}

# --- SKILL TREE PER SAVE ---
## Bepaalt waar de takken van de skill tree staan. Wordt één keer gekozen (bij de eerste keer
## openen van de skill tree in deze save) en verandert daarna niet meer. 0 = nog niet gekozen.
@export var tree_seed: int = 0
## Skills die ooit gekocht zijn in deze save. Die zie je in de boom; de rest is een zwart vakje.
## Blijft staan, ook als de skill door verval weer op 0 komt.
@export var discovered_skills: Array = []
## Skills waarvan de eenmalige vrijspeelprijs betaald is (valuta-kolommen olrite, metal ... op de
## skill-rij). Pas dan kun je er punten in zetten. Skills zonder prijs zijn altijd vrijgespeeld;
## ontdekte skills uit oudere saves tellen ook als vrijgespeeld.
@export var unlocked_skills: Array = []
## Skills die met een skill token bereikbaar zijn gemaakt (Daan 12 dec, zie skill_tree.gd).
@export var token_skills: Array = []

# --- VOORTGANG VAN DEZE SAVE ---
## Hoe vaak de boss in deze save verslagen is. Bepaalt later hoe groot de wereld wordt
## (base_world_triangles, wins_per_extra_triangle, max_world_triangles). In te stellen in F1 vóór de run.
@export var boss_wins: int = 0

# --- INSTELLINGEN VAN DEZE SAVE ---
## Koopstap in de skill tree (1, 10, 25 of 50 levels per klik). Zie skill_tree.gd BUY_STEPS.
@export var buy_step: int = 1
## Infovak in de skill tree uitgebreid (true) of compact (false). Zie SkillInfoPanel.
@export var skill_info_expanded: bool = false
## De thuisplaneet-tekst is in deze save al eens helemaal doorgeklikt. Met world/start_text_first_run_only
## = 1 komt hij daarna niet meer terug (zie StartMessage). F1 "Planeetteksten opnieuw" zet dit terug.
@export var start_text_seen: bool = false
## Planeten waarvan de tekst al eens is doorgeklikt (Daan, 6 dec): "shop", "boss". Alleen de eerste keer.
@export var planet_texts_seen: Array = []
## Behaalde achievements (ronde 37, Achievements): lijst met id's.
@export var achievements: Array = []
## Loadout: de vier wapenvakken voor de volgende run (boven, rechts, onder, links; "" = leeg).
## Alleen gebruikt bij meer dan 4 vrijgespeelde wapens; zie WeaponUnlocks.start_slots.
@export var loadout: Array = ["weapon_pistol", "", "", ""]
## Moeilijkheid van dit slot (Daan, 5 dec): 0 = Easy, 1 = Normal, 2 = Hard. Gekozen bij een nieuw spel;
## alleen een nieuw spel (leeg slot) kan hem veranderen.
@export var difficulty: int = 1
## Laatst gekozen piloot (alleen om die knop in het keuzevenster voor te selecteren). De piloot van een
## run zelf staat in RunState.extra["character"] (Daan, 12 dec: elke run opnieuw te kiezen).
@export var character: String = ""


func get_amount(id: String) -> int:
	return int(resources.get(id, 0))


func add_amount(id: String, amount: int) -> void:
	if id == "":
		return
	resources[id] = maxi(0, get_amount(id) + amount)


## Haalt 'amount' van 'id' af als er genoeg is. Geeft false (en verandert niets) als het niet past.
func try_spend(id: String, amount: int) -> bool:
	if amount < 0 or get_amount(id) < amount:
		return false
	resources[id] = get_amount(id) - amount
	return true


# FUTURE-PROOF SLOT: Hier kunnen jullie later makkelijk extra meta-progressie kwijt, zoals:
# @export var unlocked_skins: Array[String] = []
# @export var highscore_minutes: float = 0.0
