extends Control

# Entrada do aluno: nome, codigo da sala e personagem antes do carregamento.
# O que foi digitado e preservado ao voltar de um erro (codigo errado ou falha de conexao).

const NOMES_PERSONAGENS: Array[String] = ["Cachorro", "Leão", "Tartaruga", "Águia", "Gato"]
const CODE_MAX_LENGTH := 12

var nome_aluno: String = ""
var codigo_sala: String = ""
var personagem_selecionado: int = 1

var campo_nome: Dictionary
var campo_codigo: Dictionary
var input_nome: LineEdit
var input_codigo: LineEdit
var grade_personagens: GridContainer
var botoes_personagem: Array[Button] = []
var status_box: PanelContainer
var botao_jogar: Button
var botao_voltar: Button
var label_personagem: Label
var card: PanelContainer
var titulo: Label


func _ready() -> void:
	SettingsManager.pause_tree_when_open = false
	SettingsManager.close_menu()
	AudioManager.play_menu_music()
	_build_ui()
	_restore_previous_attempt()
	_update_responsive_layout()
	if input_nome.text.strip_edges().is_empty():
		input_nome.grab_focus()
	elif input_codigo.text.strip_edges().is_empty() or GameState.backend_error_kind == "room":
		input_codigo.grab_focus()
	else:
		botao_jogar.grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready() and grade_personagens != null:
		_update_responsive_layout()


func _build_ui() -> void:
	ScreenKit.add_backdrop(self)
	# O "Voltar" divide a faixa de topo com o botao de configuracoes, poupando altura no celular.
	var page := ScreenKit.scroll_page(self, 640.0, false, 12.0)
	move_child($BotaoConfiguracao, get_child_count() - 1)
	var stack := ScreenKit.vbox(UITheme.SPACE_L)
	page["column"].add_child(stack)

	var header := ScreenKit.hbox(UITheme.SPACE_S)
	header.custom_minimum_size.y = 52
	botao_voltar = UITheme.make_button("Voltar", UITheme.BUTTON_GHOST, UITheme.TEXT_BODY)
	Icons.set_button_icon(botao_voltar, "arrow_left", UITheme.FOREST)
	botao_voltar.pressed.connect(_on_botao_voltar_pressed)
	header.add_child(botao_voltar)
	stack.add_child(header)

	card = ScreenKit.card(UITheme.SPACE_XL)
	stack.add_child(card)
	var form := ScreenKit.vbox(UITheme.SPACE_L)
	card.add_child(form)

	var eyebrow := Label.new()
	eyebrow.text = "Entrada do aluno"
	UITheme.apply_eyebrow(eyebrow)
	form.add_child(eyebrow)
	titulo = Label.new()
	titulo.text = "Prepare sua expedição"
	UITheme.apply_title(titulo, UITheme.TEXT_TITLE)
	form.add_child(titulo)

	campo_nome = ScreenKit.field("Seu nome", "Ex.: Ana Souza")
	input_nome = campo_nome["input"]
	input_nome.max_length = 60
	input_nome.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	input_nome.text_submitted.connect(func(_t): input_codigo.grab_focus())
	input_nome.text_changed.connect(func(_t): ScreenKit.set_field_error(campo_nome, ""))
	form.add_child(campo_nome["box"])

	campo_codigo = ScreenKit.field("Código da sala", "Ex.: K7P2QX")
	input_codigo = campo_codigo["input"]
	input_codigo.max_length = CODE_MAX_LENGTH
	input_codigo.text_changed.connect(_on_codigo_changed)
	input_codigo.text_submitted.connect(func(_t): _on_botao_jogar_pressed())
	form.add_child(campo_codigo["box"])
	var dica := Label.new()
	dica.text = "O professor mostra o código na lousa ou no projetor."
	UITheme.apply_subtitle(dica, UITheme.TEXT_CAPTION + 1)
	campo_codigo["box"].add_child(dica)
	campo_codigo["box"].move_child(dica, 2)

	label_personagem = Label.new()
	UITheme.apply_field_label(label_personagem, UITheme.TEXT_BODY)
	form.add_child(label_personagem)
	grade_personagens = GridContainer.new()
	grade_personagens.add_theme_constant_override("h_separation", UITheme.SPACE_S)
	grade_personagens.add_theme_constant_override("v_separation", UITheme.SPACE_S)
	form.add_child(grade_personagens)
	var grupo := ButtonGroup.new()
	for indice in NOMES_PERSONAGENS.size():
		var botao := _make_character_button(indice + 1, grupo)
		grade_personagens.add_child(botao)
		botoes_personagem.append(botao)

	status_box = ScreenKit.status_box()
	form.add_child(status_box)

	botao_jogar = UITheme.make_button("Começar a jornada", UITheme.BUTTON_PRIMARY, UITheme.TEXT_TITLE_S)
	Icons.set_button_icon(botao_jogar, "arrow_right", UITheme.INK, 24)
	botao_jogar.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	botao_jogar.custom_minimum_size = Vector2(0, 60)
	botao_jogar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao_jogar.pressed.connect(_on_botao_jogar_pressed)
	form.add_child(botao_jogar)


func _make_character_button(indice: int, grupo: ButtonGroup) -> Button:
	var botao := Button.new()
	botao.name = "BotaoPersonagem%d" % indice
	botao.toggle_mode = true
	botao.button_group = grupo
	botao.focus_mode = Control.FOCUS_ALL
	botao.tooltip_text = NOMES_PERSONAGENS[indice - 1]
	botao.custom_minimum_size = Vector2(96, 120)
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.name = "Content"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 6
	content.offset_right = -6
	content.offset_top = 8
	content.offset_bottom = -6
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 2)
	var imagem := TextureRect.new()
	imagem.texture = load(str(GameState.CHARACTER_TEXTURE_PATHS[indice]))
	imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(imagem)
	var nome := Label.new()
	nome.name = "Nome"
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_font_only(nome, UITheme.TEXT_CAPTION + 1)
	content.add_child(nome)
	botao.add_child(content)
	# Selo de "escolhido" no canto: forma + cor, alem da borda.
	var selo := PanelContainer.new()
	selo.name = "Selo"
	selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selo.add_theme_stylebox_override("panel", UITheme.make_pill_style(UITheme.FOREST, Color(0, 0, 0, 0), 4, 4))
	selo.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	selo.offset_left = -34
	selo.offset_top = 6
	selo.offset_right = -6
	selo.offset_bottom = 34
	selo.add_child(Icons.rect("check", 20, UITheme.TEXT_INVERSE))
	selo.visible = false
	botao.add_child(selo)
	botao.toggled.connect(func(pressed: bool):
		if pressed:
			_selecionar_personagem(indice))
	return botao


func _restore_previous_attempt() -> void:
	# Voltando do carregamento com erro, o aluno encontra tudo como deixou.
	input_nome.text = GameState.player_name
	input_codigo.text = GameState.room_code
	personagem_selecionado = clampi(GameState.selected_character_index, 1, NOMES_PERSONAGENS.size())
	botoes_personagem[personagem_selecionado - 1].button_pressed = true
	_atualizar_selecao_personagem()
	var error_message := GameState.backend_error
	if error_message.is_empty():
		return
	match GameState.backend_error_kind:
		"room":
			ScreenKit.set_field_error(campo_codigo, error_message)
		"connection":
			ScreenKit.set_status(status_box, error_message, UITheme.STATUS_ERROR)
		_:
			ScreenKit.set_status(status_box, error_message, UITheme.STATUS_WARNING)


func _update_responsive_layout() -> void:
	var width := get_viewport_rect().size.x
	# 5 personagens em uma linha quando cabem; senao 3 + 2 sem encolher demais.
	grade_personagens.columns = 5 if width >= 560.0 else 3
	var card_height := 128.0 if width >= 560.0 else 100.0
	var compact := width < 560.0
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.SURFACE, UITheme.RADIUS_L, UITheme.SPACE_L if compact else UITheme.SPACE_XL))
	UITheme.apply_title(titulo, UITheme.TEXT_TITLE_S if compact else UITheme.TEXT_TITLE)
	for botao in botoes_personagem:
		botao.custom_minimum_size = Vector2(0, card_height)


func _selecionar_personagem(indice: int) -> void:
	personagem_selecionado = indice
	_atualizar_selecao_personagem()


func _atualizar_selecao_personagem() -> void:
	label_personagem.text = "Escolha seu personagem: %s" % NOMES_PERSONAGENS[personagem_selecionado - 1]
	for indice in botoes_personagem.size():
		_aplicar_estilo_personagem(botoes_personagem[indice], personagem_selecionado == indice + 1)


func _aplicar_estilo_personagem(botao: Button, selecionado: bool) -> void:
	# Selecionado: borda grossa verde + marca "✓" no nome (cor nunca e a unica pista).
	var fundo := UITheme.SUCCESS_BG if selecionado else UITheme.SURFACE
	var borda := UITheme.FOREST if selecionado else UITheme.LINE
	var largura := 3 if selecionado else 1
	var normal := UITheme._make_surface_style(fundo, borda, largura, UITheme.RADIUS_M, 6, 6, Color(0, 0, 0, 0), 0)
	var hover := UITheme._make_surface_style(UITheme.SURFACE_ALT if not selecionado else fundo, UITheme.FOREST_LIGHT, maxi(largura, 2), UITheme.RADIUS_M, 6, 6, Color(0, 0, 0, 0), 0)
	for estado in ["normal", "pressed", "hover_pressed"]:
		botao.add_theme_stylebox_override(estado, normal if estado == "normal" else UITheme._make_surface_style(UITheme.SUCCESS_BG, UITheme.FOREST, 3, UITheme.RADIUS_M, 6, 6, Color(0, 0, 0, 0), 0))
	botao.add_theme_stylebox_override("hover", hover)
	botao.add_theme_stylebox_override("focus", UITheme.make_focus_style(UITheme.RADIUS_M))
	var nome := botao.get_node("Content/Nome") as Label
	nome.text = NOMES_PERSONAGENS[botao.get_index()]
	(botao.get_node("Selo") as Control).visible = selecionado
	botao.tooltip_text = NOMES_PERSONAGENS[botao.get_index()] + (" (escolhido)" if selecionado else "")
	nome.add_theme_color_override("font_color", UITheme.FOREST if selecionado else UITheme.INK)


func _on_codigo_changed(texto: String) -> void:
	# Codigo sempre em maiusculas e sem espacos, mantendo a posicao do cursor.
	var limpo := texto.to_upper().replace(" ", "")
	if limpo != texto:
		var coluna := input_codigo.caret_column
		input_codigo.text = limpo
		input_codigo.caret_column = mini(coluna, limpo.length())
	ScreenKit.set_field_error(campo_codigo, "")
	ScreenKit.set_status(status_box, "")


func _on_botao_voltar_pressed() -> void:
	get_tree().change_scene_to_file.call_deferred("res://scene/selecao_perfil.tscn")


func _on_botao_jogar_pressed() -> void:
	if not validar_campos():
		return
	SettingsManager.close_menu()
	GameState.start_session(nome_aluno, codigo_sala, personagem_selecionado)
	get_tree().change_scene_to_file.call_deferred("res://scene/loading_screen.tscn")


func validar_campos() -> bool:
	nome_aluno = input_nome.text.strip_edges()
	codigo_sala = input_codigo.text.strip_edges()
	var valido := true
	if nome_aluno.is_empty():
		ScreenKit.set_field_error(campo_nome, "Escreva seu nome para o professor saber quem está jogando.")
		input_nome.grab_focus()
		valido = false
	if codigo_sala.is_empty():
		ScreenKit.set_field_error(campo_codigo, "Digite o código da sala que o professor mostrou.")
		if valido:
			input_codigo.grab_focus()
		valido = false
	elif codigo_sala.length() < 4:
		ScreenKit.set_field_error(campo_codigo, "O código parece incompleto. Confira com o professor.")
		if valido:
			input_codigo.grab_focus()
		valido = false
	return valido
