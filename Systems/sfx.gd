extends Node
## Sfx – alle geluidseffecten en muziek op één plek (Claude, 6 dec 2026). Autoload "Sfx".
##
## Gebruik in andere scripts:
##   Sfx.play("hit_enemy", global_position)         # geluid in de wereld (links/rechts, zachter op afstand)
##   Sfx.play("shoot_pistol", pos, -4.0, 0.85)      # met volume-correctie (dB) en toonhoogte (x)
##   Sfx.play_ui("ui_click")                        # menu/HUD: overal even hard, ook tijdens de pauze
##   Sfx.attach_loop("black_hole_loop", self)       # doorlopend geluid dat aan een object vastzit
##   Sfx.play_music("ambient_space")                # loopt door als dezelfde track al speelt, anders crossfade
##   Sfx.stop_music()
##
## Waar de bestanden staan (zie ook Audio/LEESMIJ.md en het projectdocument plan-geluid.md):
##   res://Audio/SFX/<id>.wav (of .ogg)              echte geluiden: gaan altijd voor
##   res://Audio/Placeholders/SFX/<id>.wav           placeholders van Claude
##   res://Audio/Music/<id>.ogg (of .wav)            echte muziek: gaat altijd voor
##   res://Audio/Placeholders/Music/<id>.ogg         placeholder-muziek van Claude
##   Varianten: <id>_1, <id>_2 ... (tot 8): er wordt er willekeurig één gekozen. Een bestand met
##   precies <id> (zonder nummer) gaat voor de varianten.
##
## Ontwikkelaarsnotities:
## - Ontbreekt een bestand, dan gebruikt het geluid zijn "fallback" uit CATALOG; ontbreekt dat ook,
##   dan klinkt er niets (één waarschuwing per id in de uitvoer, geen fout). Zo kunnen alle geluiden al
##   in de code staan voordat er een bestand voor is.
## - Een onbekend id (niet in CATALOG) geeft één waarschuwing en speelt niets: zo vallen typfouten op.
## - Prestaties: vaste pool van spelers (geen nieuwe nodes per geluid), per id een maximum aantal
##   tegelijk ("voices") en een minimale tussentijd ("gap"), en geluiden ver buiten beeld worden niet
##   gestart. Elk id wordt één keer opgezocht en daarna uit het geheugen gehaald.
## - Wereldgeluiden pauzeren mee met het spel; UI-geluiden en muziek niet (process_mode ALWAYS).
## - Volumes staan als dB-correctie in CATALOG. De spelersvolumes (alles/muziek/effecten) regelt
##   GameSettings via de audiobussen Master, Music en SFX.
## - TODO (open punt): CATALOG naar een tabblad "Geluid" in de SSOT-sheet, zodat Daan volumes zelf
##   kan tweaken. Tot dan zijn dit technische standaardwaarden, geen gameplay-waarden.

const SFX_FOLDERS := ["res://Audio/SFX/", "res://Audio/Placeholders/SFX/"]
const MUSIC_FOLDERS := ["res://Audio/Music/", "res://Audio/Placeholders/Music/"]
const EXTENSIONS := ["wav", "ogg"]
const MAX_VARIANTS := 8

const WORLD_VOICES := 32       # wereldgeluiden tegelijk (meer = oudste wordt afgekapt)
const UI_VOICES := 8
const MAX_DISTANCE := 2200.0   # px: daarbuiten is een wereldgeluid niet te horen en wordt het niet gestart
const ATTENUATION := 1.0
const MUSIC_FADE := 1.5        # seconden crossfade tussen twee tracks

## Alle geplande geluiden. vol = dB-correctie, voices = max tegelijk, gap = min seconden tussen twee
## keer starten, pitch = willekeurige afwijking van de toonhoogte (0.05 = ±5%), fallback = ander id
## als er (nog) geen bestand is. Ontbrekende sleutels krijgen de waarden uit DEFAULT.
const DEFAULT := {"vol": 0.0, "voices": 4, "gap": 0.03, "pitch": 0.05, "fallback": ""}
const CATALOG := {
	# --- UI ---
	"ui_click": {"vol": -4.0, "voices": 2, "pitch": 0.0},
	"weapon_level_up": {"vol": -4.0, "voices": 1, "pitch": 0.0},  # ronde 37: dubbel wapen = level omhoog
	"queen_spit": {"vol": -4.0, "voices": 3, "pitch": 0.1},  # ronde 37: koningin spuugt zuur
	"queen_roar": {"vol": -2.0, "voices": 1, "pitch": 0.0},  # ronde 37: koningin naar een nieuwe fase
	"egg_hatch": {"vol": -6.0, "voices": 3, "pitch": 0.15},  # ronde 37: alien-ei komt uit
	"egg_break": {"vol": -6.0, "voices": 3, "pitch": 0.15},  # ronde 43: ei kapotgeschoten (er komt niets uit)
	"maser_focus": {"vol": -8.0, "voices": 1, "gap": 0.5},  # ronde 43: Maser-straal helemaal gefocust
	"false_flag": {"vol": -6.0, "voices": 2, "gap": 0.2},  # ronde 45: Valse vlag, een unit geeft een ander de schuld
	"false_flag_on": {"vol": -5.0, "voices": 1, "gap": 0.3},  # ronde 46: vermomming aan (Valse vlag)
	"false_flag_off": {"vol": -7.0, "voices": 1, "gap": 0.3, "fallback": "ui_back"},  # ronde 46: vermomming uit
	"graze": {"vol": -12.0, "voices": 2, "gap": 0.08, "pitch": 0.2},  # ronde 45: Scherend langs (kogel net gemist)
	"achievement": {"vol": -4.0, "voices": 1, "pitch": 0.0},  # ronde 37: achievement behaald
	"flare_drop": {"vol": -6.0, "voices": 2, "pitch": 0.1},  # ronde 37: flare/baken neergezet
	"credits_glitch": {"vol": -6.0, "voices": 1, "pitch": 0.0},  # ronde 37: haperende credits (placeholder)
	"ui_hover": {"vol": -10.0, "voices": 1, "gap": 0.05, "pitch": 0.0},
	"ui_back": {"vol": -4.0, "voices": 1, "pitch": 0.0},
	"ui_error": {"vol": -4.0, "voices": 1, "gap": 0.15, "pitch": 0.0},
	"ui_buy": {"voices": 2, "pitch": 0.0},
	"ui_pause": {"fallback": "ui_click", "pitch": 0.0},
	"ui_slider": {"vol": -8.0, "voices": 1, "gap": 0.08, "fallback": "ui_hover", "pitch": 0.0},
	# --- Schieten (speler en vijanden; vijanden lager en zachter, zie enemy_gun.gd) ---
	"shoot_default": {"vol": -8.0, "voices": 6},
	"shoot_pistol": {"vol": -8.0, "voices": 6, "fallback": "shoot_default"},
	"shoot_shotgun": {"vol": -5.0, "voices": 3},
	"shoot_gatling": {"vol": -11.0, "voices": 6, "gap": 0.04, "fallback": "shoot_default"},
	"shoot_laserbeam": {"vol": -10.0, "voices": 3, "gap": 0.08, "fallback": "shoot_default"},
	"shoot_orb_bomb": {"vol": -6.0, "voices": 3, "fallback": "shoot_default"},
	"shoot_sticky_orb_bomb": {"vol": -6.0, "voices": 3, "fallback": "shoot_default"},
	"shoot_railgun": {"vol": -4.0, "voices": 2, "fallback": "shoot_default"},
	"shoot_missile": {"vol": -5.0, "voices": 3, "fallback": "shoot_default"},
	"shoot_acid_sprayer": {"vol": -10.0, "voices": 3, "gap": 0.06, "fallback": "shoot_default"},
	"shoot_magnet_cannon": {"vol": -6.0, "voices": 3, "fallback": "shoot_default"},
	"shoot_radiation_mortar": {"vol": -5.0, "voices": 3, "fallback": "shoot_default"},
	"shoot_bouncy_ball": {"vol": -7.0, "voices": 3, "fallback": "shoot_default"},
	"shoot_wave_cannon": {"vol": -4.0, "voices": 2},
	"alt_fire": {"vol": -4.0, "voices": 2, "fallback": "shoot_default"},
	"energy_empty": {"vol": -8.0, "voices": 1, "gap": 0.25, "fallback": "ui_error"},
	"ammo_empty": {"vol": -6.0, "voices": 1, "gap": 0.25, "fallback": "energy_empty"},  # wapen leeg en weg (7 dec (17))
	"ammo_pickup": {"vol": -6.0, "voices": 2, "fallback": "item_pickup"},  # munitie erbij (dubbel wapen)
	"emp_pulse": {"vol": -4.0, "voices": 2},           # EMP-puls (12 dec)
	"mine_drop": {"vol": -8.0, "voices": 3},           # mijnenlegger legt een mijn
	"cluster_split": {"vol": -6.0, "voices": 3, "fallback": "explosion_small"},  # clustermortier
	"mine_strong": {"vol": -2.0, "voices": 3, "fallback": "mine_explode"},
	"mine_push": {"vol": -4.0, "voices": 3, "fallback": "mine_explode"},
	"mine_flash": {"vol": -4.0, "voices": 3, "fallback": "mine_explode"},
	"mine_homing": {"vol": -4.0, "voices": 3, "fallback": "mine_explode"},
	"mine_emp": {"vol": -4.0, "voices": 3, "fallback": "emp_pulse"},
	"mine_black_hole": {"vol": -2.0, "voices": 2, "fallback": "mine_explode"},
	"boss_throw": {"vol": -8.0, "voices": 4},          # hippie gooit blikje/joint
	"boss_wheel_off": {"vol": -3.0, "voices": 2},      # wiel valt van de auto
	"boss_get_out": {"vol": -3.0, "voices": 1},        # hippie stapt uit
	"boss_sleep": {"vol": -6.0, "voices": 1},          # hippie valt in slaap
	"boss_death": {"vol": 0.0, "voices": 1},           # baas verslagen
	"candy_shoot": {"vol": -8.0, "voices": 3},         # snoepjes-miniboss schiet
	"candy_shout": {"vol": -4.0, "voices": 1},         # "You get in the bowl!"
	"skill_token": {"vol": -4.0, "voices": 1},         # skill token gebruikt
	"phase_jump": {"vol": -10.0, "voices": 4},         # phasing-unit springt
	"ice_block": {"vol": -10.0, "voices": 4},          # kou-unit legt een ijsblok (ronde 22)
	"ice_break": {"vol": -8.0, "voices": 4},           # ijsblok kapot
	"pulsar_pulse": {"vol": -9.0, "voices": 2},        # pulsar: elke halve draai een puls (ronde 23)
	# Bijzondere kamers (ronde 24): één geluid bij binnenkomen (magnetar ook elke 3 s zacht).
	"special_pulsar": {"vol": -8.0, "voices": 1},
	"special_magnetar": {"vol": -12.0, "voices": 1},
	"special_solar_flare": {"vol": -8.0, "voices": 1},
	"special_ring_planet": {"vol": -10.0, "voices": 1},
	"special_lagrange": {"vol": -10.0, "voices": 2},
	"special_supernova": {"vol": -10.0, "voices": 1},
	"special_dark_matter": {"vol": -8.0, "voices": 1},
	"flare_warning": {"vol": -6.0, "voices": 1},       # zonnevlam komt eraan
	"flare_wave": {"vol": -5.0, "voices": 1},          # hittegolf rolt door de kamer
	"wormhole_open": {"vol": -9.0, "voices": 1},       # wormhole-opening in de kamer (ronde 25)
	"wormhole_travel": {"vol": -5.0, "voices": 1},     # door de wormhole vliegen
	"reload_start": {"vol": -8.0, "voices": 2},    # herladen begint (12 dec)
	"reload_done": {"vol": -8.0, "voices": 2},     # herladen klaar
	"reload_perfect": {"vol": -6.0, "voices": 1},  # actief herladen: precies op tijd
	"reload_fail": {"vol": -8.0, "voices": 1},     # actief herladen: mis
	# --- Speler ---
	"player_hurt": {"vol": -3.0, "voices": 2, "gap": 0.08},
	"player_shield_hit": {"vol": -5.0, "voices": 2, "gap": 0.08, "fallback": "hit_shield"},
	"shield_down": {"voices": 1, "gap": 0.5},
	"shield_regen": {"vol": -8.0, "voices": 1, "gap": 0.5},
	"low_health": {"vol": -6.0, "voices": 1, "gap": 1.0},
	"player_death": {"voices": 1, "pitch": 0.0},
	"weapon_swap": {"vol": -8.0, "voices": 1, "fallback": "ui_click"},
	"module_swap": {"vol": -8.0, "voices": 1, "fallback": "ui_click"},
	"item_use": {"voices": 2},
	"item_throw": {"vol": -6.0, "voices": 2, "fallback": "item_use"},  # flitsgranaat/Event Horizon weggeschoten (7 dec)
	"magnet_pickup": {"vol": -4.0, "voices": 1, "fallback": "item_use"},  # magneet-item opgepakt (7 dec)
	"energy_harvest": {"vol": -8.0, "voices": 2, "gap": 0.1, "fallback": "ui_buy"},  # Energy-oogst: energy erbij (7 dec)
	"heat_burst": {"vol": -4.0, "voices": 2, "fallback": "explosion_small"},  # Heat build-up: salvo rondom (7 dec)
	# Elementreacties (7 dec (16)): één geluid per soort effect, "reaction_" + effect (ElementReactions.EFFECTS).
	"reaction_blind_area": {"vol": -6.0, "voices": 2, "fallback": "acid_hiss"},
	"reaction_explosion": {"vol": -4.0, "voices": 2, "fallback": "explosion_small"},
	"reaction_shield_break": {"vol": -6.0, "voices": 2, "fallback": "hit_shield"},
	"reaction_acid_cloud": {"vol": -6.0, "voices": 2, "fallback": "acid_hiss"},
	"reaction_vulnerable": {"vol": -6.0, "voices": 2, "fallback": "hit_armor"},
	"reaction_chain": {"vol": -6.0, "voices": 2, "fallback": "ion_zap"},
	"reaction_blind": {"vol": -8.0, "voices": 2, "fallback": "flashbang"},
	"reaction_pull": {"vol": -6.0, "voices": 2, "fallback": "push_hit"},
	"reaction_push": {"vol": -6.0, "voices": 2, "fallback": "push_hit"},
	"reaction_slow_field": {"vol": -8.0, "voices": 2, "fallback": "time_field_loop"},
	"time_field_loop": {"vol": -10.0, "voices": 2, "fallback": "ion_cloud_loop"},  # Tijddilatatie-veld (7 dec)
	"teleport_home": {"voices": 1, "pitch": 0.0},  # rode laarzen en de vloek: teleport
	"flashbang": {"voices": 1, "pitch": 0.0},  # flitsgranaat
	"cleanse": {"voices": 1, "pitch": 0.0},  # vloek opgeheven (Zuivering, fontein Engelenplaneet)
	"curse_beep": {"vol": -4.0, "voices": 1, "gap": 0.3, "pitch": 0.0},  # vloek Onrust: laatste seconden
	"decoy_drop": {"voices": 2, "gap": 0.2},  # lokdoel valt uit het schip (skill Lokdoel)
	"love_potion": {"voices": 1, "pitch": 0.0},  # liefdesdrankje: roze flits
	"bow_wave": {"vol": -6.0, "voices": 1, "gap": 0.25},  # boeggolf duwt vijanden opzij
	"grabber_grab": {"voices": 2},
	"grabber_throw": {"voices": 2},
	"dash": {"voices": 1},
	# --- Raken en ontploffen ---
	"hit_enemy": {"vol": -6.0, "voices": 6, "gap": 0.02, "pitch": 0.12},
	"hit_shield": {"vol": -8.0, "voices": 4, "gap": 0.03, "pitch": 0.08},
	"hit_armor": {"vol": -8.0, "voices": 4, "gap": 0.03, "fallback": "hit_shield"},
	"bullet_bounce": {"vol": -10.0, "voices": 4, "fallback": "hit_shield"},
	"explosion_small": {"vol": -3.0, "voices": 5, "gap": 0.02, "pitch": 0.1},
	"explosion_big": {"voices": 3, "pitch": 0.08},
	"enemy_death_light": {"vol": -4.0, "voices": 5, "fallback": "explosion_small", "pitch": 0.15},
	"enemy_death_medium": {"vol": -2.0, "voices": 4, "fallback": "explosion_small"},
	"enemy_death_heavy": {"voices": 3, "fallback": "explosion_big"},
	"factory_destroyed": {"voices": 2, "fallback": "explosion_big"},
	"rocket_launch": {"voices": 3, "fallback": "shoot_missile"},
	"rocket_explode": {"voices": 4, "fallback": "explosion_small"},
	"acid_hiss": {"vol": -10.0, "voices": 3, "gap": 0.1},
	"push_hit": {"vol": -8.0, "voices": 4, "fallback": "hit_enemy"},
	# --- Vijanden ---
	"scout_alarm": {"voices": 1, "gap": 1.0},  # speler gezien: kort piep-piep (6 dec (11))
	"faction_alert": {"vol": -8.0, "voices": 1, "gap": 1.5},  # vijandige factie gezien: één zachte ping
	"enemy_alert": {"vol": -6.0, "voices": 2, "gap": 0.3},
	"commando_charge": {"vol": -6.0, "voices": 2},
	"spore_swarm_loop": {"vol": -10.0, "voices": 3},
	# --- Loot, winkel en skill tree ---
	"loot_pickup": {"vol": -8.0, "voices": 4, "gap": 0.03, "pitch": 0.12},
	"loot_merge": {"vol": -24.0, "voices": 1, "gap": 0.35, "pitch": 0.15},  # heel subtiel (Daan, 7 dec)
	"weapon_pickup": {"voices": 2, "pitch": 0.0},
	"module_pickup": {"voices": 2, "fallback": "weapon_pickup", "pitch": 0.0},
	"item_pickup": {"voices": 2, "fallback": "weapon_pickup", "pitch": 0.0},
	"shop_buy": {"voices": 2, "fallback": "ui_buy", "pitch": 0.0},
	"shop_deny": {"voices": 1, "fallback": "ui_error", "pitch": 0.0},
	"skill_buy": {"voices": 2, "fallback": "ui_buy", "pitch": 0.0},
	# --- Wereld ---
	"room_cleared": {"vol": -4.0, "voices": 1, "pitch": 0.0},
	"room_enter": {"vol": -8.0, "voices": 1},
	"black_hole_loop": {"vol": -6.0, "voices": 2},
	"white_hole_loop": {"vol": -6.0, "voices": 2},
	"ion_cloud_loop": {"vol": -10.0, "voices": 2},
	"ion_zap": {"vol": -6.0, "voices": 3, "gap": 0.1},
	"asteroid_hit": {"vol": -8.0, "voices": 4, "fallback": "hit_enemy"},
	"asteroid_break": {"voices": 3, "fallback": "explosion_small"},
	"mine_beep": {"vol": -8.0, "voices": 3, "gap": 0.2},
	"mine_explode": {"voices": 3, "fallback": "explosion_small"},
	"wreck_hit": {"vol": -10.0, "voices": 3, "fallback": "hit_shield"},
	# Wild Aliens en asteroïden (ronde 27): kruipen in een rots, rots vol aliens breekt, samen aanvallen.
	"alien_hide": {"vol": -8.0, "voices": 2, "gap": 0.2},
	"alien_nest_burst": {"vol": -4.0, "voices": 2, "fallback": "asteroid_break"},
	"alien_swarm": {"vol": -6.0, "voices": 2, "gap": 1.0},
	# Konvooien (ronde 28): aankomst in de kamer, claxon als het konvooi wordt aangevallen.
	"convoy_arrive": {"vol": -8.0, "voices": 1, "gap": 2.0},
	"convoy_horn": {"vol": -6.0, "voices": 2, "gap": 1.5},
	# Glitch drive (ronde 29): sprong, mislukte sprong, aankomstschok (level 125).
	"glitch_jump": {"vol": -4.0, "voices": 1, "gap": 0.5},
	"glitch_fail": {"vol": -6.0, "voices": 1, "gap": 0.3},
	"glitch_shock": {"vol": -4.0, "voices": 1, "gap": 0.5},
	# Aegis (ronde 31): een schildje vangt een kogel, explosie of straal op.
	"aegis_block": {"vol": -6.0, "voices": 3, "gap": 0.05},
	"wreck_scan": {"vol": -8.0, "voices": 1, "gap": 0.5},
	# --- Ronde 34 (placeholders van Claude; Karel maakt de echte) ---
	"boss_phase": {"vol": -2.0, "voices": 1, "fallback": "boss_death"},         # eindbaas 4: nieuwe fase
	"world_grow": {"vol": -4.0, "voices": 1, "pitch": 0.0},                      # credits: "De wereld groeit..."
	"hq_hack_tick": {"vol": -8.0, "voices": 1, "gap": 0.3},                      # in de hackcirkel gevlogen
	"hq_hack_done": {"vol": -3.0, "voices": 1, "fallback": "ui_buy"},           # HQ gehackt
	"monolith_hum": {"vol": -8.0, "voices": 1, "gap": 1.0},                      # monoliet in de kamer
	"monolith_choose": {"vol": -3.0, "voices": 1, "fallback": "ui_buy"},        # gave gekozen
	"portal_enter": {"vol": -3.0, "voices": 1, "fallback": "glitch_jump"},      # portal-schip in
	"transmission": {"vol": -4.0, "voices": 1, "gap": 1.0, "pitch": 0.0},       # incoming transmission
	"event_success": {"vol": -3.0, "voices": 1, "fallback": "ui_buy", "pitch": 0.0},
	"event_fail": {"vol": -3.0, "voices": 1, "fallback": "ui_error", "pitch": 0.0},
	"singularity": {"vol": -5.0, "voices": 2, "gap": 0.1},                       # Heavy Rounds 100
	"drone_shot": {"vol": -12.0, "voices": 3, "gap": 0.05, "fallback": "shoot_default"},
	"unit_dodge": {"vol": -10.0, "voices": 2, "gap": 0.1, "fallback": "hit_armor"},  # factiebuff ontwijken
	"shoot_beehive": {"vol": -6.0, "voices": 2, "fallback": "shoot_default"},
	"shoot_ice_beam": {"vol": -10.0, "voices": 3, "gap": 0.06, "fallback": "shoot_laserbeam"},
	"shoot_drones": {"vol": -10.0, "voices": 2, "fallback": "drone_shot"},
	"shoot_maser": {"vol": -11.0, "voices": 3, "gap": 0.06, "fallback": "shoot_laserbeam"},  # Maser (ronde 36, idee Daan)
}
## Muziek: vol = dB-correctie, fallback = andere track als er (nog) geen bestand is, loop = herhalen.
const MUSIC := {
	"menu": {"vol": -6.0},
	"ambient_space": {"vol": -8.0},
	"combat": {"vol": -6.0, "fallback": "ambient_space"},
	"shop": {"vol": -8.0, "fallback": "ambient_space"},
	"safe_room": {"vol": -8.0, "fallback": "ambient_space"},
	"front": {"vol": -6.0, "fallback": "ambient_space"},
	"boss": {"vol": -4.0, "fallback": "ambient_space"},
	"game_over": {"vol": -4.0, "loop": false},
	"run_start": {"vol": -4.0, "loop": false},
	"victory": {"vol": -4.0, "loop": false, "fallback": "run_start"},  # eindbaas verslagen (12 dec)
	"credits": {"vol": -6.0, "fallback": "menu"},  # credits na een baas (ronde 34)
}

var _streams: Dictionary = {}       # id -> Array van AudioStreams (leeg = niets gevonden)
var _last_start: Dictionary = {}    # id -> Time.get_ticks_msec() van de laatste start
var _warned: Dictionary = {}        # id -> true (waarschuwing al gegeven)
var _world: Array[AudioStreamPlayer2D] = []
var _world_ids: PackedStringArray = PackedStringArray()
var _world_started: PackedInt64Array = PackedInt64Array()
var _ui: Array[AudioStreamPlayer] = []
var _ui_ids: PackedStringArray = PackedStringArray()
var _ui_started: PackedInt64Array = PackedInt64Array()
var _music_a: AudioStreamPlayer = null
var _music_b: AudioStreamPlayer = null
var _music_id: String = ""
var _music_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var world_root := Node.new()
	world_root.name = "World"
	world_root.process_mode = Node.PROCESS_MODE_PAUSABLE  # wereldgeluiden pauzeren mee
	add_child(world_root)
	for i in WORLD_VOICES:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = MAX_DISTANCE
		p.attenuation = ATTENUATION
		world_root.add_child(p)
		_world.append(p)
		_world_ids.append("")
		_world_started.append(0)
	for i in UI_VOICES:
		var u := AudioStreamPlayer.new()
		add_child(u)
		_ui.append(u)
		_ui_ids.append("")
		_ui_started.append(0)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music_a)
	add_child(_music_b)
	# Alle knoppen in het spel krijgen vanzelf een klik- en hover-geluid. Een knop zonder geluid:
	# knop.set_meta("no_sfx", true) vóór hij in de boom komt.
	get_tree().node_added.connect(_on_node_added)


# --- Effecten ---------------------------------------------------------------------------------

## Geluid in de wereld op een positie. vol_db en pitch_mult komen bovenop CATALOG.
func play(id: String, at: Vector2, vol_db: float = 0.0, pitch_mult: float = 1.0) -> void:
	var info: Dictionary = _info(id)
	if info.is_empty() or not _gap_ok(id, info):
		return
	if not _in_earshot(at):
		return
	var stream: AudioStream = _pick_stream(id, info)
	if stream == null:
		return
	var slot: int = _free_slot(_world_ids, _world_started, _world, id, int(info["voices"]))
	if slot < 0:
		return
	var p: AudioStreamPlayer2D = _world[slot]
	p.stop()
	p.stream = stream
	p.bus = _bus("SFX")
	p.volume_db = float(info["vol"]) + vol_db
	p.pitch_scale = _pitch(info, pitch_mult)
	p.global_position = at
	p.play()
	_world_ids[slot] = id
	_world_started[slot] = Time.get_ticks_msec()
	_last_start[id] = _world_started[slot]


## Geluid zonder positie (menu's, HUD, skill tree). Speelt ook tijdens de pauze.
func play_ui(id: String, vol_db: float = 0.0, pitch_mult: float = 1.0) -> void:
	var info: Dictionary = _info(id)
	if info.is_empty() or not _gap_ok(id, info):
		return
	var stream: AudioStream = _pick_stream(id, info)
	if stream == null:
		return
	var slot: int = _free_slot(_ui_ids, _ui_started, _ui, id, int(info["voices"]))
	if slot < 0:
		return
	var u: AudioStreamPlayer = _ui[slot]
	u.stop()
	u.stream = stream
	u.bus = _bus("SFX")
	u.volume_db = float(info["vol"]) + vol_db
	u.pitch_scale = _pitch(info, pitch_mult)
	u.play()
	_ui_ids[slot] = id
	_ui_started[slot] = Time.get_ticks_msec()
	_last_start[id] = _ui_started[slot]


## Doorlopend geluid (zwart gat, ionenwolk, zwerm) dat aan owner vastzit en met owner verdwijnt.
## Geeft de speler terug (of null als er geen bestand is), zodat je hem zelf kunt stoppen.
func attach_loop(id: String, owner_node: Node2D, vol_db: float = 0.0) -> AudioStreamPlayer2D:
	if not is_instance_valid(owner_node):
		return null
	var info: Dictionary = _info(id)
	if info.is_empty():
		return null
	var stream: AudioStream = _pick_stream(id, info)
	if stream == null:
		return null
	stream = stream.duplicate() as AudioStream  # eigen kopie: loop aanzetten zonder het gedeelde bestand te wijzigen
	_set_loop(stream, true)
	var p := AudioStreamPlayer2D.new()
	p.name = "Loop_" + id
	p.stream = stream
	p.bus = _bus("SFX")
	p.volume_db = float(info["vol"]) + vol_db
	p.max_distance = MAX_DISTANCE
	p.attenuation = ATTENUATION
	p.autoplay = true
	owner_node.add_child(p)
	return p


# --- Muziek -----------------------------------------------------------------------------------

## Start een track met crossfade. Speelt dezelfde track (of hetzelfde bestand via fallback) al, dan
## loopt hij gewoon door (bijvoorbeeld van kamer naar kamer).
func play_music(id: String, fade: float = MUSIC_FADE) -> void:
	if not MUSIC.has(id):
		_warn_once("music:" + id, "Sfx: onbekende muziek '%s' (staat niet in MUSIC)." % id)
		return
	var resolved: String = _resolve_music(id)
	if resolved == "":
		return
	if resolved == _music_id and _music_a.playing:
		return
	var stream: AudioStream = (_streams["music:" + resolved] as Array)[0]
	stream = stream.duplicate() as AudioStream
	_set_loop(stream, bool(MUSIC[resolved].get("loop", true)))
	var target_db: float = float(MUSIC[resolved].get("vol", 0.0))
	# Wissel: de oude track (a) wordt b en fadet uit, de nieuwe wordt a en fadet in.
	var old: AudioStreamPlayer = _music_a
	_music_a = _music_b
	_music_b = old
	_music_a.stream = stream
	_music_a.bus = _bus("Music")
	_music_a.volume_db = -60.0 if fade > 0.0 else target_db
	_music_a.play()
	_music_id = resolved
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if fade <= 0.0:
		_music_b.stop()
		return
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(_music_a, "volume_db", target_db, fade)
	if _music_b.playing:
		_music_tween.tween_property(_music_b, "volume_db", -60.0, fade)
		_music_tween.chain().tween_callback(_music_b.stop)


func stop_music(fade: float = MUSIC_FADE) -> void:
	_music_id = ""
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if fade <= 0.0 or not _music_a.playing:
		_music_a.stop()
		_music_b.stop()
		return
	_music_tween = create_tween()
	_music_tween.tween_property(_music_a, "volume_db", -60.0, fade)
	_music_tween.tween_callback(_music_a.stop)
	_music_b.stop()


# --- Intern -----------------------------------------------------------------------------------

func _info(id: String) -> Dictionary:
	if not CATALOG.has(id):
		_warn_once(id, "Sfx: onbekend geluid '%s' (staat niet in CATALOG in Systems/sfx.gd)." % id)
		return {}
	var info: Dictionary = DEFAULT.duplicate()
	info.merge(CATALOG[id], true)
	return info


func _gap_ok(id: String, info: Dictionary) -> bool:
	var last: int = int(_last_start.get(id, -100000))
	return Time.get_ticks_msec() - last >= int(float(info["gap"]) * 1000.0)


## Buiten gehoorsafstand van de camera? Dan niet starten (scheelt stemmen en rekenwerk).
func _in_earshot(at: Vector2) -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return true
	var cam: Camera2D = vp.get_camera_2d()
	if cam == null:
		return true
	return cam.get_screen_center_position().distance_to(at) <= MAX_DISTANCE


func _pitch(info: Dictionary, pitch_mult: float) -> float:
	var spread: float = clampf(float(info["pitch"]), 0.0, 0.5)
	return clampf(pitch_mult * (1.0 + randf_range(-spread, spread)), 0.25, 4.0)


## Vrije speler zoeken. Zit dit id al op zijn maximum, dan het oudste exemplaar van dit id hergebruiken
## (ook als er 0 vrij zijn: zo kapt een snel wapen zichzelf af en niet een ontploffing).
func _free_slot(ids: PackedStringArray, started: PackedInt64Array, players: Array, id: String, voices: int) -> int:
	var same_count: int = 0
	var oldest_same: int = -1
	var free_slot: int = -1
	var oldest_any: int = -1
	for i in players.size():
		var busy: bool = players[i].playing
		if not busy:
			if free_slot < 0:
				free_slot = i
			continue
		if ids[i] == id:
			same_count += 1
			if oldest_same < 0 or started[i] < started[oldest_same]:
				oldest_same = i
		if oldest_any < 0 or started[i] < started[oldest_any]:
			oldest_any = i
	if same_count >= maxi(1, voices):
		return oldest_same
	if free_slot >= 0:
		return free_slot
	return oldest_any


func _pick_stream(id: String, info: Dictionary) -> AudioStream:
	var list: Array = _find_streams(id, SFX_FOLDERS)
	var fb: String = str(info.get("fallback", ""))
	var depth: int = 0
	while list.is_empty() and fb != "" and depth < 4:  # fallback-keten, nooit eindeloos
		list = _find_streams(fb, SFX_FOLDERS)
		fb = str(CATALOG.get(fb, {}).get("fallback", ""))
		depth += 1
	if list.is_empty():
		_warn_once("file:" + id, "Sfx: nog geen bestand voor '%s' (en geen fallback). Er klinkt niets." % id)
		return null
	return list[randi() % list.size()]


func _find_streams(id: String, folders: Array) -> Array:
	if _streams.has(id):
		return _streams[id]
	var found: Array = []
	for folder in folders:
		var single: AudioStream = _load_first(str(folder) + id)
		if single != null:
			found.append(single)
			break
		for n in range(1, MAX_VARIANTS + 1):
			var variant: AudioStream = _load_first("%s%s_%d" % [folder, id, n])
			if variant != null:
				found.append(variant)
		if not found.is_empty():
			break
	_streams[id] = found
	return found


func _load_first(base_path: String) -> AudioStream:
	for ext in EXTENSIONS:
		var path: String = "%s.%s" % [base_path, ext]
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStream:
				return res
	return null


func _resolve_music(id: String) -> String:
	var current: String = id
	for i in 5:
		if _streams.has("music:" + current) and not (_streams["music:" + current] as Array).is_empty():
			return current
		var found: Array = []
		for folder in MUSIC_FOLDERS:
			var s: AudioStream = _load_first(str(folder) + current)
			if s != null:
				found.append(s)
				break
		_streams["music:" + current] = found
		if not found.is_empty():
			return current
		var fb: String = str(MUSIC.get(current, {}).get("fallback", ""))
		if fb == "" or not MUSIC.has(fb):
			break
		current = fb
	_warn_once("music-file:" + id, "Sfx: nog geen muziekbestand voor '%s'." % id)
	return ""


func _set_loop(stream: AudioStream, looping: bool) -> void:
	if stream is AudioStreamOggVorbis:
		var ogg := stream as AudioStreamOggVorbis
		ogg.loop = looping
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if looping:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	elif stream is AudioStreamMP3:
		var mp3 := stream as AudioStreamMP3
		mp3.loop = looping


func _bus(bus_name: String) -> StringName:
	return StringName(bus_name) if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"


func _warn_once(key: String, text: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(text)


# --- Knoppen ----------------------------------------------------------------------------------

func _on_node_added(node: Node) -> void:
	if not (node is BaseButton) or node.has_meta("no_sfx"):
		return
	var button := node as BaseButton
	var first_time: bool = not button.has_meta("sfx_added_ms")
	button.set_meta("sfx_added_ms", Time.get_ticks_msec())
	if not first_time:
		return  # opnieuw in de boom gezet (verplaatst): signalen zitten er al aan
	button.pressed.connect(_on_button_pressed)
	button.focus_entered.connect(_on_button_hover.bind(button))
	button.mouse_entered.connect(_on_button_hover.bind(button))


func _on_button_pressed() -> void:
	play_ui("ui_click")


func _on_button_hover(button: BaseButton) -> void:
	# Niet bij de automatische focus als een menu net opent (anders tikt elk menu bij het openen).
	if not is_instance_valid(button) or button.disabled:
		return
	if Time.get_ticks_msec() - int(button.get_meta("sfx_added_ms", 0)) < 300:
		return
	play_ui("ui_hover")
