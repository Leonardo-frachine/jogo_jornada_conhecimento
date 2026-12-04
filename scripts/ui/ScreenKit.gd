extends RefCounted
class_name ScreenKit

# Blocos de montagem das telas: fundo de expedicao, coluna rolavel centralizada,
# cartoes, mensagens de estado e marca. Mantem espacamento e hierarquia iguais
# em todas as telas sem depender de posicoes fixas.

const SettingsButtonLayout := preload("res://ui/settings/SettingsButtonLayout.gd")
const MARK_TEXTURE := preload("res://imagens/logo_jogo/jornada_exe_icon.png")


static func add_backdrop(root: Control) -> ExpeditionBackdrop:
	var backdrop := ExpeditionBackdrop.new()
	backdrop.name = "Backdrop"
	root.add_child(backdrop)
	root.move_child(backdrop, 0)
	return backdrop


static func scroll_page(root: Control, max_width: float = 560.0, center_vertically: bool = true, top_margin: float = SettingsButtonLayout.TOP_BAND_HEIGHT) -> Dictionary:
	# ScrollContainer de tela cheia + coluna centralizada. Com texto ampliado ou teclado
	# virtual aberto, o conteudo rola em vez de ser cortado.
	var scroll := ScrollContainer.new()
	scroll.name = "PageScroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	root.add_child(scroll)
	var column := CenteredColumn.new()
	column.name = "Column"
	column.max_width = max_width
	column.center_vertically = center_vertically
	column.top_margin = top_margin
	column.bottom_margin = 24.0
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return {"scroll": scroll, "column": column}


static func card(padding: int = UITheme.SPACE_XL, background: Color = UITheme.SURFACE) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.make_card_style(background, UITheme.RADIUS_L, padding))
	return panel


static func vbox(separation: int = UITheme.SPACE_L) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box


static func hbox(separation: int = UITheme.SPACE_M) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box


static func brand_row(compact: bool = false) -> HBoxContainer:
	# Marca curta para o topo das telas internas: icone + nome do jogo.
	var row := hbox(UITheme.SPACE_S)
	var icon := TextureRect.new()
	icon.texture = MARK_TEXTURE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(32, 32) if compact else Vector2(40, 40)
	row.add_child(icon)
	var label := Label.new()
	label.text = "Jornada do Conhecimento"
	UITheme.apply_font_only(label, UITheme.TEXT_BODY if compact else UITheme.TEXT_BODY_L)
	label.add_theme_color_override("font_color", UITheme.FOREST)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	return row


static func status_box(message: String = "", color: Color = UITheme.STATUS_INFO) -> PanelContainer:
	# Caixa de estado com icone textual: a cor nunca e a unica pista.
	var panel := PanelContainer.new()
	panel.name = "StatusBox"
	var row := hbox(UITheme.SPACE_S)
	row.name = "Row"
	panel.add_child(row)
	var icon := Icons.rect("info", 22, color)
	icon.name = "Icon"
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var label := Label.new()
	label.name = "Message"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	set_status(panel, message, color)
	return panel


static func set_status(panel: PanelContainer, message: String, color: Color = UITheme.STATUS_INFO) -> void:
	if panel == null:
		return
	var label := panel.get_node_or_null("Row/Message") as Label
	var icon := panel.get_node_or_null("Row/Icon") as TextureRect
	panel.visible = not message.is_empty()
	UITheme.apply_status_panel(panel, color)
	if label == null:
		return
	var icon_name := "info"
	if color == UITheme.STATUS_ERROR or color == UITheme.STATUS_WARNING:
		icon_name = "warning"
	elif color == UITheme.STATUS_SUCCESS:
		icon_name = "check"
	if icon != null:
		icon.texture = Icons.texture(icon_name, 44, color)
	label.text = message
	UITheme.apply_body_font(label, UITheme.TEXT_BODY, UITheme.INK)


static func field(label_text: String, hint_text: String = "") -> Dictionary:
	# Campo com rotulo visivel, dica opcional e area de erro logo abaixo.
	var box := vbox(UITheme.SPACE_XS + 2)
	var label := Label.new()
	label.text = label_text
	UITheme.apply_field_label(label, UITheme.TEXT_BODY)
	box.add_child(label)
	var input := LineEdit.new()
	input.placeholder_text = hint_text
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_line_edit(input)
	box.add_child(input)
	var error := Label.new()
	error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_font(error, UITheme.TEXT_CAPTION + 1, UITheme.STATUS_ERROR)
	error.visible = false
	box.add_child(error)
	return {"box": box, "label": label, "input": input, "error": error}


static func set_field_error(field_parts: Dictionary, message: String) -> void:
	var error := field_parts.get("error") as Label
	var input := field_parts.get("input") as LineEdit
	if error != null:
		error.text = message
		error.visible = not message.is_empty()
	UITheme.apply_field_error(input, not message.is_empty())


static func spacer(height: float) -> Control:
	var control := Control.new()
	control.custom_minimum_size = Vector2(0, height)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return control


static func is_compact(viewport_size: Vector2) -> bool:
	return viewport_size.x < 720.0


static func is_portrait(viewport_size: Vector2) -> bool:
	return viewport_size.y > viewport_size.x
