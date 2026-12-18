extends RefCounted

## Rules port of Reference/glyphguesser.py. The REPL calls isvalidguess with pr=False,
## so the "extracted from indicies" line never appears. time.sleep pauses are omitted.

const HELP := """Type stuff to guess the secret sequence
% to show the glyph pool
# to toggle showing how many glyphs you guess are in the sequence
@ to toggle showing which glyphs you guess are in the sequence
$ to toggle showing correct glyphs in the correct locations
! to disclose the sequence, and re-roll
+ to set the number of glyphs in the sequence, and re-roll
* to set the size of the glyph pool, and re-roll
^ to toggle duplicate glyphs, does NOT re-roll
= to set a maximum difficulty in guesses, and re-roll
? to set chaos rules for a target number of guesses, and re-roll
> to auto-play at a speed in guesses per second
< to set how many finished games the window keeps
& to set to Wordle-like rules (but with nonsense words)
~ to set to big grid rules"""

const INT64_MAX_DIGITS := "9223372036854775807"

enum Pending { NONE, SEQ_LEN, POOL, DIFFICULTY, CHAOS, AUTO, HISTORY }

var duplicates := false
var howmany := true
var which_on := false
var where_on := false
var num_glyphs := 36
var seq_len := 3
var guesses := 0
var library := ""
var allglyphs := ""
var secret_sequence := ""
var prompt := "-> "
var pending := Pending.NONE
## 0 means chaos rules are off. While set, each solved board rolls a new
## ruleset and resizes either the pool or the secret to this guess target.
var chaos_guesses := 0
## Guesses per second. 0 is auto-play off.
var auto_hz := 0.0
## Finished games kept above the one in progress. Older ones leave the log.
var history_keep := 3
var auto_solves := 0
var board_id := 0

var _accepted := false
var _accept := ""
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()
	library = _load_library()
	allglyphs = compute_glyphs(num_glyphs)
	secret_sequence = choose_sequence(seq_len, allglyphs)


func boot() -> PackedStringArray:
	var out: PackedStringArray = []
	out.append(HELP)
	_show_pool(out)
	return out


func handle(cmd: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if pending == Pending.SEQ_LEN:
		pending = Pending.NONE
		prompt = "-> "
		_apply_len(cmd, out)
		return out
	if pending == Pending.POOL:
		pending = Pending.NONE
		prompt = "-> "
		_apply_pool(cmd, out)
		return out
	if pending == Pending.DIFFICULTY:
		pending = Pending.NONE
		prompt = "-> "
		_apply_difficulty(cmd, out)
		return out
	if pending == Pending.CHAOS:
		pending = Pending.NONE
		prompt = "-> "
		_apply_chaos(cmd, out)
		return out
	if pending == Pending.AUTO:
		pending = Pending.NONE
		prompt = "-> "
		_apply_auto(cmd, out)
		return out
	if pending == Pending.HISTORY:
		pending = Pending.NONE
		prompt = "-> "
		_apply_history(cmd, out)
		return out
	if cmd.length() == 0:
		out.append(HELP)
		return out
	match cmd.substr(0, 1):
		"%":
			_show_pool(out)
		"#":
			howmany = not howmany
			if howmany:
				out.append("number of correct glyphs now shown")
			else:
				out.append("number of correct glyphs now hidden")
		"@":
			which_on = not which_on
			if which_on:
				out.append("correct glyphs now shown")
			else:
				out.append("correct glyphs now hidden")
		"$":
			where_on = not where_on
			if where_on:
				out.append("correct glyph positions now shown")
			else:
				out.append("correct glyph positions now hidden")
		"~":
			_apply_big_grid(out)
		"&":
			_apply_ampersand(out)
		"!":
			out.append("the secret sequence was %s" % secret_sequence)
			secret_sequence = choose_sequence(seq_len, allglyphs)
			guesses = 0
		"+":
			pending = Pending.SEQ_LEN
			prompt = "sequence should be how long? "
		"*":
			pending = Pending.POOL
			out.append("how many glyphs? ")
			out.append("follow by a space to select options below")
			out.append("L to use just the Latin alphabet")
			out.append("N to use just the alpha-numeric (default)")
			out.append("G to use just the Greek alphabet")
			out.append("A to use the Armenian alphabet")
			out.append("C to use the Cyrillic alphabet")
			out.append("R to use a random set of glyphs")
		"^":
			duplicates = not duplicates
			if duplicates:
				out.append("the next sequence may contain duplicate glyphs")
			else:
				out.append("no duplicate glyphs allowed in the next sequence")
		"=":
			pending = Pending.DIFFICULTY
			prompt = "maximum guesses? "
			out.append("follow by a space and P to size the pool, or S to size the secret")
		"?":
			pending = Pending.CHAOS
			prompt = "target guesses? "
			out.append("settings, pool, and secret length are randomized, then one of them is sized to the target")
		">":
			pending = Pending.AUTO
			prompt = "guesses per second? "
		"<":
			pending = Pending.HISTORY
			prompt = "finished games to keep? "
		_:
			_validate(cmd, out)
			if not _accepted:
				out.append(HELP)
				return out
			_score(_accept, out)
	return out


func compute_glyphs(num_g: int, offset: int = 0, randomize: bool = false) -> String:
	var end := mini(library.length(), offset + num_g)
	if randomize:
		var shuffled: Array[String] = []
		for i in library.length():
			shuffled.append(library.substr(i, 1))
		_shuffle(shuffled)
		var from_i := clampi(offset, 0, shuffled.size())
		var to_i := clampi(end, 0, shuffled.size())
		var s := ""
		for i in range(from_i, to_i):
			s += shuffled[i]
		return s
	if offset < 0 or offset >= library.length() or offset >= end:
		return ""
	return library.substr(offset, end - offset)


func choose_sequence(length: int, glyphs: String) -> String:
	board_id += 1
	if glyphs.is_empty():
		return ""
	if duplicates:
		return _choices(glyphs, length)
	return _sample(glyphs, mini(length, glyphs.length()))


func numcombos_text() -> String:
	var options := num_glyphs
	var combos := str(num_glyphs)
	for _i in maxi(seq_len - 1, 0):
		if not duplicates:
			options -= 1
		combos = _mul_str(combos, options)
	return combos


## Expected guesses for a best play of the feedback actually printed.
## WHERE hides WHICH and HOWMANY, and WHICH hides HOWMANY, matching _score.
## A single cell is only right or wrong, so every hint agrees with blind play.
## No feedback: (C+1)/2. WHERE has a closed form. Other hinted boards with at
## most 40 secrets are solved exactly; larger ones use a reading that cannot
## beat blind search.
func optimum_text() -> String:
	return str(_optimum_pack()["text"])


## Largest glyph pool whose expected guesses are still at most `guesses`,
## for a secret of `length` and the current duplicate / hint settings.
## 0 when even a one-glyph pool is over budget. -1 when every pool fits.
func max_glyphs(guesses: float, length: int) -> int:
	if length < 1 or not _budget_ok(guesses):
		return 0
	if is_inf(guesses):
		return -1
	if not _fits(1, length, guesses):
		return 0
	var lo := 1
	var hi := 1
	while _fits(hi, length, guesses):
		if hi >= _INVERSE_CAP:
			return -1
		lo = hi
		var nxt := hi * 2
		if nxt > _INVERSE_CAP or nxt < hi:
			nxt = _INVERSE_CAP
		if nxt == hi:
			return -1
		hi = nxt
	while lo + 1 < hi:
		var mid := lo + int((hi - lo) / 2)
		if _fits(mid, length, guesses):
			lo = mid
		else:
			hi = mid
	return lo


## Longest secret whose expected guesses are still at most `guesses`,
## for a pool of `glyphs` and the current duplicate / hint settings.
## 0 when even a one-glyph secret is over budget.
## -1 when every length fits: a one-glyph pool, or WHERE with duplicates
## once the budget is at least the pool size (the cost rises toward the
## pool size and never reaches it). With duplicates off, the length cannot
## pass the pool, so the answer is the pool itself when that still fits.
func max_length(guesses: float, glyphs: int) -> int:
	if glyphs < 1 or not _budget_ok(guesses):
		return 0
	if is_inf(guesses):
		return -1
	if not _fits(glyphs, 1, guesses):
		return 0
	if glyphs <= 1 or (duplicates and _active_mode() == "where" and guesses >= float(glyphs)):
		return -1
	var limit := _INVERSE_CAP
	if not duplicates:
		limit = glyphs
	var lo := 1
	var hi := 1
	while _fits(glyphs, hi, guesses):
		if hi >= limit:
			if not duplicates:
				return glyphs
			return -1
		lo = hi
		var nxt := hi * 2
		if nxt > limit or nxt < hi:
			nxt = limit
		if nxt == hi:
			break
		hi = nxt
	if _fits(glyphs, hi, guesses):
		if not duplicates:
			return glyphs
		return -1
	while lo + 1 < hi:
		var mid := lo + int((hi - lo) / 2)
		if _fits(glyphs, mid, guesses):
			lo = mid
		else:
			hi = mid
	return lo


const _INVERSE_CAP := 1000000


func _budget_ok(guesses: float) -> bool:
	return not is_nan(guesses) and guesses >= 1.0


func _fits(glyphs: int, length: int, guesses: float) -> bool:
	return _within_budget(_optimum_for(glyphs, length, duplicates, _active_mode()), guesses)


func _within_budget(pack: Dictionary, guesses: float) -> bool:
	if bool(pack["huge"]):
		var digits := str(pack["text"])
		if digits.begins_with("-") or digits.is_empty():
			return false
		var lo10 := pow(10.0, digits.length() - 1)
		var hi10 := pow(10.0, digits.length())
		if guesses < lo10:
			return false
		if is_inf(hi10) or guesses >= hi10:
			return true
		var lead := digits.substr(0, mini(15, digits.length()))
		var mag := lead.to_float() * pow(10.0, digits.length() - lead.length())
		return mag <= guesses
	return float(pack["value"]) <= guesses


func _active_mode() -> String:
	if where_on:
		return "where"
	if which_on:
		return "which"
	if howmany:
		return "howmany"
	return "none"


func _optimum_pack() -> Dictionary:
	return _optimum_for(num_glyphs, seq_len, duplicates, _active_mode())


func _optimum_for(glyphs: int, length_in: int, dups: bool, mode: String) -> Dictionary:
	var n := maxi(glyphs, 1)
	var length := maxi(length_in, 1)
	if not dups and length > n:
		length = n
	var blind: Dictionary = _blind_pack(n, length, dups)
	if mode == "none" or length <= 1 or n <= 1:
		if length <= 1 or n <= 1:
			return _pack_small((float(n) + 1.0) / 2.0, mode != "none", 0)
		return blind
	var expose := 0
	var value := 0.0
	if mode == "where":
		if dups:
			value = _expected_max_replaced(n, length)
			if absf(value - float(n)) < 0.05:
				expose = n - 1
		else:
			value = float(length) * float(n + 1) / float(length + 1) - float(length - 1) / 2.0
	else:
		var exact := _exact_opt(n, length, dups, mode)
		if exact >= 0.0:
			value = exact
		elif mode == "which" and not dups:
			if length > 18:
				value = _which_nodup_strategy(n, length)
			else:
				value = minf(_which_nodup_strategy(n, length), _howmany_nodup_strategy(n, length))
		elif mode == "which":
			value = _histogram_queries(n, length) + _arrangement_cost(n, length)
			var hm := _howmany_dup_cost(n, length)
			if hm >= 0.0:
				value = minf(value, hm)
		elif not dups:
			if length > 18:
				return _howmany_nodup_huge(n, length)
			value = _howmany_nodup_strategy(n, length)
		else:
			var counted := _howmany_dup_cost(n, length)
			if counted < 0.0:
				return _with_hint(blind)
			value = counted
	if not bool(blind["huge"]):
		value = minf(value, float(blind["value"]))
	if is_nan(value) or is_inf(value):
		return _with_hint(blind)
	if value < 1.0:
		value = 1.0
	return _pack_small(value, true, expose)


func _pack_small(value: float, hinted: bool, expose: int) -> Dictionary:
	return {
		"text": str(_about_int(value)),
		"huge": false,
		"expose": expose,
		"hinted": hinted,
		"value": value,
	}


func _with_hint(blind: Dictionary) -> Dictionary:
	return {
		"text": blind["text"],
		"huge": blind["huge"],
		"expose": 0,
		"hinted": true,
		"value": blind["value"],
	}


func _score(seq: String, out: PackedStringArray) -> void:
	guesses += 1
	if seq == secret_sequence:
		var opt: Dictionary = _optimum_pack()
		var brute := str(opt["text"])
		var qual := ""
		var celebrate := false
		if bool(opt["huge"]):
			if _lt_over(guesses, brute, 4):
				qual = "just "
			elif _lt_over(guesses, brute, 2):
				qual = "only "
			celebrate = _lt_over(guesses, brute, 7)
		else:
			var about := float(opt["value"])
			if float(guesses) < about / 4.0:
				qual = "just "
			elif float(guesses) < about / 2.0:
				qual = "only "
			celebrate = float(guesses) < about / 7.0
		out.append("Yes! %s is correct! You win!" % seq)
		out.append("You guessed it in %s%d tries." % [qual, guesses])
		if bool(opt["hinted"]):
			out.append("It would take about %s to bruteforce it with these hints." % brute)
		else:
			out.append("It would take about %s to bruteforce it." % brute)
		var expose := int(opt["expose"])
		if expose == 1:
			out.append("1 guess exposes every glyph.")
		elif expose > 1:
			out.append("%d guesses expose every glyph." % expose)
		if celebrate:
			out.append("Take a moment to celebrate your victory!")
		out.append("Okay. New sequence generated.")
		if chaos_guesses > 0:
			if auto_hz > 0.0:
				auto_solves += 1
				if auto_solves % 3 == 0:
					chaos_guesses += 1
					out.append("difficulty is now %d guesses" % chaos_guesses)
			_roll_chaos(out)
		else:
			secret_sequence = choose_sequence(seq_len, allglyphs)
		out.append("On with the game!")
		guesses = 0
		return
	if where_on:
		var ruler := "|_._".repeat(1 + seq_len / 4).substr(0, seq_len)
		out.append("   " + ruler)
		var hits := "   "
		for i in secret_sequence.length():
			if secret_sequence.substr(i, 1) == seq.substr(i, 1):
				hits += seq.substr(i, 1)
			else:
				hits += " "
		out.append(hits)
	if which_on and not where_on:
		var corgl := ""
		for i in seq.length():
			var gl := seq.substr(i, 1)
			if secret_sequence.find(gl) >= 0:
				corgl += gl
		if corgl.length() > 0:
			if corgl.length() == 1:
				out.append("in your guess only %s is in the sequence" % corgl)
			else:
				out.append("in your guess %s are in the sequence" % corgl)
			var n := 0
			for i in secret_sequence.length():
				if secret_sequence.substr(i, 1) == seq.substr(i, 1):
					n += 1
			if n:
				out.append("and %d are in the correct location" % n)
		else:
			out.append("none of those glyphs are in the sequence")
	elif howmany and not where_on:
		var n := 0
		for i in seq.length():
			if secret_sequence.find(seq.substr(i, 1)) >= 0:
				n += 1
		out.append("%d of your glyphs are in the sequence" % n)
	elif not where_on:
		out.append("that's not correct")


func _validate(seqtry: String, out: PackedStringArray) -> void:
	_accepted = false
	_accept = ""
	var seq_l := secret_sequence.length()
	var n := allglyphs.length()
	if n <= 10 and _is_digits(seqtry) and not _is_digits(allglyphs) and n > 0:
		var mapped := ""
		for i in seqtry.length():
			var digit := seqtry.unicode_at(i) - 48
			mapped += allglyphs.substr(posmod(digit - 1, n), 1)
		seqtry = mapped
	var bad := false
	for i in seqtry.length():
		var glph := seqtry.substr(i, 1)
		if allglyphs.find(glph) < 0:
			out.append("   %s is not (currently) a valid glyph" % glph)
			bad = true
	if bad:
		return
	if seqtry.length() != seq_l:
		if seqtry.length() == 1:
			var one := seqtry
			seqtry = one.repeat(seq_l)
		else:
			out.append("your guess was %d glyphs long,\nbut the sequence is %d long" % [seqtry.length(), seq_l])
			return
	_accepted = true
	_accept = seqtry


func _show_pool(out: PackedStringArray) -> void:
	out.append("there are %d glyphs, as follows:" % num_glyphs)
	out.append(allglyphs)
	out.append("the secret sequence is %d glyphs long" % seq_len)


func _apply_big_grid(out: PackedStringArray) -> void:
	chaos_guesses = 0
	duplicates = true
	where_on = true
	which_on = false
	seq_len = 60
	num_glyphs = 6
	allglyphs = compute_glyphs(num_glyphs, 0, true)
	num_glyphs = allglyphs.length()
	secret_sequence = choose_sequence(seq_len, allglyphs)
	seq_len = secret_sequence.length()
	out.append("there are now %d glyphs:" % num_glyphs)
	out.append(allglyphs)
	out.append("the sequence is %d glyphs long." % seq_len)


func _apply_ampersand(out: PackedStringArray) -> void:
	chaos_guesses = 0
	duplicates = true
	where_on = true
	which_on = true
	seq_len = 5
	var off := library.find("A")
	num_glyphs = 26
	allglyphs = compute_glyphs(num_glyphs, off)
	num_glyphs = allglyphs.length()
	secret_sequence = choose_sequence(seq_len, allglyphs)
	seq_len = secret_sequence.length()
	out.append("there are now %d glyphs:" % num_glyphs)
	out.append(allglyphs)
	out.append("the sequence is %d glyphs long." % seq_len)
	out.append("correct glyph count and location display has been enabled")
	out.append("also, there may be duplicate glyphs in the sequence")
	guesses = 0


func _apply_len(line: String, out: PackedStringArray) -> void:
	var n = _parse_int(line.strip_edges())
	if n == null:
		out.append("errorǃ sequence is still")
		out.append("%d glyphs long" % seq_len)
		return
	seq_len = maxi(n, 1)
	secret_sequence = choose_sequence(seq_len, allglyphs)
	seq_len = secret_sequence.length()
	out.append("sequence is now")
	out.append("%d glyphs long" % seq_len)
	guesses = 0


func _apply_pool(line: String, out: PackedStringArray) -> void:
	var selection := _py_split(line)
	var n = _parse_int(selection[0]) if selection.size() > 0 else null
	if n == null:
		out.append("errorǃ there are still")
		out.append("%d glyphs" % num_glyphs)
		return
	num_glyphs = maxi(n, 2)
	if selection.size() > 1:
		var option := selection[1].substr(0, 1).to_upper()
		if option == "L":
			num_glyphs = mini(num_glyphs, 26)
			allglyphs = compute_glyphs(num_glyphs, library.find("A"))
		elif option == "N":
			num_glyphs = mini(num_glyphs, 36)
			allglyphs = compute_glyphs(num_glyphs, 0)
		elif option == "G":
			num_glyphs = mini(num_glyphs, 23)
			allglyphs = compute_glyphs(num_glyphs, library.find("Α"))
		elif option == "C":
			num_glyphs = mini(num_glyphs, 32)
			allglyphs = compute_glyphs(num_glyphs, library.find("А"))
		elif option == "A":
			num_glyphs = mini(num_glyphs, 36)
			allglyphs = compute_glyphs(num_glyphs, library.find("Բ"))
		elif option == "R":
			allglyphs = compute_glyphs(num_glyphs, 0, true)
		else:
			allglyphs = compute_glyphs(num_glyphs)
	else:
		allglyphs = compute_glyphs(num_glyphs)
	num_glyphs = allglyphs.length()
	secret_sequence = choose_sequence(seq_len, allglyphs)
	guesses = 0
	seq_len = secret_sequence.length()
	out.append("there are now %d glyphs:" % num_glyphs)
	out.append(allglyphs)


## Size the pool (P) or the secret (S) to the largest one whose expected
## guesses are still at most the ceiling. The walk is max_glyphs / max_length.
func _apply_difficulty(line: String, out: PackedStringArray) -> void:
	var selection := _py_split(line)
	var n = _parse_int(selection[0]) if selection.size() > 0 else null
	var axis := ""
	if selection.size() > 1 and not selection[1].is_empty():
		axis = selection[1].substr(0, 1).to_upper()
	if n == null or n < 1 or (axis != "P" and axis != "S"):
		out.append("errorǃ difficulty is still unset")
		return
	chaos_guesses = 0
	if axis == "P":
		_size_pool_to(float(n), n, out)
	else:
		_size_secret_to(float(n), n, out)


func _size_pool_to(ceiling: float, shown: int, out: PackedStringArray) -> void:
	var want := max_glyphs(ceiling, seq_len)
	if want == 0:
		out.append("errorǃ there are still")
		out.append("%d glyphs" % num_glyphs)
		return
	if want < 0:
		want = library.length()
	var off := _pool_offset()
	if off < 0:
		want = mini(want, library.length())
		allglyphs = compute_glyphs(want, 0, true)
	else:
		want = mini(want, library.length() - off)
		allglyphs = compute_glyphs(want, off)
	if allglyphs.is_empty():
		out.append("errorǃ there are still")
		out.append("%d glyphs" % num_glyphs)
		return
	num_glyphs = allglyphs.length()
	secret_sequence = choose_sequence(seq_len, allglyphs)
	seq_len = secret_sequence.length()
	guesses = 0
	out.append("maximum difficulty is %d guesses" % shown)
	out.append("there are now %d glyphs:" % num_glyphs)
	out.append(allglyphs)
	out.append("the sequence is %d glyphs long." % seq_len)


func _size_secret_to(ceiling: float, shown: int, out: PackedStringArray) -> void:
	var want := max_length(ceiling, num_glyphs)
	if want == 0:
		out.append("errorǃ sequence is still")
		out.append("%d glyphs long" % seq_len)
		return
	if want < 0:
		out.append("every secret length stays within %d guesses" % shown)
		out.append("sequence is still")
		out.append("%d glyphs long" % seq_len)
		return
	seq_len = want
	secret_sequence = choose_sequence(seq_len, allglyphs)
	seq_len = secret_sequence.length()
	guesses = 0
	out.append("maximum difficulty is %d guesses" % shown)
	out.append("sequence is now")
	out.append("%d glyphs long" % seq_len)


func _apply_auto(line: String, out: PackedStringArray) -> void:
	var t := line.strip_edges()
	if not t.is_valid_float():
		out.append("errorǃ auto-play is still %s" % _hz_text())
		return
	var hz := t.to_float()
	if hz <= 0.0:
		auto_hz = 0.0
		out.append("auto-play off")
		return
	auto_hz = hz
	out.append("auto-play at %s guesses per second" % _trim_float(hz))


func _apply_history(line: String, out: PackedStringArray) -> void:
	var n = _parse_int(line.strip_edges())
	if n == null or n < 0:
		out.append("errorǃ still keeping %s" % _history_text())
		return
	history_keep = n
	out.append("keeping %s" % _history_text())


func _history_text() -> String:
	if history_keep == 1:
		return "1 finished game"
	return "%d finished games" % history_keep


func _hz_text() -> String:
	if auto_hz <= 0.0:
		return "off"
	return _trim_float(auto_hz) + " guesses per second"


func _trim_float(x: float) -> String:
	var s := "%.3f" % x
	while s.contains(".") and (s.ends_with("0") or s.ends_with(".")):
		s = s.substr(0, s.length() - 1)
	return s


func _apply_chaos(line: String, out: PackedStringArray) -> void:
	var n = _parse_int(line.strip_edges())
	if n == null or n < 1:
		out.append("errorǃ chaos target is still unset")
		return
	chaos_guesses = n
	_roll_chaos(out)


## Random hints and duplicates, random pool and secret length, then resize
## one of those two so the expected guesses land on the chaos target.
func _roll_chaos(out: PackedStringArray) -> void:
	var ceiling := float(chaos_guesses)
	var adjusted_pool := true
	var placed := false
	for _try in 48:
		duplicates = rng.randi_range(0, 1) == 1
		howmany = rng.randi_range(0, 1) == 1
		which_on = rng.randi_range(0, 1) == 1
		where_on = rng.randi_range(0, 1) == 1
		var pool := rng.randi_range(2, mini(36, library.length()))
		var length := rng.randi_range(1, 12)
		adjusted_pool = rng.randi_range(0, 1) == 1
		if adjusted_pool:
			var want := max_glyphs(ceiling, length)
			if want <= 0:
				continue
			if want < 0:
				want = library.length()
			seq_len = length
			_install_pool(want)
		else:
			var want := max_length(ceiling, pool)
			if want <= 0:
				continue
			_install_pool(pool)
			seq_len = want
		placed = true
		break
	if not placed:
		duplicates = false
		howmany = false
		which_on = false
		where_on = false
		seq_len = 1
		var want := max_glyphs(ceiling, 1)
		if want <= 0:
			want = 1
		elif want < 0:
			want = library.length()
		_install_pool(want)
		adjusted_pool = true
	secret_sequence = choose_sequence(seq_len, allglyphs)
	seq_len = secret_sequence.length()
	num_glyphs = allglyphs.length()
	guesses = 0
	_describe_chaos(out, adjusted_pool)


func _install_pool(want: int) -> void:
	want = clampi(want, 1, maxi(library.length(), 1))
	allglyphs = compute_glyphs(want, 0, true)
	num_glyphs = allglyphs.length()


func _describe_chaos(out: PackedStringArray, adjusted_pool: bool) -> void:
	out.append("chaos rules, target %d guesses" % chaos_guesses)
	if duplicates:
		out.append("the sequence may contain duplicate glyphs")
	else:
		out.append("no duplicate glyphs in the sequence")
	if where_on:
		out.append("correct glyph positions shown")
	elif which_on:
		out.append("correct glyphs shown")
	elif howmany:
		out.append("number of correct glyphs shown")
	else:
		out.append("no hints shown")
	if adjusted_pool:
		out.append("the pool was adjusted to the target")
	else:
		out.append("the secret length was adjusted to the target")
	out.append("there are now %d glyphs:" % num_glyphs)
	out.append(allglyphs)
	out.append("the sequence is %d glyphs long." % seq_len)


func _pool_offset() -> int:
	if allglyphs.is_empty():
		return 0
	var at := library.find(allglyphs)
	if at >= 0 and library.substr(at, allglyphs.length()) == allglyphs:
		return at
	return -1


func _load_library() -> String:
	var path := "res://lab/glyph_library.txt"
	if not FileAccess.file_exists(path):
		push_error("Missing %s" % path)
		return ""
	return FileAccess.get_file_as_string(path)


func _is_digits(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 48 or c > 57:
			return false
	return true


func _parse_int(s: String):
	var t := s.strip_edges()
	if t.is_empty():
		return null
	var sign := 1
	var k := 0
	if t.begins_with("+"):
		k = 1
	elif t.begins_with("-"):
		sign = -1
		k = 1
	if k >= t.length():
		return null
	var n := 0
	for i in range(k, t.length()):
		var c := t.unicode_at(i)
		if c < 48 or c > 57:
			return null
		if n > (INT64_MAX_DIGITS.to_int() - 9) / 10:
			return null
		n = n * 10 + (c - 48)
	return sign * n


func _py_split(s: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var cur := ""
	for i in s.length():
		var ch := s.substr(i, 1)
		if ch == " " or ch == "\t" or ch == "\n" or ch == "\r":
			if not cur.is_empty():
				out.append(cur)
				cur = ""
		else:
			cur += ch
	if not cur.is_empty():
		out.append(cur)
	return out


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _sample(glyphs: String, k: int) -> String:
	var idx: Array[int] = []
	for i in glyphs.length():
		idx.append(i)
	_shuffle(idx)
	var s := ""
	for i in k:
		s += glyphs.substr(idx[i], 1)
	return s


func _choices(glyphs: String, k: int) -> String:
	var s := ""
	var n := glyphs.length()
	for _i in k:
		s += glyphs.substr(rng.randi_range(0, n - 1), 1)
	return s


func _mul_str(a: String, b: int) -> String:
	if a == "0" or a == "-0" or b == 0:
		return "0"
	var neg := false
	if a.begins_with("-"):
		neg = true
		a = a.substr(1)
	if b < 0:
		neg = not neg
		b = -b
	var acc: Array[int] = []
	var carry := 0
	for i in range(a.length() - 1, -1, -1):
		var prod := (a.unicode_at(i) - 48) * b + carry
		acc.append(prod % 10)
		carry = prod / 10
	while carry > 0:
		acc.append(carry % 10)
		carry = carry / 10
	var s := ""
	for i in range(acc.size() - 1, -1, -1):
		s += str(acc[i])
	if neg:
		s = "-" + s
	return s


func _half_floor(a: String) -> String:
	var neg := a.begins_with("-")
	var d := a.substr(1) if neg else a
	if d == "0":
		return "0"
	var out := ""
	var rem := 0
	for i in d.length():
		var cur := rem * 10 + int(d.substr(i, 1))
		out += str(cur / 2)
		rem = cur % 2
	while out.begins_with("0") and out.length() > 1:
		out = out.substr(1)
	if out.is_empty():
		out = "0"
	if not neg:
		return out
	if rem == 0:
		return "-" + out
	return "-" + _inc_positive(out)


func _inc_positive(s: String) -> String:
	var digits: Array[int] = []
	for i in s.length():
		digits.append(int(s.substr(i, 1)))
	var i := digits.size() - 1
	while i >= 0 and digits[i] == 9:
		digits[i] = 0
		i -= 1
	if i < 0:
		digits.push_front(1)
	else:
		digits[i] += 1
	var out := ""
	for dig in digits:
		out += str(dig)
	return out


func _lt_over(guesses_n: int, brute: String, denom: int) -> bool:
	var n = _as_int64(brute)
	if n == null:
		return not brute.begins_with("-")
	return float(guesses_n) < float(n) / float(denom)


func _about_int(x: float) -> int:
	if x < 1.0:
		return 1
	return int(floor(x + 0.5))


func _expected_max_replaced(n: int, length: int) -> float:
	var e := 0.0
	for k in n:
		var miss := 0.0
		if k > 0:
			miss = pow(float(k) / float(n), length)
		e += 1.0 - miss
	return e


func _choose_ratio(t: int, k: int, n: int) -> float:
	if k <= 0:
		return 1.0
	if t < k or n < k:
		return 0.0
	var r := 1.0
	for i in k:
		r *= float(t - i) / float(n - i)
	return r


func _set_query_cost(n: int, length: int) -> float:
	var absent := n - length
	if length <= 0 or absent <= 0:
		return 0.0
	var e := 0.0
	var j := 0
	while j <= n:
		var t := j * length
		var p := 0.0
		if t < n - 1:
			p = 1.0 - _choose_ratio(t, length, n) - _choose_ratio(t, absent, n)
		if p <= 0.0 and j > 0:
			break
		e += p
		j += 1
	return e


## Exact expected guesses to name a hidden permutation from the bulls count.
const _PERM_BULLS: Array[float] = [0.0, 1.0, 1.5, 2.5, 3.583333333333333, 4.466666666666667]


func _perm_bulls(length: int) -> float:
	if length <= 1:
		return 1.0
	if length < _PERM_BULLS.size():
		return _PERM_BULLS[length]
	var bits := 0.0
	for i in range(2, length + 1):
		bits += log(float(i))
	return 1.8 * bits / log(float(length + 1))


func _histogram_queries(n: int, length: int) -> float:
	if n <= 1:
		return 1.0
	var e := 0.0
	for t in range(0, n - 1):
		var inside := 0.0
		if t > 0:
			inside = pow(float(t) / float(n), length)
		e += 1.0 - inside
	return e


func _arrangement_cost(n: int, length: int) -> float:
	if length <= 1 or n <= 1:
		return 0.0
	var eln := _expected_ln_multiset(n, length)
	if is_nan(eln) or is_inf(eln) or eln <= 1.0e-9:
		return 0.0
	return 1.8 * eln / log(float(length + 1))


func _expected_ln_multiset(n: int, length: int) -> float:
	## ((n-1)/n)^L underflows for a long sequence, and the recurrence cannot
	## climb back out of 0. The marginal of each glyph is still Binomial(L, 1/n).
	var p0 := pow(float(n - 1) / float(n), length)
	if p0 == 0.0 or is_nan(p0):
		return _expected_ln_multiset_wide(n, length)
	var ln_fact := 0.0
	for i in range(2, length + 1):
		ln_fact += log(float(i))
	var acc := 0.0
	var mass := p0
	var e_ln_c := 0.0
	var p := p0
	for k in range(1, length + 1):
		acc += log(float(k))
		p *= float(length - k + 1) / float(k) / float(n - 1)
		if p == 0.0:
			break
		e_ln_c += p * acc
		mass += p
	if mass > 0.0 and abs(mass - 1.0) > 1.0e-8:
		e_ln_c /= mass
	return ln_fact - float(n) * e_ln_c


func _expected_ln_multiset_wide(n: int, length: int) -> float:
	var ln_fact := _ln_fact(length)
	var prob := 1.0 / float(n)
	var mean := float(length) * prob
	var sigma := sqrt(maxf(mean * (1.0 - prob), 1.0))
	var rad := int(ceil(20.0 * sigma))
	var lo := maxi(int(floor(mean)) - rad, 0)
	var hi := mini(int(ceil(mean)) + rad, length)
	var ln_pk := _ln_binom_pmf(length, lo, prob)
	var e := 0.0
	var mass := 0.0
	var ln_kfact := _ln_fact(lo)
	for k in range(lo, hi + 1):
		if k > lo:
			ln_pk += log(float(length - k + 1)) - log(float(k)) + log(prob) - log(1.0 - prob)
			ln_kfact += log(float(k))
		var pk := exp(ln_pk)
		if is_nan(pk) or is_inf(pk):
			continue
		mass += pk
		e += pk * ln_kfact
	if mass > 0.0:
		e /= mass
	return ln_fact - float(n) * e


func _ln_fact(m: int) -> float:
	if m < 2:
		return 0.0
	if m < 40:
		var a := 0.0
		for i in range(2, m + 1):
			a += log(float(i))
		return a
	var x := float(m)
	return x * log(x) - x + 0.5 * log(TAU * x) + 1.0 / (12.0 * x) - 1.0 / (360.0 * x * x * x)


func _ln_binom_pmf(length: int, k: int, prob: float) -> float:
	var ln := _ln_fact(length) - _ln_fact(k) - _ln_fact(length - k)
	if k > 0:
		ln += float(k) * log(prob)
	if length > k:
		ln += float(length - k) * log(1.0 - prob)
	return ln


func _binom(n: int, k: int) -> float:
	if k < 0 or k > n:
		return 0.0
	if k == 0 or k == n:
		return 1.0
	if k > n - k:
		k = n - k
	var r := 1.0
	for i in k:
		r *= float(n - i)
		r /= float(i + 1)
	return r


func _blind_pack(n: int, length: int, dups: bool) -> Dictionary:
	if length <= 1 or n <= 1:
		return _pack_small((float(n) + 1.0) / 2.0, false, 0)
	var cur := float(n)
	var acc := str(n)
	var use_str := false
	for step in range(1, length):
		var factor := n if dups else n - step
		if factor <= 0:
			return _pack_small(1.0, false, 0)
		if not use_str and cur > 9007199254740992.0 / float(factor):
			use_str = true
			acc = str(int(cur))
		if use_str:
			acc = _mul_str(acc, factor)
		else:
			cur *= float(factor)
	if use_str:
		return {"text": _half_floor(acc), "huge": true, "expose": 0, "hinted": false, "value": 0.0}
	return _pack_small((cur + 1.0) / 2.0, false, 0)


func _order_value(length: int) -> float:
	if length <= 1:
		return 1.0
	if length > 18:
		return INF
	var fact := 1.0
	for i in range(2, length + 1):
		fact *= float(i)
	return (fact + 1.0) / 2.0


func _howmany_nodup_strategy(n: int, length: int) -> float:
	if length >= n:
		return _order_value(length)
	var comb := 1.0
	for i in length:
		comb *= float(n - i) / float(i + 1)
	var info := 0.0
	if comb > 1.0:
		info = log(comb) / log(float(length + 1))
	return 1.35 * info + _order_value(length)


## (L! + 1) / 2 plus the set-search term, once L! no longer fits in a float.
## The +0.5 inside (L! + 1) / 2 rounds the same way as _about_int.
func _howmany_nodup_huge(n: int, length: int) -> Dictionary:
	if length >= n:
		return _with_hint(_blind_pack(n, length, false))
	var ln_c := 0.0
	for i in length:
		ln_c += log(float(n - i)) - log(float(i + 1))
	var info := 0.0
	if ln_c > 0.0:
		info = 1.35 * ln_c / log(float(length + 1))
	var half := _half_floor(_fact_text(length))
	var bump := int(floor(info)) + 1
	return {
		"text": _add_small(half, bump),
		"huge": true,
		"expose": 0,
		"hinted": true,
		"value": 0.0,
	}


func _fact_text(length: int) -> String:
	var acc := "1"
	for i in range(2, length + 1):
		acc = _mul_str(acc, i)
	return acc


func _add_small(a: String, b: int) -> String:
	if b <= 0:
		return a
	var digits: Array[int] = []
	for i in a.length():
		digits.append(int(a.substr(i, 1)))
	var i := digits.size() - 1
	var carry := b
	while i >= 0 and carry > 0:
		var sum := digits[i] + carry
		digits[i] = sum % 10
		carry = int(sum / 10)
		i -= 1
	var out := ""
	while carry > 0:
		out = str(carry % 10) + out
		carry = int(carry / 10)
	for dig in digits:
		out += str(dig)
	return out


func _which_nodup_strategy(n: int, length: int) -> float:
	var found := _set_query_cost(n, length)
	var place := _perm_bulls(length)
	if found <= 0.0:
		return place
	return found + place


## -1 means the leftover search is still the raw space.
func _howmany_dup_cost(n: int, length: int) -> float:
	if length <= 1:
		return (float(n) + 1.0) / 2.0
	if n <= 1:
		return 1.0
	if length > 12 or n > 14 or length * log(float(n)) > log(1.0e15):
		return -1.0
	var space := pow(float(n), length)
	var total := 0.0
	var mass := 0.0
	for s in range(1, mini(n, length) + 1):
		var sur := 0.0
		for i in range(0, s + 1):
			var sgn := 1.0
			if ((s - i) % 2) == 1:
				sgn = -1.0
			var term := 0.0
			if i > 0:
				term = pow(float(i), length)
			sur += sgn * _binom(s, i) * term
		if sur < 0.0:
			sur = 0.0
		var p := _binom(n, s) * sur / space
		mass += p
		var cost := float(n) + (sur + 1.0) / 2.0
		if s == 1:
			cost = (float(n) + 1.0) / 2.0
		total += p * cost
	if mass < 0.98:
		return -1.0
	return total


var _solve_memo: Dictionary = {}
var _solve_secrets: Array[int] = []
var _solve_guesses: Array[int] = []
var _solve_rows: Array = []
var _solve_n := 0
var _solve_len := 0
var _solve_steps := 0
var _solve_abort := false


func _exact_opt(n: int, length: int, dups: bool, mode: String) -> float:
	if n > 16 or length > 6:
		return -1.0
	var span := 1
	for _i in length:
		if span > 200:
			return -1.0
		span *= n
	if span > 200:
		return -1.0
	_solve_secrets = _codes(n, length, dups)
	var count := _solve_secrets.size()
	if count == 0 or count > 40:
		return -1.0
	_solve_guesses = _solve_secrets if dups else _codes(n, length, true)
	if _solve_guesses.size() > 200:
		return -1.0
	_solve_n = n
	_solve_len = length
	_solve_rows = []
	for g in _solve_guesses:
		var row := PackedInt32Array()
		row.resize(count)
		for si in count:
			row[si] = _response(g, _solve_secrets[si], mode)
		_solve_rows.append(row)
	_solve_memo = {}
	_solve_steps = 0
	_solve_abort = false
	var full := (1 << count) - 1
	var value := _exact_state(full)
	var aborted := _solve_abort
	_solve_memo = {}
	_solve_rows = []
	_solve_secrets = []
	_solve_guesses = []
	_solve_abort = false
	if aborted or is_nan(value) or is_inf(value) or value < 1.0:
		return -1.0
	return value


func _codes(n: int, length: int, dups: bool) -> Array[int]:
	var out: Array[int] = []
	var span := 1
	for _i in length:
		span *= n
	for code in span:
		if dups or _injective(code, n, length):
			out.append(code)
	return out


func _injective(code: int, n: int, length: int) -> bool:
	var seen := 0
	var v := code
	for _i in length:
		var bit := 1 << (v % n)
		if (seen & bit) != 0:
			return false
		seen |= bit
		v = int(v / n)
	return true


func _digit(code: int, i: int) -> int:
	var v := code
	for _k in i:
		v = int(v / _solve_n)
	return v % _solve_n


func _response(guess: int, secret: int, mode: String) -> int:
	if guess == secret:
		return -1
	if mode == "where":
		var mask := 0
		for i in _solve_len:
			if _digit(guess, i) == _digit(secret, i):
				mask |= 1 << i
		return mask
	var have := 0
	var v := secret
	for _i in _solve_len:
		have |= 1 << (v % _solve_n)
		v = int(v / _solve_n)
	if mode == "howmany":
		var c := 0
		for i in _solve_len:
			if (have & (1 << _digit(guess, i))) != 0:
				c += 1
		return c
	var echo := 0
	var bulls := 0
	for i in _solve_len:
		if _digit(guess, i) == _digit(secret, i):
			bulls += 1
		if (have & (1 << _digit(guess, i))) != 0:
			echo |= 1 << i
	return bulls * (1 << _solve_len) + echo


func _exact_state(mask: int) -> float:
	if _solve_abort:
		return INF
	if _solve_memo.has(mask):
		return float(_solve_memo[mask])
	_solve_steps += 1
	# A win computes this on the main thread. Past this many states the
	# strategy reading is used so the window cannot sit inside the DP.
	if _solve_steps > 250000:
		_solve_abort = true
		return INF
	var nitem := _popcount(mask)
	if nitem <= 1:
		_solve_memo[mask] = 1.0
		return 1.0
	var items: Array[int] = []
	var walk := mask
	var si := 0
	while walk != 0:
		if (walk & 1) != 0:
			items.append(si)
		walk = int(walk / 2)
		si += 1
	var best := INF
	for gi in _solve_guesses.size():
		var row: PackedInt32Array = _solve_rows[gi]
		var buckets: Dictionary = {}
		for idx in items:
			var r := int(row[idx])
			if r == -1:
				continue
			var prev := int(buckets.get(r, 0))
			buckets[r] = prev | (1 << idx)
		var extra := 0.0
		var bad := false
		for key in buckets:
			var sub := int(buckets[key])
			var pc := _popcount(sub)
			if pc == nitem:
				bad = true
				break
			extra += float(pc) / float(nitem) * _exact_state(sub)
		if not bad:
			best = minf(best, 1.0 + extra)
	_solve_memo[mask] = best
	return best


func _popcount(mask: int) -> int:
	var c := 0
	var m := mask
	while m != 0:
		if (m & 1) != 0:
			c += 1
		m = int(m / 2)
	return c


func _as_int64(s: String):
	var neg := s.begins_with("-")
	var d := s.substr(1) if neg else s
	if d.is_empty() or d.length() > 19:
		return null
	if d.length() == 19 and d > ("9223372036854775808" if neg else INT64_MAX_DIGITS):
		return null
	if d.length() == 19 and not neg and d > INT64_MAX_DIGITS:
		return null
	var n := 0
	for i in d.length():
		n = n * 10 + int(d.substr(i, 1))
	if neg:
		n = -n
	return n
