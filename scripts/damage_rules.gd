class_name DamageRules
extends RefCounted
## Regras dos efeitos de um golpe: que número aparece, de que cor, e onde. Sem nada visual
## além disso, para dar para testar sozinho.

## Que efeito aparece. NONE: sangue sem número; DEALT e TAKEN: sangue e número; LEAVES: folhas
## de um arbusto esvaziado; CHIPS_WOOD e CHIPS_STONE: lascas de uma construção golpeada; THUD: só o
## som de um golpe que não fere ninguém (árvore, rocha, carcaça, construção).
enum Kind { NONE, DEALT, TAKEN, LEAVES, CHIPS_WOOD, CHIPS_STONE, THUD }

## Altura do ponto de impacto no jogador e a meia largura do corpo dele, em metros.
const PLAYER_HEIGHT: float = 1.2
const PLAYER_EXTENT: float = 0.45
## Maior dano aceito num efeito que chega pela rede.
const MAX_AMOUNT: float = 100000.0


## Humano ou dino domado (de qualquer dono) batendo em selvagem: DEALT (verde). Selvagem batendo
## em humano ou domado: TAKEN (vermelho). Os outros casos (selvagem x selvagem, domado x domado,
## jogador x jogador, ambiente) não mostram número.
static func get_kind(source: Node3D, victim: Node3D) -> Kind:
	if source == null or victim == null:
		return Kind.NONE
	var source_wild := _is_wild(source)
	if source_wild == _is_wild(victim):
		return Kind.NONE
	return Kind.TAKEN if source_wild else Kind.DEALT


## Ponto do golpe sem posição própria: na altura do corpo da vítima, na borda virada para
## quem bateu (no meio do corpo o número ficaria escondido dentro do modelo).
static func get_impact_point(victim: Node3D, source: Node3D) -> Vector3:
	var height := PLAYER_HEIGHT
	var extent := PLAYER_EXTENT
	var toward := source.global_position - victim.global_position
	toward.y = 0.0
	toward = toward.normalized() if toward.length_squared() > 0.0001 else Vector3.BACK
	var dino := victim as Dino
	if dino != null:
		var size := dino.get_growth_scale()
		height = dino.species.body_radius * 1.2 * size
		extent = dino.get_extent(toward) * size
	return victim.global_position + Vector3.UP * height + toward * extent


## O efeito que chegou pela rede faz sentido?
static func is_valid(point: Vector3, amount: float, kind: int) -> bool:
	return (point.is_finite() and is_finite(amount) and amount > 0.0 and amount <= MAX_AMOUNT
			and kind >= Kind.NONE and kind <= Kind.THUD)


## Texto do número: inteiro, e um golpe fraco nunca vira zero.
static func format_amount(amount: float) -> String:
	return str(maxi(roundi(amount), 1))


static func _is_wild(being: Node3D) -> bool:
	var dino := being as Dino
	return dino != null and not dino.taming.is_tamed()
