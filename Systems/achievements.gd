class_name Achievements
## Achievements – een lijst met prestaties (ronde 37, brainstorm Daan; de lijst zelf is keuze Claude,
## nog bekijken). Behaald = voor altijd in deze save (MetaProgress.achievements).
##
## Waar de lijst vandaan komt: rijen met data_type "achievement" in de SSoT (ingame_name, description,
## special_settings voor een getal zoals "minutes:20"). Zijn er nog geen rijen, dan DEFAULTS hieronder.
## Getoond: knop "Achievements" in de skill tree (AchievementsPanel) en een melding bij behalen.
##
## Ontwikkelaarsnotities:
## - unlock(id) schrijft meteen naar de save (komt zelden voor, nooit per frame).
## - Haken: Player.complete_win (baas), game_room (kamer vrij), test_body._raise_alarm (gezien),
##   RunState.level_up_weapon (wapen max). Zie de aanroepen van Achievements.* in de code.
## - Spellen als Hades, Isaac en FTL hebben vooral: eerste keer X, X zonder Y, snel, alles verzamelen,
##   moeilijkheid. Die soorten staan hieronder.

const DEFAULTS := {
	"first_boss": ["Eerste overwinning", "Versla een baas."],
	"unseen": ["Schim", "Bereik de boss room zonder ooit gespot te worden."],
	"cartographer": ["Cartograaf", "Ontdek in één run elke kamer."],
	"queen_slayer": ["Koninginnenmoord", "Versla de alien-koningin."],
	"hard_win": ["IJzeren wil", "Versla een baas op Hard."],
	"speedrun": ["Lichtsnelheid", "Versla een baas binnen 20 minuten."],
	"weapon_max": ["Wapensmid", "Breng een wapen naar het hoogste level."],
	"full_hands": ["Volle handen", "Heb vier wapens tegelijk."],
	"egg_free": ["Op eieren lopen", "Versla de koningin zonder dat er een ei uitkomt."],
	"untouched_boss": ["Onaantastbaar", "Versla een baas zonder levens te verliezen in de boss room."],
}

static var _shown_this_session: Dictionary = {}


static func ids() -> Array:
	var from_sheet: Array = Ssot.get_ids("achievement")
	return from_sheet if not from_sheet.is_empty() else DEFAULTS.keys()


static func title(id: String) -> String:
	if Ssot.has_row(id):
		return Ssot.get_text(id, "ingame_name", id)
	return TranslationServer.translate(str(DEFAULTS.get(id, [id, ""])[0]))


static func text(id: String) -> String:
	if Ssot.has_row(id):
		return Ssot.get_text(id, "description", "")
	return TranslationServer.translate(str(DEFAULTS.get(id, ["", ""])[1]))


static func has(id: String) -> bool:
	var meta: MetaProgress = StartMessage._load_meta()
	return meta.achievements.has(id)


## Behaald: opslaan en een melding tonen. Twee keer behalen doet niets.
static func unlock(id: String) -> void:
	if id == "" or not id in ids():
		return
	var save_system = load("res://Systems/SaveSystem.gd").new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress() as MetaProgress
	if meta == null or meta.achievements.has(id):
		return
	meta.achievements.append(id)
	save_system.save_meta_progress(meta)
	Sfx.play_ui("achievement")
	AchievementToast.show_text(title(id), text(id))


# --- haken ---

static func on_spotted() -> void:
	if RunState.active:
		RunState.extra["spotted"] = true


static func on_room_entered(ring: int) -> void:
	if not RunState.active:
		return
	if ring == LevelManager.LAYER_WIDTHS.size() - 1 and not RunState.extra.get("spotted", false):
		unlock("unseen")
	if ring == LevelManager.LAYER_WIDTHS.size() - 1:
		RunState.extra["boss_room_hp_lost"] = false


static func on_room_cleared() -> void:
	if not RunState.active:
		return
	var total: int = 0
	for r in range(1, LevelManager.LAYER_WIDTHS.size() - 1):
		total += LevelManager.LAYER_WIDTHS[r]
	var done: int = 0
	for key in RunState.rooms:
		if RunState.rooms[key] is Dictionary and RunState.rooms[key].get("cleared", false):
			done += 1
	if total > 0 and done >= total:
		unlock("cartographer")


static func on_weapons_changed() -> void:
	if RunState.active and not RunState.weapon_slots.has(""):
		unlock("full_hands")


static func on_boss_won(boss_id: String) -> void:
	unlock("first_boss")
	if RunState.difficulty >= 2:
		unlock("hard_win")
	if RunState.run_seconds <= RowSettings.number("world", "achievement_speedrun_minutes", 20.0, 1.0, 600.0) * 60.0:
		unlock("speedrun")
	if not RunState.extra.get("boss_room_hp_lost", true):
		unlock("untouched_boss")
	if boss_id == QueenRoom.ID:
		unlock("queen_slayer")
		if not RunState.extra.get("egg_hatched", false):
			unlock("egg_free")
