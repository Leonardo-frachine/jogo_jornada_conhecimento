extends Control

# Acesso do professor: entrar ou criar conta no mesmo formulario.
# Erros aparecem junto ao campo; o que foi digitado continua preenchido.
const STATUS_INFO := UITheme.STATUS_INFO
const STATUS_OK := UITheme.STATUS_SUCCESS
const STATUS_ERROR := UITheme.STATUS_ERROR

var modo_cadastro := false
var requisicao_em_andamento := false

var titulo: Label
var subtitulo: Label
var botao_entrar: Button
var botao_cadastrar: Button
var campo_nome: Dictionary
var campo_email: Dictionary
var campo_senha: Dictionary
var input_nome: LineEdit
var input_email: LineEdit
var input_senha: LineEdit
var botao_mostrar_senha: Button
var status_box: PanelContainer
var botao_acao: Button
var botao_alternar: Button
var botao_voltar: Button
var card: PanelContainer


func _ready() -> void:
	# Entrar nesta tela encerra sessao anterior para evitar administrar a conta errada.
	SettingsManager.pause_tree_when_open = false
	SettingsManager.close_menu()
	ProfessorSession.clear_session()
	_build_ui()
	_set_modo(false)
	_update_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready() and card != null:
		_update_layout()


func _build_ui() -> void:
	ScreenKit.add_backdrop(self)
	var page := ScreenKit.scroll_page(self, 560.0, false, 12.0)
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
	eyebrow.text = "Área do professor"
	UITheme.apply_eyebrow(eyebrow)
	form.add_child(eyebrow)
	titulo = Label.new()
	UITheme.apply_title(titulo, UITheme.TEXT_TITLE)
	form.add_child(titulo)
	subtitulo = Label.new()
	subtitulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_subtitle(subtitulo, UITheme.TEXT_BODY)
	form.add_child(subtitulo)

	# Abas Entrar / Criar conta: o estado ativo aparece por estilo e por texto acessivel.
	var modos := ScreenKit.hbox(UITheme.SPACE_S)
	botao_entrar = UITheme.make_button("Entrar", UITheme.BUTTON_TAB_ACTIVE, UITheme.TEXT_BODY)
	botao_cadastrar = UITheme.make_button("Criar conta", UITheme.BUTTON_TAB_INACTIVE, UITheme.TEXT_BODY)
	for botao in [botao_entrar, botao_cadastrar]:
		botao.toggle_mode = true
		botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		modos.add_child(botao)
	botao_entrar.pressed.connect(func() -> void: _set_modo(false))
	botao_cadastrar.pressed.connect(func() -> void: _set_modo(true))
	form.add_child(modos)

	campo_nome = ScreenKit.field("Seu nome", "Ex.: Maria Oliveira")
	input_nome = campo_nome["input"]
	input_nome.max_length = 80
	input_nome.text_submitted.connect(func(_t): input_email.grab_focus())
	input_nome.text_changed.connect(func(_t): ScreenKit.set_field_error(campo_nome, ""))
	form.add_child(campo_nome["box"])

	campo_email = ScreenKit.field("E-mail", "nome@escola.pr.gov.br")
	input_email = campo_email["input"]
	input_email.max_length = 120
	# KEYBOARD_TYPE_EMAIL_ADDRESS gera <input type="email"> no navegador, que quebra a selecao
	# de texto do Godot Web em celulares (setSelectionRange). O teclado padrao funciona em todos.
	input_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	input_email.text_submitted.connect(func(_t): input_senha.grab_focus())
	input_email.text_changed.connect(func(_t): ScreenKit.set_field_error(campo_email, ""))
	form.add_child(campo_email["box"])

	campo_senha = ScreenKit.field("Senha", "Sua senha")
	input_senha = campo_senha["input"]
	input_senha.secret = true
	input_senha.max_length = 128
	input_senha.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	input_senha.text_submitted.connect(func(_t): _on_botao_acao_pressed())
	input_senha.text_changed.connect(func(_t): ScreenKit.set_field_error(campo_senha, ""))
	# Senha + botao "Mostrar" na mesma linha (acao visivel, sem depender de hover).
	var linha_senha := ScreenKit.hbox(UITheme.SPACE_S)
	var senha_box: VBoxContainer = campo_senha["box"]
	senha_box.remove_child(input_senha)
	linha_senha.add_child(input_senha)
	botao_mostrar_senha = UITheme.make_button("Mostrar", UITheme.BUTTON_SURFACE, UITheme.TEXT_CAPTION + 1)
	Icons.set_button_icon(botao_mostrar_senha, "eye", UITheme.INK, 20)
	botao_mostrar_senha.tooltip_text = "Mostrar ou esconder a senha"
	botao_mostrar_senha.pressed.connect(_on_mostrar_senha_pressed)
	linha_senha.add_child(botao_mostrar_senha)
	senha_box.add_child(linha_senha)
	senha_box.move_child(linha_senha, 1)
	form.add_child(senha_box)

	status_box = ScreenKit.status_box()
	form.add_child(status_box)

	botao_acao = UITheme.make_button("Entrar", UITheme.BUTTON_PRIMARY, UITheme.TEXT_TITLE_S)
	Icons.set_button_icon(botao_acao, "arrow_right", UITheme.INK, 24)
	botao_acao.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	botao_acao.custom_minimum_size = Vector2(0, 60)
	botao_acao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao_acao.pressed.connect(_on_botao_acao_pressed)
	form.add_child(botao_acao)

	botao_alternar = UITheme.make_button("", UITheme.BUTTON_GHOST, UITheme.TEXT_BODY)
	botao_alternar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_alternar.pressed.connect(_on_botao_alternar_pressed)
	form.add_child(botao_alternar)


func _update_layout() -> void:
	var compact := get_viewport_rect().size.x < 480.0
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		var pad := UITheme.SPACE_L if compact else UITheme.SPACE_XL
		style.content_margin_left = pad
		style.content_margin_right = pad
		style.content_margin_top = pad
		style.content_margin_bottom = pad
	UITheme.apply_title(titulo, UITheme.TEXT_TITLE_S + 2 if compact else UITheme.TEXT_TITLE)


func _update_mode_button_styles() -> void:
	UITheme.apply_button(botao_entrar, UITheme.BUTTON_TAB_ACTIVE if not modo_cadastro else UITheme.BUTTON_TAB_INACTIVE, UITheme.TEXT_BODY)
	UITheme.apply_button(botao_cadastrar, UITheme.BUTTON_TAB_ACTIVE if modo_cadastro else UITheme.BUTTON_TAB_INACTIVE, UITheme.TEXT_BODY)
	botao_entrar.set_pressed_no_signal(not modo_cadastro)
	botao_cadastrar.set_pressed_no_signal(modo_cadastro)


func _set_modo(cadastro: bool) -> void:
	# Os dois modos reutilizam o mesmo formulario; os dados digitados sao mantidos.
	modo_cadastro = cadastro
	titulo.text = "Criar conta de professor" if modo_cadastro else "Entrar no painel"
	subtitulo.text = "Com a conta você cria salas e acompanha a turma." if modo_cadastro else "Acompanhe sua turma e organize as perguntas."
	campo_nome["box"].visible = modo_cadastro
	botao_acao.text = "Criar conta" if modo_cadastro else "Entrar"
	botao_alternar.text = "Já tenho conta" if modo_cadastro else "Ainda não tenho conta"
	ScreenKit.set_status(status_box, "")
	for campo in [campo_nome, campo_email, campo_senha]:
		ScreenKit.set_field_error(campo, "")
	_update_mode_button_styles()
	# Cadastro comeca no nome; login comeca diretamente no e-mail.
	if modo_cadastro and input_nome.text.strip_edges().is_empty():
		input_nome.grab_focus()
	elif input_email.text.strip_edges().is_empty():
		input_email.grab_focus()
	else:
		input_senha.grab_focus()


func _on_mostrar_senha_pressed() -> void:
	input_senha.secret = not input_senha.secret
	botao_mostrar_senha.text = "Mostrar" if input_senha.secret else "Esconder"


func _on_botao_alternar_pressed() -> void:
	_set_modo(not modo_cadastro)


func _on_botao_voltar_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/selecao_perfil.tscn")


func _on_botao_acao_pressed() -> void:
	# Bloqueia cliques repetidos enquanto a API ainda processa a solicitacao.
	if requisicao_em_andamento:
		return

	var nome: String = input_nome.text.strip_edges()
	var email: String = input_email.text.strip_edges()
	var senha: String = input_senha.text.strip_edges()

	var primeiro_erro: LineEdit = null
	if modo_cadastro and nome.is_empty():
		ScreenKit.set_field_error(campo_nome, "Informe seu nome.")
		primeiro_erro = input_nome
	if email.is_empty():
		ScreenKit.set_field_error(campo_email, "Informe seu e-mail.")
		primeiro_erro = primeiro_erro if primeiro_erro != null else input_email
	elif not email.contains("@") or not email.contains("."):
		# Verificacao local simples; o backend valida de verdade.
		ScreenKit.set_field_error(campo_email, "Confira o e-mail. Ex.: nome@escola.pr.gov.br")
		primeiro_erro = primeiro_erro if primeiro_erro != null else input_email
	if senha.is_empty():
		ScreenKit.set_field_error(campo_senha, "Informe sua senha.")
		primeiro_erro = primeiro_erro if primeiro_erro != null else input_senha
	if primeiro_erro != null:
		ScreenKit.set_status(status_box, "")
		primeiro_erro.grab_focus()
		return

	requisicao_em_andamento = true
	_set_form_enabled(false)
	ScreenKit.set_status(status_box, "Criando sua conta…" if modo_cadastro else "Entrando…", STATUS_INFO)

	var response: Dictionary = {}
	if modo_cadastro:
		response = await ApiClient.register_teacher(nome, email, senha)
	else:
		response = await ApiClient.login_teacher(email, senha)

	requisicao_em_andamento = false
	_set_form_enabled(true)

	# Erro HTTP/rede permanece na mesma tela, com os dados ainda preenchidos.
	if not response.get("ok", false):
		var status_code := int(response.get("status", response.get("status_code", 0)))
		var mensagem: String = str(response.get("error", ""))
		if status_code == 0 or status_code >= 500:
			mensagem = "Sem conexão com o servidor. Confira a internet e toque em %s de novo." % ("Criar conta" if modo_cadastro else "Entrar")
		elif mensagem.is_empty():
			mensagem = "Não foi possível concluir o acesso. Confira os dados."
		ScreenKit.set_status(status_box, mensagem, STATUS_ERROR)
		botao_acao.grab_focus()
		return

	var payload: Dictionary = response.get("data", {})
	var professor: Dictionary = payload.get("professor", {})
	# Sucesso sem dados publicos do professor e contrato incompleto da API.
	if professor.is_empty():
		ScreenKit.set_status(status_box, "O servidor não enviou os dados do professor. Tente novamente.", STATUS_ERROR)
		return

	ProfessorSession.start_session(professor, str(payload.get("token", "")))
	ScreenKit.set_status(status_box, "Acesso liberado. Abrindo o painel…", STATUS_OK)
	await get_tree().create_timer(0.35).timeout
	get_tree().change_scene_to_file("res://scene/painel_professor.tscn")


func _set_form_enabled(enabled: bool) -> void:
	input_nome.editable = enabled
	input_email.editable = enabled
	input_senha.editable = enabled
	botao_acao.disabled = not enabled
	botao_alternar.disabled = not enabled
	botao_entrar.disabled = not enabled
	botao_cadastrar.disabled = not enabled
	botao_voltar.disabled = not enabled
	botao_mostrar_senha.disabled = not enabled
