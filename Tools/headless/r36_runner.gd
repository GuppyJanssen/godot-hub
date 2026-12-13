extends Node
# Rooktest ronde 36: Bestiary-plaatjes en wapen-animaties, Maser-factor, fabriek-verhouding.
var _state: int = 0
var _hold: float = 0.0
var _b: Bestiary = null

func _process(d: float) -> void:
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			_b = Bestiary.open(get_tree().root)
			_hold = 0.3
			_state = 1
		1:
			var shown: Dictionary = {}
			for t in Bestiary.TABS:
				_b._tab = t[0]
				_b._ids = _b._entries(t[0])
				var with_pic: int = 0
				for id in _b._ids:
					_b._show_picture(str(id))
					if _b._preview.visible:
						with_pic += 1
				shown[t[0]] = "%d/%d" % [with_pic, _b._ids.size()]
			print("BESTIARY plaatjes per tab ", shown)
			_b._tab = "weapon"
			_b._show_picture("weapon_shotgun")
			_hold = 1.0
			_state = 2
		2:
			print("SALVO shotgun kogels in beeld ", _b._preview._bullets.size())
			_b._show_picture("weapon_maser")
			print("MASER rij ", Ssot.has_row("weapon_maser"), " vs_neutral ", RowSettings.number("weapon_maser", "vs_neutral", 1.0))
			get_tree().quit()
