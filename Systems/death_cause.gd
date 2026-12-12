class_name DeathCause
## DeathCause – onthoudt wat de speler als laatste raakte, voor het death screen (Daan 12 dec: "de
## oorzaak moet terug te leiden zijn naar de vijand die de kogel afvuurde, een mijn, een asteroïde").
## Elke plek die de speler schade doet roept vlak ervoor DeathCause.note(doel, tekst) aan. Alleen als
## het doel de speler is wordt het onthouden. Schade over tijd (DoT) overschrijft niets: dan blijft de
## schutter die het veroorzaakte staan.
##
## Ontwikkelaarsnotities: static, geen autoload. MAX_AGE: ouder dan dit = "onbekend" (dan zoekt
## Player._death_cause zelf de dichtstbijzijnde vijand).

const MAX_AGE := 8.0
static var _text: String = ""
static var _time: float = -1000.0


static func note(target: Object, text: String) -> void:
	if target == null or target != Game.active_player or text == "":
		return
	_text = text.left(80)
	_time = Time.get_ticks_msec() / 1000.0


## De laatste oorzaak, of "" als die te oud is.
static func last() -> String:
	if Time.get_ticks_msec() / 1000.0 - _time > MAX_AGE:
		return ""
	return _text


static func clear() -> void:
	_text = ""
	_time = -1000.0


## Een leesbare naam voor een unit, baas of ander ding.
static func name_of(node: Object) -> String:
	if node == null or not is_instance_valid(node):
		return ""
	if node is BossBody:
		return Ssot.get_text(str(node.row), "ingame_name", "baas")
	if "faction" in node and "unit_type" in node and str(node.get("faction")) != "":
		var faction: String = str(node.get("faction"))
		var unit: String = str(node.get("unit_type"))
		var own: String = Ssot.get_text(EnemyStats.enemy_row(faction, unit), "ingame_name", "")
		if own != "":
			return own
		return "%s %s" % [Ssot.get_text(EnemyStats.faction_row(faction), "ingame_name", faction), unit]
	return str(node.get("name")) if "name" in node else ""
