# Marcadores dos jogadores no tabuleiro: agrupa quem esta na mesma casa, mostra o nome
# sem cobrir o HUD e abre a lista de alunos ao tocar no marcador.
# Recuperado da build publicada em 03/12/2026 (jornada-2026120308), cujo fonte nao tinha sido versionado.
extends Control

const BORDER := Color(0.75, 0.83, 0.96, 0.36)
const ACCENT := Color("ffca36")
const MAX_NICKNAME_WIDTH := 174.0
const NAME_GAP := 5.0
const LABEL_OFFSETS: Array[Vector2] = [
	Vector2.ZERO, Vector2(-36, 0), Vector2(36, 0),
	Vector2(0, -32), Vector2(-36, -32), Vector2(36, -32),
	Vector2(0, -64), Vector2(-52, -64), Vector2(52, -64),
]

var markers: Dictionary[Node2D, Button] = {}
var occupants: Dictionary[Node2D, Dictionary] = {}
var blocked_areas: Array[Rect2] = []
var roster := PopupPanel.new()
var roster_title := Label.new()
var roster_names := Label.new()
var roster_house := 0
var roster_pawn: Node2D

func _ready() -> void :
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	set_process(false)
	roster.name = "PlayersInHouse"
	roster.add_theme_stylebox_override("panel", _surface_style(BORDER, Color("18243b"), 16, 14))
	add_child(roster)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	roster.add_child(content)
	content.add_child(roster_title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	content.add_child(scroll)
	roster_names.size_flags_horizontal = SIZE_EXPAND_FILL
	roster_names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(roster_names)
	var close_button := Button.new()
	close_button.text = "Fechar"
	content.add_child(close_button)
	UITheme.apply_button(close_button, UITheme.BUTTON_PRIMARY, 15)
	close_button.pressed.connect(roster.hide)

func update_markers(groups: Dictionary[Node2D, Dictionary], blocked: Array[Rect2], in_motion: bool) -> void :
	occupants = groups
	blocked_areas = blocked
	for pawn in markers.keys():
		if not occupants.has(pawn):
			var obsolete := markers[pawn]
			pawn.remove_child(obsolete)
			obsolete.queue_free()
			markers.erase(pawn)
	for pawn in occupants:
		var group: Dictionary = occupants[pawn]
		var marker := _get_marker(pawn, group["local"])
		var names: Array = group["names"]
		UITheme.apply_font_only(marker, 16 if group["local"] else 15)
		marker.text = _short_nickname(marker, names)
		marker.tooltip_text = "Ver %d jogadores" % names.size() if names.size() > 1 else str(names[0])
		var font_size := marker.get_theme_font_size("font_size")
		var width := _text_width(marker, marker.text) + 18.0
		marker.size = Vector2(maxf(32.0, ceilf(width)), font_size + 10.0)
	_place_markers()
	set_process(in_motion)

	if roster.visible:
		var group: Dictionary = occupants.get(roster_pawn, {})
		if roster_house > 0 and int(group.get("house", 0)) != roster_house:
			group = {}
			for candidate in occupants.values():
				if candidate["house"] == roster_house:
					group = candidate
					break
		if not group.is_empty():
			_set_roster_text(group)
		else:
			roster.hide()

func _get_marker(pawn: Node2D, local: bool) -> Button:
	if markers.has(pawn):
		return markers[pawn]
	var marker := Button.new()
	marker.name = "Nickname"
	marker.set_meta("ui_compact_button", true)
	marker.z_index = 2
	marker.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var outline := ACCENT if local else BORDER
	marker.add_theme_stylebox_override("normal", _surface_style(outline, Color(0.05, 0.08, 0.14, 0.86), 8, 3))
	marker.add_theme_stylebox_override("hover", _surface_style(outline, Color("26354d"), 8, 3))
	marker.add_theme_stylebox_override("pressed", _surface_style(outline, Color("344663"), 8, 3))
	marker.add_theme_stylebox_override("focus", _surface_style(ACCENT, Color.TRANSPARENT, 0, 0))
	marker.pressed.connect(_show_roster.bind(pawn))

	pawn.add_child(marker)
	markers[pawn] = marker
	return marker

func _text_width(marker: Button, value: String) -> float:
	var font := marker.get_theme_font("font")
	return font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, marker.get_theme_font_size("font_size")).x

func _short_nickname(marker: Button, names: Array) -> String:
	var nickname := str(names[0]).strip_edges().replace("\n", " ")
	var suffix := " +%d" % (names.size() - 1) if names.size() > 1 else ""
	if nickname.length() <= 28 and _text_width(marker, nickname + suffix) <= MAX_NICKNAME_WIDTH:
		return nickname + suffix
	var abbreviated := nickname.left(28)
	while not abbreviated.is_empty() and _text_width(marker, abbreviated + "…" + suffix) > MAX_NICKNAME_WIDTH:
		abbreviated = abbreviated.left(-1)
	return abbreviated + "…" + suffix

func _process(_delta: float) -> void :
	_place_markers()

func _place_markers() -> void :
	var bounds := get_viewport_rect().grow(-8.0)
	var reserved := blocked_areas.duplicate()
	var centers: Dictionary[Node2D, Vector2] = {}
	for pawn in occupants:
		var center := pawn.get_global_transform_with_canvas().origin
		centers[pawn] = center
		var head := float(occupants[pawn]["head"])
		reserved.append(Rect2(center - Vector2(31.0, head), Vector2(62.0, head * 2.0)))
	for pawn in occupants:
		var marker := markers[pawn]
		var center := centers[pawn]
		var head := float(occupants[pawn]["head"])
		var preferred := center - Vector2(marker.size.x * 0.5, head + NAME_GAP + marker.size.y)
		var placement := Rect2()
		for offset in LABEL_OFFSETS:
			var origin := preferred + offset
			origin.x = clampf(origin.x, bounds.position.x, bounds.end.x - marker.size.x)
			var candidate := Rect2(origin, marker.size)
			if bounds.encloses(candidate) and not _overlaps(candidate, reserved):
				placement = candidate
				break
		marker.visible = placement.has_area()
		if marker.visible:
			marker.position = placement.position - center
			reserved.append(placement.grow(3.0))

func _overlaps(candidate: Rect2, reserved: Array[Rect2]) -> bool:
	for area in reserved:
		if candidate.intersects(area):
			return true
	return false

func _show_roster(pawn: Node2D) -> void :
	if not occupants.has(pawn):
		return
	var group: Dictionary = occupants[pawn]
	roster_pawn = pawn
	roster_house = group["house"]
	_set_roster_text(group)
	var available := get_viewport_rect().size
	var height := clampi(120 + group["names"].size() * 32, 164, mini(396, int(available.y) - 32))
	roster.popup_centered(Vector2i(mini(380, int(available.x) - 32), height))

func _set_roster_text(group: Dictionary) -> void :
	UITheme.apply_title(roster_title, 22, UITheme.TEXT_INVERSE)
	UITheme.apply_subtitle(roster_names, 16, UITheme.TEXT_INVERSE)
	roster_title.text = "Jogadores na casa %d" % roster_house if roster_house > 0 else "Jogador em movimento"
	roster_names.text = "\n".join(group["names"])

func _surface_style(border_color: Color, fill: Color, horizontal_padding: int, vertical_padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = horizontal_padding
	style.content_margin_right = horizontal_padding
	style.content_margin_top = vertical_padding
	style.content_margin_bottom = vertical_padding
	return style
