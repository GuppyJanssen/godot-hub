class_name Translations
## Translations – taalkeuze Nederlands/Engels (Daan, 5 dec).
##
## De vertalingen staan in Data/translations.json als {"brontekst": {"nl": "...", "en": "..."}}.
## De brontekst is de tekst zoals hij nu in de code of scene staat (soms Engels, soms Nederlands).
## Bij het opstarten worden twee Godot-vertalingen gemaakt (nl en en) en aan TranslationServer gegeven.
## Daardoor vertaalt Godot elke knop en elk label waarvan de tekst precies een brontekst is vanzelf.
## In code: tr("brontekst") of tr("Niet genoeg %s.") % naam voor teksten met een getal of naam erin.
##
## Ontwikkelaarsnotities:
## - Nog niet alles is vertaald: menu's, slotscherm, instellingen, moeilijkheid, pauze, game-over,
##   HUD-locatie en de winkel-/ruilteksten wel. De rest (skill tree, sheet-teksten) volgt.
## - Teksten uit de sheet (namen en omschrijvingen) hebben later een eigen kolom per taal nodig.
## - Ontbreekt een vertaling, dan blijft de brontekst staan (geen crash, geen lege knop).
## - Begrensd: hooguit MAX_ENTRIES regels en MAX_TEXT tekens per tekst.

const PATH := "res://Data/translations.json"
const MAX_ENTRIES := 5000
const MAX_TEXT := 1000

static var _registered: bool = false


static func set_language(code: String) -> void:
	_register()
	TranslationServer.set_locale(code if code in GameSettings.LANGUAGES else "nl")


static func _register() -> void:
	if _registered:
		return
	_registered = true
	if not FileAccess.file_exists(PATH):
		push_warning("Translations: %s ontbreekt; geen vertalingen." % PATH)
		return
	var file: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_warning("Translations: %s is geen geldige JSON." % PATH)
		return
	var by_locale: Dictionary = {}
	for code in GameSettings.LANGUAGES:
		var t := Translation.new()
		t.locale = code
		by_locale[code] = t
	var count: int = 0
	for source in parsed:
		if count >= MAX_ENTRIES:
			break
		var entry: Variant = parsed[source]
		if not entry is Dictionary or str(source).length() > MAX_TEXT:
			continue
		count += 1
		for code in by_locale:
			var text: String = str(entry.get(code, source))
			if text.length() <= MAX_TEXT:
				(by_locale[code] as Translation).add_message(str(source), text)
	for code in by_locale:
		TranslationServer.add_translation(by_locale[code])


## Naam van een taal voor in beeld (altijd in die taal zelf).
static func language_name(code: String) -> String:
	return {"nl": "Nederlands", "en": "English"}.get(code, code)
