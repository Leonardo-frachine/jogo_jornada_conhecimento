extends RefCounted
class_name Icons

# Icones vetoriais desenhados a partir de SVG em tempo de execucao. As fontes do
# jogo nao possuem simbolos (✓, ★, ⚠...), que no navegador apareceriam como
# quadrados vazios; por isso todo simbolo da interface vem daqui.

const PATHS := {
	"check": '<path d="M4.5 12.5l5 5L19.5 7" {S}/>',
	"cross": '<path d="M6 6l12 12M18 6L6 18" {S}/>',
	"star": '<path d="M12 2.8l2.8 5.9 6.4.8-4.7 4.4 1.2 6.4L12 17.2l-5.7 3.1 1.2-6.4-4.7-4.4 6.4-.8z" {F}/>',
	"warning": '<path d="M12 3.5L21.5 20h-19z" {S}/><path d="M12 10v4.5" {S}/><circle cx="12" cy="17.3" r="1.3" {F}/>',
	"info": '<circle cx="12" cy="12" r="9" {S}/><path d="M12 11v6" {S}/><circle cx="12" cy="7.6" r="1.3" {F}/>',
	"arrow_left": '<path d="M19 12H5M11 6l-6 6 6 6" {S}/>',
	"arrow_right": '<path d="M5 12h14M13 6l6 6-6 6" {S}/>',
	"download": '<path d="M12 4v11M7 10l5 5 5-5M5 20h14" {S}/>',
	"upload": '<path d="M12 16V5M7 10l5-5 5 5M5 20h14" {S}/>',
	"flag": '<path d="M6 21V4M6 4h12l-2.5 4L18 12H6" {S}/>',
	"refresh": '<path d="M20 12a8 8 0 1 1-2.4-5.7M20 4v5h-5" {S}/>',
	"clock": '<circle cx="12" cy="12" r="9" {S}/><path d="M12 7v5l3.5 2" {S}/>',
	"dot": '<circle cx="12" cy="12" r="6" {F}/>',
	"ring": '<circle cx="12" cy="12" r="7" {S}/>',
	"dice": '<rect x="3.5" y="3.5" width="17" height="17" rx="4" {S}/><circle cx="8.5" cy="8.5" r="1.6" {F}/><circle cx="15.5" cy="15.5" r="1.6" {F}/><circle cx="12" cy="12" r="1.6" {F}/>',
	"user": '<circle cx="12" cy="8" r="4" {S}/><path d="M4 21c1.2-4 4.3-6 8-6s6.8 2 8 6" {S}/>',
	"users": '<circle cx="9" cy="8" r="3.5" {S}/><path d="M2.5 20c1-3.6 3.6-5.5 6.5-5.5s5.5 1.9 6.5 5.5" {S}/><path d="M15.5 4.8a3.5 3.5 0 0 1 0 6.4M18 14.8c1.8.8 3 2.6 3.5 5.2" {S}/>',
	"search": '<circle cx="10.5" cy="10.5" r="6.5" {S}/><path d="M15.5 15.5L21 21" {S}/>',
	"plus": '<path d="M12 5v14M5 12h14" {S}/>',
	"edit": '<path d="M4 20l1-4.5L16 4.5l3.5 3.5L8.5 19z" {S}/><path d="M13.5 7l3.5 3.5" {S}/>',
	"trash": '<path d="M4 7h16M9 7V4h6v3M6.5 7l1 13h9l1-13" {S}/>',
	"menu": '<path d="M4 6h16M4 12h16M4 18h16" {S}/>',
	"close": '<path d="M6 6l12 12M18 6L6 18" {S}/>',
	"copy": '<rect x="8" y="8" width="12" height="12" rx="2.5" {S}/><path d="M16 8V5.5A1.5 1.5 0 0 0 14.5 4h-9A1.5 1.5 0 0 0 4 5.5v9A1.5 1.5 0 0 0 5.5 16H8" {S}/>',
	"eye": '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z" {S}/><circle cx="12" cy="12" r="3" {S}/>',
	"sparkles": '<path d="M10 3l1.8 5.2L17 10l-5.2 1.8L10 17l-1.8-5.2L3 10l5.2-1.8z" {F}/><path d="M18 14l.9 2.1L21 17l-2.1.9L18 20l-.9-2.1L15 17l2.1-.9z" {F}/>',
	"filter": '<path d="M3.5 5h17l-6.5 8v6l-4 1.5V13z" {S}/>',
	"chart": '<path d="M4 20V4M4 20h16" {S}/><path d="M8 16v-5M12 16V8M16 16v-8" {S}/>',
	"home": '<path d="M3.5 11L12 4l8.5 7M6 9.5V20h12V9.5" {S}/>',
	"logout": '<path d="M14 4H5v16h9M10 12h10M16.5 8.5L20 12l-3.5 3.5" {S}/>',
	"book": '<path d="M4 5.5C6.5 4 9.5 4 12 5.5 14.5 4 17.5 4 20 5.5V19c-2.5-1.5-5.5-1.5-8 0-2.5-1.5-5.5-1.5-8 0z" {S}/><path d="M12 5.5V19" {S}/>',
	"projector": '<rect x="3" y="4" width="18" height="12" rx="2" {S}/><path d="M12 16v4M8 20h8" {S}/>',
	"settings": '<circle cx="12" cy="12" r="3.2" {S}/><path d="M12 2.8v2.6M12 18.6v2.6M2.8 12h2.6M18.6 12h2.6M5.5 5.5l1.8 1.8M16.7 16.7l1.8 1.8M5.5 18.5l1.8-1.8M16.7 7.3l1.8-1.8" {S}/>',
	"wifi_off": '<path d="M3 3l18 18" {S}/><path d="M8.5 16a5 5 0 0 1 7 0M5 12.5a10 10 0 0 1 5-2.6M14.5 10a10 10 0 0 1 4.5 2.5M2 9a15 15 0 0 1 4-2.6M11 5.2A15 15 0 0 1 22 9" {S}/><circle cx="12" cy="19.5" r="1.2" {F}/>',
	"trophy": '<path d="M7 4h10v5a5 5 0 0 1-10 0z" {S}/><path d="M7 6H4v1.5A3.5 3.5 0 0 0 7.5 11M17 6h3v1.5a3.5 3.5 0 0 1-3.5 3.5M12 14v3.5M8 20.5h8M9.5 17.5h5" {S}/>',
	"target": '<circle cx="12" cy="12" r="8.5" {S}/><circle cx="12" cy="12" r="4.5" {S}/><circle cx="12" cy="12" r="1.3" {F}/>',
	"mountain": '<path d="M2.5 19.5l6.5-11 4 6.5 2.5-3.5 6 8z" {S}/><path d="M9 8.5V3.5l4 1.5-4 1.5" {S}/>',
}

static var _cache := {}


static func texture(name: String, size: int = 24, color: Color = UITheme.INK, stroke_width: float = 2.2) -> Texture2D:
	var key := "%s|%d|%s|%.1f" % [name, size, color.to_html(), stroke_width]
	if _cache.has(key):
		return _cache[key]
	var body: String = PATHS.get(name, PATHS["dot"])
	var hex := "#" + color.to_html(false)
	var opacity := "%.3f" % color.a
	var stroke_attr := 'fill="none" stroke="%s" stroke-opacity="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"' % [hex, opacity, stroke_width]
	var fill_attr := 'fill="%s" fill-opacity="%s"' % [hex, opacity]
	body = body.replace("{S}", stroke_attr).replace("{F}", fill_attr)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">%s</svg>' % body
	var image := Image.new()
	var error := image.load_svg_from_string(svg, float(size) / 24.0)
	if error != OK:
		image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var result := ImageTexture.create_from_image(image)
	_cache[key] = result
	return result


static func rect(name: String, size: int = 24, color: Color = UITheme.INK) -> TextureRect:
	# TextureRect pronto para HBoxContainer: tamanho fixo e centralizado verticalmente.
	var icon := TextureRect.new()
	icon.texture = texture(name, size * 2, color)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(size, size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


static func set_button_icon(button: Button, name: String, color: Color, size: int = 22) -> void:
	# A textura e gerada em dobro para continuar nitida em telas de alta densidade.
	button.icon = texture(name, size * 2, color)
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", size)
