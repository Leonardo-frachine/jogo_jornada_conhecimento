extends Node

# Aplica escala de fonte, altura minima de toque, tema global, escala de layout
# responsiva e a preferencia de movimento reduzido a todas as cenas.
signal reduced_motion_changed(enabled: bool)
signal layout_scale_changed

const META_BASE_FONT_SIZE := &"accessibility_base_font_size"
const META_BASE_MIN_HEIGHT := &"accessibility_base_min_height"
const META_APPLIED_MIN_HEIGHT := &"accessibility_applied_min_height"
const MIN_TOUCH_HEIGHT := 48.0
# A interface usa "pixels de layout" proximos ao pixel CSS do navegador: um celular de
# 360 px de largura recebe um layout de celular, e nao um desktop encolhido.
const MIN_LAYOUT_SIZE := Vector2(360.0, 360.0)
const LARGE_SCREEN_REFERENCE := Vector2(1440.0, 900.0)

var system_prefers_reduced_motion := false
var layout_scale := 1.0
var _last_window_size := Vector2i.ZERO

func _ready() -> void:
	# Reaplica acessibilidade quando a preferencia de fonte muda.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Evita conexao duplicada do autoload ao sinal global.
	if not SettingsManager.font_scale_changed.is_connected(_on_font_scale_changed):
		SettingsManager.font_scale_changed.connect(_on_font_scale_changed)
	if not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)
	# Observa controles adicionados depois do carregamento inicial, como dialogos dinamicos.
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	# Tema global: foco visivel, campos, rolagem e janelas com a identidade do jogo.
	var root := get_tree().root
	root.theme = UITheme.build_global_theme()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if not root.size_changed.is_connected(_update_layout_scale):
		root.size_changed.connect(_update_layout_scale)
	_update_layout_scale()
	_detect_reduced_motion()
	call_deferred("refresh_all")

func _process(_delta: float) -> void:
	# Alguns navegadores nao avisam o giro do aparelho; confere o tamanho real da janela.
	if DisplayServer.window_get_size() != _last_window_size:
		_update_layout_scale()

func _update_layout_scale() -> void:
	var window_size := DisplayServer.window_get_size()
	if window_size.x <= 0 or window_size.y <= 0:
		return
	_last_window_size = window_size
	var device_ratio := _device_pixel_ratio()
	var css_size := Vector2(window_size) / device_ratio
	# Telas grandes (projetor, monitor 4K) ganham interface proporcionalmente maior.
	var boost := clampf(minf(css_size.x / LARGE_SCREEN_REFERENCE.x, css_size.y / LARGE_SCREEN_REFERENCE.y), 1.0, 2.0)
	var scale := device_ratio * boost
	# Janelas muito pequenas reduzem a escala para manter a area minima de layout.
	scale = minf(scale, minf(float(window_size.x) / MIN_LAYOUT_SIZE.x, float(window_size.y) / MIN_LAYOUT_SIZE.y))
	scale = maxf(scale, 0.25)
	var layout_size := Vector2i(maxi(1, roundi(window_size.x / scale)), maxi(1, roundi(window_size.y / scale)))
	var root := get_tree().root
	if root.content_scale_size == layout_size and is_equal_approx(layout_scale, scale):
		return
	layout_scale = scale
	root.content_scale_size = layout_size
	layout_scale_changed.emit()

func _device_pixel_ratio() -> float:
	if OS.has_feature("web"):
		var ratio = JavaScriptBridge.eval("window.devicePixelRatio || 1", true)
		if ratio is float or ratio is int:
			return clampf(float(ratio), 0.5, 4.0)
		return 1.0
	return clampf(DisplayServer.screen_get_scale(), 1.0, 4.0)

func _detect_reduced_motion() -> void:
	if not OS.has_feature("web"):
		return
	var result = JavaScriptBridge.eval("!!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches)", true)
	system_prefers_reduced_motion = result == true
	reduced_motion_changed.emit(is_reduced_motion())

func is_reduced_motion() -> bool:
	# Preferencia do sistema/navegador ou a opcao de efeitos visuais desligada no jogo.
	return system_prefers_reduced_motion or not SettingsManager.vfx_enabled

func _on_settings_changed() -> void:
	reduced_motion_changed.emit(is_reduced_motion())

func apply_font_size(control: Control, base_font_size: int) -> void:
	# Referencia invalida ou tamanho nao positivo nao produz override util.
	if control == null or base_font_size <= 0:
		return
	control.set_meta(META_BASE_FONT_SIZE, base_font_size)
	_apply_control(control)

func refresh_all() -> void:
	_apply_subtree(get_tree().root)

func _on_font_scale_changed(_value: float) -> void:
	call_deferred("refresh_all")

func _on_node_added(node: Node) -> void:
	# Somente Controls possuem fonte e tamanho minimo de interface.
	if node is Control:
		call_deferred("_apply_new_control", node)

func _apply_new_control(control) -> void:
	# O deferred pode executar depois que a cena removeu (ou liberou) o controle;
	# por isso o parametro nao e tipado: um objeto ja liberado nao pode ser convertido.
	if not is_instance_valid(control) or not (control as Control).is_inside_tree():
		return
	_apply_subtree(control)

func _apply_subtree(node: Node) -> void:
	# Protege a recursao contra raiz inexistente durante troca de cena.
	if node == null:
		return
	# Aplica apenas em controles capazes de exibir texto.
	if node is Control and _is_text_control(node as Control):
		_apply_control(node as Control)
	# Percorre toda a arvore para alcancar controles aninhados em containers.
	for child in node.get_children():
		_apply_subtree(child)

func _apply_control(control: Control) -> void:
	# Captura o tamanho original uma unica vez para evitar multiplicar a escala repetidamente.
	if not control.has_meta(META_BASE_FONT_SIZE):
		control.set_meta(META_BASE_FONT_SIZE, control.get_theme_font_size("font_size"))

	var base_font_size := maxi(int(control.get_meta(META_BASE_FONT_SIZE, 16)), 1)
	var scaled_font_size := maxi(roundi(float(base_font_size) * SettingsManager.font_scale), 1)
	control.add_theme_font_size_override("font_size", scaled_font_size)
	if control is RichTextLabel:
		control.add_theme_font_size_override("normal_font_size", scaled_font_size)
		control.add_theme_font_size_override("bold_font_size", scaled_font_size)

	# Cada tipo recebe ajustes adicionais para preservar legibilidade e toque.
	if control is Button:
		_prepare_button(control as Button, scaled_font_size)
	# Campos de entrada ganham altura proporcional a fonte.
	elif control is LineEdit or control is TextEdit:
		_prepare_input(control, scaled_font_size)
	# Labels com quebra automatica precisam ocupar a largura oferecida pelo container.
	elif control is Label:
		var label := control as Label
		# Labels de uma linha mantem seu comportamento original.
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _prepare_button(button: Button, scaled_font_size: int) -> void:
	# Seletores (OptionButton) mantem o corte com reticencias: o item escolhido pode ser
	# longo e nao deve alargar a tela; a lista aberta mostra o texto completo.
	if button is OptionButton:
		_apply_minimum_height(button, maxf(MIN_TOUCH_HEIGHT, float(scaled_font_size) + 26.0))
		return
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	# Botoes de resposta e acoes longas pedem quebra de linha; os demais ficam em uma linha.
	if not button.has_meta(&"keep_wrap"):
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
	_apply_minimum_height(button, maxf(MIN_TOUCH_HEIGHT, float(scaled_font_size) + 26.0))

func _prepare_input(control: Control, scaled_font_size: int) -> void:
	_apply_minimum_height(control, maxf(MIN_TOUCH_HEIGHT, float(scaled_font_size) + 28.0))

func _apply_minimum_height(control: Control, required_height: float) -> void:
	# Guarda a altura definida pela tela para nunca reduzi-la. Se a tela mudou a altura
	# depois da ultima aplicacao (ex.: botao principal maior), esse valor vira a nova base.
	var last_applied := float(control.get_meta(META_APPLIED_MIN_HEIGHT, -1.0))
	if not control.has_meta(META_BASE_MIN_HEIGHT) or not is_equal_approx(control.custom_minimum_size.y, last_applied):
		control.set_meta(META_BASE_MIN_HEIGHT, control.custom_minimum_size.y)
	var base_height := float(control.get_meta(META_BASE_MIN_HEIGHT, 0.0))
	control.custom_minimum_size.y = maxf(base_height, required_height)
	control.set_meta(META_APPLIED_MIN_HEIGHT, control.custom_minimum_size.y)

func _is_text_control(control: Control) -> bool:
	# Lista explicita evita alterar controles visuais que nao renderizam texto.
	return (
		control is Label
		or control is Button
		or control is LineEdit
		or control is TextEdit
		or control is RichTextLabel
	)
