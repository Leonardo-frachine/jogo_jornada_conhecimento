extends RefCounted
class_name UITheme

# Sistema visual do Jornada do Conhecimento ("expedição pelo conhecimento").
# Centraliza cores, tipografia, espaçamentos e estados dos controles. As telas
# continuam chamando as mesmas funções de antes; o tema global (build_global_theme)
# cobre também os controles criados em tempo de execução.

const FONT_RESOURCE := preload("res://fonts/Fredoka-Bold.ttf")

# --- Paleta base -----------------------------------------------------------
# Tinta e papel: texto escuro sobre superfícies claras, legível quando projetado.
const INK := Color("1b2b3a")
const INK_MUTED := Color("4a5868")
const PAPER := Color("f6f0e1")
const SURFACE := Color("fffcf5")
const SURFACE_ALT := Color("f1e9d6")
const LINE := Color("d9cba8")
const LINE_STRONG := Color("a8946a")
# Marca: verde-floresta da expedição e o dourado do caminho (ação principal).
const FOREST := Color("1f4a3d")
const FOREST_LIGHT := Color("2e6b57")
const SUN := Color("f2b233")
const SUN_DARK := Color("8a5d08")
const SKY := Color("1f6fa8")
const FOCUS := Color("0b5cad")
# Estados: sempre acompanhados de texto ou ícone na interface.
const STATUS_SUCCESS := Color("1d7a4c")
const STATUS_WARNING := Color("8f5600")
const STATUS_ERROR := Color("b42318")
const STATUS_INFO := Color("1f5f99")
const SUCCESS_BG := Color("e3f4ea")
const ERROR_BG := Color("fde8e6")
const WARNING_BG := Color("fff1d6")
const INFO_BG := Color("e4eef8")
# Faixas de dificuldade do tabuleiro (casas 1-7, 8-14, 15-21, 22-28).
const LEVEL_COLORS: Array[Color] = [Color("2f8a5b"), Color("2b6fad"), Color("b86412"), Color("7d3c98")]
const LEVEL_NAMES: Array[String] = ["Fácil", "Médio", "Difícil", "Especial"]

# --- Nomes antigos (compatibilidade com as telas existentes) ---------------
const TEXT_PRIMARY := INK
const TEXT_MUTED := INK_MUTED
const TEXT_INVERSE := Color("fdfbf6")
const TEXT_PRIMARY_COLOR := TEXT_PRIMARY
const TEXT_SECONDARY_COLOR := TEXT_MUTED
const TEXT_ON_DARK_COLOR := TEXT_INVERSE

const APP_BACKGROUND := PAPER
const APP_SURFACE := SURFACE
const APP_SURFACE_ALT := SURFACE_ALT
const APP_BORDER := LINE
const APP_TEXT := INK
const APP_MUTED := INK_MUTED
const APP_ACCENT := SUN
const APP_ACCENT_DARK := SUN_DARK
const APP_SIDEBAR := FOREST
const APP_SIDEBAR_BORDER := FOREST_LIGHT
const APP_SIDEBAR_TEXT := TEXT_INVERSE
const APP_SIDEBAR_MUTED := Color("cfe1d8")
const APP_GLOW_PRIMARY := Color(0.95, 0.70, 0.20, 0.16)
const APP_GLOW_SECONDARY := Color(0.12, 0.29, 0.24, 0.10)

const PROFESSOR_BACKGROUND := APP_BACKGROUND
const PROFESSOR_SURFACE := APP_SURFACE
const PROFESSOR_SURFACE_ALT := APP_SURFACE_ALT
const PROFESSOR_BORDER := APP_BORDER
const PROFESSOR_TEXT := APP_TEXT
const PROFESSOR_MUTED := APP_MUTED
const PROFESSOR_ACCENT := APP_ACCENT
const PROFESSOR_ACCENT_DARK := APP_ACCENT_DARK
const PROFESSOR_SIDEBAR := APP_SIDEBAR
const PROFESSOR_SIDEBAR_BORDER := APP_SIDEBAR_BORDER
const PROFESSOR_SIDEBAR_TEXT := APP_SIDEBAR_TEXT
const PROFESSOR_SIDEBAR_MUTED := APP_SIDEBAR_MUTED

# --- Escala de espaçamento e raios ----------------------------------------
const SPACE_XS := 4
const SPACE_S := 8
const SPACE_M := 12
const SPACE_L := 16
const SPACE_XL := 24
const SPACE_XXL := 32
const RADIUS_S := 10
const RADIUS_M := 14
const RADIUS_L := 20
const TOUCH_MIN := 48.0

# --- Escala tipográfica (tamanhos base, antes da ampliação de texto) -------
const TEXT_CAPTION := 15
const TEXT_BODY := 18
const TEXT_BODY_L := 20
const TEXT_TITLE_S := 22
const TEXT_TITLE := 28
const TEXT_DISPLAY := 36

const BUTTON_PRIMARY := "primary"
const BUTTON_SECONDARY := "secondary"
const BUTTON_SURFACE := "surface"
const BUTTON_DANGER := "danger"
const BUTTON_GHOST := "ghost"
const BUTTON_TAB_ACTIVE := "tab_active"
const BUTTON_TAB_INACTIVE := "tab_inactive"

static var _global_theme: Theme

# ---------------------------------------------------------------------------
# Tipografia
# ---------------------------------------------------------------------------
static func body_font() -> Font:
	# Fonte de leitura (texto corrido, enunciados, tabelas): a fonte padrão do Godot.
	return ThemeDB.fallback_font

static func apply_font_only(control: Control, font_size: int = -1) -> void:
	# Fonte de marca (títulos, botões, números). Mantém a assinatura antiga.
	if control == null:
		return
	control.add_theme_font_override("font", FONT_RESOURCE)
	_apply_size(control, font_size)

static func apply_body_font(control: Control, font_size: int = TEXT_BODY, color: Color = INK) -> void:
	# Texto de leitura com tamanho acessível e cor de alto contraste.
	if control == null:
		return
	control.add_theme_font_override("font", body_font())
	if control is RichTextLabel:
		control.add_theme_font_override("normal_font", body_font())
		control.add_theme_font_override("bold_font", FONT_RESOURCE)
		control.add_theme_color_override("default_color", color)
	else:
		control.add_theme_color_override("font_color", color)
	_apply_size(control, font_size)

static func _apply_size(control: Control, font_size: int) -> void:
	if font_size <= 0:
		return
	var accessibility_manager := _get_accessibility_manager()
	# A ampliação de texto escolhida pelo usuário é aplicada pelo autoload.
	if accessibility_manager != null and accessibility_manager.has_method("apply_font_size"):
		accessibility_manager.call("apply_font_size", control, font_size)
	else:
		control.add_theme_font_size_override("font_size", font_size)

static func apply_font_tree(root: Node) -> void:
	# Mantido por compatibilidade: o tema global já define a fonte padrão.
	if root == null:
		return
	if root is Button or (root is Label and (root as Label).has_theme_font_override("font")):
		apply_font_only(root as Control)
	for child in root.get_children():
		apply_font_tree(child)

static func apply_title(label: Label, font_size: int = TEXT_TITLE, color: Color = INK) -> void:
	if label == null:
		return
	apply_font_only(label, font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

static func apply_subtitle(label: Label, font_size: int = TEXT_BODY, color: Color = INK_MUTED) -> void:
	if label == null:
		return
	apply_body_font(label, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

static func apply_field_label(label: Label, font_size: int = TEXT_BODY, color: Color = INK) -> void:
	if label == null:
		return
	apply_font_only(label, font_size)
	label.add_theme_color_override("font_color", color)

static func apply_eyebrow(label: Label, color: Color = FOREST_LIGHT, font_size: int = TEXT_CAPTION) -> void:
	# Rótulo curto acima de títulos ("Etapa 1 de 3", "Sala").
	if label == null:
		return
	apply_font_only(label, font_size)
	label.add_theme_color_override("font_color", color)

# ---------------------------------------------------------------------------
# Superfícies
# ---------------------------------------------------------------------------
static func apply_surface_panel(panel: Control) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", make_card_style())

static func apply_page_shell(panel: Control) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", _make_surface_style(PAPER, Color(0, 0, 0, 0), 0, 0, 0, 0, Color(0, 0, 0, 0), 0))

static func apply_overlay_panel(panel: Control) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", make_card_style(SURFACE, RADIUS_L, SPACE_XL))

static func make_card_style(background: Color = SURFACE, radius: int = RADIUS_L, padding: int = SPACE_XL, border: Color = LINE) -> StyleBoxFlat:
	return _make_surface_style(background, border, 1, radius, padding, padding, Color(0.11, 0.09, 0.04, 0.10), 10)

static func make_inset_style(background: Color = SURFACE_ALT, radius: int = RADIUS_M, padding: int = SPACE_L) -> StyleBoxFlat:
	return _make_surface_style(background, Color(0, 0, 0, 0), 0, radius, padding, padding, Color(0, 0, 0, 0), 0)

static func make_status_style(color: Color, padding: int = SPACE_M) -> StyleBoxFlat:
	# Caixa de mensagem de estado: fundo suave, barra lateral forte.
	var background := SUCCESS_BG
	if color == STATUS_ERROR:
		background = ERROR_BG
	elif color == STATUS_WARNING:
		background = WARNING_BG
	elif color == STATUS_INFO:
		background = INFO_BG
	var style := _make_surface_style(background, color, 0, RADIUS_M, padding + 4, padding, Color(0, 0, 0, 0), 0)
	style.border_width_left = 5
	return style

static func apply_status_panel(panel: Control, color: Color) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", make_status_style(color))

static func make_pill_style(background: Color, border: Color = Color(0, 0, 0, 0), padding_h: int = SPACE_M, padding_v: int = SPACE_XS) -> StyleBoxFlat:
	return _make_surface_style(background, border, 1 if border.a > 0.0 else 0, 999, padding_h, padding_v, Color(0, 0, 0, 0), 0)

static func make_focus_style(radius: int = RADIUS_M) -> StyleBoxFlat:
	# Anel de foco visível para teclado: contorno azul por fora do controle.
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = FOCUS
	style.set_border_width_all(3)
	style.set_corner_radius_all(radius + 3)
	style.expand_margin_left = 3
	style.expand_margin_right = 3
	style.expand_margin_top = 3
	style.expand_margin_bottom = 3
	return style

# ---------------------------------------------------------------------------
# Campos e botões
# ---------------------------------------------------------------------------
static func apply_line_edit(line_edit: LineEdit, font_size: int = TEXT_BODY_L) -> void:
	if line_edit == null:
		return
	line_edit.custom_minimum_size.y = maxf(line_edit.custom_minimum_size.y, 52.0)
	apply_body_font(line_edit, font_size)
	line_edit.add_theme_stylebox_override("normal", _field_style(LINE_STRONG, 1))
	line_edit.add_theme_stylebox_override("focus", make_focus_style(RADIUS_M))
	line_edit.add_theme_stylebox_override("read_only", _make_surface_style(SURFACE_ALT, LINE, 1, RADIUS_M, 16, 12, Color(0, 0, 0, 0), 0))
	line_edit.add_theme_color_override("font_color", INK)
	line_edit.add_theme_color_override("font_placeholder_color", Color("6b7684"))
	line_edit.add_theme_color_override("caret_color", INK)
	line_edit.add_theme_color_override("selection_color", Color(SKY, 0.28))

static func apply_field_error(line_edit: LineEdit, has_error: bool) -> void:
	# Borda vermelha + mensagem de texto (a mensagem fica a cargo da tela).
	if line_edit == null:
		return
	line_edit.add_theme_stylebox_override("normal", _field_style(STATUS_ERROR if has_error else LINE_STRONG, 2 if has_error else 1))

static func _field_style(border: Color, width: int) -> StyleBoxFlat:
	return _make_surface_style(Color.WHITE, border, width, RADIUS_M, 16, 12, Color(0, 0, 0, 0), 0)

static func apply_button(button: Button, variant: String = BUTTON_PRIMARY, font_size: int = TEXT_BODY_L) -> void:
	if button == null:
		return
	var scheme := _button_scheme(variant)
	var radius := RADIUS_M
	var padding_h := 22
	var padding_v := 12
	# Botões compactos de barras de ferramentas mantêm área de toque mínima.
	if button.custom_minimum_size.y > 0.0 and button.custom_minimum_size.y <= 46.0:
		padding_h = 16
		padding_v = 8
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, TOUCH_MIN)
	apply_font_only(button, font_size)
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if button.get_parent() is Container and button.autowrap_mode == TextServer.AUTOWRAP_OFF:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_constant_override("h_separation", 10)
	button.add_theme_constant_override("icon_max_width", 28)
	var font: Color = scheme["font"]
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, font)
	button.add_theme_color_override("font_disabled_color", Color(font, 0.55))
	var border_width := 2 if variant in [BUTTON_SURFACE, BUTTON_TAB_INACTIVE] else 0
	var background: Color = scheme["background"]
	var border: Color = scheme["border"]
	var shadow := Color(0.11, 0.09, 0.04, 0.14) if variant in [BUTTON_PRIMARY, BUTTON_SECONDARY, BUTTON_DANGER] else Color(0, 0, 0, 0)
	button.add_theme_stylebox_override("normal", _make_surface_style(background, border, border_width, radius, padding_h, padding_v, shadow, 3))
	button.add_theme_stylebox_override("hover", _make_surface_style(scheme["hover"], border, border_width, radius, padding_h, padding_v, shadow, 5))
	button.add_theme_stylebox_override("pressed", _make_surface_style(scheme["pressed"], border, border_width, radius, padding_h, padding_v, Color(0, 0, 0, 0), 0))
	button.add_theme_stylebox_override("hover_pressed", _make_surface_style(scheme["pressed"], border, border_width, radius, padding_h, padding_v, Color(0, 0, 0, 0), 0))
	button.add_theme_stylebox_override("disabled", _make_surface_style(Color(background, 0.45), Color(border, 0.4), border_width, radius, padding_h, padding_v, Color(0, 0, 0, 0), 0))
	button.add_theme_stylebox_override("focus", make_focus_style(radius))

static func apply_toggle_button(button: Button, enabled: bool, font_size: int = TEXT_BODY) -> void:
	if button == null:
		return
	apply_button(button, BUTTON_TAB_ACTIVE if enabled else BUTTON_TAB_INACTIVE, font_size)

static func _button_scheme(variant: String) -> Dictionary:
	match variant:
		BUTTON_SECONDARY:
			return {"background": FOREST, "hover": FOREST_LIGHT, "pressed": FOREST.darkened(0.2), "border": FOREST, "font": TEXT_INVERSE}
		BUTTON_SURFACE:
			return {"background": SURFACE, "hover": SURFACE_ALT, "pressed": SURFACE_ALT.darkened(0.06), "border": LINE_STRONG, "font": INK}
		BUTTON_DANGER:
			return {"background": STATUS_ERROR, "hover": STATUS_ERROR.lightened(0.1), "pressed": STATUS_ERROR.darkened(0.15), "border": STATUS_ERROR, "font": TEXT_INVERSE}
		BUTTON_GHOST:
			return {"background": Color(0, 0, 0, 0), "hover": Color(FOREST, 0.08), "pressed": Color(FOREST, 0.14), "border": Color(0, 0, 0, 0), "font": FOREST}
		BUTTON_TAB_ACTIVE:
			return {"background": FOREST, "hover": FOREST_LIGHT, "pressed": FOREST.darkened(0.2), "border": FOREST, "font": TEXT_INVERSE}
		BUTTON_TAB_INACTIVE:
			return {"background": SURFACE, "hover": SURFACE_ALT, "pressed": SURFACE_ALT.darkened(0.06), "border": LINE, "font": INK}
		_:
			return {"background": SUN, "hover": SUN.lightened(0.12), "pressed": SUN.darkened(0.1), "border": SUN_DARK, "font": INK}

# ---------------------------------------------------------------------------
# Tema global: padrões para todo controle, inclusive os criados em código.
# ---------------------------------------------------------------------------
static func build_global_theme() -> Theme:
	if _global_theme != null:
		return _global_theme
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = TEXT_BODY

	for type_name in ["Label", "RichTextLabel", "LineEdit", "TextEdit", "Button", "CheckBox", "CheckButton", "OptionButton", "MenuButton", "ItemList", "Tree", "PopupMenu", "TabBar", "SpinBox"]:
		theme.set_color("font_color", type_name, INK)
	theme.set_color("default_color", "RichTextLabel", INK)
	theme.set_color("font_placeholder_color", "LineEdit", Color("6b7684"))
	theme.set_color("font_placeholder_color", "TextEdit", Color("6b7684"))
	theme.set_color("font_disabled_color", "Button", Color(INK, 0.5))

	var focus := make_focus_style()
	for type_name in ["Button", "CheckBox", "CheckButton", "OptionButton", "MenuButton", "LineEdit", "TextEdit", "ItemList", "Tree", "TabBar", "LinkButton", "TextureButton", "HSlider", "VSlider", "SpinBox"]:
		theme.set_stylebox("focus", type_name, focus)

	var surface_button := _make_surface_style(SURFACE, LINE_STRONG, 2, RADIUS_M, 18, 10, Color(0, 0, 0, 0), 0)
	theme.set_stylebox("normal", "Button", surface_button)
	theme.set_stylebox("hover", "Button", _make_surface_style(SURFACE_ALT, LINE_STRONG, 2, RADIUS_M, 18, 10, Color(0, 0, 0, 0), 0))
	theme.set_stylebox("pressed", "Button", _make_surface_style(SURFACE_ALT.darkened(0.06), LINE_STRONG, 2, RADIUS_M, 18, 10, Color(0, 0, 0, 0), 0))
	theme.set_stylebox("disabled", "Button", _make_surface_style(Color(SURFACE, 0.6), Color(LINE, 0.6), 2, RADIUS_M, 18, 10, Color(0, 0, 0, 0), 0))
	theme.set_font("font", "Button", FONT_RESOURCE)
	for type_name in ["OptionButton", "MenuButton"]:
		theme.set_stylebox("normal", type_name, surface_button)
		theme.set_stylebox("hover", type_name, theme.get_stylebox("hover", "Button"))
		theme.set_stylebox("pressed", type_name, theme.get_stylebox("pressed", "Button"))
		theme.set_stylebox("disabled", type_name, theme.get_stylebox("disabled", "Button"))

	theme.set_stylebox("normal", "LineEdit", _field_style(LINE_STRONG, 1))
	theme.set_stylebox("read_only", "LineEdit", _make_surface_style(SURFACE_ALT, LINE, 1, RADIUS_M, 16, 12, Color(0, 0, 0, 0), 0))
	theme.set_stylebox("normal", "TextEdit", _field_style(LINE_STRONG, 1))
	theme.set_color("caret_color", "LineEdit", INK)
	theme.set_color("selection_color", "LineEdit", Color(SKY, 0.28))

	theme.set_stylebox("panel", "Panel", make_card_style())
	theme.set_stylebox("panel", "PanelContainer", make_card_style())
	theme.set_stylebox("panel", "PopupPanel", make_card_style(SURFACE, RADIUS_L, SPACE_L))
	theme.set_stylebox("panel", "PopupMenu", make_card_style(SURFACE, RADIUS_M, SPACE_S))
	theme.set_stylebox("hover", "PopupMenu", _make_surface_style(INFO_BG, Color(0, 0, 0, 0), 0, RADIUS_S, 12, 10, Color(0, 0, 0, 0), 0))
	theme.set_color("font_hover_color", "PopupMenu", INK)
	theme.set_constant("v_separation", "PopupMenu", 14)
	theme.set_stylebox("panel", "AcceptDialog", _make_surface_style(SURFACE, Color(0, 0, 0, 0), 0, 0, 24, 20, Color(0, 0, 0, 0), 0))
	theme.set_stylebox("embedded_border", "Window", _make_surface_style(SURFACE, LINE_STRONG, 1, RADIUS_L, 0, 0, Color(0, 0, 0, 0.25), 18))
	theme.set_stylebox("embedded_unfocused_border", "Window", _make_surface_style(SURFACE, LINE_STRONG, 1, RADIUS_L, 0, 0, Color(0, 0, 0, 0.2), 14))
	theme.set_color("title_color", "Window", INK)
	theme.set_font("title_font", "Window", FONT_RESOURCE)
	theme.set_font_size("title_font_size", "Window", TEXT_BODY_L)
	theme.set_constant("title_height", "Window", 44)

	theme.set_stylebox("panel", "TooltipPanel", _make_surface_style(INK, INK, 0, RADIUS_S, 12, 8, Color(0, 0, 0, 0.2), 6))
	theme.set_color("font_color", "TooltipLabel", TEXT_INVERSE)

	# Barras de rolagem largas o bastante para o dedo e visíveis sobre papel.
	var scroll_track := make_pill_style(Color(INK, 0.06), Color(0, 0, 0, 0), 6, 6)
	var scroll_grab := make_pill_style(Color(INK, 0.38), Color(0, 0, 0, 0), 6, 6)
	for type_name in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", type_name, scroll_track)
		theme.set_stylebox("grabber", type_name, scroll_grab)
		theme.set_stylebox("grabber_highlight", type_name, make_pill_style(Color(INK, 0.55), Color(0, 0, 0, 0), 6, 6))
		theme.set_stylebox("grabber_pressed", type_name, make_pill_style(Color(INK, 0.7), Color(0, 0, 0, 0), 6, 6))

	theme.set_stylebox("background", "ProgressBar", make_pill_style(SURFACE_ALT, LINE, 0, 0))
	theme.set_stylebox("fill", "ProgressBar", make_pill_style(FOREST_LIGHT, Color(0, 0, 0, 0), 0, 0))
	theme.set_color("font_color", "ProgressBar", INK)

	theme.set_stylebox("tab_selected", "TabBar", _make_surface_style(FOREST, FOREST, 0, RADIUS_S, 16, 10, Color(0, 0, 0, 0), 0))
	theme.set_stylebox("tab_unselected", "TabBar", _make_surface_style(SURFACE_ALT, LINE, 1, RADIUS_S, 16, 10, Color(0, 0, 0, 0), 0))
	theme.set_color("font_selected_color", "TabBar", TEXT_INVERSE)
	theme.set_color("font_unselected_color", "TabBar", INK)

	theme.set_stylebox("panel", "ItemList", _field_style(LINE, 1))
	theme.set_stylebox("selected", "ItemList", _make_surface_style(INFO_BG, SKY, 1, RADIUS_S, 8, 6, Color(0, 0, 0, 0), 0))
	theme.set_stylebox("panel", "Tree", _field_style(LINE, 1))
	theme.set_constant("h_separation", "HBoxContainer", SPACE_M)
	theme.set_constant("separation", "HBoxContainer", SPACE_M)
	theme.set_constant("separation", "VBoxContainer", SPACE_M)
	theme.set_constant("separation", "BoxContainer", SPACE_M)
	theme.set_constant("h_separation", "GridContainer", SPACE_M)
	theme.set_constant("v_separation", "GridContainer", SPACE_M)
	theme.set_constant("h_separation", "HFlowContainer", SPACE_S)
	theme.set_constant("v_separation", "HFlowContainer", SPACE_S)
	theme.set_color("font_color", "CheckBox", INK)
	theme.set_color("font_color", "CheckButton", INK)
	_global_theme = theme
	return theme

# ---------------------------------------------------------------------------
# Utilitários
# ---------------------------------------------------------------------------
static func level_color(level: int) -> Color:
	return LEVEL_COLORS[clampi(level, 1, 4) - 1]

static func level_name(level: int) -> String:
	return LEVEL_NAMES[clampi(level, 1, 4) - 1]

static func make_label(text: String, font_size: int = TEXT_BODY, color: Color = INK, heading: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if heading:
		apply_font_only(label, font_size)
		label.add_theme_color_override("font_color", color)
	else:
		apply_body_font(label, font_size, color)
	return label

static func make_button(text: String, variant: String = BUTTON_PRIMARY, font_size: int = TEXT_BODY_L) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	apply_button(button, variant, font_size)
	return button

static func _make_surface_style(
	background: Color,
	border: Color,
	border_width: int = 2,
	radius: int = 18,
	padding_horizontal: int = 18,
	padding_vertical: int = 14,
	shadow_color: Color = Color(0.0, 0.0, 0.0, 0.12),
	shadow_size: int = 8
) -> StyleBoxFlat:
	# Cada chamada cria um StyleBox novo para não compartilhar estado entre controles.
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_border_width_all(border_width)
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding_horizontal
	style.content_margin_top = padding_vertical
	style.content_margin_right = padding_horizontal
	style.content_margin_bottom = padding_vertical
	style.shadow_color = shadow_color
	style.shadow_size = shadow_size
	style.shadow_offset = Vector2(0, 3)
	style.anti_aliasing = true
	return style

static func _tint(color_value: Color, amount: float) -> Color:
	return color_value.lerp(Color(1.0, 1.0, 1.0, color_value.a), clampf(amount, 0.0, 1.0))

static func _shade(color_value: Color, amount: float) -> Color:
	return color_value.lerp(Color(0.0, 0.0, 0.0, color_value.a), clampf(amount, 0.0, 1.0))

static func _get_accessibility_manager() -> Node:
	var main_loop := Engine.get_main_loop()
	if not main_loop is SceneTree:
		return null
	return (main_loop as SceneTree).root.get_node_or_null("AccessibilityManager")
