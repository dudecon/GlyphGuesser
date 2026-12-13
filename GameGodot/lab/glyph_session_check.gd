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
	var log: TextEdit = node.get_node("Log")
	if not log.text.contains("there are 36 glyphs"):
		_bad("scene boot missing pool")
	node._on_submitted("#")
	if not log.text.contains("number of correct glyphs now hidden"):
		_bad("scene # toggle")
	if failures:
		print("FAIL %d" % failures)
		quit(1)
		return
	print("OK")
	quit(0)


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
	if not "\n".join(lines).contains("about 7800"):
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
	if not "\n".join(lines).contains("about " + BIG_HALF):
		_bad("big midpoint")
	if not "\n".join(lines).contains("just "):
		_bad("big just")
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


func _bad(msg: String) -> void:
	failures += 1
	print("FAIL: " + msg)
