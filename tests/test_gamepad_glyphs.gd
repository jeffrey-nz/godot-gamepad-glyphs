extends "res://tests/test_case.gd"
## GamepadKind and GamepadGlyph: the family from real pads' names and GUIDs, Nintendo's swapped letters,
## whose hands are on the game (and the dead zones that keep the hints from flickering), hot-plug, the
## {TOKEN} text, and a glyph's rects through a painter.


func run() -> void:
	var F := GamepadKind.Family
	GamepadKind.reset()

	section("the family from real pads' names (Input.get_joy_name, SDL's mapping names)")
	for n: String in ["XInput Controller", "Xbox One Controller", "Xbox Series Controller", "Xbox 360 Controller",
			"Steam Deck Controller", "Steam Virtual Gamepad", "8BitDo Ultimate Controller", "Logitech Dual Action",
			"Xbox Wireless Controller", "Xbox Elite Wireless Controller"]:
		eq(GamepadKind.family_of_name(n), F.XBOX, "%s: Xbox" % n)
	for n: String in ["PS5 Controller", "PS4 Controller", "DualSense Wireless Controller", "Sony DualShock 4",
			"Wireless Controller", "PlayStation 3 Controller"]:
		eq(GamepadKind.family_of_name(n), F.PLAY_STATION, "%s: PlayStation" % n)
	for n: String in ["Nintendo Switch Pro Controller", "Switch Pro Controller", "Joy-Con (L/R)", "Nintendo Switch Joy-Con (R)"]:
		eq(GamepadKind.family_of_name(n), F.NINTENDO, "%s: Nintendo" % n)
	eq(GamepadKind.family_of_name(""), F.KEYBOARD, "no name: says nothing (KEYBOARD)")

	section("the family from the GUID's maker, when the name says nothing")
	eq(GamepadKind.family_of_guid("030000004c050000e60c000000006800"), F.PLAY_STATION, "Sony's 054c: PlayStation")
	eq(GamepadKind.family_of_guid("030000007e0500000920000000006800"), F.NINTENDO, "Nintendo's 057e: Nintendo")
	eq(GamepadKind.family_of_guid("030000005e0400008e02000000007200"), F.KEYBOARD, "Microsoft's 045e: says nothing")
	eq(GamepadKind.family_of_guid("0300fa675e040000ff02000000007801"), F.KEYBOARD, "an Xbox One pad seen through XInput: nothing")
	eq(GamepadKind.family_of_guid("abc"), F.KEYBOARD, "too short: nothing")
	GamepadKind.test_pads = [0, 1, 2]
	GamepadKind.test_names = {0: "Generic USB Joystick", 1: "XInput Controller", 2: "PS5 Controller"}
	GamepadKind.test_guids = {0: "030000004c050000e60c000000006800", 1: "030000005e0400008e02000000007200", 2: ""}
	eq(GamepadKind.family_of_device(0), F.PLAY_STATION, "a pad named nothing useful, made by Sony: PlayStation")
	eq(GamepadKind.family_of_device(1), F.XBOX, "XInput by Microsoft: Xbox")
	eq(GamepadKind.family_of_device(2), F.PLAY_STATION, "the name decides before the GUID")
	eq(GamepadKind.family_of_device(-1), F.XBOX, "no pad at all: Xbox")

	section("labels: a place's name on each family's pad")
	var said := {}
	for f: int in [F.XBOX, F.PLAY_STATION, F.NINTENDO]:
		var row: Array[String] = []
		for t: String in GamepadKind.TOKENS:
			row.append(GamepadKind.label(t, f))
		said[f] = " ".join(row)
	eq(said[F.XBOX], "A B X Y LB RB LT RT LS RS DPAD Start View Guide", "Xbox")
	eq(said[F.PLAY_STATION], "Cross Circle Square Triangle L1 R1 L2 R2 LS RS DPAD Options Create PS", "PlayStation")
	eq(said[F.NINTENDO], "B A Y X L R ZL ZR LS RS DPAD + Minus Home", "Nintendo: A and B swap places, and X and Y")
	eq(GamepadKind.label("A", F.KEYBOARD), "A", "KEYBOARD labels as Xbox")
	eq(GamepadKind.token_of(JOY_BUTTON_A), "A", "JOY_BUTTON_A is the bottom place, token A")
	eq(GamepadKind.token_of(JOY_BUTTON_RIGHT_SHOULDER), "RB", "the right bumper")
	eq(GamepadKind.token_of(GamepadKind.RT), "RT", "a trigger by its id")
	eq(GamepadKind.token_of(JOY_BUTTON_DPAD_LEFT), "DPAD", "every D-pad direction is the D-pad")
	eq(GamepadKind.token_of(JOY_BUTTON_GUIDE), "GUIDE", "the middle button has a token")
	eq(GamepadKind.place("GUIDE"), -1, "the middle button is not a face button")
	eq(GamepadKind.token_of(-1), "", "unknown buttons have no token")
	eq(GamepadKind.label("GUIDE", F.KEYBOARD), "Guide", "KEYBOARD labels Guide as Xbox")

	section("whose hands: the last device used")
	GamepadKind.reset()
	var flips: Array[bool] = []
	var on_flip := func(pad: bool) -> void: flips.append(pad)
	GamepadKind.events.hands_changed.connect(on_flip)
	GamepadKind.test_pads = [0, 1]
	GamepadKind.test_names = {0: "Steam Deck Controller", 1: "PS5 Controller"}
	eq(GamepadKind.family_now(), F.KEYBOARD, "nothing used yet: the keys' hints")
	GamepadKind.note(_axis(1, JOY_AXIS_LEFT_X, 0.3))
	check(not GamepadKind.pad_last, "a stick resting off centre (0.3) changes nothing")
	GamepadKind.note(_axis(1, JOY_AXIS_LEFT_X, 0.8), 2.0)
	check(GamepadKind.pad_last and GamepadKind.pad_device == 1, "a stick past its dead zone: pad 1's hands")
	eq(GamepadKind.hands_at, 2.0, "  and when, on the game's clock")
	eq(GamepadKind.family_now(), F.PLAY_STATION, "  in pad 1's family, not the first pad's")
	GamepadKind.note(_motion(Vector2(5, 0)))
	check(GamepadKind.pad_last, "a mouse nudged 5 px keeps the pad's")
	GamepadKind.note(_motion(Vector2(8, 0)))
	check(not GamepadKind.pad_last, "  13 px in all: the mouse's")
	GamepadKind.note(_button(0, JOY_BUTTON_A, true))
	check(GamepadKind.pad_last and GamepadKind.pad_device == 0, "a button on pad 0: the pad's again, pad 0")
	eq(GamepadKind.family_now(), F.XBOX, "  a Steam Deck: Xbox")
	GamepadKind.note(_button(0, JOY_BUTTON_A, false))
	check(GamepadKind.pad_last, "a release says nothing")
	var k := InputEventKey.new()
	k.keycode = KEY_W
	k.pressed = true
	GamepadKind.note(k)
	check(not GamepadKind.pad_last, "a key: the keys' again")
	GamepadKind.note(_button(1, JOY_BUTTON_B, true))
	GamepadKind.note(_click(Vector2(4, 4)))
	check(not GamepadKind.pad_last, "a click: the keys' again")
	GamepadKind.note(_button(1, JOY_BUTTON_B, true))
	GamepadKind.note(_touch(Vector2(4, 4)))
	check(not GamepadKind.pad_last, "a touch: the keys' again")
	eq(flips, [true, false, true, false, true, false, true, false] as Array[bool], "hands_changed once per change, never for nothing")
	GamepadKind.events.hands_changed.disconnect(on_flip)
	GamepadKind.note(_button(1, JOY_BUTTON_B, true))
	GamepadKind.test_pads = [0]
	GamepadKind.test_names = {0: "Nintendo Switch Pro Controller"}
	eq(GamepadKind.family_now(), F.NINTENDO, "the last pad gone: the first one plugged in")
	GamepadKind.forced_family = F.PLAY_STATION
	eq(GamepadKind.family_now(), F.PLAY_STATION, "forced_family overrides")
	eq(GamepadKind.family_of_device(0), F.PLAY_STATION, "  for every pad")
	GamepadKind.forced_family = -1
	eq(GamepadKind.glyph_family(F.KEYBOARD), F.XBOX, "glyphs for KEYBOARD are drawn as Xbox's")

	section("hot-plug")
	var plugged: Array[String] = []
	var on_in := func(d: int) -> void: plugged.append("in %d" % d)
	var on_out := func(d: int) -> void: plugged.append("out %d" % d)
	GamepadKind.events.connected.connect(on_in)
	GamepadKind.events.disconnected.connect(on_out)
	GamepadKind.watch()
	GamepadKind.watch()
	Input.joy_connection_changed.emit(3, true)
	Input.joy_connection_changed.emit(3, false)
	eq(plugged, ["in 3", "out 3"] as Array[String], "Input's joy_connection_changed reaches events, once however often watch() runs")
	GamepadKind.events.connected.disconnect(on_in)
	GamepadKind.events.disconnected.disconnect(on_out)

	section("token text")
	check(GamepadGlyph.is_token("{GUIDE}"), "Guide is a token")
	eq(GamepadGlyph.words("Press {GUIDE}.", F.XBOX), "Press Guide.", "Guide: Xbox")
	eq(GamepadGlyph.words("Press {GUIDE}.", F.PLAY_STATION), "Press PS.", "Guide: PlayStation")
	eq(GamepadGlyph.words("Press {GUIDE}.", F.NINTENDO), "Press Home.", "Guide: Nintendo")
	eq(GamepadGlyph.pieces("Hit {GUIDE}."), [{"words": "Hit"}, {"token": "GUIDE", "tail": "."}]
			as Array[Dictionary], "Guide is laid out as a glyph with punctuation")
	check(GamepadGlyph.is_token("{A}") and GamepadGlyph.is_token("{DPAD}"), "{A} and {DPAD} are tokens")
	check(not GamepadGlyph.is_token("{Q}") and not GamepadGlyph.is_token("A") and not GamepadGlyph.is_token("{}"), "{Q}, A and {} are not")
	eq(GamepadGlyph.words("Press {A}, then {LS} or {DPAD}", F.XBOX), "Press A, then the left stick or the D-pad", "words: Xbox")
	eq(GamepadGlyph.words("{A} {B} {LB} {RT} {START}", F.PLAY_STATION), "Cross Circle L1 R2 Options", "words: PlayStation")
	eq(GamepadGlyph.words("{A} {B} {LB} {RT} {START}", F.NINTENDO), "B A L ZR +", "words: Nintendo")
	eq(GamepadGlyph.pieces("Press {A}. to {Q} go ↓, now", ["↓"]), [{"words": "Press"}, {"token": "A", "tail": "."},
			{"words": "to {Q} go"}, {"icon": "↓", "tail": ","}, {"words": "now"}] as Array[Dictionary], "pieces: words, a token and its stop, an unknown token as words, an icon")
	check(GamepadGlyph.special("{A}") and GamepadGlyph.special("go ↓", ["↓"]) and not GamepadGlyph.special("go"), "special: a token or an icon")
	var hooks := {
		"words": func(s: String, _x: float) -> float: return 10.0 * s.length(),
		"token": func(tok: String, _x: float) -> float: return GamepadGlyph.size_of(tok).x,
		"tail": func(s: String, _x: float) -> float: return 3.0 * s.length(),
	}
	# "Hit" 30 + gap 4; {A} 18, "." 3 + 1, gap 4; "now" 30: 30+4+18+4+4+30 = 90 from x 10.
	eq(GamepadGlyph.lay("Hit {A}. now", 10.0, hooks), 100.0, "lay: each piece's width, a gap between, the stop right after the glyph")
	eq(GamepadGlyph.lay("", 10.0, hooks), 10.0, "lay: nothing ends where it began")

	section("the glyphs")
	eq(GamepadGlyph.size_of("A"), Vector2(18, 18), "a face button: 9 cells a side at 2 px a cell")
	eq(GamepadGlyph.size_of("LB"), Vector2(26, 16), "a bumper: 13 x 8")
	eq(GamepadGlyph.fit_cell("A", Vector2(40, 40)), 4.0, "fit_cell: 40 px holds 9 cells at 4")
	eq(GamepadGlyph.fit_cell("A", Vector2(10, 10)), 2.0, "  never under one art pixel")
	var fills: Array = []
	var labels: Array = []
	var painter := {"fill": func(r: Rect2, c: Color) -> void: fills.append([r, c]),
			"label": func(b: Rect2, s: String, c: Color) -> void: labels.append([b, s, c])}
	var r := GamepadGlyph.paint("A", Vector2(11, 7), painter, 2.0, false, F.XBOX)
	eq(r, Rect2(12, 8, 18, 18), "paint: snapped to whole art pixels, its rect returned")
	eq(fills.size(), 25, "ROUND is 25 runs of one colour")
	var pal := GamepadGlyph.PALETTE
	check(fills.any(func(f: Array) -> bool: return f[1] == pal["a"]), "an Xbox A in its green")
	eq(labels, [[Rect2(12, 10, 18, 12), "A", pal["light"]]], "  its letter above its foot, light ink")
	fills.clear()
	labels.clear()
	GamepadGlyph.paint("A", Vector2.ZERO, painter, 2.0, false, F.NINTENDO)
	eq(labels[0][1], "B", "a Nintendo pad's bottom button says B")
	check(not fills.any(func(f: Array) -> bool: return f[1] == pal["a"]), "  on a dark face")
	fills.clear()
	labels.clear()
	GamepadGlyph.paint("A", Vector2.ZERO, painter, 2.0, false, F.PLAY_STATION)
	check(labels.is_empty() and fills.any(func(f: Array) -> bool: return f[1] == pal["cross"]), "a PlayStation bottom button: the cross, no letter")
	fills.clear()
	GamepadGlyph.paint("Y", Vector2.ZERO, painter, 2.0, true, F.XBOX)
	eq(fills[0][0].position.y, 2.0, "held: one cell lower")
	check(fills.any(func(f: Array) -> bool: return f[1] == pal["y"].lightened(0.25)), "  its face lit")
	eq(GamepadGlyph.shape("START", F.PLAY_STATION), GamepadGlyph.OPTIONS, "Start is Options' pill on PlayStation")
	eq(GamepadGlyph.shape("BACK", F.NINTENDO), GamepadGlyph.MINUS, "Back is Nintendo's minus")
	section("the guide glyph")
	var house := [
		"..ooooo..",
		".oh####o.",
		"oh##l###o",
		"o##lll##o",
		"o#lllll#o",
		"o##l#l##o",
		"o##l#l##o",
		".ossssso.",
		"..ooooo..",
	]
	for family: int in [F.XBOX, F.PLAY_STATION, F.NINTENDO]:
		eq(GamepadGlyph.shape("GUIDE", family), house if family == F.NINTENDO else GamepadGlyph.ROUND,
				"Guide shape: a house for Nintendo, a plain disc otherwise (%s)" % family)
		eq(GamepadGlyph.size_of("GUIDE", family), Vector2(18, 18), "Guide fits a 9x9 grid")
		eq(GamepadGlyph.mark("GUIDE", family), [], "no maker's mark")
		eq(GamepadGlyph.letter("GUIDE", family)[0], "", "no lettering")
		for held: bool in [false, true]:
			fills.clear()
			labels.clear()
			var rect := GamepadGlyph.paint("GUIDE", Vector2(10, 4), painter, 2.0, held, family)
			eq(rect, Rect2(10, 6 if held else 4, 18, 18), "Guide paint returns its snapped, held or resting rect")
			check(not fills.is_empty() and fills.all(func(fill: Array) -> bool: return rect.encloses(fill[0])),
					"all Guide cells stay inside the returned rect")
			check(labels.is_empty(), "Guide draws no label")
			eq(fills.any(func(fill: Array) -> bool: return fill[1] == pal["cap"]), family == F.NINTENDO,
					"only Nintendo has a house drawn with the cap colour")
			check(fills.any(func(fill: Array) -> bool: return fill[1] == (pal["body"].lightened(0.25) if held else pal["body"])),
					"Guide uses the neutral body colour, lit while held")
	GamepadKind.reset()
	finished = true


static func _axis(dev: int, a: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = dev
	e.axis = a
	e.axis_value = v
	return e


static func _button(dev: int, b: JoyButton, down: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = dev
	e.button_index = b
	e.pressed = down
	return e


static func _motion(rel: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = rel
	return e


static func _click(at: Vector2) -> InputEventMouseButton:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.position = at
	m.global_position = at
	m.pressed = true
	return m


static func _touch(at: Vector2) -> InputEventScreenTouch:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = at
	t.pressed = true
	return t
