class_name FallRules
extends RefCounted
## Dano de queda (bloco 171). Vale pela velocidade vertical no pouso, convertida na altura de
## uma queda livre (h = v² / 2g), e não pela altura de onde se saiu: descer andando não conta.
## O `g` é a gravidade que de fato puxa o corpo (o jogador cai com fall_gravity_scale).
## Só sofrem o jogador e o dino montado: dino sem cavaleiro (selvagem ou domado) não se machuca.
## O dano é fração da Vida MÁXIMA e, sem fonte, não passa por roupa, sela, vínculo, casal nem
## teto por golpe: a única redução é a do cavaleiro. Só quem hospeda aplica.

## Jogador: altura sem dano, em metros, e fração da Vida máxima perdida por metro acima dela.
const PLAYER_SAFE_HEIGHT: float = 4.0
const PLAYER_DAMAGE_PER_METER: float = 0.10
## Dino: altura segura = DINO_SAFE_PER_BODY x body_height da espécie, entre o mínimo e o máximo.
const DINO_SAFE_PER_BODY: float = 2.5
const DINO_SAFE_MIN: float = 3.0
const DINO_SAFE_MAX: float = 10.0
const DINO_DAMAGE_PER_METER: float = 0.08
## Parte do dano de jogador que o cavaleiro leva (a sela amortece).
const RIDER_SHARE: float = 0.5
## Segundos sem dano de queda depois de nascer, carregar, renascer, teleportar ou desmontar.
const GRACE_SECONDS: float = 1.5
## Quanto o aviso do cliente pode passar da altura que o host viu, em metros.
const REPORT_TOLERANCE: float = 1.5
## Teto da velocidade aceita de um cliente, em m/s (bem acima de qualquer queda que mata).
const MAX_IMPACT_SPEED: float = 200.0


static func get_height(impact_speed: float, gravity: float) -> float:
	if gravity <= 0.0 or not is_finite(impact_speed) or impact_speed <= 0.0:
		return 0.0
	var speed := minf(impact_speed, MAX_IMPACT_SPEED)
	return speed * speed / (2.0 * gravity)


## Fração da Vida máxima que o jogador perde numa queda desta altura.
static func get_player_fraction(height: float) -> float:
	return maxf(height - PLAYER_SAFE_HEIGHT, 0.0) * PLAYER_DAMAGE_PER_METER


static func get_dino_safe_height(species: DinoSpecies) -> float:
	var body := species.body_height if species.body_height > 0.0 else species.body_radius * 2.0
	return clampf(body * DINO_SAFE_PER_BODY, DINO_SAFE_MIN, DINO_SAFE_MAX)


static func get_dino_fraction(height: float, species: DinoSpecies) -> float:
	return maxf(height - get_dino_safe_height(species), 0.0) * DINO_DAMAGE_PER_METER


## Tira de um ser vivo a fração da Vida máxima (mata se a vida atual for menor), com número,
## sangue e som. Só quem hospeda chama.
static func apply(being: Node3D, fraction: float) -> void:
	var health := Health.of(being)
	if fraction <= 0.0 or health.is_dead():
		return
	var amount := fraction * health.max_health
	# Sobra de arredondamento não pode deixar vivo, com quase zero, quem caiu o bastante.
	if amount >= health.get_health() - 0.001:
		amount = health.get_health()
	HitEffects.report_fall(amount, being)
	health.take_damage(amount, null)
