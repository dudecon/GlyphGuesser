extends Control

## Playable lab port of Reference/glyphguesser.py. Schematic terminal, no extra art.

const MonoLog = preload("res://lab/mono_log.gd")
const Solver = preload("res://lab/glyph_solver.gd")

var session
var log: Control
var entry
var input: LineEdit
var solver
var _auto_debt := 0.0
var _auto_blind := false
var _blind_rng := RandomNumberGenerator.new()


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
	_submit(text)


func _submit(text: String) -> PackedStringArray:
	_write(session.prompt + text)
	var lines: PackedStringArray = session.handle(text)
	for line in lines:
		_write(line)
	entry.set_prompt(session.prompt)
	input.text = ""
	input.edit()
	return lines


func _write(line: String) -> void:
	log.append_text(line + "\n")
