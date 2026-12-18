extends Control

## One cell per character. A "monospace" system font still falls back to a
## proportional face for glyphs it does not contain, and those advances
## shift the columns of the ruler and the hit line.

const _BAR := 12.0

var font: Font
var font_size := 18
var font_color := Color(0.86, 0.91, 0.78)
var text := ""

## Logical rows, before wrap. A 1 in _nowrap keeps that row on one line.
var _logical: PackedStringArray = PackedStringArray()
var _nowrap: PackedByteArray = PackedByteArray()
var _lines: PackedStringArray = PackedStringArray()
var _cell_w := 1.0
var _line_h := 1.0
var _ascent := 1.0
var _widths := {}
var _scroll := Vector2.ZERO
var _stick := true
var _anchor := Vector2i(-1, -1)
var _caret := Vector2i(-1, -1)
var _drag := false
var _bar_lock := false
var _vbar: VScrollBar
var _hbar: HScrollBar
var _menu: PopupMenu


func configure(p_font: Font, p_size: int, p_color: Color) -> void:
	font = p_font
	font_size = p_size
	font_color = p_color
	_cell_w = maxf(font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, 1.0)
	_line_h = maxf(font.get_height(font_size), 1.0)
	_ascent = font.get_ascent(font_size)


## nowrap is for a guess, its ruler, and its hit row. Those stay one line
## so the columns keep lining up. Everything else wraps to wrap_columns().
func append_text(chunk: String, nowrap: bool = false) -> void:
	if chunk.is_empty():
		return
	var continuing := not text.is_empty() and not text.ends_with("\n")
	text += chunk
	var parts := chunk.split("\n")
	var limit := parts.size()
	if chunk.ends_with("\n"):
		limit -= 1
	for i in limit:
		if i == 0 and continuing and not _logical.is_empty():
			_logical[_logical.size() - 1] = str(_logical[_logical.size() - 1]) + parts[0]
			if nowrap:
				_nowrap[_nowrap.size() - 1] = 1
		else:
			_logical.append(parts[i])
			_nowrap.append(1 if nowrap else 0)
	_reflow()
	if _stick:
		_scroll.y = _max_scroll().y
	_sync_bars()
	queue_redraw()


## `mark` starts the game after a finished one. Keep that many finished
## games, plus the one still in progress, and drop the lines above them.
func drop_finished_games(keep: int, mark: String) -> void:
	if keep < 0:
		return
	var marks: Array[int] = []
	for i in _logical.size():
		if str(_logical[i]) == mark:
			marks.append(i)
	if marks.size() <= keep:
		return
	var start := int(marks[marks.size() - keep - 1])
	var removed := 0
	var cols := wrap_columns()
	for i in start:
		if int(_nowrap[i]) == 1:
			removed += 1
		else:
			removed += _wrap_line(str(_logical[i]), cols).size()
	var next_logical := PackedStringArray()
	var next_nowrap := PackedByteArray()
	for i in range(start, _logical.size()):
		next_logical.append(str(_logical[i]))
		next_nowrap.append(_nowrap[i])
	_logical = next_logical
	_nowrap = next_nowrap
	if _logical.is_empty():
		text = ""
	else:
		text = "\n".join(_logical) + "\n"
	_anchor = Vector2i(-1, -1)
	_caret = Vector2i(-1, -1)
	_reflow()
	if _stick:
		_scroll.y = _max_scroll().y
	else:
		_scroll.y = clampf(_scroll.y - removed * _line_h, 0.0, _max_scroll().y)
	_scroll.x = clampf(_scroll.x, 0.0, _max_scroll().x)
	_sync_bars()
	queue_redraw()


## Window chrome sits outside this count. Before layout, size is unknown.
func wrap_columns() -> int:
	var width := size.x - _BAR
	if width < _cell_w:
		return 64
	return maxi(int(floor(width / _cell_w)), 1)


## Viewport width whose text area fits `columns` cells, plus `slack` pixels
## and the vertical scrollbar, inside `margin` on each side.
func viewport_width_for(columns: int, margin: float, slack: float) -> int:
	return int(ceil(margin * 2.0 + _BAR + float(columns) * _cell_w + slack))


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vbar = VScrollBar.new()
	_vbar.focus_mode = Control.FOCUS_NONE
	_vbar.value_changed.connect(_on_vbar)
	add_child(_vbar)
	_hbar = HScrollBar.new()
	_hbar.focus_mode = Control.FOCUS_NONE
	_hbar.value_changed.connect(_on_hbar)
	add_child(_hbar)
	_menu = PopupMenu.new()
	_menu.add_item("Copy", 0)
	_menu.id_pressed.connect(func(_id: int) -> void: _copy_selection())
	add_child(_menu)
	resized.connect(_on_resized)
	_sync_bars()


func _reflow() -> void:
	var cols := wrap_columns()
	var visual := PackedStringArray()
	for i in _logical.size():
		var line := str(_logical[i])
		if int(_nowrap[i]) == 1:
			visual.append(line)
		else:
			for part in _wrap_line(line, cols):
				visual.append(part)
	_lines = visual


func _wrap_line(line: String, cols: int) -> PackedStringArray:
	var out := PackedStringArray()
	if cols < 1:
		cols = 1
	var rest := line
	if rest.length() <= cols:
		out.append(rest)
		return out
	while rest.length() > cols:
		var edge := rest.substr(0, cols)
		var sp := edge.rfind(" ")
		if sp > 0:
			out.append(rest.substr(0, sp))
			rest = rest.substr(sp + 1)
			while rest.begins_with(" "):
				rest = rest.substr(1)
		else:
			out.append(rest.substr(0, cols))
			rest = rest.substr(cols)
	out.append(rest)
	return out


func _content_size() -> Vector2:
	var cols := 0
	for line in _lines:
		cols = maxi(cols, line.length())
	return Vector2(cols * _cell_w, _lines.size() * _line_h)


func _view_size() -> Vector2:
	var s := size
	if _vbar != null and _vbar.visible:
		s.x = maxf(s.x - _BAR, 1.0)
	if _hbar != null and _hbar.visible:
		s.y = maxf(s.y - _BAR, 1.0)
	return s


func _max_scroll() -> Vector2:
	var content := _content_size()
	var view := _view_size()
	return Vector2(maxf(content.x - view.x, 0.0), maxf(content.y - view.y, 0.0))


func _on_resized() -> void:
	_reflow()
	_scroll.x = clampf(_scroll.x, 0.0, _max_scroll().x)
	if _stick:
		_scroll.y = _max_scroll().y
	else:
		_scroll.y = clampf(_scroll.y, 0.0, _max_scroll().y)
	_sync_bars()
	queue_redraw()


func _sync_bars() -> void:
	if _vbar == null:
		return
	var content := _content_size()
	var need_v := content.y > size.y + 0.5
	var need_h := content.x > size.x - (_BAR if need_v else 0.0) + 0.5
	if need_h:
		need_v = content.y > size.y - _BAR + 0.5
	_vbar.visible = need_v
	_hbar.visible = need_h
	_vbar.position = Vector2(size.x - _BAR, 0)
	_vbar.size = Vector2(_BAR, size.y - (_BAR if need_h else 0.0))
	_hbar.position = Vector2(0, size.y - _BAR)
	_hbar.size = Vector2(size.x - (_BAR if need_v else 0.0), _BAR)
	var view := _view_size()
	_bar_lock = true
	_vbar.max_value = content.y
	_vbar.page = view.y
	_vbar.value = _scroll.y
	_hbar.max_value = content.x
	_hbar.page = view.x
	_hbar.value = _scroll.x
	_bar_lock = false


func _on_vbar(value: float) -> void:
	if _bar_lock:
		return
	_scroll.y = value
	_stick = value >= _max_scroll().y - 1.0
	queue_redraw()


func _on_hbar(value: float) -> void:
	if _bar_lock:
		return
	_scroll.x = value
	queue_redraw()


func _draw() -> void:
	if font == null:
		return
	var view := _view_size()
	_draw_selection(view)
	if _lines.is_empty():
		return
	var first := clampi(int(floor(_scroll.y / _line_h)), 0, _lines.size())
	var last := clampi(int(ceil((_scroll.y + view.y) / _line_h)) + 1, 0, _lines.size())
	for li in range(first, last):
		var baseline := li * _line_h + _ascent - _scroll.y
		var line := _lines[li]
		for i in line.length():
			var x := i * _cell_w - _scroll.x
			if x + _cell_w < 0.0 or x > view.x:
				continue
			_draw_glyph(line.substr(i, 1), x, baseline)


func _draw_selection(view: Vector2) -> void:
	var span := _selection_span()
	if span.x < 0:
		return
	var color := Color(font_color.r, font_color.g, font_color.b, 0.22)
	for li in range(span.x, span.y + 1):
		var from_c := 0
		var to_c := _lines[li].length()
		if li == span.x:
			from_c = span.z
		if li == span.y:
			to_c = span.w
		if to_c <= from_c:
			continue
		var rect := Rect2(
			from_c * _cell_w - _scroll.x,
			li * _line_h - _scroll.y,
			(to_c - from_c) * _cell_w,
			_line_h
		)
		rect = rect.intersection(Rect2(Vector2.ZERO, view))
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			draw_rect(rect, color)


func _draw_glyph(ch: String, x: float, baseline: float) -> void:
	paint_char(self, font, font_size, _cell_w, ch, x, baseline, font_color, _widths)


static func paint_char(node: CanvasItem, font: Font, font_size: int, cell_w: float, ch: String, x: float, baseline: float, color: Color, widths: Dictionary) -> void:
	if ch == " " or ch == "\t" or font == null:
		return
	var w := 0.0
	if widths.has(ch):
		w = widths[ch]
	else:
		w = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		widths[ch] = w
	var canvas := node.get_canvas_item()
	if w <= 0.01:
		font.draw_string(canvas, Vector2(x, baseline), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		return
	var sx := 1.0
	var box := w
	if w > cell_w:
		sx = cell_w / w
		box = cell_w
	var dx := (cell_w - box) * 0.5
	node.draw_set_transform(Vector2(x + dx, 0.0), 0.0, Vector2(sx, 1.0))
	font.draw_string(canvas, Vector2(0.0, baseline), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_scroll_by(0.0, -_line_h * 3.0)
			accept_event()
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_scroll_by(0.0, _line_h * 3.0)
			accept_event()
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				grab_focus()
				var cell := _cell_at(button.position)
				_anchor = cell
				_caret = cell
				_drag = true
			else:
				_drag = false
			queue_redraw()
			accept_event()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			grab_focus()
			_menu.set_item_disabled(0, _selection_span().x < 0)
			_menu.position = Vector2i(get_global_mouse_position())
			_menu.popup()
			accept_event()
	elif event is InputEventMouseMotion and _drag:
		_caret = _cell_at((event as InputEventMouseMotion).position)
		queue_redraw()
		accept_event()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_C and event.ctrl_pressed and not event.echo:
		_copy_selection()
		accept_event()


func _scroll_by(dx: float, dy: float) -> void:
	var limit := _max_scroll()
	_scroll.x = clampf(_scroll.x + dx, 0.0, limit.x)
	_scroll.y = clampf(_scroll.y + dy, 0.0, limit.y)
	_stick = _scroll.y >= limit.y - 1.0
	_sync_bars()
	queue_redraw()


func _cell_at(local: Vector2) -> Vector2i:
	if _lines.is_empty():
		return Vector2i.ZERO
	var li := clampi(int(floor((local.y + _scroll.y) / _line_h)), 0, _lines.size() - 1)
	var col := clampi(int(floor((local.x + _scroll.x) / _cell_w)), 0, _lines[li].length())
	return Vector2i(col, li)


## Returns (first_line, last_line, first_col, last_col) or x < 0 when empty.
## last_col is exclusive.
func _selection_span() -> Vector4i:
	if _anchor.y < 0 or _caret.y < 0 or _lines.is_empty():
		return Vector4i(-1, -1, -1, -1)
	var a := _anchor
	var b := _caret
	if a.y > b.y or (a.y == b.y and a.x > b.x):
		var swap := a
		a = b
		b = swap
	if a == b:
		return Vector4i(-1, -1, -1, -1)
	a.y = clampi(a.y, 0, _lines.size() - 1)
	b.y = clampi(b.y, 0, _lines.size() - 1)
	a.x = clampi(a.x, 0, _lines[a.y].length())
	b.x = clampi(b.x, 0, _lines[b.y].length())
	return Vector4i(a.y, b.y, a.x, b.x)


func _copy_selection() -> void:
	var span := _selection_span()
	if span.x < 0:
		return
	var parts: PackedStringArray = PackedStringArray()
	for li in range(span.x, span.y + 1):
		var line := _lines[li]
		var from_c := 0
		var to_c := line.length()
		if li == span.x:
			from_c = span.z
		if li == span.y:
			to_c = span.w
		parts.append(line.substr(from_c, maxi(to_c - from_c, 0)))
	DisplayServer.clipboard_set("\n".join(parts))


## Prompt plus the guess, drawn on the same cell grid as the log.
## The LineEdit keeps keyboard editing, but its own glyphs use the font's
## unrounded advance, which is slightly narrower than a cell.
class Entry extends Control:

	var grid
	var field: LineEdit
	var prompt := "-> "
	var _scroll_x := 0.0
	var _blink_on := true
	var _last_col := -1
	var _drag := false
	var _drag_from := 0

	func setup(p_grid: Control) -> void:
		grid = p_grid
		focus_mode = Control.FOCUS_NONE
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		field = LineEdit.new()
		field.name = "Input"
		field.mouse_filter = Control.MOUSE_FILTER_IGNORE
		field.caret_blink = false
		field.keep_editing_on_text_submit = true
		field.set_anchors_preset(Control.PRESET_FULL_RECT)
		var clear := Color(0, 0, 0, 0)
		field.add_theme_color_override("font_color", clear)
		field.add_theme_color_override("font_selected_color", clear)
		field.add_theme_color_override("font_uneditable_color", clear)
		field.add_theme_color_override("caret_color", clear)
		field.add_theme_color_override("selection_color", clear)
		var empty := StyleBoxEmpty.new()
		field.add_theme_stylebox_override("normal", empty)
		field.add_theme_stylebox_override("focus", empty)
		field.add_theme_stylebox_override("read_only", empty)
		field.text_changed.connect(func(_t: String) -> void:
			_follow()
			queue_redraw()
		)
		add_child(field)

	func set_prompt(value: String) -> void:
		prompt = value
		_follow()
		queue_redraw()

	func _process(_delta: float) -> void:
		if field == null:
			return
		var col := field.caret_column
		var blink := int(Time.get_ticks_msec() / 530.0) % 2 == 0
		if col != _last_col or (field.is_editing() and blink != _blink_on):
			_last_col = col
			_blink_on = blink
			_follow()
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var button := event as InputEventMouseButton
			if button.button_index != MOUSE_BUTTON_LEFT:
				return
			var col := _column_at(button.position.x)
			if button.pressed:
				field.grab_focus()
				field.edit()
				_drag = true
				_drag_from = col
				field.deselect()
				field.caret_column = col
			else:
				_drag = false
			_follow()
			queue_redraw()
			accept_event()
		elif event is InputEventMouseMotion and _drag:
			var col := _column_at((event as InputEventMouseMotion).position.x)
			field.select(mini(_drag_from, col), maxi(_drag_from, col))
			field.caret_column = col
			_follow()
			queue_redraw()
			accept_event()

	func _column_at(local_x: float) -> int:
		var cell: float = grid._cell_w
		var raw := int(floor((local_x + _scroll_x) / cell)) - prompt.length()
		return clampi(raw, 0, field.text.length())

	func _follow() -> void:
		var cell: float = grid._cell_w
		var x := (prompt.length() + field.caret_column) * cell
		var view := size.x
		if view <= cell:
			return
		if x - _scroll_x > view - cell * 2.0:
			_scroll_x = x - view + cell * 2.0
		elif x - _scroll_x < cell:
			_scroll_x = maxf(x - cell, 0.0)

	func _draw() -> void:
		if grid == null or grid.font == null:
			return
		var cell: float = grid._cell_w
		var line_h: float = grid._line_h
		var baseline: float = (size.y - line_h) * 0.5 + float(grid._ascent)
		var top := (size.y - line_h) * 0.5
		if field.has_selection() and field.has_method("get_selection_from_column"):
			var a := int(field.get_selection_from_column())
			var b := int(field.get_selection_to_column())
			var from_c := mini(a, b)
			var to_c := maxi(a, b)
			if to_c > from_c:
				var color := Color(grid.font_color.r, grid.font_color.g, grid.font_color.b, 0.22)
				draw_rect(Rect2((prompt.length() + from_c) * cell - _scroll_x, top, (to_c - from_c) * cell, line_h), color)
		var shown := prompt + field.text
		for i in shown.length():
			var x := i * cell - _scroll_x
			if x + cell < 0.0 or x > size.x:
				continue
			grid.paint_char(self, grid.font, grid.font_size, cell, shown.substr(i, 1), x, baseline, grid.font_color, grid._widths)
		if field.is_editing() and _blink_on:
			var cx := (prompt.length() + field.caret_column) * cell - _scroll_x
			draw_rect(Rect2(cx, top, 1.0, line_h), grid.font_color)
