class_name ChaosItem
## ChaosItem – de skill tree opnieuw indelen (Daan, 5 dec).
##
## Je skillpunten blijven precies zoals ze waren; alleen de PLEK van de skills in de boom wordt opnieuw
## gekozen, volgens dezelfde regels als altijd (tiers, deuren, het pistool als root, de voorouder-regel).
## Dat gebeurt door een nieuwe tree_seed in de save te zetten: SkillTreeLayout bouwt daarmee de boom.
##
## Waar het vandaan komt:
##   - F1 → "Skill tree herschikken" (testen)
##   - de winkelkamer, soms (rij item_chaos, data_type player_item; prijs = cost_unlock van die rij)
##
## Ontwikkelaarsnotities:
## - Geen autoload: alles static. Werkt meteen op de save (MetaProgress.tree_seed) en slaat op.
## - Skills met een parent in de sheet (parent_skill_id) houden die parent; alleen de rest schuift.
## - De nieuwe seed is nooit 0 (0 betekent "nog niet gekozen", zie skill_tree._ensure_tree_seed).

const ROW := "item_chaos"


## Herschikt de boom van de huidige save. Geeft de nieuwe seed terug (0 = mislukt).
static func use() -> int:
	var save_system = load("res://Systems/SaveSystem.gd").new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress() as MetaProgress
	if meta == null:
		push_warning("ChaosItem: geen save geladen; de boom is niet herschikt.")
		return 0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var new_seed: int = rng.randi_range(1, 2147483646)
	if new_seed == meta.tree_seed:
		new_seed = (new_seed % 2147483645) + 1
	meta.tree_seed = new_seed
	save_system.save_meta_progress(meta)
	print("CHAOS: skill tree herschikt (nieuwe seed ", new_seed, ").")
	return new_seed


## Naam voor in beeld (winkel).
static func display_name() -> String:
	return Ssot.get_text(ROW, "ingame_name", "Chaos-item")
