class_name UiStyle
extends RefCounted
## Medidas das telas de menu.
##
## O guia (docs/arte/guia-ui.md) mede em 1080p; o projeto desenha em 648 de
## altura (1152x648, esticado). K converte as medidas do guia para o projeto.
## As fontes (Source Sans 3 e Cinzel, em assets/ui/fonts/) ficam no tema.

const K: float = 0.6


## Medida do guia (1080p) em unidades do projeto.
static func px(guide_px: float) -> float:
	return roundf(guide_px * K)
