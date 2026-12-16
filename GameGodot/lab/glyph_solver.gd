extends RefCounted

## Plays from the feedback handle() prints.
## A guess spends its cells on different glyphs whenever the reply can say
## which of them mattered. WHERE keeps a candidate list per cell. WHICH reads
## the echoed set a batch at a time, then bull counts. HOWMANY gives several
## glyphs different weights so the count identifies the subset. After that,
## a guess is a remaining secret chosen to split the field.

var fault := false
var bound_id := -1
var mode := ""
var pool := ""
var length := 0
var dups := false
var last := ""
var poss: Array = []
var rot := 0
var scan_at := 0
var scan_done := false
var members := ""
var absent := ""
var batch: Array = []
var batch_w: Array = []
var hist: Array = []
var rng := RandomNumberGenerator.new()
var support: Array = []
var enum_kind := ""
var enum_ready := false
var pick: Array = []
var which_ready := false
var pending: Array = []
var enum_fallback := false
var seek_nodes := 0
var best_assign: Dictionary = {}
var best_score := 0
var dup_counts: Dictionary = {}
var dup_mode := ""
var dup_word := ""
var dup_fill := ""
var dup_probe := ""
var dup_pos := -1
var dup_base_bulls := -1
var _echo_text := ""


func next_guess(session) -> String:
	var id: int = session.board_id
	if id != bound_id:
		_bind(session)
	if fault or length < 1 or pool.is_empty():
		return ""
	last = _intended()
	if last.is_empty():
		return ""
	return _encode(session, last)


func observe(lines: PackedStringArray) -> bool:
	for line in lines:
		if line.begins_with("Yes!"):
			return true
	if fault:
		return false
	if mode == "where":
		return _observe_where(lines)
	if mode == "none":
		return _observe_enum(lines)
	if not scan_done:
		return _observe_scan(lines)
	return _observe_place(lines)


func _bind(session) -> void:
	fault = false
	bound_id = session.board_id
	pool = session.allglyphs
	length = session.seq_len
	dups = session.duplicates
	if session.where_on:
		mode = "where"
	elif session.which_on:
		mode = "which"
	elif session.howmany:
		mode = "howmany"
	else:
		mode = "none"
	poss = []
	for _i in length:
		poss.append(pool)
	rot = 0
	scan_at = 0
	scan_done = false
	members = ""
	absent = ""
	batch = []
	batch_w = []
	hist = []
	rng.seed = 1009 + bound_id * 13 + length
	support = []
	enum_kind = ""
	enum_ready = false
	pick = []
	which_ready = false
	pending = []
	enum_fallback = false
	seek_nodes = 0
	best_assign = {}
	best_score = 0
	dup_counts = {}
	dup_mode = ""
	dup_word = ""
	dup_fill = ""
	dup_probe = ""
	dup_pos = -1
	dup_base_bulls = -1
	last = ""


func _intended() -> String:
	if mode == "where":
		return _where_guess()
	if mode == "none":
		return _enum_guess()
	if not scan_done:
		var scanned := _scan_guess()
		if scanned != "":
			return scanned
	return _place_guess()


func _where_guess() -> String:
	var out := ""
	var used := {}
	for i in length:
		var src := str(poss[i])
		if src.is_empty():
			fault = true
			return ""
		var pick_g := ""
		if src.length() == 1:
			pick_g = src
		else:
			for k in src.length():
				var g := src.substr((rot + i + k) % src.length(), 1)
				if not used.has(g):
					pick_g = g
					break
			if pick_g == "":
				pick_g = src.substr((rot + i) % src.length(), 1)
		used[pick_g] = true
		out += pick_g
	rot += 1
	return out


func _observe_where(lines: PackedStringArray) -> bool:
	var body := ""
	for line in lines:
		if line.begins_with("   ") and line.length() == length + 3:
			body = line.substr(3)
	if body.length() != length or last.length() != length:
		fault = true
		return false
	for i in length:
		var shown := body.substr(i, 1)
		if shown != " ":
			poss[i] = shown
		else:
			poss[i] = str(poss[i]).replace(last.substr(i, 1), "")
	_cascade_where()
	return false


func _cascade_where() -> void:
	var guard := 0
	var changed := true
	while changed and not fault:
		guard += 1
		if guard > length * length:
			fault = true
			return
		changed = false
		for i in length:
			var p := str(poss[i])
			if p.is_empty():
				fault = true
				return
			if not dups and p.length() == 1:
				var g := p
				for j in length:
					if j == i:
						continue
					var q := str(poss[j])
					if q.find(g) < 0:
						continue
					var next := q.replace(g, "")
					if next.length() >= q.length():
						continue
					poss[j] = next
					changed = true


func _scan_guess() -> String:
	if scan_done:
		return ""
	if (not dups and members.length() >= length) or scan_at >= pool.length():
		_finish_scan()
		return ""
	if mode == "howmany":
		return _howmany_scan()
	return _which_scan()


func _which_scan() -> String:
	batch = []
	batch_w = []
	while batch.size() < length and scan_at < pool.length():
		batch.append(pool.substr(scan_at, 1))
		scan_at += 1
	if batch.is_empty():
		_finish_scan()
		return ""
	var out := ""
	for g in batch:
		out += str(g)
	while out.length() < length:
		if absent.length() > 0:
			out += absent.substr(0, 1)
		else:
			out += str(batch[0])
	return out


func _howmany_scan() -> String:
	var room := _weight_room()
	batch = []
	while batch.size() < room and scan_at < pool.length():
		batch.append(pool.substr(scan_at, 1))
		scan_at += 1
	if batch.is_empty():
		_finish_scan()
		return ""
	batch_w = _weights(batch.size())
	var out := ""
	for i in batch.size():
		out += _repeat(str(batch[i]), int(batch_w[i]))
	return out


func _weight_room() -> int:
	var n := 0
	var sum := 0
	var bit := 1
	while sum + bit <= length:
		n += 1
		sum += bit
		bit *= 2
	return maxi(n, 1)


func _weights(n: int) -> Array:
	var w: Array = []
	var sum := 0
	var bit := 1
	while w.size() < n and sum + bit <= length:
		w.append(bit)
		sum += bit
		bit *= 2
	if w.is_empty():
		w.append(length)
		return w
	w[w.size() - 1] = int(w[w.size() - 1]) + (length - sum)
	return w


func _observe_scan(lines: PackedStringArray) -> bool:
	if mode == "which":
		if not _read_echo(lines):
			fault = true
			return false
		for g in batch:
			var glyph := str(g)
			if _echo_text.find(glyph) >= 0:
				if members.find(glyph) < 0:
					members += glyph
			elif absent.find(glyph) < 0:
				absent += glyph
		var bulls := _bulls(lines)
		if bulls < 0:
			fault = true
			return false
		hist.append({"kind": "bull", "guess": last, "n": bulls})
	else:
		var count := _howmany_count(lines)
		if count < 0 or batch_w.size() != batch.size():
			fault = true
			return false
		var left := count
		var got: Array = []
		for i in range(batch.size() - 1, -1, -1):
			if left >= int(batch_w[i]):
				got.append(batch[i])
				left -= int(batch_w[i])
		if left != 0:
			fault = true
			return false
		var present := {}
		for g in got:
			present[str(g)] = true
		for g in batch:
			var glyph := str(g)
			if present.has(glyph):
				if members.find(glyph) < 0:
					members += glyph
			elif absent.find(glyph) < 0:
				absent += glyph
		hist.append({"kind": "count", "guess": last, "n": count})
	if (not dups and members.length() >= length) or scan_at >= pool.length():
		_finish_scan()
	return false


func _read_echo(lines: PackedStringArray) -> bool:
	var only_pre := "in your guess only "
	var only_suf := " is in the sequence"
	var many_pre := "in your guess "
	var many_suf := " are in the sequence"
	for line in lines:
		if line == "none of those glyphs are in the sequence":
			_echo_text = ""
			return true
		if line.begins_with(only_pre) and line.ends_with(only_suf):
			_echo_text = line.substr(only_pre.length(), line.length() - only_pre.length() - only_suf.length())
			return true
		if line.begins_with(many_pre) and line.ends_with(many_suf):
			_echo_text = line.substr(many_pre.length(), line.length() - many_pre.length() - many_suf.length())
			return true
	return false


func _finish_scan() -> void:
	if scan_done:
		return
	scan_done = true
	if not dups:
		for i in pool.length():
			var g := pool.substr(i, 1)
			if members.find(g) < 0 and absent.find(g) < 0:
				absent += g
		if members.length() != length:
			fault = true
	elif members.is_empty():
		fault = true


func _observe_place(lines: PackedStringArray) -> bool:
	if mode == "howmany":
		if not _advance_fast():
			fault = true
		return false
	var bulls := _bulls(lines)
	if bulls < 0:
		fault = true
		return false
	hist.append({"kind": "bull", "guess": last, "n": bulls})
	if enum_fallback:
		if bulls == 0:
			_drop_placed(last)
			if fault:
				return false
			enum_fallback = false
			pending.clear()
		return false
	if pending.is_empty():
		enum_fallback = true
		return false
	var job: Dictionary = pending[0]
	var got := bulls - _locked_count()
	var asked: int = job["pos"].size()
	if got < 0 or got > asked:
		enum_fallback = true
		return false
	job["hits"] = got
	_pump()
	return false


func _place_guess() -> String:
	if fault:
		return ""
	if mode == "which":
		var close := _close_guess()
		if close != "":
			pending.clear()
			enum_fallback = true
			return close
	if mode == "howmany" or enum_fallback:
		return _member_enum()
	return _which_guess()


## Once a guess has only a few cells wrong, those cells are the whole
## remaining problem. Swapping half the word looks like a fresh random
## guess and throws away the cells that were already right.
func _close_guess() -> String:
	var anchor := ""
	var best := -1
	for h in hist:
		if str(h["kind"]) != "bull":
			continue
		var n := int(h["n"])
		if n > best:
			best = n
			anchor = str(h["guess"])
	if anchor == "" or anchor.length() != length or best < 0:
		return ""
	var wrong := length - best
	if wrong < 1 or wrong > 4:
		return ""
	if not dups and members.length() != length:
		return ""
	if members.is_empty():
		return ""
	if dups:
		_dup_read_counts()
	if _combo_count(length, wrong) > 4000:
		return ""
	if dups and dup_counts.size() != members.length():
		var budget := _combo_count(length, wrong)
		for _i in wrong:
			if budget > 20000:
				return ""
			budget *= members.length()
		if budget > 20000:
			return ""
	var cands := _close_candidates(anchor, wrong)
	if cands.is_empty():
		return ""
	return _pick_close(cands)


func _combo_count(n: int, k: int) -> int:
	if k < 0 or k > n:
		return 0
	var c := 1
	for i in k:
		c = int(c * (n - i) / (i + 1))
	return c


func _close_candidates(anchor: String, wrong: int) -> Array:
	var combos: Array = []
	var cur: Array = []
	_comb_rec(0, length, wrong, cur, combos)
	var out: Array = []
	for combo in combos:
		if out.size() > 20000:
			return []
		var used := ""
		var ok := true
		var counts := {}
		for i in length:
			var in_wrong := false
			for p in combo:
				if int(p) == i:
					in_wrong = true
					break
			if in_wrong:
				continue
			var g := anchor.substr(i, 1)
			if members.find(g) < 0 or str(poss[i]).find(g) < 0:
				ok = false
				break
			if not dups and used.find(g) >= 0:
				ok = false
				break
			used += g
			counts[g] = int(counts.get(g, 0)) + 1
		if not ok:
			continue
		if not dups:
			var rest := ""
			for s in members.length():
				var ch := members.substr(s, 1)
				if used.find(ch) < 0:
					rest += ch
			if rest.length() != wrong:
				continue
			_fill_close(anchor, combo, rest, 0, {}, {}, out)
		elif dup_counts.size() == members.length():
			var left := {}
			for s2 in members.length():
				var glyph := members.substr(s2, 1)
				var need := int(dup_counts.get(glyph, 0)) - int(counts.get(glyph, 0))
				if need < 0:
					ok = false
					break
				if need > 0:
					left[glyph] = need
			if not ok:
				continue
			_fill_close_counts(anchor, combo, left, 0, {}, out)
		else:
			_fill_close_members(anchor, combo, 0, {}, out)
	if out.size() > 20000:
		return []
	return out


func _comb_rec(start: int, n: int, k: int, cur: Array, out: Array) -> void:
	if cur.size() == k:
		out.append(cur.duplicate())
		return
	for i in range(start, n - (k - cur.size()) + 1):
		cur.append(i)
		_comb_rec(i + 1, n, k, cur, out)
		cur.pop_back()


func _fill_close(anchor: String, combo: Array, rest: String, k: int, used: Dictionary, assign: Dictionary, out: Array) -> void:
	if out.size() > 20000:
		return
	if k == combo.size():
		var word := _apply_assign(anchor, assign)
		if _fits_hist(word):
			out.append(word)
		return
	var pos := int(combo[k])
	for s in rest.length():
		if used.has(s):
			continue
		var ch := rest.substr(s, 1)
		if ch == anchor.substr(pos, 1):
			continue
		if str(poss[pos]).find(ch) < 0:
			continue
		used[s] = true
		assign[pos] = ch
		_fill_close(anchor, combo, rest, k + 1, used, assign, out)
		assign.erase(pos)
		used.erase(s)


func _fill_close_counts(anchor: String, combo: Array, left: Dictionary, k: int, assign: Dictionary, out: Array) -> void:
	if out.size() > 20000:
		return
	if k == combo.size():
		var word := _apply_assign(anchor, assign)
		if _fits_hist(word):
			out.append(word)
		return
	var pos := int(combo[k])
	for glyph in left.keys():
		if int(left[glyph]) <= 0:
			continue
		var ch := str(glyph)
		if ch == anchor.substr(pos, 1):
			continue
		if str(poss[pos]).find(ch) < 0:
			continue
		left[glyph] = int(left[glyph]) - 1
		assign[pos] = ch
		_fill_close_counts(anchor, combo, left, k + 1, assign, out)
		assign.erase(pos)
		left[glyph] = int(left[glyph]) + 1


func _fill_close_members(anchor: String, combo: Array, k: int, assign: Dictionary, out: Array) -> void:
	if out.size() > 20000:
		return
	if k == combo.size():
		var word := _apply_assign(anchor, assign)
		if _fits_hist(word):
			out.append(word)
		return
	var pos := int(combo[k])
	for s in members.length():
		var ch := members.substr(s, 1)
		if ch == anchor.substr(pos, 1):
			continue
		if str(poss[pos]).find(ch) < 0:
			continue
		assign[pos] = ch
		_fill_close_members(anchor, combo, k + 1, assign, out)
		assign.erase(pos)


func _apply_assign(anchor: String, assign: Dictionary) -> String:
	var word := ""
	for i in length:
		if assign.has(i):
			word += str(assign[i])
		else:
			word += anchor.substr(i, 1)
	return word


func _fits_hist(word: String) -> bool:
	for h in hist:
		if str(h["kind"]) != "bull":
			continue
		if _count_bulls(str(h["guess"]), word) != int(h["n"]):
			return false
	return true


func _count_bulls(guess: String, secret: String) -> int:
	var n := mini(guess.length(), secret.length())
	var bulls := 0
	for i in n:
		if guess.substr(i, 1) == secret.substr(i, 1):
			bulls += 1
	return bulls


func _pick_close(cands: Array) -> String:
	var fresh: Array = []
	for c in cands:
		if _hist_bulls(str(c)) < 0:
			fresh.append(str(c))
	if fresh.is_empty():
		return ""
	if fresh.size() == 1:
		return str(fresh[0])
	var limit := mini(fresh.size(), 24)
	var best := str(fresh[0])
	var best_score := -1
	for i in limit:
		var g := str(fresh[i])
		var bins := {}
		for c in fresh:
			var b := _count_bulls(g, str(c))
			bins[b] = int(bins.get(b, 0)) + 1
		var max_bin := 0
		for key in bins.keys():
			max_bin = maxi(max_bin, int(bins[key]))
		var score := bins.size() * 10000 - max_bin
		if score > best_score:
			best_score = score
			best = g
	return best


func _which_guess() -> String:
	if not which_ready:
		which_ready = true
		poss = []
		for _i in length:
			poss.append(members)
		_cascade_where()
	if fault or enum_fallback:
		return _member_enum()
	_pump()
	if fault or enum_fallback:
		return _member_enum()
	if _singles():
		return _join(poss)
	if pending.is_empty() or int(pending[0]["hits"]) >= 0:
		_push_hypothesis()
	if fault or enum_fallback:
		return _member_enum()
	if pending.is_empty():
		enum_fallback = true
		return _member_enum()
	return _render(pending[0])


func _singles() -> bool:
	for cell in poss:
		if str(cell).length() != 1:
			return false
	return true


func _locked_count() -> int:
	var n := 0
	for cell in poss:
		if str(cell).length() == 1:
			n += 1
	return n


func _filler(i: int) -> String:
	if absent.length() > 0:
		return absent.substr(0, 1)
	var have := str(poss[i])
	for k in pool.length():
		var g := pool.substr(k, 1)
		if have.find(g) < 0:
			return g
	return ""


func _push_hypothesis() -> void:
	if not dups:
		_cascade_where()
		if fault:
			return
	var free: Array = []
	for i in length:
		if str(poss[i]).length() > 1:
			free.append(i)
	for a in range(free.size()):
		var best_i := a
		for b in range(a + 1, free.size()):
			if str(poss[int(free[b])]).length() < str(poss[int(free[best_i])]).length():
				best_i = b
		if best_i != a:
			var swap = free[a]
			free[a] = free[best_i]
			free[best_i] = swap
	if free.is_empty():
		return
	var used := {}
	if not dups:
		for i in length:
			var locked := str(poss[i])
			if locked.length() == 1:
				used[locked] = true
	best_assign = {}
	best_score = 0
	seek_nodes = 0
	_assign_free(0, free, used, {})
	if best_score < 1:
		enum_fallback = true
		return
	var pos: Array = []
	var hyp: Array = []
	for i in free:
		var key := int(i)
		if not best_assign.has(key):
			continue
		pos.append(key)
		hyp.append(str(best_assign[key]))
	rot += 1
	pending = [{"pos": pos, "hyp": hyp, "hits": -1}]


## A missed greedy pass used to throw away every elimination and walk rotations.
## Keep the largest assignment the open cells still allow.
func _assign_free(k: int, free: Array, used: Dictionary, assign: Dictionary) -> void:
	if assign.size() > best_score:
		best_score = assign.size()
		best_assign = assign.duplicate()
	if k >= free.size() or seek_nodes > 4000:
		return
	seek_nodes += 1
	var i := int(free[k])
	var src := str(poss[i])
	if src.is_empty():
		_assign_free(k + 1, free, used, assign)
		return
	var start := posmod(rot, src.length())
	var any := false
	for t in src.length():
		var ch := src.substr((start + t) % src.length(), 1)
		if not dups and used.has(ch):
			continue
		any = true
		if not dups:
			used[ch] = true
		assign[i] = ch
		_assign_free(k + 1, free, used, assign)
		assign.erase(i)
		if not dups:
			used.erase(ch)
		if best_score == free.size() or seek_nodes > 4000:
			return
	if not any:
		_assign_free(k + 1, free, used, assign)


func _drop_placed(word: String) -> void:
	var n := mini(length, word.length())
	for i in n:
		poss[i] = str(poss[i]).replace(word.substr(i, 1), "")
		if str(poss[i]).is_empty():
			fault = true
			return
	_cascade_where()


func _render(job: Dictionary) -> String:
	var out: Array = []
	out.resize(length)
	for i in length:
		out[i] = ""
	var asked: Array = job["pos"]
	var hyp: Array = job["hyp"]
	for k in asked.size():
		out[int(asked[k])] = str(hyp[k])
	for i in length:
		if str(out[i]) != "":
			continue
		var src := str(poss[i])
		if src.length() == 1:
			out[i] = src
			continue
		var fill := _filler(i)
		if fill == "":
			enum_fallback = true
			return _member_enum()
		out[i] = fill
	return _join(out)


func _pump() -> void:
	var guard := 0
	while pending.size() > 0 and guard < length * 8:
		guard += 1
		var job: Dictionary = pending[0]
		var h := int(job["hits"])
		var asked: Array = job["pos"]
		var n: int = asked.size()
		if h < 0:
			return
		if job.has("sib_pos"):
			var right_hits := int(job["total"]) - h
			if right_hits < 0:
				pending.clear()
				enum_fallback = true
				return
			var right := {
				"pos": job["sib_pos"],
				"hyp": job["sib_hyp"],
				"hits": right_hits,
			}
			var left := {"pos": asked, "hyp": job["hyp"], "hits": h}
			pending.pop_front()
			pending.push_front(right)
			pending.push_front(left)
			continue
		if h == n:
			var hyp_lock: Array = job["hyp"]
			for k in n:
				poss[int(asked[k])] = str(hyp_lock[k])
			pending.pop_front()
			_cascade_where()
			continue
		if h == 0:
			var hyp_cut: Array = job["hyp"]
			for k in n:
				var at := int(asked[k])
				poss[at] = str(poss[at]).replace(str(hyp_cut[k]), "")
			pending.pop_front()
			_cascade_where()
			continue
		if n < 2 or not _can_split(job):
			pending.clear()
			enum_fallback = true
			return
		var mid := int(n / 2)
		var left_pos: Array = []
		var left_hyp: Array = []
		var right_pos: Array = []
		var right_hyp: Array = []
		var hyp_all: Array = job["hyp"]
		for k in n:
			if k < mid:
				left_pos.append(asked[k])
				left_hyp.append(hyp_all[k])
			else:
				right_pos.append(asked[k])
				right_hyp.append(hyp_all[k])
		pending[0] = {
			"pos": left_pos,
			"hyp": left_hyp,
			"hits": -1,
			"sib_pos": right_pos,
			"sib_hyp": right_hyp,
			"total": h,
		}
		return
	if guard >= length * 8:
		pending.clear()
		enum_fallback = true


func _can_split(job: Dictionary) -> bool:
	var left := {}
	var asked: Array = job["pos"]
	var mid := int(asked.size() / 2)
	for k in mid:
		left[int(asked[k])] = true
	for i in length:
		if str(poss[i]).length() == 1:
			continue
		if left.has(i):
			continue
		if _filler(i) == "":
			return false
	return true


func _member_enum() -> String:
	if mode == "which":
		return _diverse_word()
	if not enum_ready:
		_seed_enum()
		if fault:
			return ""
	return _current_word()


## Splitting needs a cell that cannot hold the filler glyph. A zero-bull guess
## creates those cells. Until one shows up, try arrangements still allowed
## by the open cells, including ones the bull list has not accepted yet.
## Duplicates have no such zero: a repeated glyph's bulls are its count, and
## swapping one cell against that baseline is +1, -1, or 0.
func _diverse_word() -> String:
	if dups:
		return _dup_word()
	var picked := ""
	for _try in 48:
		var word := _random_poss_word()
		if word == "" or _already_guessed(word):
			continue
		if picked == "":
			picked = word
		if _matches_bulls(word):
			return word
	if picked != "":
		return picked
	return _random_poss_word()


func _dup_word() -> String:
	_dup_read_counts()
	if members.is_empty():
		fault = true
		return ""
	if dup_counts.size() < members.length():
		for s in members.length():
			var ch := members.substr(s, 1)
			if dup_counts.has(ch):
				continue
			if dup_counts.size() == members.length() - 1:
				var sum := 0
				for k in dup_counts.keys():
					sum += int(dup_counts[k])
				if sum > length:
					fault = true
					return ""
				dup_counts[ch] = length - sum
				break
			return _repeat(ch, length)
	for _step in length * members.length() + 8:
		if fault:
			return ""
		if dup_mode == "base" or dup_mode == "test":
			var experiment := _dup_experiment()
			if fault:
				return ""
			if experiment != "":
				return experiment
			continue
		var left := _dup_left()
		_dup_prune(left)
		if fault:
			return ""
		left = _dup_left()
		var open_n := 0
		var pos := -1
		for i in length:
			if str(poss[i]).length() != 1:
				open_n += 1
				if pos < 0:
					pos = i
		if pos < 0:
			return _join(poss)
		var live: Array = []
		for s in members.length():
			var ch := members.substr(s, 1)
			if int(left.get(ch, 0)) > 0:
				live.append(ch)
		if live.size() == 1 and int(left[str(live[0])]) == open_n:
			var only := str(live[0])
			for i in length:
				if str(poss[i]).length() != 1:
					poss[i] = only
			return _join(poss)
		if live.is_empty():
			fault = true
			return ""
		var cands: Array = []
		var here := str(poss[pos])
		for ch in live:
			if here.find(str(ch)) >= 0:
				cands.append(str(ch))
		if cands.is_empty():
			fault = true
			return ""
		if cands.size() == 1:
			poss[pos] = str(cands[0])
			dup_mode = ""
			continue
		dup_pos = pos
		dup_fill = str(cands[0])
		dup_word = _dup_build(pos, dup_fill, dup_fill)
		dup_mode = "base"
		dup_base_bulls = -1
		var known := _hist_bulls(dup_word)
		if known >= 0:
			dup_base_bulls = known
			continue
		return dup_word
	fault = true
	return ""


## The test guess changes one cell of the baseline. Rebuilding from the
## open cells picks a new cell after a prune and the bull delta is no
## longer about the cell under test.
func _dup_experiment() -> String:
	if dup_pos < 0 or dup_pos >= length or dup_word.length() != length:
		fault = true
		return ""
	if dup_mode == "base":
		var got := _hist_bulls(dup_word)
		if got < 0:
			return dup_word
		dup_base_bulls = got
		var left := _dup_left()
		dup_probe = ""
		var here := str(poss[dup_pos])
		for s in here.length():
			var ch := here.substr(s, 1)
			if ch != dup_fill and int(left.get(ch, 0)) > 0:
				dup_probe = ch
				break
		if dup_probe == "":
			if here.find(dup_fill) >= 0 and int(left.get(dup_fill, 0)) > 0:
				poss[dup_pos] = dup_fill
			else:
				var trimmed := ""
				for s2 in here.length():
					var ch2 := here.substr(s2, 1)
					if ch2 != dup_fill and int(left.get(ch2, 0)) > 0:
						trimmed += ch2
				if trimmed.is_empty():
					fault = true
					return ""
				poss[dup_pos] = trimmed
			dup_mode = ""
			return ""
		dup_word = _replace_at(dup_word, dup_pos, dup_probe)
		dup_mode = "test"
		return dup_word
	var got2 := _hist_bulls(dup_word)
	if got2 < 0:
		return dup_word
	var delta := got2 - dup_base_bulls
	if delta == 1:
		poss[dup_pos] = dup_probe
	elif delta == -1:
		poss[dup_pos] = dup_fill
	elif delta == 0:
		var trimmed2 := str(poss[dup_pos]).replace(dup_probe, "").replace(dup_fill, "")
		if trimmed2.is_empty():
			fault = true
			return ""
		poss[dup_pos] = trimmed2
	else:
		fault = true
		return ""
	dup_mode = ""
	return ""


func _dup_read_counts() -> void:
	for h in hist:
		if str(h["kind"]) != "bull":
			continue
		var g := str(h["guess"])
		if g.length() != length or length < 1:
			continue
		var ch := g.substr(0, 1)
		var same := true
		for i in length:
			if g.substr(i, 1) != ch:
				same = false
				break
		if same and not dup_counts.has(ch):
			dup_counts[ch] = int(h["n"])


func _dup_left() -> Dictionary:
	var left := dup_counts.duplicate()
	for i in length:
		var p := str(poss[i])
		if p.length() == 1 and left.has(p):
			left[p] = int(left[p]) - 1
	return left


func _dup_prune(left: Dictionary) -> void:
	for i in length:
		var p := str(poss[i])
		if p.length() <= 1:
			continue
		var keep := ""
		for s in p.length():
			var ch := p.substr(s, 1)
			if int(left.get(ch, 0)) > 0:
				keep += ch
		if keep.is_empty():
			fault = true
			return
		poss[i] = keep


func _replace_at(word: String, pos: int, ch: String) -> String:
	if pos < 0 or pos >= word.length():
		return word
	return word.substr(0, pos) + ch + word.substr(pos + 1)


func _dup_build(pos: int, at: String, fill: String) -> String:
	var out := ""
	for i in length:
		if i == pos:
			out += at
		elif str(poss[i]).length() == 1:
			out += str(poss[i])
		else:
			out += fill
	return out


func _hist_bulls(word: String) -> int:
	var found := -1
	for h in hist:
		if str(h["kind"]) == "bull" and str(h["guess"]) == word:
			found = int(h["n"])
	return found


func _random_poss_word() -> String:
	var order: Array = []
	for i in length:
		order.append(i)
	for i in range(length - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var used := {}
	var out: Array = []
	out.resize(length)
	for i in length:
		out[i] = ""
	for slot in order:
		var i := int(slot)
		var src := str(poss[i])
		var choices: Array = []
		for k in src.length():
			var ch := src.substr(k, 1)
			if dups or not used.has(ch):
				choices.append(ch)
		if choices.is_empty():
			continue
		var ch2: String = str(choices[rng.randi_range(0, choices.size() - 1)])
		out[i] = ch2
		if not dups:
			used[ch2] = true
	for i in length:
		if str(out[i]) != "":
			continue
		if str(poss[i]).length() == 1:
			out[i] = str(poss[i])
			continue
		var fill := _filler(i)
		if fill == "":
			var src2 := str(poss[i])
			if src2.is_empty():
				fault = true
				return ""
			out[i] = src2.substr(rng.randi_range(0, src2.length() - 1), 1)
		else:
			out[i] = fill
	return _join(out)


func _already_guessed(word: String) -> bool:
	for h in hist:
		if str(h["guess"]) == word:
			return true
	return false


func _matches_bulls(word: String) -> bool:
	for h in hist:
		if str(h["kind"]) != "bull":
			continue
		if _hits(str(h["guess"]), word) != int(h["n"]):
			return false
	return true


func _hits(guess: String, secret: String) -> int:
	var n := 0
	var npos: int = mini(guess.length(), secret.length())
	for i in npos:
		if guess.substr(i, 1) == secret.substr(i, 1):
			n += 1
	return n


func _seed_enum() -> void:
	enum_kind = "sur" if dups else "inj"
	support = []
	for i in members.length():
		support.append(members.substr(i, 1))
	if support.is_empty():
		fault = true
		return
	if dups and support.size() > length:
		fault = true
		return
	if not dups and support.size() != length:
		fault = true
		return
	pick = []
	pick.resize(length)
	if dups:
		var counts: Array = []
		counts.resize(support.size())
		for s in support.size():
			counts[s] = 0
		_fill_suffix(0, counts)
		if fault:
			return
	else:
		for i in length:
			pick[i] = i
	enum_ready = true


func _advance_fast() -> bool:
	var steps := 0
	while steps < 4000:
		steps += 1
		var moved := _advance_sur() if dups else _advance_injection()
		if not moved:
			return false
		if mode != "which" or _matches_bulls(_current_word()):
			return true
	return true


func _advance_sur() -> bool:
	var counts: Array = []
	counts.resize(support.size())
	for s in support.size():
		counts[s] = 0
	for slot in pick:
		counts[int(slot)] = int(counts[int(slot)]) + 1
	var i := length - 1
	while i >= 0:
		var old := int(pick[i])
		counts[old] = int(counts[old]) - 1
		var placed := false
		for s in range(old + 1, support.size()):
			counts[s] = int(counts[s]) + 1
			if _suffix_ok(counts, i + 1):
				pick[i] = s
				_fill_suffix(i + 1, counts)
				return true
			counts[s] = int(counts[s]) - 1
		i -= 1
	return false


func _suffix_ok(counts: Array, filled_after: int) -> bool:
	var missing := 0
	for c in counts:
		if int(c) == 0:
			missing += 1
	return length - filled_after >= missing


func _fill_suffix(from: int, counts: Array) -> void:
	for i in range(from, length):
		var chosen := -1
		for s in support.size():
			counts[s] = int(counts[s]) + 1
			if _suffix_ok(counts, i + 1):
				chosen = s
				break
			counts[s] = int(counts[s]) - 1
		if chosen < 0:
			fault = true
			return
		pick[i] = chosen


func _enum_guess() -> String:
	if not enum_ready:
		enum_kind = "all" if dups else "inj"
		var glyphs: Array = []
		for i in pool.length():
			glyphs.append(pool.substr(i, 1))
		_start_enum(glyphs)
		enum_ready = true
		if fault:
			return ""
	return _current_word()


func _observe_enum(_lines: PackedStringArray) -> bool:
	if not _advance_enum():
		fault = true
	return false


func _start_enum(glyphs: Array) -> void:
	support = glyphs
	pick = []
	if glyphs.is_empty() or length < 1:
		fault = true
		return
	if enum_kind == "inj":
		if glyphs.size() < length:
			fault = true
			return
		for i in length:
			pick.append(i)
		return
	for _i in length:
		pick.append(0)


func _current_word() -> String:
	var out := ""
	for slot in pick:
		out += str(support[int(slot)])
	return out


func _advance_enum() -> bool:
	if enum_kind == "inj":
		return _advance_injection()
	var base := support.size()
	for i in range(length - 1, -1, -1):
		var n: int = int(pick[i]) + 1
		if n < base:
			pick[i] = n
			return true
		pick[i] = 0
	return false


func _advance_injection() -> bool:
	var n := support.size()
	for at in range(length - 1, -1, -1):
		var used := {}
		for j in at:
			used[int(pick[j])] = true
		var g: int = int(pick[at]) + 1
		while g < n and used.has(g):
			g += 1
		if g >= n:
			continue
		pick[at] = g
		used[g] = true
		var nxt := 0
		for j in range(at + 1, length):
			while nxt < n and used.has(nxt):
				nxt += 1
			if nxt >= n:
				return false
			pick[j] = nxt
			used[nxt] = true
			nxt += 1
		return true
	return false


func _join(cells: Array) -> String:
	var out := ""
	for cell in cells:
		out += str(cell)
	return out


func _repeat(ch: String, n: int) -> String:
	var out := ""
	for _i in n:
		out += ch
	return out


func _encode(session, desired: String) -> String:
	var glyphs: String = session.allglyphs
	var n := glyphs.length()
	if n == 0 or n > 10 or not _digits(desired) or _digits(glyphs):
		return desired
	var out := ""
	for i in desired.length():
		var idx := glyphs.find(desired.substr(i, 1))
		if idx < 0:
			return desired
		out += str((idx + 1) % 10)
	return out


func _digits(s: String) -> bool:
	if s.is_empty():
		return false
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 48 or c > 57:
			return false
	return true


func _bulls(lines: PackedStringArray) -> int:
	for line in lines:
		if line == "none of those glyphs are in the sequence":
			return 0
		if line.begins_with("and ") and line.ends_with(" are in the correct location"):
			var parts := line.split(" ")
			if parts.size() >= 2 and parts[1].is_valid_int():
				return int(parts[1])
	for line in lines:
		if line.begins_with("in your guess "):
			return 0
	return -1


func _howmany_count(lines: PackedStringArray) -> int:
	for line in lines:
		if line.ends_with(" of your glyphs are in the sequence"):
			var head := line.split(" ")[0]
			if head.is_valid_int():
				return int(head)
	return -1
