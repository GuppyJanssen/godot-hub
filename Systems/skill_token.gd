class_name SkillToken
## SkillToken – zeldzame drop van minibosses (Daan 12 dec: alien-koningin en het snoepje).
## Het is een grondstof (loot-rij skill_token): oppakken, aan het eind van de run naar de kluis. In de
## skill tree kun je er één uitgeven om een skill te kopen waar je normaal nog niet bij kunt (een
## tijdelijke tak van tak naar tak). Zie skill_tree.gd "SKILL TOKEN".
##
## SSoT: world/skill_token_drops "bron:kans/...", bijv. "x_queen:1/boss_candy:1".
##   bron = <factie>_<type> van een unit (x_queen) of de rij van een baas (boss_candy).

const RESOURCE := "skill_token"


static func chance(source: String) -> float:
	for part in Ssot.get_text("world", "skill_token_drops", "x_queen:1/boss_candy:1").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == source and kv[1].strip_edges().is_valid_float():
			return clampf(kv[1].strip_edges().to_float(), 0.0, 1.0)
	return 0.0


static func maybe_drop(parent: Node, at: Vector2, source: String) -> void:
	if parent == null or not LootResources.exists(RESOURCE) or randf() >= chance(source):
		return
	PlayLog.loot_source("skill_token")  # speellog: loot per bron (ronde 42)
	LootDrops.spawn(parent, at, Vector2.from_angle(randf() * TAU), 1, RESOURCE, LootSplatter.default_settings())
