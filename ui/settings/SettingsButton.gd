extends TextureButton

# Botao reutilizavel que concentra layout e comportamento das configuracoes.
const Layout := preload("res://ui/settings/SettingsButtonLayout.gd")


func _ready() -> void:
	apply_standard_layout()
	focus_mode = Control.FOCUS_ALL
	tooltip_text = "Configurações (som, texto e efeitos)"
	# A propria instancia abre o menu para evitar callbacks repetidos em cada tela.
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	for signal_name in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited"]:
		connect(signal_name, queue_redraw)


func apply_standard_layout() -> void:
	# Ancoras no canto superior direito mantem tamanho e margem em qualquer resolucao.
	custom_minimum_size = Layout.BUTTON_SIZE
	anchor_left = 1.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 0.0
	offset_left = -Layout.BUTTON_SIZE.x - Layout.SCREEN_MARGIN
	offset_top = Layout.SCREEN_MARGIN
	offset_right = -Layout.SCREEN_MARGIN
	offset_bottom = Layout.SCREEN_MARGIN + Layout.BUTTON_SIZE.y
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_END
	ignore_texture_size = true
	stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED


func _draw() -> void:
	# Fundo circular claro garante contraste do icone sobre qualquer cena.
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	var hovered := is_hovered()
	draw_circle(center, radius, UITheme.SURFACE if not hovered else UITheme.SURFACE_ALT)
	draw_arc(center, radius - 1.0, 0.0, TAU, 48, UITheme.LINE_STRONG, 2.0, true)
	# O icone e desenhado por cima do circulo (o desenho nativo fica por baixo).
	if texture_normal != null:
		var inset := size * 0.18
		draw_texture_rect(texture_normal, Rect2(inset, size - inset * 2.0), false)
	if has_focus():
		draw_arc(center, radius + 3.0, 0.0, TAU, 48, UITheme.FOCUS, 3.0, true)


func _on_pressed() -> void:
	SettingsManager.open_menu()
