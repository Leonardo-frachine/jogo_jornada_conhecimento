extends RefCounted
class_name PwaBridge

# Ponte com o shell HTML (web/jornada-web.html), que expoe window.jornadaPwa.
# Fora do navegador todas as funcoes respondem "nao se aplica".


static func _available() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("!!window.jornadaPwa", true))


static func can_install() -> bool:
	# O navegador ofereceu a instalacao (evento beforeinstallprompt) e o jogo nao esta instalado.
	return _available() and bool(JavaScriptBridge.eval("window.jornadaPwa.canInstall()", true))


static func is_standalone() -> bool:
	return _available() and bool(JavaScriptBridge.eval("window.jornadaPwa.isStandalone()", true))


static func needs_ios_hint() -> bool:
	# Safari no iPhone/iPad nao tem botao de instalar: mostramos a instrucao manual.
	return _available() and bool(JavaScriptBridge.eval("window.jornadaPwa.needsIosHint()", true))


static func prompt_install() -> void:
	if _available():
		JavaScriptBridge.eval("window.jornadaPwa.promptInstall()", true)


static func is_online() -> bool:
	if not OS.has_feature("web"):
		return true
	return bool(JavaScriptBridge.eval("navigator.onLine !== false", true))
