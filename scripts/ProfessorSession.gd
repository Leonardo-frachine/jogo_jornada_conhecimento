extends Node

# Estado local da sessao do professor e da sala atualmente selecionada no painel.
var professor_id: int = 0
var professor_name: String = ""
var professor_email: String = ""
# Token JWT devolvido pelo login; fica so em memoria e e enviado pelo ApiClient.
var auth_token: String = ""
var current_room_id: int = 0
var current_room_name: String = ""
var current_room_code: String = ""

func clear_session() -> void:
	# Logout remove identidade e contexto da sala para impedir vazamento entre professores.
	professor_id = 0
	professor_name = ""
	professor_email = ""
	auth_token = ""
	current_room_id = 0
	current_room_name = ""
	current_room_code = ""

func start_session(professor_payload: Dictionary, token: String = "") -> void:
	# Inicia com dados publicos da API e sem herdar a sala de uma sessao anterior.
	professor_id = int(professor_payload.get("id", 0))
	professor_name = str(professor_payload.get("nome", "")).strip_edges()
	professor_email = str(professor_payload.get("email", "")).strip_edges()
	auth_token = token.strip_edges()
	current_room_id = 0
	current_room_name = ""
	current_room_code = ""

func has_session() -> bool:
	# IDs positivos representam professores persistidos e autenticados.
	return professor_id > 0

func set_current_room(room_payload: Dictionary) -> void:
	# Guarda somente os metadados necessarios para as demais telas e requisicoes.
	current_room_id = int(room_payload.get("id", 0))
	current_room_name = str(room_payload.get("nome", "")).strip_edges()
	current_room_code = str(room_payload.get("codigo", "")).strip_edges()

func has_current_room() -> bool:
	# A sala atual e valida quando possui identificador persistido.
	return current_room_id > 0
