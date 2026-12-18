extends SceneTree

## Headless check that the lab session matches Reference/glyphguesser.py.

const Session = preload("res://lab/glyph_session.gd")
const BIG_HALF := "24436838990344628744661376136887301932830425088"

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_logic()
	if failures:
		print("FAIL %d" % failures)
		quit(1)
		return
	var packed: PackedScene = load("res://lab/glyph_lab.tscn")
	var node: Node = packed.instantiate()
	root.add_child(node)
	await process_frame
	var log = node.get_node("Log")
	if not String(log.text).contains("there are 36 glyphs"):
		_bad("scene boot missing pool")
	if not node.input.keep_editing_on_text_submit:
		_bad("enter releases the input")
	if not node.input.is_editing():
		_bad("input was not editing after boot")
	node._on_submitted("#")
	await process_frame
	if not node.input.is_editing():
		_bad("enter left the input")
	if not String(log.text).contains("number of correct glyphs now hidden"):
		_bad("scene # toggle")
	node.session.auto_hz = 4.0
	node._submit("QQ")
	if node.session.auto_hz != 4.0:
		_bad("auto submit cancelled itself")
	node.input.insert_text_at_caret("Z")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_Z
	key.physical_keycode = KEY_Z
	key.unicode = 90
	node._input(key)
	node._process(1.0)
	if node.session.auto_hz != 0.0 or not String(log.text).contains("auto-play off"):
		_bad("typing left auto on")
	if node.input.text != "Z":
		_bad("typing was cleared")
	node.session.auto_hz = 4.0
	node._on_submitted("1")
	if node.session.auto_hz != 0.0 or not String(log.text).contains("-> 1"):
		_bad("enter left auto on")
	node.session.allglyphs = "A"
	node.session.num_glyphs = 1
	node.session.seq_len = 1
	node.session.duplicates = true
	node.session.secret_sequence = "A"
	node.session.guesses = 0
	node.session.chaos_guesses = 0
	node.session.history_keep = 1
	node.session.pending = node.session.Pending.NONE
	node.session.prompt = "-> "
	node._on_submitted("A")
	node._on_submitted("A")
	if _mark_count(String(log.text)) != 2 or String(log.text).contains("there are 36 glyphs"):
		_bad("history trim %s" % _mark_count(String(log.text)))
	if not String(log.text).contains("Yes! A is correct!"):
		_bad("history dropped the kept game")
	node._on_submitted("<")
	node._on_submitted("0")
	if node.session.history_keep != 0 or _mark_count(String(log.text)) != 1:
		_bad("history zero trim")
	if String(log.text).contains("Yes! A is correct!") or not String(log.text).contains("keeping 0 finished games"):
		_bad("history zero text")
	if failures:
		print("FAIL %d" % failures)
		quit(1)
		return
	print("OK")
	quit(0)


func _mark_count(text: String) -> int:
	var n := 0
	for line in text.split("\n"):
		if line == "On with the game!":
			n += 1
	return n


func _logic() -> void:
	var s = Session.new()
	if s.library.substr(0, 36) != "1234567890ABCDEFGHIJKLMNOPQRSTUVWXYZ":
		_bad("library head")
	if s.allglyphs != s.library.substr(0, 36):
		_bad("startup pool")
	if s.secret_sequence.length() != 3:
		_bad("startup length")
	var boot := PackedStringArray(s.boot())
	var boot_text := "\n".join(boot)
	if not boot_text.begins_with("Type stuff to guess the secret sequence"):
		_bad("help missing")
	if not boot_text.contains("there are 36 glyphs, as follows:"):
		_bad("boot pool line")
	s.howmany = true
	s.which_on = false
	s.where_on = false
	s.duplicates = false
	s.num_glyphs = 26
	s.seq_len = 3
	s.allglyphs = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	s.secret_sequence = "AAB"
	s.guesses = 0
	var lines := PackedStringArray(s.handle("AAA"))
	if lines[0] != "3 of your glyphs are in the sequence":
		_bad("non-consuming count got %s" % lines)
	s.which_on = true
	lines = s.handle("AAA")
	if lines[0] != "in your guess AAA are in the sequence" or lines[1] != "and 2 are in the correct location":
		_bad("which lines %s" % lines)
	s.which_on = false
	s.secret_sequence = "ABC"
	s.where_on = true
	lines = s.handle("ABX")
	if lines[0] != "   |_." or lines[1] != "   AB ":
		_bad("where ruler %s" % lines)
	if lines.size() != 2:
		_bad("where should suppress other feedback")
	s.where_on = false
	s.howmany = false
	s.which_on = false
	lines = s.handle("ABC")
	if not lines[0].contains("Yes! ABC is correct!"):
		_bad("win line")
	if not "\n".join(lines).contains("just "):
		_bad("just qualifier")
	if not "\n".join(lines).contains("about 7801"):
		_bad("midpoint %s" % lines)
	if not "\n".join(lines).contains("Take a moment to celebrate your victory!"):
		_bad("celebration")
	if s.guesses != 0:
		_bad("guesses not reset")
	s.secret_sequence = "AAA"
	s.seq_len = 3
	lines = s.handle("A")
	if not lines[0].begins_with("Yes! AAA"):
		_bad("repeat single glyph %s" % lines)
	s.secret_sequence = "ABC"
	lines = s.handle("[")
	var joined := "\n".join(lines)
	if not joined.contains("   [ is not (currently) a valid glyph") or not joined.contains("Type stuff"):
		_bad("bad glyph plus help")
	lines = s.handle("ABCD")
	if not "\n".join(lines).contains("your guess was 4 glyphs long,\nbut the sequence is 3 long"):
		_bad("length error")
	var saved: String = s.secret_sequence
	var g: int = s.guesses
	s.handle("^")
	if not s.duplicates or s.secret_sequence != saved or s.guesses != g:
		_bad("^ should only flip the next-roll flag")
	s.handle("^")
	s.guesses = 7
	s.howmany = true
	lines = s.handle("&")
	if not s.duplicates or not s.where_on or not s.which_on:
		_bad("& flags")
	if s.howmany != true:
		_bad("& must leave howmany alone")
	if s.allglyphs != "ABCDEFGHIJKLMNOPQRSTUVWXYZ" or s.seq_len != 5 or s.guesses != 0:
		_bad("& pool %s %s %s" % [s.allglyphs, s.seq_len, s.guesses])
	if not "\n".join(lines).contains("correct glyph count and location display has been enabled"):
		_bad("& blurb")
	s.guesses = 4
	lines = s.handle("~")
	if s.guesses != 4 or s.seq_len != 60 or s.num_glyphs != 6 or not s.where_on or s.which_on:
		_bad("~ state")
	if not s.duplicates:
		_bad("~ duplicates")
	s.duplicates = true
	s.num_glyphs = 6
	s.seq_len = 60
	s.secret_sequence = "A".repeat(60)
	s.allglyphs = "ABCDEF"
	s.guesses = 0
	lines = s.handle("A")
	var big_win := "\n".join(lines)
	if not big_win.contains("about 6"):
		_bad("big optimum %s" % lines)
	if not big_win.contains("with these hints"):
		_bad("big hints clause")
	if not big_win.contains("5 guesses expose every glyph."):
		_bad("big exposure")
	if big_win.contains(BIG_HALF):
		_bad("big still uses raw half")
	if not big_win.contains("just "):
		_bad("big just")
	if big_win.contains("Take a moment"):
		_bad("one guess is not under a seventh of 6")
	s = Session.new()
	s.handle("*")
	lines = s.handle("4 L")
	if s.allglyphs != "ABCD":
		_bad("latin slice %s" % s.allglyphs)
	s.handle("+")
	s.handle("3")
	s.secret_sequence = "ADA"
	s.seq_len = 3
	lines = s.handle("101")
	if not lines[0].begins_with("Yes! ADA"):
		_bad("index map 101 -> ADA, got %s" % lines)
	s.secret_sequence = "ADA"
	lines = s.handle("03")
	if not "\n".join(lines).contains("your guess was 2 glyphs long"):
		_bad("03 must not repeat")
	s.allglyphs = "9876543210"
	s.num_glyphs = 10
	s.secret_sequence = "10"
	s.seq_len = 2
	lines = s.handle("10")
	if not lines[0].begins_with("Yes! 10"):
		_bad("numeric pool must not index-map")
	var before: int = s.seq_len
	s.handle("+")
	lines = s.handle("nope")
	if s.seq_len != before or not "\n".join(lines).contains("errorǃ sequence is still"):
		_bad("+ error path")
	s.handle("*")
	lines = s.handle("x")
	if not "\n".join(lines).contains("errorǃ there are still"):
		_bad("* error path")
	s.handle("*")
	s.handle("100 G")
	if s.num_glyphs != 23 or s.allglyphs.substr(0, 1) != "Α":
		_bad("greek cap %s %s" % [s.num_glyphs, s.allglyphs.substr(0, 1)])
	s.handle("*")
	s.handle("100 C")
	if s.num_glyphs != 32 or s.allglyphs.substr(0, 1) != "А":
		_bad("cyrillic cap")
	s.handle("*")
	s.handle("100 A")
	if s.num_glyphs != 36 or s.allglyphs.substr(0, 1) != "Բ":
		_bad("armenian cap")
	s.handle("*")
	s.handle("1")
	if s.num_glyphs != 2:
		_bad("* floors at 2, got %s" % s.num_glyphs)
	s.duplicates = false
	s.allglyphs = "AB"
	if s.choose_sequence(10, "AB").length() != 2:
		_bad("sample clamps to pool")
	if s._half_floor("-5") != "-3" or s._half_floor("-4") != "-2" or s._half_floor("1") != "0":
		_bad("floor div")
	s.where_on = false
	s.which_on = false
	s.howmany = true
	s.duplicates = false
	s.num_glyphs = 36
	s.seq_len = 3
	if s.optimum_text() != "12":
		_bad("howmany optimum %s" % s.optimum_text())
	s.which_on = true
	if s.optimum_text() != "12":
		_bad("which optimum %s" % s.optimum_text())
	s.which_on = false
	s.where_on = true
	if s.optimum_text() != "27":
		_bad("where no-dup optimum %s" % s.optimum_text())
	s.duplicates = true
	s.num_glyphs = 6
	s.seq_len = 60
	s.where_on = true
	s.which_on = false
	s.howmany = true
	if s.optimum_text() != "6":
		_bad("where big optimum %s" % s.optimum_text())
	s.where_on = false
	s.which_on = true
	if s.optimum_text() != "47":
		_bad("which big optimum %s" % s.optimum_text())
	s.which_on = false
	s.howmany = true
	if s.optimum_text() != BIG_HALF:
		_bad("howmany big still raw %s" % s.optimum_text())
	s.howmany = true
	s.which_on = false
	s.where_on = false
	s.num_glyphs = 6
	s.seq_len = 3
	s.duplicates = true
	if s.optimum_text() != "9":
		_bad("howmany small dup %s" % s.optimum_text())
	s.duplicates = false
	s.num_glyphs = 6
	s.seq_len = 1
	s.where_on = true
	if s.optimum_text() != "4":
		_bad("single cell %s" % s.optimum_text())
	_optimum_grid(s)
	_difficulty_cases(s)
	_chaos_cases(s)
	_auto_cases(s)


func _bad(msg: String) -> void:
	failures += 1
	print("FAIL: " + msg)


func _set_board(s, dups: bool, where_b: bool, which_b: bool, how_b: bool, n: int, length: int) -> void:
	s.duplicates = dups
	s.where_on = where_b
	s.which_on = which_b
	s.howmany = how_b
	s.num_glyphs = n
	s.seq_len = length


func _small_int(text: String) -> bool:
	return text.is_valid_int() and text.length() < 8 and not text.begins_with("-")


func _optimum_grid(s) -> void:
	for dups in [false, true]:
		for mask in 8:
			_set_board(s, dups, (mask & 4) != 0, (mask & 2) != 0, (mask & 1) != 0, 2, 1)
			if s.optimum_text() != "2":
				_bad("length-1 %s dups=%s mask=%s" % [s.optimum_text(), dups, mask])
	_assert_flags(s, 6, 60, true)
	_assert_flags(s, 36, 3, false)
	_assert_flags(s, 4, 2, true)
	_assert_flags(s, 6, 3, true)
	_expect(s, true, false, false, true, 2, 2, "2", "dup howmany 2x2")
	_expect(s, true, false, false, false, 2, 2, "3", "dup blind 2x2")
	_expect(s, false, false, false, false, 2, 2, "2", "nodup blind 2x2")
	_expect(s, false, false, false, true, 2, 2, "2", "nodup howmany 2x2")
	_expect(s, false, false, true, false, 3, 2, "2", "nodup which 3x2")
	_expect(s, true, false, false, true, 3, 3, "4", "dup howmany 3x3")
	_expect(s, false, false, false, false, 3, 3, "4", "nodup blind 3x3")
	_expect(s, false, false, false, true, 3, 3, "4", "nodup howmany 3x3")
	_expect(s, true, false, false, false, 4, 2, "9", "dup blind 4x2")
	_expect(s, false, false, false, false, 5, 5, "61", "nodup blind 5x5")
	_expect(s, false, false, false, true, 5, 5, "61", "nodup howmany 5x5")
	_expect(s, false, true, false, false, 4, 3, "3", "nodup where 4x3")
	_expect(s, true, true, false, false, 4, 2, "3", "dup where 4x2")
	_expect(s, true, true, false, false, 2, 4, "2", "dup where 2x4")
	_expect(s, false, false, false, true, 20, 19, "60822550204416002", "howmany wide order")
	_set_board(s, false, false, false, false, 19, 19)
	var blind19: String = s.optimum_text()
	s.howmany = true
	if s.optimum_text() != blind19:
		_bad("full perm howmany %s vs %s" % [s.optimum_text(), blind19])
	for mask in 8:
		_set_board(s, false, (mask & 4) != 0, (mask & 2) != 0, (mask & 1) != 0, 3, 3)
		var short: String = s.optimum_text()
		s.seq_len = 8
		if s.optimum_text() != short:
			_bad("clamp L>N mask %s %s vs %s" % [mask, short, s.optimum_text()])
	_set_board(s, true, false, true, false, 6, 4000)
	var long_which: String = s.optimum_text()
	if not long_which.is_valid_int() or int(long_which) < 100:
		_bad("long which %s" % long_which)
	_inverse_cases(s)


func _auto_cases(s) -> void:
	if not s.HELP.contains("> to auto-play"):
		_bad("help missing auto")
	if s.history_keep != 3 or not s.HELP.contains("< to set how many finished games"):
		_bad("history default")
	s.handle("<")
	if s.pending != s.Pending.HISTORY or s.prompt != "finished games to keep? ":
		_bad("history prompt")
	var hist_bad := PackedStringArray(s.handle("nope"))
	if s.history_keep != 3 or not "\n".join(hist_bad).contains("errorǃ still keeping 3 finished games"):
		_bad("history bad")
	s.handle("<")
	var hist_one := PackedStringArray(s.handle("1"))
	if s.history_keep != 1 or not "\n".join(hist_one).contains("keeping 1 finished game"):
		_bad("history one")
	s.handle("<")
	s.handle("0")
	if s.history_keep != 0:
		_bad("history zero")
	s.history_keep = 3
	var menu := PackedStringArray(s.handle(">"))
	if s.pending != s.Pending.AUTO or s.prompt != "guesses per second? ":
		_bad("auto prompt")
	var bad := PackedStringArray(s.handle("nope"))
	if s.auto_hz != 0.0 or not "\n".join(bad).contains("errorǃ auto-play is still off"):
		_bad("auto bad")
	s.handle(">")
	var on := PackedStringArray(s.handle("2.5"))
	if absf(s.auto_hz - 2.5) > 0.001 or not "\n".join(on).contains("auto-play at 2.5"):
		_bad("auto hz %s" % s.auto_hz)
	s.handle(">")
	s.handle("0")
	if s.auto_hz != 0.0:
		_bad("auto off")
	var Solver = preload("res://lab/glyph_solver.gd")
	_diverse(s, Solver, true, true, false, false, "ABCD", 3)
	_diverse(s, Solver, false, false, true, false, "ABCDEF", 4)
	_diverse(s, Solver, false, false, false, true, "ABCDEF", 3)
	_solve_case(s, Solver, true, true, false, false, "ABCD", "CAD")
	_solve_case(s, Solver, false, true, false, false, "ABCDE", "CEA")
	_solve_case(s, Solver, true, true, false, false, "WXYZ0123", "000")
	_solve_case(s, Solver, false, false, true, false, "ABCD", "BD")
	_solve_case(s, Solver, true, false, true, true, "ABC", "ABA")
	_solve_case(s, Solver, false, false, false, true, "ABCD", "CAD")
	_solve_case(s, Solver, true, false, false, true, "AB", "AAB")
	_solve_case(s, Solver, true, false, false, false, "ABC", "BA")
	_solve_case(s, Solver, false, false, false, false, "ABCDE", "BE")
	_solve_case(s, Solver, false, false, true, false, "ABCDEFGH", "HEBD")
	_solve_case(s, Solver, true, false, true, false, "ABCD", "ABBA", 24)
	_solve_case(s, Solver, false, false, false, true, "ABCDEFGH", "HFEA")
	_solve_case(s, Solver, true, true, false, false, "ABCDEF", "FEED")
	_solve_case(s, Solver, false, false, true, false, "ABCDEFGH", "HDAFCE")
	_solve_case(s, Solver, false, false, true, false, "ABCDEFGH", "HDAFCEBG", 40)
	_solve_case(s, Solver, false, false, true, false, "ABCDEFGHIJ", "JIHGFEDCBA", 40)
	_solve_case(s, Solver, true, false, true, false, "ABC", "AABBCC", 40)
	_solve_case(s, Solver, true, false, true, false, "ABCD", "ABACADABACAD", 80)
	_solve_case(s, Solver, false, false, true, true, "1234567890ABCDEFGH", "HGFEDCBA0987654321", 80)
	_match_case(Solver)
	_listing(Solver)
	_dup_swap(Solver)
	s.auto_hz = 1.0
	s.auto_solves = 2
	s.chaos_guesses = 4
	s.duplicates = true
	s.where_on = false
	s.which_on = false
	s.howmany = false
	s.allglyphs = "AB"
	s.num_glyphs = 2
	s.seq_len = 1
	s.secret_sequence = "A"
	s.guesses = 0
	var won := PackedStringArray(s.handle("A"))
	if s.chaos_guesses != 5 or not "\n".join(won).contains("difficulty is now 5 guesses"):
		_bad("auto bump %s" % s.chaos_guesses)
	s.auto_hz = 0.0


func _dup_swap(solver_script) -> void:
	var solver = solver_script.new()
	solver.dups = true
	solver.length = 4
	solver.members = "ABC"
	solver.pool = "ABC"
	solver.mode = "which"
	solver.poss = ["A", "ABC", "ABC", "ABC"]
	solver.dup_counts = {"A": 2, "B": 1, "C": 1}
	solver.dup_mode = "base"
	solver.dup_pos = 2
	solver.dup_fill = "B"
	solver.dup_word = "ABBB"
	solver.hist = [{"kind": "bull", "guess": "ABBB", "n": 1}]
	var word: String = solver._dup_word()
	if solver.fault or word.length() != 4:
		_bad("dup swap fault %s" % word)
		return
	var diffs := 0
	for i in 4:
		if word.substr(i, 1) != "ABBB".substr(i, 1):
			diffs += 1
	if diffs != 1 or solver.dup_pos != 2:
		_bad("dup swap diffs %s word %s pos %s" % [diffs, word, solver.dup_pos])


func _match_case(solver_script) -> void:
	var solver = solver_script.new()
	solver.dups = false
	solver.length = 3
	solver.poss = ["AB", "BC", "AC"]
	solver.rot = 0
	solver.pool = "ABC"
	solver._push_hypothesis()
	if solver.enum_fallback or solver.pending.is_empty():
		_bad("match missed")
		return
	var job: Dictionary = solver.pending[0]
	var pos: Array = job["pos"]
	if pos.size() != 3:
		_bad("match short %s" % pos.size())


func _listing(solver_script) -> void:
	var solver = solver_script.new()
	solver.dups = true
	solver.length = 4
	solver.members = "ABC"
	solver._seed_enum()
	var seen := {}
	var guard := 0
	while guard < 80:
		guard += 1
		var word: String = solver._current_word()
		if seen.has(word):
			_bad("surjection repeat %s" % word)
			return
		seen[word] = true
		if not solver._advance_fast():
			break
	if seen.size() != 36:
		_bad("surjection count %s" % seen.size())
	solver = solver_script.new()
	solver.dups = true
	solver.length = 10
	solver.members = "ABCDEFGH"
	solver._seed_enum()
	for _i in 30:
		if not solver._advance_fast():
			break


func _diverse(s, solver_script, dups: bool, where_b: bool, which_b: bool, how_b: bool, pool: String, n: int) -> void:
	s.duplicates = dups
	s.where_on = where_b
	s.which_on = which_b
	s.howmany = how_b
	s.chaos_guesses = 0
	s.auto_hz = 0.0
	s.allglyphs = pool
	s.num_glyphs = pool.length()
	s.seq_len = n
	s.secret_sequence = pool.substr(0, n)
	s.guesses = 0
	var solver = solver_script.new()
	var guess: String = solver.next_guess(s)
	var seen := {}
	for i in guess.length():
		seen[guess.substr(i, 1)] = true
	if seen.size() < 2:
		_bad("narrow guess %s" % guess)


func _solve_case(s, solver_script, dups: bool, where_b: bool, which_b: bool, how_b: bool, pool: String, secret: String, limit: int = 80) -> void:
	s.duplicates = dups
	s.where_on = where_b
	s.which_on = which_b
	s.howmany = how_b
	s.chaos_guesses = 0
	s.auto_hz = 0.0
	s.allglyphs = pool
	s.num_glyphs = pool.length()
	s.seq_len = secret.length()
	s.secret_sequence = secret
	s.guesses = 0
	var solver = solver_script.new()
	var steps := 0
	while steps < limit:
		var guess: String = solver.next_guess(s)
		if guess.is_empty():
			_bad("solver stuck on %s" % secret)
			return
		var lines := PackedStringArray(s.handle(guess))
		steps += 1
		if solver.observe(lines):
			if lines.is_empty() or not lines[0].begins_with("Yes!"):
				_bad("solver won without Yes on %s" % secret)
			return
		if solver.fault:
			_bad("solver fault on %s after %s" % [secret, guess])
			return
	_bad("solver slow on %s" % secret)


func _chaos_cases(s) -> void:
	if not s.HELP.contains("? to set chaos rules"):
		_bad("help missing chaos")
	var menu := PackedStringArray(s.handle("?"))
	if s.pending != s.Pending.CHAOS or s.prompt != "target guesses? ":
		_bad("chaos prompt")
	if not "\n".join(menu).contains("randomized"):
		_bad("chaos menu")
	var bad := PackedStringArray(s.handle("nope"))
	if s.chaos_guesses != 0 or not "\n".join(bad).contains("errorǃ chaos target is still unset"):
		_bad("chaos bad target")
	s.rng.seed = 11
	s.handle("?")
	var rolled := PackedStringArray(s.handle("8"))
	var rolled_text := "\n".join(rolled)
	if s.chaos_guesses != 8 or not rolled_text.contains("chaos rules, target 8 guesses"):
		_bad("chaos set")
	if not rolled_text.contains("adjusted to the target"):
		_bad("chaos axis")
	if not _under_ceiling(s, 8.0):
		_bad("chaos over target")
	var before := _chaos_sig(s)
	var mark := ""
	for i in s.allglyphs.length():
		var ch: String = s.allglyphs.substr(i, 1)
		if ch < "0" or ch > "9":
			mark = ch
			break
	if mark != "":
		s.secret_sequence = mark.repeat(s.seq_len)
	var secret: String = s.secret_sequence
	var won := PackedStringArray(s.handle(secret))
	var won_text := "\n".join(won)
	if not won_text.contains("Yes!") or not won_text.contains("chaos rules, target 8 guesses"):
		_bad("chaos win reroll")
	if s.chaos_guesses != 8 or s.guesses != 0 or _chaos_sig(s) == before:
		_bad("chaos win kept the board")
	if not _under_ceiling(s, 8.0):
		_bad("chaos reroll over target")
	s.chaos_guesses = 6
	s.rng.seed = 3
	for i in 8:
		s._roll_chaos(PackedStringArray())
		if s.chaos_guesses != 6 or not _under_ceiling(s, 6.0):
			_bad("chaos roll %s" % i)
			break
		if s.num_glyphs < 1 or s.seq_len < 1 or s.secret_sequence.length() != s.seq_len:
			_bad("chaos shape")
			break
	s.handle("~")
	if s.chaos_guesses != 0 or s.num_glyphs != 6 or s.seq_len != 60:
		_bad("big grid clears chaos")


func _chaos_sig(s) -> String:
	return "%s|%s|%s|%s|%s|%s|%s" % [s.duplicates, s.howmany, s.which_on, s.where_on, s.num_glyphs, s.seq_len, s.allglyphs]


func _under_ceiling(s, ceiling: float) -> bool:
	var pack: Dictionary = s._optimum_pack()
	if bool(pack["huge"]):
		return false
	return float(pack["value"]) <= ceiling


func _difficulty_cases(s) -> void:
	if not s.HELP.contains("= to set a maximum difficulty"):
		_bad("help missing difficulty")
	s.duplicates = true
	s.where_on = true
	s.which_on = false
	s.howmany = false
	s.seq_len = 60
	s.num_glyphs = 36
	s.allglyphs = s.library.substr(0, 36)
	s.secret_sequence = "A"
	s.guesses = 4
	var lines := PackedStringArray(s.handle("="))
	if s.pending != s.Pending.DIFFICULTY or s.prompt != "maximum guesses? ":
		_bad("difficulty prompt")
	if not "\n".join(lines).contains("P to size the pool"):
		_bad("difficulty menu")
	lines = s.handle("6 P")
	var joined := "\n".join(lines)
	if s.num_glyphs != 6 or s.seq_len != 60 or s.allglyphs != s.library.substr(0, 6):
		_bad("pool ceiling %s %s" % [s.num_glyphs, s.seq_len])
	if s.guesses != 0 or not joined.contains("maximum difficulty is 6 guesses"):
		_bad("pool ceiling text")
	if not joined.contains("there are now 6 glyphs:"):
		_bad("pool ceiling count")
	if float(s._optimum_pack()["value"]) > 6.0:
		_bad("pool still over ceiling")
	s.seq_len = 30
	s.secret_sequence = s.choose_sequence(30, s.allglyphs)
	s.guesses = 2
	lines = s.handle("=")
	lines = s.handle("5 S")
	var want: int = s.max_length(5.0, s.num_glyphs)
	if s.seq_len != want or s.guesses != 0:
		_bad("secret ceiling %s want %s" % [s.seq_len, want])
	if float(s._optimum_pack()["value"]) > 5.0:
		_bad("secret still over ceiling")
	var stayed: int = s.seq_len
	lines = s.handle("=")
	lines = s.handle("6 S")
	joined = "\n".join(lines)
	if s.seq_len != stayed or not joined.contains("every secret length stays within 6 guesses"):
		_bad("unbounded secret %s" % joined)
	var pool: int = s.num_glyphs
	var length: int = s.seq_len
	lines = s.handle("=")
	lines = s.handle("nope")
	if s.num_glyphs != pool or s.seq_len != length or not "\n".join(lines).contains("errorǃ difficulty is still unset"):
		_bad("difficulty bad text")
	s.handle("=")
	lines = s.handle("0 P")
	if s.num_glyphs != pool or not "\n".join(lines).contains("errorǃ difficulty is still unset"):
		_bad("difficulty zero")
	s.handle("=")
	lines = s.handle("5 Q")
	if s.num_glyphs != pool or s.seq_len != length:
		_bad("difficulty bad axis")


func _inverse_cases(s) -> void:
	var keep_n := int(s.num_glyphs)
	var keep_l := int(s.seq_len)
	_set_board(s, true, true, false, false, 36, 3)
	if s.max_glyphs(0.5, 1) != 0 or s.max_length(0.5, 6) != 0:
		_bad("inverse below one")
	if s.max_glyphs(4.0, 1) != 7 or s.max_glyphs(3.5, 1) != 6:
		_bad("length-1 pool %s %s" % [s.max_glyphs(4.0, 1), s.max_glyphs(3.5, 1)])
	s.where_on = false
	s.which_on = true
	s.howmany = true
	s.duplicates = false
	if s.max_glyphs(4.0, 1) != 7:
		_bad("length-1 other hints")
	_set_board(s, true, true, true, true, 9, 4)
	if s.max_glyphs(6.0, 60) != 6:
		_bad("big-grid pool %s" % s.max_glyphs(6.0, 60))
	if s.max_length(6.0, 6) != -1:
		_bad("where length unbounded %s" % s.max_length(6.0, 6))
	var finite: int = s.max_length(5.0, 6)
	if finite < 2 or not _fits_check(s, 6, finite, 5.0) or _fits_check(s, 6, finite + 1, 5.0):
		_bad("where length under 5 is %s" % finite)
	_set_board(s, false, false, false, false, 8, 2)
	if s.max_length(100000.0, 8) != 8:
		_bad("nodup length caps at pool %s" % s.max_length(100000.0, 8))
	if s.max_length(3.0, 5) != 1:
		_bad("nodup short budget %s" % s.max_length(3.0, 5))
	if s.max_length(4.0, 1) != -1:
		_bad("one glyph length %s" % s.max_length(4.0, 1))
	_set_board(s, true, false, false, true, 3, 3)
	var budget := float(s._optimum_for(3, 3, true, "howmany")["value"])
	var pool: int = s.max_glyphs(budget, 3)
	if pool < 3 or not _fits_check(s, pool, 3, budget) or _fits_check(s, pool + 1, 3, budget):
		_bad("howmany inverse pool %s" % pool)
	var span: int = s.max_length(budget, 3)
	if span < 3 or not _fits_check(s, 3, span, budget) or _fits_check(s, 3, span + 1, budget):
		_bad("howmany inverse length %s" % span)
	if s.num_glyphs != 3 or s.seq_len != 3 or not s.duplicates or not s.howmany:
		_bad("inverse moved the session")
	s.num_glyphs = keep_n
	s.seq_len = keep_l


func _fits_check(s, glyphs: int, length: int, guesses: float) -> bool:
	return bool(s._within_budget(s._optimum_for(glyphs, length, s.duplicates, s._active_mode()), guesses))


func _expect(s, dups: bool, where_b: bool, which_b: bool, how_b: bool, n: int, length: int, want: String, label: String) -> void:
	_set_board(s, dups, where_b, which_b, how_b, n, length)
	var got: String = s.optimum_text()
	if got != want:
		_bad("%s %s" % [label, got])


func _assert_flags(s, n: int, length: int, dups: bool) -> void:
	var where_text := ""
	var which_text := ""
	var how_text := ""
	var none_text := ""
	for mask in 8:
		var where_b := (mask & 4) != 0
		var which_b := (mask & 2) != 0
		var how_b := (mask & 1) != 0
		_set_board(s, dups, where_b, which_b, how_b, n, length)
		var text: String = s.optimum_text()
		if text.is_empty() or text == "0" or text.contains("-") or text.contains("nan") or text.contains("inf"):
			_bad("bad optimum '%s' N=%s L=%s dups=%s mask=%s" % [text, n, length, dups, mask])
			continue
		if where_b:
			if where_text == "":
				where_text = text
			elif text != where_text:
				_bad("where flags N=%s L=%s %s vs %s" % [n, length, where_text, text])
		elif which_b:
			if which_text == "":
				which_text = text
			elif text != which_text:
				_bad("which flags N=%s L=%s %s vs %s" % [n, length, which_text, text])
		elif how_b:
			how_text = text
		else:
			none_text = text
	if _small_int(which_text) and _small_int(how_text) and int(which_text) > int(how_text):
		_bad("which above howmany N=%s L=%s %s > %s" % [n, length, which_text, how_text])
	if _small_int(how_text) and _small_int(none_text) and int(how_text) > int(none_text):
		_bad("howmany above blind N=%s L=%s %s > %s" % [n, length, how_text, none_text])
