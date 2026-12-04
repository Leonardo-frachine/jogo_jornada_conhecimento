extends RefCounted

# Fonte unica das dimensoes do botao de configuracoes e da faixa que o conteudo deve respeitar.
# O botao fica no canto superior direito: as telas reservam uma faixa de topo (TOP_BAND_HEIGHT)
# em vez de uma coluna lateral, o que preserva a largura util em celulares.
const BUTTON_SIZE := Vector2(52.0, 52.0)
const SCREEN_MARGIN := 12.0
const TOP_BAND_HEIGHT := BUTTON_SIZE.y + SCREEN_MARGIN * 2.0
const CONTENT_SAFE_MARGIN := BUTTON_SIZE.x + SCREEN_MARGIN * 2.0
const CENTERED_CONTENT_HORIZONTAL_CLEARANCE := 32.0


static func fit_centered_content_width(viewport_width: float, desired_width: float) -> float:
	# Conteudo centralizado ocupa a largura disponivel menos uma margem lateral confortavel.
	return minf(desired_width, maxf(0.0, viewport_width - CENTERED_CONTENT_HORIZONTAL_CLEARANCE))
