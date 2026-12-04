extends Control

# Preparacao da partida em etapas reais (sala -> jogador -> perguntas -> tabuleiro).
# Em caso de erro explica o que houve e oferece o caminho certo: tentar de novo
# (falha de conexao) ou corrigir o codigo (sala nao encontrada), sem perder o que foi digitado.
const GAME_SCENE := "res://scene/game.tscn"
const ENTRY_SCENE := "res://scene/tela_inicial.tscn"
const STEP_TITLES: Array[String] = ["Encontrar sua sala", "Registrar sua entrada", "Carregar as perguntas", "Abrir o tabuleiro"]
const STEP_PREFIXES: Array[String] = ["Procurando", "Registrando", "Carregando", "Tudo pronto"]

var card: PanelContainer
var title: Label
var status_text: Label
var progress_bar: ProgressBar
var steps_box: VBoxContainer
var error_box: PanelContainer
var actions: BoxContainer
var retry_button: Button
var back_button: Button
var hint_text: Label

var _step_labels: Array[Label] = []
var _step_marks: Array[TextureRect] = []
var _progress_tween: Tween
var _progress_target := 0.0
var _current_step := 0
var _busy := false
var _failed := false
var _finished := false
var _leaving := false
var _waiting_seconds := 0.0


func _ready() -> void:
	SettingsManager.pause_tree_when_open = false
	SettingsManager.close_menu()
	_build_ui()
	GameState.session_preparation_updated.connect(_on_session_preparation_updated)
	_begin_preparation()


func _build_ui() -> void:
	ScreenKit.add_backdrop(self)
	var page := ScreenKit.scroll_page(self, 560.0)
	move_child($BotaoConfiguracao, get_child_count() - 1)
	card = ScreenKit.card(UITheme.SPACE_XL)
	page["column"].add_child(card)
	var stack := ScreenKit.vbox(UITheme.SPACE_L)
	card.add_child(stack)

	# Quem esta entrando e em qual sala: confirma os dados antes de qualquer erro.
	var identity := ScreenKit.hbox(UITheme.SPACE_M)
	var avatar := TextureRect.new()
	var texture_path := GameState.get_selected_character_texture_path()
	if ResourceLoader.exists(texture_path):
		avatar.texture = load(texture_path)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.custom_minimum_size = Vector2(64, 64)
	identity.add_child(avatar)
	var who := ScreenKit.vbox(2)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := Label.new()
	name_label.text = GameState.player_name if not GameState.player_name.is_empty() else "Aluno"
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_title(name_label, UITheme.TEXT_TITLE_S)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	who.add_child(name_label)
	var room_label := Label.new()
	room_label.text = "Sala %s · %s" % [GameState.room_code, GameState.get_selected_character_name()]
	UITheme.apply_subtitle(room_label, UITheme.TEXT_BODY)
	who.add_child(room_label)
	identity.add_child(who)
	stack.add_child(identity)

	title = Label.new()
	UITheme.apply_title(title, UITheme.TEXT_TITLE)
	stack.add_child(title)
	status_text = Label.new()
	status_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_font(status_text, UITheme.TEXT_BODY_L, UITheme.INK_MUTED)
	stack.add_child(status_text)

	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(0, 12)
	progress_bar.show_percentage = false
	progress_bar.max_value = 100.0
	stack.add_child(progress_bar)

	steps_box = ScreenKit.vbox(UITheme.SPACE_S)
	stack.add_child(steps_box)
	for index in STEP_TITLES.size():
		var row := ScreenKit.hbox(UITheme.SPACE_M)
		var mark := Icons.rect("ring", 24, UITheme.INK_MUTED)
		row.add_child(mark)
		var label := Label.new()
		label.text = STEP_TITLES[index]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_body_font(label, UITheme.TEXT_BODY)
		row.add_child(label)
		steps_box.add_child(row)
		_step_marks.append(mark)
		_step_labels.append(label)

	error_box = ScreenKit.status_box()
	stack.add_child(error_box)

	actions = BoxContainer.new()
	actions.add_theme_constant_override("separation", UITheme.SPACE_M)
	stack.add_child(actions)
	retry_button = UITheme.make_button("Tentar novamente", UITheme.BUTTON_PRIMARY)
	retry_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry_button.pressed.connect(_on_retry_pressed)
	back_button = UITheme.make_button("Corrigir nome ou código", UITheme.BUTTON_SURFACE)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.pressed.connect(_on_back_pressed)
	actions.add_child(retry_button)
	actions.add_child(back_button)

	hint_text = Label.new()
	hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_subtitle(hint_text, UITheme.TEXT_CAPTION + 1)
	stack.add_child(hint_text)
	_update_responsive_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready() and actions != null:
		_update_responsive_layout()


func _update_responsive_layout() -> void:
	actions.vertical = get_viewport_rect().size.x < 520.0


func _begin_preparation() -> void:
	if _busy or _leaving:
		return
	_busy = true
	_failed = false
	_finished = false
	_current_step = 0
	_progress_target = 0.0
	_waiting_seconds = 0.0
	_stop_progress_tween()
	progress_bar.value = 0.0
	progress_bar.add_theme_stylebox_override("fill", UITheme.make_pill_style(UITheme.FOREST_LIGHT, Color(0, 0, 0, 0), 0, 0))
	title.text = "Preparando sua jornada"
	actions.hide()
	ScreenKit.set_status(error_box, "")
	hint_text.text = "Dica: leia cada pergunta com calma antes de responder."
	_set_step(0)
	var result: Dictionary = await GameState.prepare_session()
	if _leaving or not is_inside_tree():
		return
	if not result.get("ok", false):
		_show_startup_error(str(result.get("error", "")))
		return
	_set_step(3)
	var request_error := ResourceLoader.load_threaded_request(GAME_SCENE)
	if request_error != OK:
		_show_startup_error("Não foi possível abrir o tabuleiro.")
		return
	while ResourceLoader.load_threaded_get_status(GAME_SCENE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		if _leaving or not is_inside_tree():
			return
	var game_scene := ResourceLoader.load_threaded_get(GAME_SCENE) as PackedScene
	if game_scene == null:
		_show_startup_error("Não foi possível abrir o tabuleiro.")
		return
	_finished = true
	title.text = "Tudo pronto!"
	status_text.text = "Boa jornada, %s." % GameState.player_name
	_update_steps()
	_animate_progress_to(100.0)
	await get_tree().create_timer(0.35).timeout
	if _leaving or not is_inside_tree():
		return
	SettingsManager.close_menu()
	_leaving = true
	get_tree().change_scene_to_packed(game_scene)


func _on_session_preparation_updated(message: String) -> void:
	if not _busy or _leaving or _failed:
		return
	for index in STEP_PREFIXES.size():
		if message.begins_with(STEP_PREFIXES[index]):
			_set_step(index)
			return


func _set_step(index: int) -> void:
	_current_step = maxi(_current_step, index)
	_waiting_seconds = 0.0
	status_text.text = "Etapa %d de 4 · %s" % [_current_step + 1, STEP_TITLES[_current_step]]
	_update_steps()
	_animate_progress_to(float(_current_step) * 25.0 + 8.0)


func _update_steps() -> void:
	for index in _step_labels.size():
		var complete := _finished or index < _current_step
		var active := not _finished and index == _current_step
		var failed := active and _failed
		var mark := "check" if complete else ("cross" if failed else ("dot" if active else "ring"))
		var color := UITheme.STATUS_SUCCESS if complete else (UITheme.STATUS_ERROR if failed else (UITheme.INK if active else UITheme.INK_MUTED))
		_step_marks[index].texture = Icons.texture(mark, 48, color)
		_step_labels[index].add_theme_color_override("font_color", color)
		var suffix := ""
		if complete:
			suffix = " — concluído"
		elif failed:
			suffix = " — não concluído"
		elif active:
			suffix = " — agora"
		_step_labels[index].text = STEP_TITLES[index] + suffix


func _animate_progress_to(target: float) -> void:
	_progress_target = maxf(_progress_target, target)
	_stop_progress_tween()
	if AccessibilityManager.is_reduced_motion():
		progress_bar.value = _progress_target
		return
	_progress_tween = create_tween()
	_progress_tween.tween_property(progress_bar, "value", _progress_target, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _stop_progress_tween() -> void:
	if _progress_tween != null and _progress_tween.is_valid():
		_progress_tween.kill()


func _show_startup_error(message: String) -> void:
	_busy = false
	_failed = true
	_stop_progress_tween()
	progress_bar.value = _progress_target
	progress_bar.add_theme_stylebox_override("fill", UITheme.make_pill_style(UITheme.STATUS_ERROR, Color(0, 0, 0, 0), 0, 0))
	title.text = "Não deu para entrar ainda"
	status_text.text = "Etapa %d de 4 · %s" % [_current_step + 1, STEP_TITLES[_current_step]]
	if message.is_empty():
		message = "Algo deu errado. Toque em Tentar novamente."
	ScreenKit.set_status(error_box, message, UITheme.STATUS_ERROR)
	_update_steps()
	actions.show()
	# Codigo errado: a acao principal e corrigir. Falha de conexao: tentar de novo.
	var room_problem := GameState.backend_error_kind == "room"
	retry_button.visible = not room_problem
	back_button.text = "Corrigir o código" if room_problem else "Corrigir nome ou código"
	UITheme.apply_button(back_button, UITheme.BUTTON_PRIMARY if room_problem else UITheme.BUTTON_SURFACE)
	hint_text.text = "Seu nome, o código e o personagem continuam preenchidos."
	_focus_recovery_action.call_deferred(back_button if room_problem else retry_button)


func _focus_recovery_action(button: Button) -> void:
	await get_tree().process_frame
	if _leaving or not is_inside_tree() or not _failed:
		return
	var overlay = SettingsManager.overlay
	if overlay != null and is_instance_valid(overlay) and overlay.has_method("is_open") and overlay.is_open():
		return
	button.grab_focus()


func _on_retry_pressed() -> void:
	if _failed and not _busy:
		_begin_preparation()


func _on_back_pressed() -> void:
	if _busy or _leaving:
		return
	_leaving = true
	SettingsManager.close_menu()
	get_tree().change_scene_to_file.call_deferred(ENTRY_SCENE)


func _process(delta: float) -> void:
	if not _busy or _finished:
		return
	_waiting_seconds += delta
	if _waiting_seconds >= 8.0 and _current_step < 3:
		hint_text.text = "Está demorando mais que o normal. Continuamos tentando falar com o servidor."


func _exit_tree() -> void:
	_leaving = true
	_stop_progress_tween()
	if GameState.session_preparation_updated.is_connected(_on_session_preparation_updated):
		GameState.session_preparation_updated.disconnect(_on_session_preparation_updated)
