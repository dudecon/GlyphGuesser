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
& to set to Wordle-like rules (but with nonsense words)
~ to set to big grid rules"""

const INT64_MAX_DIGITS := "9223372036854775807"

enum Pending { NONE, SEQ_LEN, POOL }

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


func _score(seq: String, out: PackedStringArray) -> void:
	guesses += 1
	if seq == secret_sequence:
		var brute := _half_floor(numcombos_text())
		var qual := ""
		if _lt_over(guesses, brute, 4):
			qual = "just "
		elif _lt_over(guesses, brute, 2):
			qual = "only "
		out.append("Yes! %s is correct! You win!" % seq)
		out.append("You guessed it in %s%d tries." % [qual, guesses])
		out.append("It would take about %s to bruteforce it." % brute)
		if _lt_over(guesses, brute, 7):
			out.append("Take a moment to celebrate your victory!")
		out.append("Okay. New sequence generated.")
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
