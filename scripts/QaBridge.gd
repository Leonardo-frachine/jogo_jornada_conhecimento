extends Node

# Ponte de testes automatizados. So existe na exportacao "Web (teste local)"
# (recurso "teste_local"); em qualquer outra build se remove no primeiro frame.
# Expoe window.jornadaQa para o Playwright localizar controles pelo texto.

var _callbacks: Array = []


func _ready() -> void:
	if not (OS.has_feature("web") and OS.has_feature("teste_local")):
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var qa = JavaScriptBridge.create_object("Object")
	_expose(qa, "find", _find)
	_expose(qa, "list", _list)
	_expose(qa, "board", _board)
	_expose(qa, "scene", _scene)
	_expose(qa, "wide", _wide)
	JavaScriptBridge.get_interface("window").jornadaQa = qa


func _expose(target, name: String, method: Callable) -> void:
	var callback := JavaScriptBridge.create_callback(func(args):
		var result = method.call(args)
		# Copia o retorno em window.jornadaQaLast caso o navegador ignore o valor de retorno.
		JavaScriptBridge.get_interface("window").jornadaQaLast = result
		return result)
	_callbacks.append(callback)
	target[name] = callback


# Diagnostico de layout: controles visiveis cuja largura minima passa da janela.
func _wide(_args) -> String:
	var limit := get_viewport().get_visible_rect().size.x
	if _args is Array and _args.size() > 0 and float(_args[0]) > 0.0:
		limit = float(_args[0])
	var out: Array = []
	# Percorre a arvore inteira (cena atual e sobreposicoes globais, como as configuracoes).
	_collect_wide(get_tree().root, limit, out)
	return JSON.stringify(out.slice(0, 40))


func _collect_wide(node: Node, limit: float, out: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return
	if node is Control:
		var min_w := (node as Control).get_combined_minimum_size().x
		if min_w > limit:
			out.append({"path": str(node.get_path()).trim_prefix("/root/"), "min": min_w, "type": node.get_class()})
	for child in node.get_children():
		_collect_wide(child, limit, out)


func _scene(_args) -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path if scene != null else ""


func _css_rect(control: Control) -> Dictionary:
	var transform := get_viewport().get_final_transform() * control.get_global_transform_with_canvas()
	var rect := transform * Rect2(Vector2.ZERO, control.size)
	var ratio := 1.0
	var value = JavaScriptBridge.eval("window.devicePixelRatio || 1", true)
	if value is float or value is int:
		ratio = float(value)
	return {"x": rect.position.x / ratio, "y": rect.position.y / ratio, "w": rect.size.x / ratio, "h": rect.size.y / ratio}


func _control_text(control: Control) -> String:
	if control is Button:
		var own := (control as Button).text
		if not own.is_empty():
			return own
		# Botoes compostos (alternativas, personagens) guardam o texto em labels filhos.
		var parts: Array[String] = []
		for label in control.find_children("*", "Label", true, false):
			if (label as Label).is_visible_in_tree():
				parts.append((label as Label).text)
		return " ".join(parts)
	if control is LineEdit:
		return "%s|%s" % [(control as LineEdit).placeholder_text, (control as LineEdit).text]
	if control is Label:
		return (control as Label).text
	return ""


func _collect(node: Node, out: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return
	if node is Control:
		var control := node as Control
		var text := _control_text(control)
		if not text.is_empty() or control is Button or control is LineEdit:
			var item := _css_rect(control)
			item["type"] = control.get_class()
			item["name"] = String(control.name)
			item["text"] = text
			item["disabled"] = control is BaseButton and (control as BaseButton).disabled
			item["focus"] = control.has_focus()
			out.append(item)
	for child in node.get_children():
		_collect(child, out)


func _list(_args) -> String:
	var out: Array = []
	_collect(get_tree().root, out)
	return JSON.stringify(out)


func _find(args) -> String:
	# Procura primeiro botoes/campos, depois labels; texto parcial e sem diferenciar maiusculas.
	var query := str(args[0]).to_lower()
	var out: Array = []
	_collect(get_tree().root, out)
	var best = null
	for item in out:
		var name_match := str(item["name"]).to_lower() == query
		if not (name_match or str(item["text"]).to_lower().contains(query)):
			continue
		var interactive: bool = item["type"] in ["Button", "LineEdit", "TextureButton", "CheckBox", "OptionButton"]
		if best == null or (interactive and not (best["type"] in ["Button", "LineEdit", "TextureButton", "CheckBox", "OptionButton"])):
			best = item
	return JSON.stringify(best)


func _board(_args) -> String:
	var scene := get_tree().current_scene
	if scene == null or scene.get_node_or_null("Board") == null:
		return "null"
	var board = scene.get_node("Board")
	var viewport := get_viewport()
	var to_window := viewport.get_final_transform() * viewport.get_canvas_transform()
	var ratio := float(JavaScriptBridge.eval("window.devicePixelRatio || 1", true))
	var houses: Array = []
	for point in board.positions:
		var p: Vector2 = to_window * point
		houses.append([p.x / ratio, p.y / ratio])
	var player_point: Vector2 = to_window * scene.get_node("Player").global_position
	return JSON.stringify({
		"tile": board.tile_size * viewport.get_final_transform().get_scale().x / ratio,
		"columns": board.columns,
		"rows": board.rows,
		"overflow": board.overflow,
		"current": GameState.current_house,
		"houses": houses,
		"player": [player_point.x / ratio, player_point.y / ratio],
		"score": GameState.score,
		"answered": GameState.questions_answered,
		"correct_slot": scene.get("pending_correct_index"),
		"turn_state": scene.get("turn_state"),
	})
