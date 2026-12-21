class_name AlertRules
extends RefCounted
## Regras puras do alerta do Parasauro (sem nó, sem tela): números da spec
## (docs/specs/para-rex-bronto.md, seção 6), raio com Aptidão, classe do aviso,
## direção em setores e distância arredondada. Quem aplica é o AlertHub (host).

## O que o aviso diz. Nunca a espécie, o sexo ou o nível.
enum Kind { LIGHT, PREDATOR, GIANT, CLOSE }
## Oito setores em volta do olhar, na ordem da spec.
enum Sector { FRONT, FRONT_RIGHT, RIGHT, BACK_RIGHT, BACK, BACK_LEFT, LEFT, FRONT_LEFT }

## Quem recebe: o dono e todo jogador a até esta distância do Parasauro.
const LISTEN_RADIUS: float = 60.0
## A trompa é ouvida a até esta distância por qualquer jogador.
const HORN_RADIUS: float = 70.0
## Cada ponto de Aptidão soma 3% ao raio, até +40% (14 pontos = 56 m).
const APTITUDE_STEP: float = 0.03
const APTITUDE_CAP: float = 0.4
## Gigante: corpo de 8 m ou mais.
const GIANT_LENGTH: float = 8.0
## "Está chegando!" quando o animal cruza esta fração do raio.
const CLOSE_FRACTION: float = 0.5
## Mesmo animal só dispara de novo depois de sair e voltar após este tempo, em segundos.
const LIGHT_COOLDOWN: float = 60.0
const ALARM_COOLDOWN: float = 30.0
## Avisos leves dentro desta janela viram um só; no máximo um a cada LIGHT_MIN_GAP.
const LIGHT_MERGE: float = 10.0
const LIGHT_MIN_GAP: float = 15.0
## No máximo um alarme a cada tanto por jogador; o alarme silencia o leve por LIGHT_SILENCE.
const ALARM_MIN_GAP: float = 5.0
const LIGHT_SILENCE: float = 10.0
## A distância dita vai de 10 em 10 m.
const DISTANCE_STEP: int = 10
## Limite do que o cliente aceita receber (dado de rede não é confiável).
const MAX_DISTANCE: int = 9990

const DIRECTION_KEYS: Array[String] = [
	"DIR_FRONT", "DIR_FRONT_RIGHT", "DIR_RIGHT", "DIR_BACK_RIGHT",
	"DIR_BACK", "DIR_BACK_LEFT", "DIR_LEFT", "DIR_FRONT_LEFT",
]
const KIND_KEYS: Array[String] = ["ALERT_LIGHT", "ALERT_PREDATOR", "ALERT_GIANT", "ALERT_CLOSE"]


## Raio de percepção: base x (1 + 3% por ponto de Aptidão), com teto de +40%. Os pontos
## são o valor efetivo (DinoGenes.get_effective_points), por isso podem ser fracionários.
static func get_radius(base: float, aptitude_points: float) -> float:
	var bonus := minf(APTITUDE_STEP * maxf(aptitude_points, 0.0), APTITUDE_CAP)
	return base * (1.0 + bonus)


## A classe vem do nível de alerta e do porte, nunca do nome da espécie.
static func get_kind(alert_level: int, body_length: float) -> Kind:
	if alert_level <= 1:
		return Kind.LIGHT
	return Kind.GIANT if body_length >= GIANT_LENGTH else Kind.PREDATOR


static func is_alarm(kind: int) -> bool:
	return kind != Kind.LIGHT


## Ângulo do jogador até o animal, em graus inteiros de 0 a 359, no mesmo sentido da
## rotação Y da Godot (0 = para -Z, cresce virando para a esquerda). Não revela posição.
static func get_bearing(from: Vector3, to: Vector3) -> int:
	var delta := to - from
	var degrees := roundi(rad_to_deg(atan2(-delta.x, -delta.z)))
	return posmod(degrees, 360)


## Setor relativo ao olhar: `camera_yaw` é a rotação Y da câmera em radianos.
static func get_sector(bearing_degrees: int, camera_yaw: float) -> Sector:
	var relative := posmod(bearing_degrees - roundi(rad_to_deg(camera_yaw)), 360)
	# relative cresce virando para a esquerda; a ordem do enum cresce para a direita.
	var steps := posmod(roundi(float(relative) / 45.0), 8)
	return (posmod(8 - steps, 8)) as Sector


static func get_direction_key(sector: int) -> String:
	return DIRECTION_KEYS[clampi(sector, 0, DIRECTION_KEYS.size() - 1)]


## Arredonda a distância a 10 m (mínimo 10).
static func round_distance(meters: float) -> int:
	return clampi(maxi(roundi(meters / float(DISTANCE_STEP)), 1) * DISTANCE_STEP, DISTANCE_STEP, MAX_DISTANCE)


## O que chegou pela rede está dentro da faixa?
static func is_valid(kind: int, bearing_degrees: int, distance: int) -> bool:
	return (
		kind >= 0 and kind < KIND_KEYS.size()
		and bearing_degrees >= 0 and bearing_degrees < 360
		and distance >= 0 and distance <= MAX_DISTANCE
	)


## Texto já traduzido do aviso. `sector` é relativo ao olhar de quem lê.
static func get_text(kind: int, sector: int, distance: int) -> String:
	var direction := TranslationServer.translate(get_direction_key(sector))
	var key := KIND_KEYS[clampi(kind, 0, KIND_KEYS.size() - 1)]
	return TranslationServer.translate(key).format({"dir": direction, "m": distance})


## Rotação Y (mesmo sentido do get_bearing) de quem olha na direção `forward`.
static func get_yaw(forward: Vector3) -> float:
	return atan2(-forward.x, -forward.z)
