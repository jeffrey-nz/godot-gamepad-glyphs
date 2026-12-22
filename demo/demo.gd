extends Control
## The prompts for the connected pad, drawn with GamepadGlyph and the default theme font.
## Tab cycles the family (auto, Xbox, PlayStation, Nintendo). A button held on a pad is drawn pressed in.

const HINT := "Press {A} to jump, {LS} or {DPAD} to move. {START}: pause"
const INK := Color("#F2EEE4")
const DIM := Color("#A8A296")
const BACK := Color("#24211F")
const FAMILY_NAMES := ["Keyboard", "Xbox", "PlayStation", "Nintendo"]

var _font: Font
var _held := {}          # token -> true while its button is down
var _painter: Dictionary


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_painter = {
		"fill": func(r: Rect2, c: Color) -> void: draw_rect(r, c),
		"label": func(box: Rect2, text: String, ink: Color) -> void:
			var fs := maxi(8, int(box.size.y * 0.9))
			var y := box.position.y + (box.size.y + _font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
			draw_string(_font, Vector2(box.position.x, y), text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, fs, ink),
	}
	GamepadKind.watch()
	GamepadKind.events.connected.connect(func(_dev: int) -> void: queue_redraw())
	GamepadKind.events.disconnected.connect(func(_dev: int) -> void: queue_redraw())
	GamepadKind.events.hands_changed.connect(func(_pad: bool) -> void: queue_redraw())


func _input(event: InputEvent) -> void:
	GamepadKind.note(event)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		GamepadKind.forced_family = GamepadKind.Family.XBOX if GamepadKind.forced_family < 0 \
				else (GamepadKind.forced_family + 1 if GamepadKind.forced_family < GamepadKind.Family.NINTENDO else -1)
	elif event is InputEventJoypadButton:
		_hold(GamepadKind.token_of(event.button_index), event.pressed)
	elif event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_TRIGGER_LEFT:
			_hold("LT", event.axis_value >= GamepadKind.STICK_DEAD)
		elif event.axis == JOY_AXIS_TRIGGER_RIGHT:
			_hold("RT", event.axis_value >= GamepadKind.STICK_DEAD)
	queue_redraw()


func _hold(tok: String, down: bool) -> void:
	if tok == "":
		return
	if down:
		_held[tok] = true
	else:
		_held.erase(tok)


## The family to draw: the forced one, else the last pad's, else the first pad's, else Xbox.
func _family() -> int:
	var pads := GamepadKind.connected()
	var dev := GamepadKind.pad_device
	if not pads.has(dev):
		dev = pads[0] if not pads.is_empty() else -1
	return GamepadKind.family_of_device(dev)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var fam := _family()
	var pads := GamepadKind.connected()
	var who := "no pad connected" if pads.is_empty() else ", ".join(pads.map(
			func(d: int) -> String: return "%d: %s" % [d, GamepadKind.name_of_device(d)]))
	_text("Family: %s (%s)    Tab: next family" % [FAMILY_NAMES[fam],
			"forced" if GamepadKind.forced_family >= 0 else "detected"], Vector2(32, 44), 20, INK)
	_text("Pads: %s    Last used: %s" % [who, "a pad" if GamepadKind.pad_last else "keyboard, mouse or touch"],
			Vector2(32, 72), 14, DIM)

	# Every token at four canvas pixels a cell, its name on this family's pad underneath.
	var x := 32.0
	for tok: String in GamepadKind.TOKENS:
		var sz := GamepadGlyph.size_of(tok, fam, 4.0)
		var col := maxf(sz.x, 60.0)
		GamepadGlyph.paint(tok, Vector2(x + (col - sz.x) * 0.5, 120.0 + (36.0 - sz.y) * 0.5), _painter, 4.0,
				_held.has(tok), fam)
		draw_string(_font, Vector2(x, 190.0), GamepadKind.label(tok, fam), HORIZONTAL_ALIGNMENT_CENTER, col, 12, DIM)
		x += col + 8.0

	# One line laid out with glyphs, then the same hint as words (what text that wraps would say).
	var base := 280.0
	var words := func(s: String, at: float) -> float: return _text(s, Vector2(at, base), 16, INK)
	var token := func(tok: String, at: float) -> float:
		return GamepadGlyph.paint(tok, Vector2(at, base - 15.0), _painter, 2.0, _held.has(tok), fam).size.x
	GamepadGlyph.lay(HINT, 32.0, {"words": words, "token": token, "tail": words})
	_text(GamepadGlyph.words(HINT, fam), Vector2(32, 330), 16, DIM)


func _text(s: String, at: Vector2, fs: int, ink: Color) -> float:
	draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, ink)
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
