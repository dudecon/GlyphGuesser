extends Control

## Playable lab port of Reference/glyphguesser.py. Schematic terminal, no extra art.

const MonoLog = preload("res://lab/mono_log.gd")
const Solver = preload("res://lab/glyph_solver.gd")

## Text area fits this many cells, plus a few pixels and the scrollbar.
const _COLUMNS := 64
const _SLACK := 6.0
const _COMMANDS := "%#@$!~+*^=>?&<"

var session
var log: Control
var entry
var input: LineEdit
var solver
var _auto_debt := 0.0
var _auto_blind := false
var _blind_rng := RandomNumberGenerator.new()
var _hold_input := false


func _ready() -> void:
	session = load("res://lab/glyph_session.gd").new()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := Color(0.07, 0.08, 0.07)
	var fg := Color(0.86, 0.91, 0.78)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Courier New", "monospace"])
	font.font_weight = 400
	font.allow_system_fallback = true
	var backdrop := ColorRect.new()
	backdrop.color = bg
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var mono := MonoLog.new()
	mono.name = "Log"
	mono.configure(font, 18, fg)
	_fit_window(mono)
	mono.set_anchors_preset(Control.PRESET_FULL_RECT)
	mono.offset_left = 12
	mono.offset_top = 12
	mono.offset_right = -12
	mono.offset_bottom = -52
	log = mono
	add_child(log)
	entry = MonoLog.Entry.new()
	entry.name = "Entry"
	entry.setup(mono)
	entry.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	entry.offset_left = 12
	entry.offset_top = -44
	entry.offset_right = -12
	entry.offset_bottom = -10
	entry.set_prompt(session.prompt)
	add_child(entry)
	input = entry.field
	input.text_submitted.connect(_on_submitted)
	input.text_changed.connect(_on_user_text)
	for line in session.boot():
		_write(line)
	solver = Solver.new()
	_blind_rng.randomize()
	get_window().title = "Glyph Guesser lab"
	input.grab_focus()
	_start_from_args()


func _process(delta: float) -> void:
	var hz := float(session.auto_hz)
	if hz <= 0.0 or session.pending != session.Pending.NONE:
		_auto_debt = 0.0
		return
	_auto_debt += delta
	var steps := 0
	var gap := 1.0 / hz
	while _auto_debt >= gap and steps < 8:
		_auto_debt -= gap
		_auto_step()
		steps += 1
		if float(session.auto_hz) <= 0.0:
			break
	if steps == 8:
		_auto_debt = 0.0


func _auto_step() -> void:
	if solver.bound_id != session.board_id:
		_auto_blind = false
		solver.fault = false
	var guess := ""
	if not _auto_blind:
		guess = solver.next_guess(session)
		if guess.is_empty():
			_auto_blind = true
		elif solver.fault:
			solver.fault = false
	if _auto_blind:
		guess = _blind_guess()
	if guess.is_empty():
		return
	var lines := _submit(guess)
	print(">> " + guess)
	for line in lines:
		if line.begins_with("Yes!") or line.begins_with("difficulty") or line.begins_with("chaos rules") or line.begins_with("auto-play"):
			print(line)
	var won := false
	for line in lines:
		if line.begins_with("Yes!"):
			won = true
			break
	if won:
		_auto_blind = false
		solver.fault = false
		return
	if _auto_blind:
		return
	solver.observe(lines)
	if solver.fault:
		_auto_blind = true


func _blind_guess() -> String:
	var pool: String = session.allglyphs
	var n: int = session.seq_len
	if pool.is_empty() or n < 1:
		return ""
	var span := pool.length()
	if not session.duplicates:
		n = mini(n, span)
	var out := ""
	if session.duplicates:
		for _i in n:
			out += pool.substr(_blind_rng.randi_range(0, span - 1), 1)
		return out
	var idxs: Array = []
	for i in span:
		idxs.append(i)
	for i in range(span - 1, 0, -1):
		var j := _blind_rng.randi_range(0, i)
		var tmp = idxs[i]
		idxs[i] = idxs[j]
		idxs[j] = tmp
	for i in n:
		out += pool.substr(int(idxs[i]), 1)
	return out


func _start_from_args() -> void:
	var args := OS.get_cmdline_user_args()
	var chaos := 0
	var hz := 0.0
	var i := 0
	while i < args.size():
		var arg := str(args[i])
		if arg == "--chaos" and i + 1 < args.size():
			chaos = int(str(args[i + 1]))
			i += 2
		elif arg == "--hz" and i + 1 < args.size():
			hz = float(str(args[i + 1]))
			i += 2
		else:
			i += 1
	if chaos > 0:
		_on_submitted("?")
		_on_submitted(str(chaos))
	if hz > 0.0:
		session.auto_hz = hz
		_write("auto-play at %s guesses per second" % session._trim_float(hz))


func _on_submitted(text: String) -> void:
	_stop_auto()
	_submit(text)


func _input(event: InputEvent) -> void:
	if float(session.auto_hz) <= 0.0 or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var typing := key.unicode >= 32 and not key.ctrl_pressed and not key.alt_pressed and not key.meta_pressed
	var submit := key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER
	var edit := key.keycode == KEY_BACKSPACE or key.keycode == KEY_DELETE
	var paste := key.ctrl_pressed and key.keycode == KEY_V
	if typing or submit or edit or paste:
		_stop_auto()


func _on_user_text(_new_text: String) -> void:
	if _hold_input:
		return
	_stop_auto()


func _stop_auto() -> void:
	if float(session.auto_hz) <= 0.0:
		return
	session.auto_hz = 0.0
	_auto_debt = 0.0
	_write("auto-play off")


func _submit(text: String) -> PackedStringArray:
	_write(session.prompt + text, not _is_guess_echo(text))
	var lines: PackedStringArray = session.handle(text)
	var expect_hits := false
	for line in lines:
		for piece in line.split("\n"):
			var nowrap := false
			if _is_ruler(piece):
				nowrap = true
				expect_hits = true
			elif expect_hits:
				nowrap = true
				expect_hits = false
			_write(piece, not nowrap)
	entry.set_prompt(session.prompt)
	_hold_input = true
	input.text = ""
	_hold_input = false
	input.edit()
	_trim_history()
	return lines


func _trim_history() -> void:
	log.drop_finished_games(int(session.history_keep), "On with the game!")


func _is_guess_echo(text: String) -> bool:
	if session.pending != session.Pending.NONE:
		return false
	if text.is_empty():
		return false
	return not _COMMANDS.contains(text.substr(0, 1))


func _is_ruler(line: String) -> bool:
	var n: int = session.seq_len
	if n < 1 or line.length() != 3 + n or not line.begins_with("   |"):
		return false
	var body := line.substr(3)
	for i in body.length():
		var ch := body.substr(i, 1)
		if ch != "|" and ch != "_" and ch != ".":
			return false
	return true


func _fit_window(mono) -> void:
	var width: int = mono.viewport_width_for(_COLUMNS, 12.0, _SLACK)
	var window := get_window()
	var height := window.size.y
	if height < 100:
		height = 720
	var base_h := window.content_scale_size.y
	if base_h < 100:
		base_h = height
	window.content_scale_size = Vector2i(width, base_h)
	window.size = Vector2i(width, height)


func _write(line: String, wrap: bool = true) -> void:
	log.append_text(line + "\n", not wrap)
