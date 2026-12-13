extends Control

## Playable lab port of Reference/glyphguesser.py. Schematic terminal, no extra art.

var session
var log: TextEdit
var prompt_label: Label
var input: LineEdit


func _ready() -> void:
	session = load("res://lab/glyph_session.gd").new()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := Color(0.07, 0.08, 0.07)
	var fg := Color(0.86, 0.91, 0.78)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Courier New"])
	font.font_weight = 400
	var backdrop := ColorRect.new()
	backdrop.color = bg
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	log = TextEdit.new()
	log.name = "Log"
	log.editable = false
	log.wrap_mode = TextEdit.LINE_WRAPPING_NONE
	log.scroll_smooth = false
	log.highlight_current_line = false
	log.context_menu_enabled = true
	log.selecting_enabled = true
	log.set_anchors_preset(Control.PRESET_FULL_RECT)
	log.offset_left = 12
	log.offset_top = 12
	log.offset_right = -12
	log.offset_bottom = -52
	log.add_theme_font_override("font", font)
	log.add_theme_font_size_override("font_size", 18)
	log.add_theme_color_override("font_color", fg)
	log.add_theme_color_override("font_readonly_color", fg)
	log.add_theme_color_override("background_color", bg)
	add_child(log)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_left = 12
	row.offset_top = -44
	row.offset_right = -12
	row.offset_bottom = -10
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	prompt_label = Label.new()
	prompt_label.name = "Prompt"
	prompt_label.add_theme_font_override("font", font)
	prompt_label.add_theme_font_size_override("font_size", 18)
	prompt_label.add_theme_color_override("font_color", fg)
	prompt_label.text = session.prompt
	row.add_child(prompt_label)
	input = LineEdit.new()
	input.name = "Input"
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.caret_blink = true
	input.add_theme_font_override("font", font)
	input.add_theme_font_size_override("font_size", 18)
	input.add_theme_color_override("font_color", fg)
	input.add_theme_color_override("caret_color", fg)
	var empty := StyleBoxEmpty.new()
	input.add_theme_stylebox_override("normal", empty)
	input.add_theme_stylebox_override("focus", empty)
	input.text_submitted.connect(_on_submitted)
	row.add_child(input)
	for line in session.boot():
		_write(line)
	get_window().title = "Glyph Guesser lab"
	input.grab_focus()


func _on_submitted(text: String) -> void:
	_write(session.prompt + text)
	for line in session.handle(text):
		_write(line)
	prompt_label.text = session.prompt
	input.text = ""
	input.grab_focus()


func _write(line: String) -> void:
	log.text += line + "\n"
	var last := maxi(log.get_line_count() - 1, 0)
	log.set_caret_line(last, true)
	log.scroll_vertical = last
