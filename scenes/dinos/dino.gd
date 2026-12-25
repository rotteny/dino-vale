class_name Dino
extends CharacterBody3D
## Dino selvagem: passeia, revida quando apanha e luta até morrer.
## Só foge quando o torpor está alto e ele está quase apagando.
## Carnívoros caçam jogadores e dinos de outras espécies, até os que dormem.
## Nocauteado por flechas de sono, pode ser domado e passa a seguir o dono.
## As espécies maiores podem ser montadas (ver Rider).
##
## No co-op, a IA só roda em quem hospeda. Os outros computadores recebem posição,
## estado e animação pelo StateSync e apenas mostram.
##
## A IA é uma máquina de estados: o dino está sempre em um único State, e cada
## estado tem uma função que decide o que fazer e quando trocar.

## A sela foi colocada, tirada ou melhorada (em todos os computadores).
signal saddle_changed
## Só quem hospeda: o corpo de um selvagem sumiu (saque acabou ou apodreceu). O mundo repõe a vaga
## depois de `species.respawn_seconds`, contados daqui, uma vez só por corpo.
signal wild_place_vacated(species: DinoSpecies, home: Vector3)
## Os genes mudaram (nível, pontos, treino): a interface refaz o que mostra do dino.
signal genes_changed

## Novos estados entram no fim: o save guarda a ordem pelo número.
enum State { IDLE, WANDER, CHASE, ATTACK, FLEE, DEAD, UNCONSCIOUS, FOLLOW, STAY, MOUNTED, WORK, MATE, FORAGE, EAT, CURIOUS, WARN }

## Estágios de crescimento. Filhote (BABY) só segue e come; jovem (JUVENILE)
## trabalha e luta com dano reduzido; adulto (ADULT) faz tudo.
enum GrowthStage { BABY, JUVENILE, ADULT }

## Aviso de quem o load liberou de um posto, por espécie (o padrão é o do Trike).
const FREED_NOTICES: Dictionary[StringName, String] = {&"compsognathus": "LOG_COMP_FREED"}
## Segundos de vida para virar jovem e adulto. Quem nasce tem 0; os outros já são adultos.
const JUVENILE_SECONDS: float = 600.0
const ADULT_SECONDS: float = 1800.0
## Tamanho ao nascer, em relação ao adulto. Cresce em linha reta até 1,0 aos 1800 s.
const BABY_SCALE: float = 0.35
## O corpo só é refeito quando a escala muda pelo menos isto (1%), não todo quadro.
const SCALE_STEP: float = 0.01
## Dano de um jovem em relação ao de um adulto.
const JUVENILE_DAMAGE_MULT: float = 0.5
## Fome de quem está crescendo (bloco 232). Ao nascer a barriga só enche até esta fração da
## comida máxima do adulto e esvazia este número de vezes mais rápido. As duas andam em linha
## reta com a idade até 1 no adulto.
const BABY_FOOD_CAPACITY_FRACTION: float = 0.2
const BABY_HUNGER_MULT: float = 3.0
## Fração da vida máxima que o recém-nascido perde por minuto de barriga vazia (bloco 234): morre
## em cerca de 20 min. Cai com a idade até species.starve_per_minute no adulto. A curva (idade
## elevada a esta potência) segura a taxa alta no começo; em linha reta ele chegaria a adulto vivo.
const BABY_STARVE_PER_MINUTE: float = 0.05
const BABY_STARVE_CURVE: float = 4.0
## Fração da comida máxima do adulto que cada item dado na mão enche.
const HAND_FEED_FRACTION: float = 0.25
## A rede envia a idade em degraus de 10 s: sem tráfego por quadro, e a
## escala ainda anda em passos de menos de 0,4%.
const NET_GROWTH_STEP: float = 10.0
## Cor que o filho mutante ganha, por atributo (mesma ordem de DinoGenes.Attribute).
const MUTATION_TINTS: Array[Color] = [
	Color(1.0, 0.55, 0.55),
	Color(1.0, 0.95, 0.5),
	Color(1.0, 0.7, 0.4),
	Color(0.55, 0.75, 1.0),
	Color(0.8, 0.6, 1.0),
]
## Chaves de tradução do nome de cada atributo.
const ATTRIBUTE_KEYS: Array[String] = [
	"ATTR_HEALTH", "ATTR_STAMINA", "ATTR_STRENGTH", "ATTR_CARRY", "ATTR_APTITUDE"
]

## Distância até um posto para o dono poder mandar o dino trabalhar nele.
const WORK_ASSIGN_RANGE: float = 30.0
const TREES_GROUP: StringName = &"trees"
## Anel em volta do posto onde o dino circula, em metros.
const WORK_RING_MIN: float = 1.2
const WORK_RING_MAX: float = 1.9
const WORK_SPOT_MIN_SECONDS: float = 6.0
const WORK_SPOT_MAX_SECONDS: float = 12.0
const WORK_SPOT_TOLERANCE: float = 0.25
## Distância até um comedouro para o dino comer dele, em metros.
const FEED_RANGE: float = Feeder.FEED_RANGE
## Segundos entre uma ida ao comedouro e outra.
const FEED_CHECK_SECONDS: float = 1.0
## Com a barriga nesta fração ou menos, e sem comida na bolsa nem no cocho, o dono é avisado.
const HUNGRY_FRACTION: float = 0.25
## Camada de física "world". O corpo de um dino morto passa a fazer parte dela.
const WORLD_MASK: int = 1
## Dino de corpo até esta altura (m, no tamanho atual) cede passagem: Comp (0,5) e dodô (1,0) adultos
## e filhotes; o menor dos outros adultos tem 1,6.
const PUSHABLE_HEIGHT: float = 1.1
const SHOVE_SPEED: float = 3.0
## Folga entre os corpos para a colisão voltar.
const CLEAR_MARGIN: float = 0.3
## Camadas "world", "structure" e "deck": o que barra o caminho (rocha, árvore, parede e porta
## fechada) e o que se pisa (terreno, fundação, escada e teto de madeira).
const SOLID_MASK: int = 161
## Altura do raio que procura obstáculos: mais baixa que a menor fundação comum.
const LOW_RAY_HEIGHT: float = 0.3
## Leitura do relevo à frente: distância entre os pontos, quanto o chão pode subir de
## um ponto ao outro (uns 45 graus) e até onde procurar o chão, em metros.
const PROFILE_STEP: float = 0.4
const PROFILE_MAX_RISE: float = 0.42
const PROFILE_PROBE: float = 1.2
## Quanto acima de um ponto à frente começa a busca do relevo, e até onde ela desce, em metros.
const SLOPE_PROBE_HEIGHT: float = 12.0
const SLOPE_PROBE_DEPTH: float = 60.0
## Altura máxima da colisão do corpo caído: baixa o bastante para subir pulando.
const CORPSE_MAX_HEIGHT: float = 0.9
## Quanto o lugar de um seguidor pode se afastar antes de ele voltar a andar, em metros.
const FOLLOW_SLACK: float = 2.0
## Desvios testados, em graus, quando o caminho está bloqueado.
const DETOURS: Array[float] = [0.0, 35.0, -35.0, 70.0, -70.0, 110.0, -110.0, 180.0]
## Grupo com todos os seres vivos que podem virar presa.
const BEINGS_GROUP: StringName = &"beings"
## Filhotes e jovens. O Caretaker só varre este grupo, pequeno mesmo com centenas de dinos.
const YOUNG_GROUP: StringName = &"young_dinos"
## Estados calmos: longe de todo jogador, o dino só pensa a 4 Hz neles (DinoLod).
const CALM_STATES: Array[State] = [State.IDLE, State.WANDER, State.FOLLOW, State.STAY, State.WORK, State.FORAGE, State.EAT, State.UNCONSCIOUS, State.MATE]
## Estados em que o fim da animação conta para a regra: sem passo reduzido.
## Queda acumulada a partir da qual o dino conta como no ar, em metros.
const AIRBORNE_HEIGHT: float = 0.5
const EXACT_ANIMATION_STATES: Array[State] = [State.ATTACK, State.MOUNTED, State.DEAD]
## Quadros seguidos em que um dino parado no chão não precisa do move_and_slide.
const REST_SKIP_TICKS: int = 9
## Segundos entre uma procura por presas e outra.
const SCAN_INTERVAL: float = 0.5
## Curiosidade (Comp): quem está a até isto do jogador conta para o ataque em grupo; atacando,
## o grupo se mantém enquanto houver gente suficiente no dobro.
const CURIOUS_PACK_RADIUS: float = 6.0
## Depois de atacado, o que foge fica este tempo sem se aproximar de novo, em segundos.
const WARY_SECONDS: float = 30.0
## Longe de casa além disto, o curioso larga o jogador e volta.
const CURIOUS_LEASH: float = 40.0
## Raio do corpo do jogador e folga, para o alcance do golpe nunca ser menor que o encosto.
const PLAYER_RADIUS: float = 0.4
const REACH_SLACK: float = 0.1
## Só alcances menores que isto recebem esse mínimo.
const SMALL_REACH: float = 1.0
## Com o alvo a menos disto, o territorial não o larga mesmo fora do território.
const LEASH_GRAPPLE: float = 10.0
## Camada de física só das áreas que a flecha acerta nos gigantes em pé (footprint_radius).
const HURTBOX_LAYER: int = 256
## Gigante em pé quase não fica parado, e passeio que não anda é trocado por outro.
const GIANT_IDLE_MIN: float = 1.5
const GIANT_IDLE_MAX: float = 3.5
const STUCK_SECONDS: float = 2.5
const STUCK_DISTANCE: float = 0.5
## Passeio calmo: parado, às vezes pasta ou fareja por mais tempo e olha em volta.
const GRAZE_CHANCE: float = 0.3
const LOOK_CHANCE: float = 0.5
const LOOK_SPEED: float = 1.2
## O bote para a esta fração do alcance do golpe, para não atropelar o alvo.
const LUNGE_STOP: float = 0.7
## Cone da frente que o golpe de cauda não alcança: 90 graus, o cosseno de 45.
const TAIL_BLIND_ARC: float = 0.7071
## Ritmos de Vida que toda espécie tinha antes de cada uma ter o seu. Só servem
## para ler a vida de um save antigo, que guardava o valor e não a fração.
const LEGACY_HEALTH_PER_LEVEL: float = 0.02
const LEGACY_HEALTH_PER_POINT: float = 0.05
## Vida-base que as espécies tinham na época do save antigo (as que mudaram depois).
const LEGACY_MAX_HEALTH: Dictionary[StringName, float] = {
	&"stegosaurus": 160.0, &"triceratops": 200.0, &"carnotaurus": 260.0,
}
## Segundos entre uma checagem do bônus de casal e outra (cada dino começa em
## um ponto sorteado, para não checar todos no mesmo quadro).
const PAIR_CHECK_SECONDS: float = 1.0
## Raio mínimo, em metros, em que o parceiro conta como "por perto".
const PAIR_MIN_RADIUS: float = 8.0
## Diferença de altura que o golpe ainda alcança, em metros.
const STRIKE_HEIGHT: float = 2.0
## Tempo com o alvo coberto por peça que o dino não fere, sem acertar, até desistir dele.
## Dá para contornar uma parede curta antes; a conta zera se o caminho fica livre por
## COVER_CLEAR_SECONDS ou se um golpe acerta.
const COVER_GIVE_UP_SECONDS: float = 8.0
const COVER_CLEAR_SECONDS: float = 3.0
## Depois de desistir, por quanto tempo ele não volta a escolher o mesmo alvo enquanto coberto.
const COVER_IGNORE_SECONDS: float = 30.0
## Ganho de velocidade montado, em metros por segundo ao quadrado.
const RIDE_ACCELERATION: float = 8.0
## Degrau da montaria: altura por metro de corpo, com piso e teto.
const RIDE_STEP_PER_LENGTH: float = 0.55
const RIDE_STEP_MIN: float = 0.5
const RIDE_STEP_MAX: float = 1.5
## Quanto à frente se confere o degrau, e a folga acima do topo no salto.
const RIDE_STEP_REACH: float = 0.3
const RIDE_STEP_CLEARANCE: float = 0.15
## Seguindo um dono que está num andar de cima (sobre um teto ou uma escada), o dino só para
## quando também está em cima, na mesma altura; senão anda até quase embaixo dele (para achar a
## escada em linha reta: não há busca de caminho).
const FOLLOW_STOREY_HEIGHT: float = 0.6
## Altura do cavaleiro sentado, acima do assento (para a trava de teto).
const RIDER_HEIGHT: float = 1.85
const FOLLOW_UNDER_DISTANCE: float = 1.0
## Até onde procurar, para baixo, a peça em que alguém está pisando.
const FOLLOW_FLOOR_PROBE: float = 0.8
## Segundos até desistir de um passeio que não chega ao destino.
const WANDER_TIMEOUT: float = 12.0
## Quanto da inclinação da coluna a sela acompanha (1 = toda): a sela deitada reta fica mais firme.
const SADDLE_TILT: float = 0.6
## A coleta do dino só aparece no registro do dono se ele estiver a até esta distância (m).
const GATHER_REPORT_RANGE: float = 40.0
## Limite do texto que vai pela rede (Player.log_activity corta em 60).
const GATHER_ARG_MAX: int = 60

## Materiais pintados (mutação e cor da espécie), por material do modelo e cor.
static var _tinted_materials: Dictionary = {}

@export var species: DinoSpecies
## Nível ao nascer no mundo. Com 0, é sorteado.
@export_range(0, 30) var wild_level: int = 0
## Rapidez com que o dino vira, em graus por segundo.
@export var turn_speed: float = 150.0
## Distância à frente em que ele procura obstáculos e buracos, em metros.
@export var look_ahead: float = 4.5
## Segundos sem receber golpe para poder colocar ou tirar a sela.
@export_range(0.0, 10.0) var saddle_combat_seconds: float = 5.0

## Sexo e pontos de nível deste dino.
var genes: DinoGenes = DinoGenes.new()
## Comida na barriga. Só os dinos domados sentem fome.
var food: float = 0.0
## Domado com pouca comida e sem de onde comer (HUNGRY_FRACTION). Quem hospeda decide; vai pela
## rede junto da comida (FoodSync).
var is_hungry: bool = false:
	set(value):
		if is_hungry == value:
			return
		is_hungry = value
		if _interaction != null:
			_interaction.refresh()
## Só no host: último nível de fome avisado ao dono (0 nenhum, 1 baixa, 2 zerada).
var _hunger_warned: int = 0
## Segundos de vida. Dinos que já existiam, e saves antigos, contam como adultos.
var growth_age: float = ADULT_SECONDS:
	set(value):
		growth_age = value
		if value < ADULT_SECONDS:
			add_to_group(YOUNG_GROUP)
		elif is_in_group(YOUNG_GROUP):
			remove_from_group(YOUNG_GROUP)
## Preenchido pelo mundo antes de entrar na cena, quando o dino nasce de um ovo:
## {"genes": ..., "owner": ...}. Vazio nos outros.
var birth_data: Dictionary = {}
## Nível da sela (0 = sem sela). Quem hospeda altera; vai pela rede e pelo save.
## O nível vira dano reduzido e o desenho da sela nas costas (_refresh_saddle).
var saddle_level: int = 0:
	set(value):
		var clamped := clampi(value, 0, _get_max_saddle_level())
		if clamped == saddle_level:
			return
		saddle_level = clamped
		_on_saddle_set()
## Tipo da sela em uso (combate ou carga). Só vale com saddle_level > 0. Vai pela rede e pelo save.
var saddle_kind: ItemData.SaddleKind = ItemData.SaddleKind.COMBAT:
	set(value):
		var clamped := value if value == ItemData.SaddleKind.CARGO else ItemData.SaddleKind.COMBAT
		if clamped == saddle_kind:
			return
		saddle_kind = clamped
		_on_saddle_set()
## Modo de comportamento do domado (passivo ou defensor). Novo domado e save antigo são
## defensor. Vai pela rede só para a placa; quem decide a briga é o host (Defender).
var behavior: Defender.Mode = Defender.Mode.DEFENDER
var defender: Defender
## Modo vigilante do Parasauro: só com ele ligado o vigia (Sentinel) detecta e avisa. Desligado
## no dino novo e em save antigo. Quem hospeda altera (pedido do dono, conferido no Sentinel);
## vai pela rede e pelo save.
var watch_mode: bool = false:
	set(value):
		if value == watch_mode:
			return
		watch_mode = value
		if is_node_ready():
			_refresh_nameplate()
## Regeneração de vida e devorar carcaça (só no host). Spec: docs/specs/regeneracao.md.
var regeneration: Regeneration
## Bônus de casal ativo. Só quem hospeda decide (_refresh_mate, a cada segundo);
## o bool viaja só para a placa mostrar o coração. Não vai para o save: é recalculado.
var has_mate: bool = false
## Quem cuida deste filhote (só no host) e se ele está sendo cuidado agora (vai pela rede,
## só para a placa e o aviso). O efeito é recalculado a cada quadro de crescimento.
var caretaker: Caretaker
## Choco de ovos (species.brood_radius). Só existe no host.
var brooder: Brooder
var is_cared: bool = false
## Bolsa (toda espécie), colheita de frutas (gathers_fruit) e coleta no golpe
## (gather_rules). Os dois últimos só existem no host.
var bag: DinoBag
var forager: Forager
var gatherer: StrikeGatherer
var training: DinoTraining
## O que a rede envia. Um Resource não viaja, então os genes vão em partes.
var net_position: Vector3
var net_yaw: float = 0.0
## Selvagem grande correndo: atropela jogador a pé (replicado, ver DinoOverrun).
var net_overrunning: bool = false
var net_sex: int:
	get:
		return genes.sex
	set(value):
		genes.sex = value as DinoGenes.Sex
var net_points: PackedInt32Array:
	get:
		# Uma cópia, senão a rede não perceberia que os pontos mudaram.
		return genes.points.duplicate()
	set(value):
		var changed := genes.points != value
		genes.points = value
		if changed:
			genes_changed.emit()
## Qualidade sorteada de cada atributo. Viaja junto dos pontos; o cliente só recebe, nunca sorteia.
var net_values: PackedInt32Array:
	get:
		return genes.values.duplicate()
	set(value):
		var changed := genes.values != value
		genes.values = DinoGenes.sanitize_net_values(value)
		if changed:
			genes_changed.emit()

## Mutação e idade também viajam: só servem para a cor, a placa e o tamanho.
var net_mutations: int:
	get:
		return genes.mutations
	set(value):
		genes.mutations = clampi(value, 0, DinoGenes.MAX_MUTATIONS)
var net_mutated_attr: int:
	get:
		return genes.mutated_attr
	set(value):
		genes.mutated_attr = value if value >= 0 and value < DinoGenes.Attribute.size() else -1
var net_growth: int:
	get:
		return floori(growth_age / NET_GROWTH_STEP)
	set(value):
		# Arredonda para baixo: o estágio nunca chega antes da hora.
		growth_age = clampf(float(value) * NET_GROWTH_STEP, 0.0, ADULT_SECONDS)

## Bando do selvagem (só no host). Null: sozinho (domado, nascido de ovo, criado fora da população).
var herd: Herd
## Trajeto de fuga, criado na primeira vez que foge (só em quem hospeda).
var _flee_route: FleeRoute
## Só no host: quanto ainda dura o atordoamento do porrete (a fuga anda devagar).
var _daze_left: float = 0.0
## Só no host: o ninho desta fêmea (INF = não tem) e até onde ela se afasta dele.
var nest_spot: Vector3 = Vector3.INF
var nest_radius: float = 0.0

var _state: State = State.IDLE
## Espaço pessoal no grupo (só no host), criado no primeiro uso.
var _spacing: HerdSpacing
## Última ordem do dono, para voltar a ela depois de uma luta.
var _order: State = State.FOLLOW
var _state_time: float = 0.0
var _idle_duration: float = 2.0
var _cooldown_left: float = 0.0
var _has_hit: bool = false
## Crédito de XP de coleta: cada golpe soma strike_power_scale e um ganho gasta 1, para o treino
## não acelerar junto com a cadência.
var _strike_xp_credit: float = 1.0
var _has_killed_target: bool = false
var _home: Vector3
var _destination: Vector3
## Quem ele persegue ou de quem foge: um Player ou outro Dino.
var _target: Node3D
var _scan_left: float = 0.0
## Territorial: segundos até procurar de novo um intruso.
var _intruder_scan_left: float = 0.0
## Raiva de quem levou o ovo do ninho: o ladrão, o tempo que falta, o ninho e o raio de guarda.
var _egg_thief: Player
var _anger_left: float = 0.0
var _anger_center: Vector3
var _anger_radius: float = 0.0
## Alvo cujo interesse está sendo contado e quanto falta para perdê-lo.
var _interest_target: Node3D
var _interest_left: float = 0.0
var _hunt_rest_left: float = 0.0
## Segundos desde o último golpe de quem ele persegue.
var _since_provoked: float = 0.0
## Quem atacou e até onde ele é lembrado: de longe (flecha) o alcance cresce junto.
var _provoker: Node3D
var _provoked_reach: float = 0.0
## Segundos desde o último golpe recebido (de alguém, não de fome).
var _since_hit: float = 1000000.0
## Quanto falta sem dano de queda (só conta em quem hospeda).
var _fall_grace_left: float = 0.0
var _fall := FallTracker.new()
## Só no host: os menores sob este dino, em quem ele passa por cima (nasce no primeiro contato).
var _overrun: DinoOverrun
## O cavaleiro desceu no ar: a queda em andamento ainda conta como montada (só no host).
var _rider_fall: bool = false
## Relógio do dino em segundos (para o prazo de quem o atacou).
var _age: float = 0.0
## Quem atacou este caçador oportunista (id de instância -> até quando lembra). Só quem tem
## `avoid_mass_ratio`: o dino grande que o atacou deixa de ser evitado (PreyRules).
var _attackers: Dictionary = {}
var _threat_left: float = 0.0
## Segundos que faltam da pose de comer (pasto ou carcaça).
var _eat_left: float = 0.0
## A última vítima morta por este golpe (para devorar a carcaça).
var _killed_victim: Dino
var _saddle: Node3D
var _saddle_bones: Vector2i = Vector2i(-1, -1)
var _feed_check_left: float = 0.0
var _pair_check_left: float = 0.0
var _work_station: WorkStation
## Só no host: o load liberou o dino de um posto e o dono ainda não foi avisado.
var _freed_notice_pending: bool = false
var _work_left: float = 0.0
## Só na espécie que larga ovo no chão (ground_egg). Só no host.
var ground_layer: GroundEggLayer
var _work_spot: Vector3
## Segundos até trocar de ponto no anel do posto.
var _work_spot_left: float = 0.0
## Curioso (Comp): quando conferir de novo e quanto falta para voltar a se aproximar.
var _curious_left: float = 0.0
var _wary_left: float = 0.0
## Para onde olhar durante a pausa do passeio (NAN: não olha).
var _look_yaw: float = NAN
## Voz do dino neste computador. Null no servidor dedicado.
var _voice: DinoVoice
var _is_corpse: bool = false
var _skeleton: Skeleton3D
var _model: Node3D
## Escala do último desenho do corpo, para redesenhar só quando mudar o bastante.
var _shown_scale: float = 1.0
var _animation: AnimationPlayer
## O dino está parado porque o teto à frente é baixo demais, e a animação que ele pediu.
var _is_ceiling_blocked: bool = false
var _wanted_action: String = "Idle"
var _wanted_action_speed: float = 1.0
## Se o corpo está saindo do lugar neste computador: Walk e Run só aparecem assim.
var _gait := GaitDetector.new()
## A coçada de quem está parado (só onde há tela).
var _scratch: Scratching
var _strength: float = 0.0
var _is_catching_up: bool = false
## O que o cavaleiro pediu neste passo.
var _ride_direction: Vector3
## Montado e no passo de corrida agora (o arco não atira correndo).
var _ride_is_running: bool = false
var _ride_wants_run: bool = false
var _ride_current_speed: float = 0.0
var _is_striking: bool = false
var _strike_warning: StrikeWarning
## A peça de construção que barra a perseguição (só selvagem, só em quem hospeda) e onde batê-la.
## Peça (Structure) ou móvel (Durability) que barra o caminho.
var _obstacle: Node3D
var _obstacle_point: Vector3
var _obstacle_left: float = 0.0
## Contagem do alvo coberto (só em quem hospeda), ver _give_up_if_covered.
var _cover_target: Node3D
var _cover_time: float = 0.0
var _cover_clear_time: float = 0.0
var _cover_scan_left: float = 0.0
var _is_target_covered: bool = false
var _given_up_foe: Node3D
var _given_up_until_frame: int = 0
## Animação atual, também enviada pela rede.
var _action: String = "Idle"
var _action_speed: float = 1.0
## A última animação mostrada nos outros computadores.
var _shown_action: String = ""
var _shown_speed: float = 0.0

@onready var health: Health = $Health
@onready var taming: Taming = $Taming
@onready var breeding: Breeding = $Breeding
@onready var stamina: Stamina = $Stamina
@onready var _interaction: DinoInteraction = $Interaction
@onready var _interaction_shape: CollisionShape3D = $Interaction/CollisionShape3D
@onready var _visual: Node3D = $Visual
@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _nameplate: Nameplate = $Nameplate
## Se a placa está mostrando o nome de domado (verde).
var _nameplate_tamed: bool = false
## Quadros seguidos parado no chão (veja _can_skip_slide).
var _rest_ticks: int = 0
var _foundation_check_left: float = 0.0
var _stuck_left: float = STUCK_SECONDS
var _stuck_spot: Vector3
## LOD (DinoLod). Animação: passo atual (0 = a cada quadro), tempo acumulado e quando reavaliar.
var _anim_step: float = 0.0
var _anim_accum: float = 0.0
var _anim_eval_left: float = 0.0
var _lod_visual: bool = false
## IA (só no host): longe de todo jogador, pensa a 4 Hz com o tempo acumulado.
var _ai_far: bool = false
var _ai_eval_left: float = 0.0
var _ai_accum: float = 0.0
## Alterna os quadros de física de quem está longe e em movimento (move_and_slide a 30 Hz).
var _far_slide_skip: bool = false
@onready var _wounds: Wounds = $Wounds
@onready var carcass: Carcass = $Carcass
@onready var _state_sync: MultiplayerSynchronizer = $StateSync


func _ready() -> void:
	_home = global_position
	# Nasceu ou voltou de um save: a primeira acomodação no chão não machuca.
	_fall_grace_left = FallRules.GRACE_SECONDS
	add_to_group(BEINGS_GROUP)
	# Cada dino começa num ponto do ciclo, para os parados não conferirem o chão no mesmo quadro.
	_rest_ticks = get_instance_id() % (REST_SKIP_TICKS + 1)
	if is_multiplayer_authority():
		var level := wild_level if wild_level > 0 else randi_range(1, DinoGenes.MAX_WILD_LEVEL)
		genes = DinoGenes.roll(level)
		if not birth_data.is_empty():
			genes = DinoGenes.from_dict(birth_data["genes"])
			growth_age = 0.0
		_publish_motion()
	_pair_check_left = randf() * PAIR_CHECK_SECONDS
	taming.setup(species, genes)
	_setup_body()
	_setup_model()
	health.changed.connect(_on_health_changed)
	if not _is_dedicated_server():
		_voice = DinoVoice.new(self)
	carcass.changed.connect(_interaction.refresh)
	# Toda espécie tem bolsa: é dela que o dino domado come sem cocho.
	bag = DinoBag.new()
	bag.name = "Bag"
	bag.dino = self
	add_child(bag)
	if species.alert_radius > 0.0:
		add_child(Sentinel.create())
	training = DinoTraining.create()
	add_child(training)
	defender = Defender.create()
	defender.dino = self
	add_child(defender)
	if not is_multiplayer_authority():
		global_position = net_position
		rotation.y = net_yaw
		_interaction.setup()
		_state_sync.delta_synchronized.connect(_on_state_received)
		_on_state_received()
		return
	regeneration = Regeneration.create(self)
	add_child(regeneration)
	taming.knocked_out.connect(_on_knocked_out)
	taming.woke_up.connect(_calm_down)
	taming.tamed.connect(_on_tamed)
	taming.changed.connect(_on_taming_changed)
	health.struck.connect(HitEffects.report.bind(self))
	health.damaged.connect(_on_damaged)
	health.fatal_hit.connect(_on_fatal_hit)
	health.died.connect(_on_died)
	carcass.rotted.connect(_on_carcass_rotted)
	health.damaged.connect(breeding.on_damaged)
	breeding.status_changed.connect(_interaction.refresh)
	if species.cares_for_young:
		add_child(Caretaker.new())
	if species.brood_radius > 0.0:
		brooder = Brooder.new()
		add_child(brooder)
	if species.gathers_fruit and bag != null:
		forager = Forager.new()
		forager.dino = self
		add_child(forager)
	if not species.gather_rules.is_empty() and bag != null:
		gatherer = StrikeGatherer.new()
		gatherer.dino = self
		add_child(gatherer)
	if species.ground_egg != null:
		ground_layer = GroundEggLayer.new()
		ground_layer.dino = self
		add_child(ground_layer)
	_apply_genes()
	if birth_data.is_empty():
		_enter(State.IDLE)
	else:
		_adopt_newborn()
	_interaction.setup()


## Só o visual: a sela segue o corpo animado.
func _process(delta: float) -> void:
	_update_animation_lod(delta)
	if _scratch != null and _scratch.tick(delta, _anim_step == 0.0):
		_show_clip()
	_update_saddle_pose()
	if _voice != null:
		_voice.tick(delta)


func _physics_process(delta: float) -> void:
	# Antes de tudo: vale para o host e para os clientes, que medem o próprio movimento.
	_update_gait(delta)
	# No co-op, só quem hospeda a partida controla os dinos.
	if not is_multiplayer_authority():
		NetMotion.follow_position(self, net_position, delta)
		NetMotion.follow_yaw(self, net_yaw, delta)
		# O corpo do jogador é movido no computador dele: a passagem também tem de valer aqui.
		if net_overrunning or _overrun != null:
			get_overrun().tick_players()
		return
	_fall_grace_left -= delta
	if _update_ai_lod(delta):
		return
	delta = _take_ai_delta(delta)
	if taming.is_tamed() and not health.is_dead():
		_process_hunger(delta)
		_process_growth(delta)
	_process_pair(delta)
	_state_time += delta
	_since_hit += delta
	_age += delta
	_cooldown_left -= delta
	_retarget_mounted_player()
	if _egg_thief != null:
		_process_egg_anger(delta)
	if _state in [State.IDLE, State.WANDER]:
		_look_for_prey(delta)
		_look_for_curiosity(delta)
		_look_for_big_threat(delta)
		_look_for_intruder(delta)
	match _state:
		State.IDLE:
			_process_idle(delta)
		State.CURIOUS:
			_process_curious(delta)
		State.WARN:
			_process_warn(delta)
		State.WANDER:
			_process_wander(delta)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack(delta)
		State.FLEE:
			_process_flee(delta)
		State.FOLLOW:
			_process_follow(delta)
		State.MOUNTED:
			_process_mounted(delta)
		State.WORK:
			_process_work(delta)
		State.FORAGE:
			_process_forage(delta)
		State.STAY:
			_process_stay(delta)
		State.EAT:
			_process_eat(delta)
		State.DEAD, State.UNCONSCIOUS, State.MATE:
			_stop()
	if _state != State.MOUNTED:
		stamina.update_stamina(false, delta)
	if not is_on_floor():
		velocity += get_gravity() * delta
	if _can_skip_slide():
		return
	var speed := _flat(velocity).length()
	move_and_slide()
	_pass_over(speed)
	var impact := _fall.step(self, get_gravity().length(), delta)
	if impact > 0.0:
		_land(impact)
	if is_on_floor():
		_rider_fall = false
	_publish_motion()
	defender.update_cell()


## Só em quem hospeda, depois do move_and_slide: passar por cima e atropelar (DinoOverrun).
func _pass_over(speed: float) -> void:
	DinoOverrun.check_contacts(self)
	net_overrunning = DinoOverrun.is_charging(self, speed)
	if net_overrunning or _overrun != null:
		get_overrun().tick_players()
	if _overrun != null:
		_overrun.tick(speed)


func get_overrun() -> DinoOverrun:
	if _overrun == null:
		_overrun = DinoOverrun.new(self)
	return _overrun


## Correndo: a `fraction` da velocidade de corrida da espécie ou mais. Montado, só no passo de
## corrida (há espécie em que o passo montado comum já é quase a corrida).
func is_running_at(speed: float, fraction: float) -> bool:
	if _state == State.MOUNTED and not _ride_is_running:
		return false
	return speed >= species.run_speed * fraction


## Pousou (só em quem hospeda). Só há dano de queda montado, ou numa queda que começou montada.
## O cavaleiro apanha antes: se o
## dino morrer, ele já desce.
func _land(impact_speed: float) -> void:
	if (_state != State.MOUNTED and not _rider_fall) or health.is_dead():
		return
	_rider_fall = false
	var height := FallRules.get_height(impact_speed, get_gravity().length())
	var share := FallRules.get_player_fraction(height) * FallRules.RIDER_SHARE
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.rider.get_mount() == self and player.can_take_fall_damage():
			FallRules.apply(player, share)
	if _fall_grace_left <= 0.0:
		FallRules.apply(self, FallRules.get_dino_fraction(height, species))


## Longe de todo jogador (DinoLod.AI_FAR_RANGE) e fazendo algo calmo, o dino só pensa a cada
## AI_THINK_STEP, com o tempo acumulado (fome, crescimento e relógios continuam certos). Nos
## quadros entre um pensamento e outro só a física roda, a 30 Hz se ele anda. Devolve true
## se este quadro é só de física (e já foi tratado).
func _update_ai_lod(delta: float) -> bool:
	_ai_eval_left -= delta
	if _ai_eval_left <= 0.0:
		_ai_eval_left = DinoLod.AI_EVAL_SECONDS * randf_range(0.75, 1.25)
		_ai_far = DinoLod.is_far_from_players(get_tree(), global_position, _is_dedicated_server())
	if not DinoLod.enabled or not _ai_far or not _state in CALM_STATES:
		return false
	_ai_accum += delta
	if _ai_accum >= DinoLod.AI_THINK_STEP:
		return false
	_physics_only(delta)
	return true


## O tempo que o pensamento deste quadro cobre: o do quadro, ou o acumulado de quem estava longe.
func _take_ai_delta(delta: float) -> float:
	if _ai_accum <= 0.0:
		return delta
	var total := maxf(_ai_accum, delta)
	_ai_accum = 0.0
	return total


## Quadro sem pensar: gravidade e movimento. Parado no chão pula (_can_skip_slide); andando,
## faz o move_and_slide a cada 2 quadros com a velocidade dobrada (30 Hz, mesmo deslocamento).
func _physics_only(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	if _can_skip_slide():
		return
	_far_slide_skip = not _far_slide_skip
	if _far_slide_skip:
		return
	var kept := velocity
	velocity *= 2.0
	move_and_slide()
	_pass_over(_flat(kept).length())
	velocity = Vector3(kept.x, velocity.y * 0.5, kept.z) if is_on_floor() else velocity * 0.5
	_publish_motion()
	defender.update_cell()


## Animação com passo reduzido (DinoLod): o AnimationPlayer passa a ser avançado à mão, em
## passos maiores com o tempo acumulado, então o fim do clipe chega com no máximo um passo
## de atraso. Quem depende do fim exato (golpe, morte, montado) volta ao quadro a quadro.
func _update_animation_lod(delta: float) -> void:
	if not _lod_visual:
		return
	_anim_eval_left -= delta
	if _anim_eval_left <= 0.0:
		_anim_eval_left = DinoLod.ANIM_EVAL_SECONDS * randf_range(0.75, 1.25)
		_set_animation_step(_wanted_animation_step())
	if _anim_step > 0.0:
		_anim_accum += delta
		if _anim_accum >= _anim_step:
			_animation.advance(_anim_accum)
			_anim_accum = 0.0


func _wanted_animation_step() -> float:
	if not DinoLod.enabled or _state in EXACT_ANIMATION_STATES:
		return 0.0
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 0.0
	var distance := camera.global_position.distance_to(global_position)
	if distance <= DinoLod.ANIM_ALWAYS_RANGE:
		return 0.0
	var top := global_position + Vector3.UP * species.get_nameplate_height() * _shown_scale
	var on_screen := camera.is_position_in_frustum(global_position) or camera.is_position_in_frustum(top)
	return DinoLod.animation_step(distance, on_screen)


func _set_animation_step(step: float) -> void:
	if is_equal_approx(step, _anim_step):
		return
	_anim_step = step
	if step > 0.0:
		_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		return
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if _anim_accum > 0.0:
		_animation.advance(_anim_accum)
	_anim_accum = 0.0


## Parado no chão (sem velocidade) não há o que mover: o move_and_slide só confere o chão e
## empurra para fora de quem invadiu o corpo, e isso não precisa ser a cada quadro. Pula
## REST_SKIP_TICKS quadros e confere no seguinte, então um chão que some é notado em
## uma fração de segundo. Com centenas de dinos parados numa base, era o maior custo do host.
func _can_skip_slide() -> bool:
	if not is_on_floor() or not velocity.is_zero_approx():
		_rest_ticks = 0
		return false
	_rest_ticks += 1
	if _rest_ticks > REST_SKIP_TICKS:
		_rest_ticks = 0
		return false
	return true


## Descansando depois de caçar? Enquanto descansa, o vigia (Sentinel) não o conta.
func is_hunt_resting() -> bool:
	return _hunt_rest_left > 0.0


func get_state() -> State:
	return _state


## Segundos desde o Ãºltimo golpe recebido de alguÃ©m (fome nÃ£o conta). Muito alto se nunca levou.
func get_seconds_since_hit() -> float:
	return _since_hit


## Indefeso: nocauteado ou dormindo na doma. NÃ£o revida nem foge.
func is_helpless() -> bool:
	return taming.is_asleep() or _state == State.UNCONSCIOUS


## Pose de comer (pasto ou carcaÃ§a): para e toca a animaÃ§Ã£o por `seconds`. O host liga; quem
## decide se vale Ã© a Regeneration. Ignorado se estÃ¡ morto, nocauteado ou montado.
func begin_eating(seconds: float) -> void:
	if _state in [State.DEAD, State.UNCONSCIOUS, State.MOUNTED]:
		return
	_eat_left = seconds
	_enter(State.EAT)


## Sai da pose de comer antes da hora.
func stop_eating() -> void:
	if _state == State.EAT:
		_leave_eating()


func _process_eat(delta: float) -> void:
	_stop()
	# O descanso pÃ³s-caÃ§a corre enquanto ele come.
	_hunt_rest_left -= delta
	_eat_left -= delta
	if _eat_left <= 0.0:
		_leave_eating()


func _leave_eating() -> void:
	_enter(_order if taming.is_tamed() else State.IDLE)


## Faixa de peso da carga do dino (CarryRules). Dino sem sacola nunca pesa.
func get_carry_band() -> CarryRules.Band:
	return bag.get_load_band() if bag != null else CarryRules.Band.NORMAL


func is_following() -> bool:
	return _order == State.FOLLOW


func get_spacing() -> HerdSpacing:
	if _spacing == null:
		_spacing = HerdSpacing.new(self)
	return _spacing


func is_ridden() -> bool:
	return _state == State.MOUNTED


## A última ordem do dono (seguir, ficar ou trabalhar).
func get_order() -> State:
	return _order


## Passa o dino domado para a próxima ordem: seguir, ficar e, perto de um
## posto da função dele, trabalhar.
func change_order() -> void:
	_apply_order(get_next_order())


## Ordem pedida pelo dono na tela do dino (só em quem hospeda). Seguir, ficar ou trabalhar
## (este só com posto perto). Devolve true se aplicou; dono e distância o chamador confere.
func set_owner_order(order: State) -> bool:
	if not order in [State.FOLLOW, State.STAY, State.WORK]:
		return false
	if health.is_dead() or not taming.is_tamed() or get_state() in [State.MOUNTED, State.UNCONSCIOUS, State.DEAD]:
		return false
	if order == State.WORK and find_work_station() == null:
		return false
	_apply_order(order)
	return true


## O dono pede uma ordem pela tela do dino: no host aplica, no cliente o host confere e aplica.
func request_owner_order(order: State) -> void:
	_interaction.request_order(order)


func _apply_order(order: State) -> void:
	_order = order
	_work_station = find_work_station() if _order == State.WORK else null
	# Uma ordem também interrompe uma luta.
	_target = null
	defender.clear_anchor()
	_enter(_order)
	_interaction.refresh()


## Assobio do dono (só em quem hospeda): põe direto na ordem pedida, seguir ou ficar. Quem
## decide se o dino obedece é o Whistle; aqui só se aplica, como o E faz em change_order.
func set_whistle_order(order: State) -> void:
	if order != State.FOLLOW and order != State.STAY:
		return
	_order = order
	_target = null
	defender.clear_anchor()
	_enter(_order)
	_interaction.refresh()


## A ordem que o próximo E vai dar.
func get_next_order() -> State:
	match _order:
		State.FOLLOW:
			return State.STAY
		State.STAY:
			return State.WORK if find_work_station() else State.FOLLOW
	return State.FOLLOW


## O posto da função deste dino mais perto, ou nada.
func find_work_station() -> WorkStation:
	# Filhote ainda não trabalha; o dodô só trabalha adulto.
	if species.work_kind.is_empty() or get_growth_stage() == GrowthStage.BABY \
			or (species.work_needs_adult and not is_adult()):
		return null
	return WorkStation.find_nearest(get_tree(), species.work_kind, global_position, WORK_ASSIGN_RANGE)


## Espécie e nível, como aparecem na tela. O sexo aparece como ícone. Quem
## nasceu de uma mutação ganha o atributo que mutou no fim.
func get_title() -> String:
	var values := {"dino": tr(species.name_key), "level": genes.get_level()}
	var title := tr("DINO_TITLE").format(values)
	if genes.mutated_attr >= 0:
		values["attr"] = tr(ATTRIBUTE_KEYS[genes.mutated_attr])
		title = tr("DINO_TITLE_MUTANT").format(values)
	var stage_key := get_growth_stage_key()
	return title if stage_key.is_empty() else "%s (%s)" % [title, tr(stage_key)]


func is_adult() -> bool:
	return growth_age >= ADULT_SECONDS


func get_growth_stage() -> GrowthStage:
	if growth_age >= ADULT_SECONDS:
		return GrowthStage.ADULT
	if growth_age >= JUVENILE_SECONDS:
		return GrowthStage.JUVENILE
	return GrowthStage.BABY


## Chave de tradução do estágio, ou vazio para o adulto (que não mostra nada).
func get_growth_stage_key() -> String:
	match get_growth_stage():
		GrowthStage.BABY:
			return "GROWTH_BABY"
		GrowthStage.JUVENILE:
			return "GROWTH_JUVENILE"
	return ""


## Tamanho do corpo em relação ao adulto: cresce em linha reta de 35% a 100%.
func get_growth_scale() -> float:
	return lerpf(BABY_SCALE, 1.0, clampf(growth_age / ADULT_SECONDS, 0.0, 1.0))


## O golpe do jovem vale metade; o do filhote não existe.
func get_damage_multiplier() -> float:
	match get_growth_stage():
		GrowthStage.BABY:
			return 0.0
		GrowthStage.JUVENILE:
			return JUVENILE_DAMAGE_MULT
	return 1.0


## Dar comida na mão do filhote, só em quem hospeda. Devolve vazio se deu, ou
## a chave do aviso que explica por que não deu.
func request_hand_feed(player: Player) -> String:
	if health.is_dead() or not taming.is_owned_by(player):
		return "NOTICE_FEED_NOT_NEEDED"
	if get_growth_stage() != GrowthStage.BABY:
		return "NOTICE_FEED_NOT_NEEDED"
	if not player.is_near(self):
		return "NOTICE_FEED_TOO_FAR"
	if food >= get_food_capacity():
		return "NOTICE_FEED_FULL"
	var item := find_hand_feed_item(player.inventory.get_amount)
	if item != null and player.inventory.spend({item: 1}):
		apply_hand_feed()
		return ""
	return "NOTICE_FEED_NO_FOOD"


## O primeiro item da dieta (na ordem de preferência da espécie) que a fonte tem.
## `amount_of` recebe um ItemData e devolve quantos a fonte tem (inventário ou bolsa).
func find_hand_feed_item(amount_of: Callable) -> ItemData:
	for item: ItemData in species.diet_foods:
		if int(amount_of.call(item)) > 0:
			return item
	return null


## Quanto de comida um item dado na mão enche.
func get_hand_feed_gain() -> float:
	return species.max_food * HAND_FEED_FRACTION


## Há espaço para um item: o Parasauro só dá agora (a mesma regra da bolsa e do cocho).
func can_take_hand_feed() -> bool:
	return BagMeal.has_room_for(self, get_hand_feed_gain())


## A única conta do ganho de comida na mão: serve à tecla V e ao Parasauro (Caretaker).
## Quem chama já tirou o item da fonte.
func apply_hand_feed() -> void:
	food = minf(food + get_hand_feed_gain(), get_food_capacity())
	_interaction.refresh()


## O dino domado para por completo enquanto acasala.
func begin_mating() -> void:
	_target = null
	_enter(State.MATE)


## Volta à última ordem, se nada interrompeu antes.
func end_mating() -> void:
	if _state == State.MATE and not health.is_dead():
		_enter(_order)


## O dono pede para colocar ou tirar a sela (tecla J), só em quem hospeda. Confere tudo e
## devolve a chave do aviso: NOTICE_SADDLE_ON ou NOTICE_SADDLE_OFF se deu certo,
## ou o motivo da recusa. Sem sela, põe a de combate de maior nível (ou, sem ela, a de carga).
func request_saddle(player: Player) -> String:
	var reason := _check_saddle_access(player)
	if not reason.is_empty():
		return reason
	if saddle_level > 0:
		return _take_off_saddle(player)
	return _put_on_saddle(player)


## O dono pede, pela tela do dino, a sela `item_id` do inventário dele (vazio: tirar a atual).
## Só em quem hospeda. Com outra sela no dino, a troca é num passo só: a nova sai do inventário
## e a antiga ocupa o lugar dela. Trocar ou tirar só com a bolsa vazia. O id é dado de rede.
func request_saddle_item(player: Player, item_id: StringName) -> String:
	var reason := _check_saddle_access(player)
	if not reason.is_empty():
		return reason
	if item_id == &"":
		return _take_off_saddle(player) if saddle_level > 0 else "NOTICE_SADDLE_NOT_NOW"
	var item := Catalog.find_item(item_id)
	if item == null or not item.is_saddle() or item.saddle_species != species.id \
			or species.saddle.get_item(item.saddle_level, item.saddle_kind) != item:
		return "NOTICE_SADDLE_WRONG_SPECIES"
	if player.inventory.get_amount(item) < 1:
		return "NOTICE_SADDLE_NONE"
	var current := get_saddle_item()
	if current == item:
		return "NOTICE_SADDLE_SAME"
	if current == null:
		if not player.inventory.spend({item: 1}):
			return "NOTICE_SADDLE_NONE"
	else:
		if bag != null and not bag.is_empty():
			return "NOTICE_SADDLE_BAG_NOT_EMPTY"
		if not player.inventory.swap_single(item, current):
			return "NOTICE_SADDLE_NONE"
	_wear_saddle(item)
	return "NOTICE_SADDLE_ON"


## Motivo (chave de aviso) pelo qual o jogador não pode mexer na sela agora, ou vazio.
func _check_saddle_access(player: Player) -> String:
	if player == null or player.health.is_dead() or health.is_dead() or not taming.is_tamed() or taming.is_asleep():
		return "NOTICE_SADDLE_NOT_NOW"
	if not taming.is_owned_by(player):
		return "NOTICE_SADDLE_NOT_OWNER"
	if species.saddle == null:
		return "NOTICE_SADDLE_UNUSED"
	if not is_adult():
		return "NOTICE_SADDLE_TOO_YOUNG"
	if not player.is_near(self):
		return "NOTICE_SADDLE_TOO_FAR"
	if _state == State.MOUNTED:
		return "NOTICE_SADDLE_DISMOUNT_FIRST"
	if _since_hit < saddle_combat_seconds:
		return "NOTICE_SADDLE_COMBAT"
	return ""


## O item da sela que está no dino, ou null.
func get_saddle_item() -> ItemData:
	return species.saddle.get_item(saddle_level, saddle_kind) if species.saddle else null


## Espaços da bolsa com a sela de agora.
func get_bag_slots() -> int:
	if species.saddle == null or saddle_level <= 0:
		return species.bag_slots_base
	return species.bag_slots_cargo if saddle_kind == ItemData.SaddleKind.CARGO else species.bag_slots_combat


## Aumento da capacidade de peso que a sela de agora dá (só a de carga).
func get_saddle_capacity_bonus() -> float:
	return species.saddle.get_capacity_bonus(saddle_level, saddle_kind) if species.saddle else 0.0


## Pode ser montado (com sela, se é adulto, vivo, domado e sem cavaleiro)?
func can_be_ridden() -> bool:
	return saddle_level > 0 and _is_mountable_without_saddle()


## É montável em tudo, menos que está sem sela? Serve para avisar "Precisa de sela".
func needs_saddle() -> bool:
	return saddle_level == 0 and species.saddle != null and _is_mountable_without_saddle()


## A redução de dano que a sela dá agora (0 a SaddleData.MAX_REDUCTION).
func get_saddle_reduction() -> float:
	return species.saddle.get_reduction(saddle_level, saddle_kind) if species.saddle else 0.0


func _is_mountable_without_saddle() -> bool:
	return (
		species.is_rideable
		and is_adult()
		and _state != State.MOUNTED
		and not health.is_dead()
		and taming.is_tamed()
	)


func _get_max_saddle_level() -> int:
	# Antes de a espécie chegar (spawn pela rede) ainda não dá para limitar.
	if species == null:
		return 99
	if species.saddle == null:
		return 0
	return maxi(species.saddle.get_max_level(), species.saddle.get_max_level(ItemData.SaddleKind.CARGO))


func _put_on_saddle(player: Player) -> String:
	var inventory := player.inventory
	# Combate antes da carga e, dentro de cada tipo, a de maior nível.
	for kind: ItemData.SaddleKind in [ItemData.SaddleKind.COMBAT, ItemData.SaddleKind.CARGO]:
		for level in range(species.saddle.get_max_level(kind), 0, -1):
			var item := species.saddle.get_item(level, kind)
			if item != null and inventory.get_amount(item) > 0 and inventory.spend({item: 1}):
				_wear_saddle(item)
				return "NOTICE_SADDLE_ON"
	for item: ItemData in inventory.get_items():
		if item.is_saddle():
			return "NOTICE_SADDLE_WRONG_SPECIES"
	return "NOTICE_SADDLE_NONE"


func _take_off_saddle(player: Player) -> String:
	if _state == State.WORK:
		return "NOTICE_SADDLE_STOP_WORK"
	if bag != null and not bag.is_empty():
		return "NOTICE_SADDLE_BAG_NOT_EMPTY"
	var item := get_saddle_item()
	if item == null:
		return "NOTICE_SADDLE_NOT_NOW"
	# A sela nunca cai no chão: sem espaço na carga, ela continua no dino.
	if not player.inventory.has_room_for(item, 1):
		return "NOTICE_SADDLE_FULL"
	player.inventory.add_item(item, 1)
	saddle_level = 0
	return "NOTICE_SADDLE_OFF"


func _wear_saddle(item: ItemData) -> void:
	saddle_kind = item.saddle_kind
	saddle_level = item.saddle_level


## Nível ou tipo mudou (no host ou pela rede): desenho, armadura e bolsa.
func _on_saddle_set() -> void:
	_refresh_saddle()
	if bag != null:
		bag.refresh_capacity()


## Põe o desenho e o redutor de dano de acordo com o nível. Roda em todos os
## computadores: no host quando o nível muda, nos outros quando ele chega pela rede.
func _refresh_saddle() -> void:
	# Antes do _setup_model não há modelo nem vida prontos; ele chama esta função de novo.
	if _model == null:
		return
	if saddle_level > _get_max_saddle_level():
		saddle_level = _get_max_saddle_level()
		return
	health.saddle_multiplier = species.saddle.get_multiplier(saddle_level, saddle_kind) if species.saddle else 1.0
	var item := get_saddle_item()
	if item == null or item.world_mesh == null:
		if _saddle != null:
			_saddle.queue_free()
			_saddle = null
	else:
		if _saddle == null:
			_saddle = Node3D.new()
			_saddle.name = "Saddle"
			_saddle.add_child(MeshInstance3D.new())
			add_child(_saddle)
			_saddle_bones = Vector2i(_skeleton.find_bone(species.saddle_rear_bone), _skeleton.find_bone(species.saddle_front_bone))
		(_saddle.get_child(0) as MeshInstance3D).mesh = item.world_mesh
		_update_saddle_pose()
	_clear_saddle_plates()
	saddle_changed.emit()
	if _interaction != null:
		_interaction.refresh()


## Com sela, as placas do dorso no lugar dela somem (Stego); sem sela, voltam.
func _clear_saddle_plates() -> void:
	if species.saddle_hides_material.is_empty():
		return
	var rest := Transform3D.IDENTITY
	var box := AABB()
	if _saddle != null and _saddle_bones.x >= 0 and _saddle_bones.y >= 0:
		var to_dino := global_transform.affine_inverse() * _skeleton.global_transform
		var pose := _get_saddle_transform(
				to_dino * _skeleton.get_bone_global_rest(_saddle_bones.x).origin,
				to_dino * _skeleton.get_bone_global_rest(_saddle_bones.y).origin)
		rest = to_dino.affine_inverse() * pose
		box = (_saddle.get_child(0) as MeshInstance3D).mesh.get_aabb()
	SaddleClearance.apply(_skeleton, species.saddle_hides_material, box.has_volume(), rest, box)


## A sela acompanha o corpo animado: fica entre o quadril e os ombros e inclina
## com a coluna.
func _update_saddle_pose() -> void:
	if _saddle == null or _saddle_bones.x < 0 or _saddle_bones.y < 0:
		return
	var to_dino := global_transform.affine_inverse() * _skeleton.global_transform
	var rear := to_dino * _skeleton.get_bone_global_pose(_saddle_bones.x).origin
	var front := to_dino * _skeleton.get_bone_global_pose(_saddle_bones.y).origin
	_saddle.transform = _get_saddle_transform(rear, front)


## Onde a sela fica para um quadril e ombros nesses pontos (espaço do dino).
func _get_saddle_transform(rear: Vector3, front: Vector3) -> Transform3D:
	var spine := front - rear
	var tilt := Basis.looking_at(Vector3(0.0, spine.y * SADDLE_TILT, spine.z).normalized(), Vector3.UP)
	return Transform3D(tilt, (rear + front) * 0.5 + tilt * species.saddle_offset)


## A sela do corpo é entregue com o resto do saque, no mesmo nível.
func _take_saddle_loot(player: Player) -> void:
	var item := get_saddle_item()
	if item != null and player.inventory.add_item(item, 1) == 1:
		saddle_level = 0


func start_ride() -> void:
	_target = null
	_ride_direction = Vector3.ZERO
	_ride_current_speed = 0.0
	_ride_is_running = false
	_is_striking = false
	_nameplate.visible = false
	_enter(State.MOUNTED)


## No ar de verdade (caindo, ou sem chão logo abaixo), e não só um degrau do relevo.
func is_airborne() -> bool:
	if is_on_floor():
		return false
	if get_fall_height() > AIRBORNE_HEIGHT:
		return true
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 1.0, Rider.WORLD_MASK
	)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Quanto já caiu na queda em andamento, em metros (só em quem hospeda).
func get_fall_height() -> float:
	return 0.0 if is_on_floor() else _fall.get_height(get_gravity().length())


## O cavaleiro vai descer no ar: o pouso ainda fere como montado.
func keep_rider_fall() -> void:
	_rider_fall = true


## Volta à última ordem, seguir ou ficar.
func end_ride() -> void:
	_nameplate.visible = true
	if not health.is_dead():
		_enter(_order)


## Pedido do cavaleiro: para onde ir e se é para correr.
func set_ride_command(direction: Vector3, wants_run: bool) -> void:
	_ride_direction = direction
	_ride_wants_run = wants_run


## Montado e correndo, ou ainda embalado da corrida (só quem hospeda sabe).
func is_ride_running() -> bool:
	return _state == State.MOUNTED and (_ride_is_running or _ride_current_speed > species.ride_speed + 0.1)


## Onde ficam os pés do cavaleiro: no assento da sela, que acompanha o corpo.
func get_seat_position() -> Vector3:
	if _saddle != null:
		return _saddle.global_transform * species.saddle_seat_offset
	return global_transform * species.seat_offset


## Golpe ordenado pelo cavaleiro.
func strike() -> void:
	if _state != State.MOUNTED or _is_striking or _cooldown_left > 0.0:
		return
	_is_striking = true
	_has_hit = false
	_state_time = 0.0
	_play("Attack", species.attack_speed)


## [E] no corpo: a carne vai toda para a mochila; com o machado na mão, o couro e a quitina
## também. A sela e a carga saem junto. O corpo só some quando não resta nada de nada.
func harvest(player: Player) -> void:
	if is_queued_for_deletion() or not health.is_dead():
		return
	var tool := player.hotbar.get_equipped_tool()
	carcass.give_to_player(player, tool != null and tool.tool_kind == &"axe")
	_take_saddle_loot(player)
	if bag != null:
		bag.drain_to(player.inventory)
	clear_corpse_if_empty()


## Só quem hospeda. Tira o corpo do mundo se não tem mais nada a oferecer: nem carne, couro ou
## quitina, nem sela, nem o que estava na carga.
func clear_corpse_if_empty() -> void:
	if not carcass.has_stock() and saddle_level == 0 and (bag == null or bag.is_empty()):
		_remove_corpse()


## O tempo da carne e do couro acabou. O selvagem some inteiro; o domado perde só a carne e o
## couro e fica enquanto houver sela ou carga (só o loot do corpo pode ser recuperado).
func _on_carcass_rotted() -> void:
	if taming.is_tamed():
		clear_corpse_if_empty()
	else:
		_remove_corpse()


## Só quem hospeda. Tira o corpo do mundo uma única vez e, se era de selvagem, avisa o mundo.
func _remove_corpse() -> void:
	if is_queued_for_deletion():
		return
	var was_wild := not taming.is_tamed()
	_interaction.queue_free()
	queue_free()
	if was_wild:
		leave_herd()


## Quanto o corpo se estende do centro até a borda, numa direção.
func get_extent(direction: Vector3) -> float:
	var alignment := absf(global_basis.z.dot(direction.normalized()))
	return lerpf(species.body_radius, species.body_length * 0.5, alignment)


## Uma flecha de sono dá sono, mas também irrita quem ainda está acordado.
func receive_torpor(torpor: float, thrower: Player) -> void:
	if health.is_dead() or taming.is_tamed():
		return
	var was_asleep := taming.is_asleep()
	taming.add_torpor(torpor)
	if not taming.is_asleep():
		_react_to(thrower)
	elif _state == State.UNCONSCIOUS and not was_asleep:
		# Apagou de uma vez: o bando reage mesmo assim.
		_call_herd(thrower)


## Golpe de porrete (só no host): a espécie que atordoa foge devagar por alguns segundos.
func daze() -> void:
	if health.is_dead() or taming.is_tamed() or taming.is_asleep():
		return
	_daze_left = species.club_daze_seconds


func is_dazed() -> bool:
	return _daze_left > 0.0


func _look_for_prey(delta: float) -> void:
	_hunt_rest_left -= delta
	_scan_left -= delta
	if species.sight_range <= 0.0 or _scan_left > 0.0:
		return
	# No começo do descanso ignora todos; depois, só quem chega bem perto o provoca.
	if _hunt_rest_left > species.hunt_rest - species.hunt_rest_grace:
		return
	var hunt_range := species.rest_wake_range if _hunt_rest_left > 0.0 else species.sight_range
	# Filhote não caça.
	if get_growth_stage() == GrowthStage.BABY:
		return
	_scan_left = SCAN_INTERVAL
	# Zonzo demais para caçar. Fora do território, primeiro volta.
	if _is_groggy() or _is_out_of_territory():
		return
	var prey := _find_prey(null, hunt_range)
	if prey:
		_hunt_rest_left = 0.0
		_target = prey
		_enter(State.WARN if _warns_before_hunt(prey) else State.CHASE)


## O caçador avisa o jogador antes do bote (territorial já tem o aviso dele).
func _warns_before_hunt(prey: Node3D) -> bool:
	return prey is Player and species.hunt_warn_seconds > 0.0 and not taming.is_tamed()


## Territorial (TerritoryRules): quem entra no espaço pessoal do selvagem recebe o aviso.
func _look_for_intruder(delta: float) -> void:
	_intruder_scan_left -= delta
	if species.territorial_range <= 0.0 or _intruder_scan_left > 0.0 or not _state in [State.IDLE, State.WANDER]:
		return
	_intruder_scan_left = SCAN_INTERVAL
	if taming.is_tamed() or get_growth_stage() == GrowthStage.BABY or _is_groggy():
		return
	var intruder := TerritoryRules.find_intruder(self)
	if intruder != null:
		_target = intruder
		_enter(State.WARN)


## O aviso: parado, pescoço erguido. No fim, quem ainda está no raio apanha; quem saiu fica em paz.
func _process_warn(delta: float) -> void:
	_stop()
	if not is_instance_valid(_target):
		_target = null
		_enter(State.IDLE)
		return
	var hunting := species.territorial_range <= 0.0
	var seconds := species.hunt_warn_seconds if hunting else species.territorial_warn_seconds
	if _state_time < seconds:
		_turn_to(_flat(_target.global_position - global_position), delta)
		return
	var stays := _is_still_in_sight(_target) if hunting else TerritoryRules.is_inside(self, _target)
	if stays:
		_since_provoked = 0.0
		_enter(State.CHASE)
	else:
		_target = null
		_enter(State.IDLE)


## No fim do rosnado, a presa ainda está viva, a pé e à vista?
func _is_still_in_sight(prey: Node3D) -> bool:
	if Health.of(prey).is_dead() or (prey is Player and (prey as Player).rider.is_mounted()):
		return false
	return global_position.distance_to(prey.global_position) <= species.sight_range


## Curioso (Comp): repara no jogador e vai até ele. Só olha os jogadores, então custa pouco.
func _look_for_curiosity(delta: float) -> void:
	_wary_left -= delta
	_curious_left -= delta
	if species.curious_range <= 0.0 or _curious_left > 0.0 or _wary_left > 0.0 or taming.is_tamed():
		return
	_curious_left = SCAN_INTERVAL
	if get_growth_stage() == GrowthStage.BABY or _is_groggy() or _is_beyond_leash():
		return
	var nearest: Player = null
	var nearest_distance := species.curious_range
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		var distance := global_position.distance_to(player.global_position)
		if distance < nearest_distance and not player.is_dead() and not player.rider.is_mounted() \
				and not player.is_spawn_protected():
			nearest = player
			nearest_distance = distance
	if nearest and not _is_given_up_on(nearest):
		_target = nearest
		_enter(State.CURIOUS)


## Chega até o anel, para e só encara o jogador (Comps não cercam). Em grupo, parte para o ataque.
func _process_curious(delta: float) -> void:
	var player: Player = _target as Player if is_instance_valid(_target) else null
	if player == null or player.is_dead() or player.rider.is_mounted() or player.is_spawn_protected() \
			or _is_beyond_leash() or taming.is_tamed() \
			or global_position.distance_to(player.global_position) > species.curious_range * 1.5:
		# Sem _calm_down: a casa não muda, então ele volta para o bando.
		_target = null
		_enter(State.IDLE)
		return
	_curious_left -= delta
	if _curious_left <= 0.0:
		_curious_left = SCAN_INTERVAL
		if _is_pack_ready(player, CURIOUS_PACK_RADIUS):
			_since_provoked = 0.0
			# Partida do bando, não revide: um agressor antigo não estica a perseguição.
			_provoker = null
			_enter(State.CHASE)
			_call_pack(player)
			return
	var to_player := _flat(player.global_position - global_position)
	var gap := to_player.length() - species.curious_ring
	if gap > 3.0:
		_play("Run")
		_move_towards(to_player, species.run_speed, delta)
	elif gap > 0.6:
		_play("Walk")
		_move_towards(to_player, species.walk_speed, delta)
	else:
		_stop()
		_play("Idle")
		_turn_to(to_player, delta)


func _is_beyond_leash() -> bool:
	return _flat(global_position - _home).length() > CURIOUS_LEASH


## Há curiosos bastantes da mesma espécie, este incluído, a até `radius` do jogador?
func _is_pack_ready(player: Node3D, radius: float) -> bool:
	if species.pack_attack_size <= 0:
		return false
	var count := 0
	for being: Node3D in get_tree().get_nodes_in_group(BEINGS_GROUP):
		var dino := being as Dino
		if dino == null or dino.species != species or not dino.is_ready_to_mob():
			continue
		if dino.global_position.distance_to(player.global_position) > radius:
			continue
		count += 1
		if count >= species.pack_attack_size:
			return true
	return false


## Um curioso partiu para o ataque: os calmos do mesmo bando partem junto.
func _call_pack(player: Node3D) -> void:
	if herd == null:
		return
	for dino in herd.get_members():
		if dino == self or not dino.is_ready_to_mob() or dino.get_growth_stage() == GrowthStage.BABY:
			continue
		if dino.get_state() not in [State.IDLE, State.WANDER, State.CURIOUS]:
			continue
		if dino.global_position.distance_to(global_position) <= Herd.ALERT_RANGE:
			dino._target = player
			dino._since_provoked = 0.0
			dino._provoker = null
			dino._enter(State.CHASE)


## Selvagem acordado, calmo ou já atacando, que conta para o grupo.
func is_ready_to_mob() -> bool:
	return (
		not health.is_dead() and not taming.is_tamed() and not taming.is_asleep() and _wary_left <= 0.0
		and _state in [State.IDLE, State.WANDER, State.CURIOUS, State.CHASE, State.ATTACK]
	)


## Selvagem de espécie que foge ao ser atacada.
func _flees_from_attack() -> bool:
	return species.flees_when_attacked and not taming.is_tamed()


## Caçador selvagem perde o interesse no alvo de tempos em tempos e procura
## outro à vista. Sem outro, desiste e descansa (_give_up_chase). Domado
## não faz isso: a busca de presa poderia escolher o próprio dono.
func _update_interest(delta: float) -> void:
	# Com raiva do ladrão ele não troca de presa nem desiste.
	if species.sight_range <= 0.0 or taming.is_tamed() or _egg_thief != null:
		return
	if _target != _interest_target:
		_interest_target = _target
		_interest_left = randf_range(species.interest_seconds_min, species.interest_seconds_max)
		return
	_interest_left -= delta
	if _interest_left > 0.0:
		return
	var other := _find_prey(_target, species.sight_range)
	if other:
		_target = other
	else:
		_give_up_chase()


## Sem outro alvo à vista, o caçador larga a perseguição, descansa sem caçar
## por hunt_rest e volta a passear perto da própria casa. Não muda a casa
## para onde parou, como o _calm_down faz, senão ficaria rondando o jogador.
func _give_up_chase() -> void:
	_interest_target = null
	_target = null
	_hunt_rest_left = species.hunt_rest
	_enter(State.IDLE)


## O ser mais perto que ele pode caçar até `max_distance`, ignorando `ignored`.
func _find_prey(ignored: Node3D, max_distance: float) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := max_distance
	for being: Node3D in get_tree().get_nodes_in_group(BEINGS_GROUP):
		if being == ignored:
			continue
		# A distância vem primeiro: é a conta mais barata e descarta quase todos.
		var distance := global_position.distance_to(being.global_position)
		if distance >= nearest_distance:
			continue
		# Territorial não começa caçada fora do território, a não ser que esteja colado nele.
		if _is_leashed() and distance > LEASH_GRAPPLE \
				and _flat(being.global_position - get_leash_origin()).length() > species.leash_radius:
			continue
		if being is Dino and (being as Dino).species == species:
			continue
		if being is Dino and not _is_valid_dino_prey(being as Dino):
			continue
		# Carnívoro só caça carnívoro se a espécie for assim (hunts_carnivores).
		if being is Dino and not species.hunts_carnivores and (being as Dino).species.diet == &"carnivore":
			continue
		# Quem está montado fica fora de alcance; a presa é a montaria. Recém-nascido não é alvo.
		if being is Player and ((being as Player).rider.is_mounted() or (being as Player).is_spawn_protected()):
			continue
		if not Health.of(being).is_dead() and not _is_given_up_on(being):
			nearest = being
			nearest_distance = distance
	return nearest


## Regra do caÃ§ador selvagem oportunista (PreyRules): este dino pode ser escolhido como presa?
## Domado e espÃ©cie sem regra nova caem no padrÃ£o (true, ou nunca chegam aqui).
func _is_valid_dino_prey(other: Dino) -> bool:
	if taming.is_tamed():
		return true
	return PreyRules.can_hunt(
			species, other.species, _was_attacked_by(other), other.is_helpless(), other.health.get_fraction(),
			other.health.max_health)


## Este dino o atacou hÃ¡ pouco (sÃ³ quem tem `avoid_mass_ratio` lembra)?
func _was_attacked_by(other: Node3D) -> bool:
	return _attackers.get(other.get_instance_id(), -1.0) > _age


func _remember_attacker(attacker: Node3D) -> void:
	_attackers[attacker.get_instance_id()] = _age + PreyRules.ATTACKER_MEMORY_SECONDS
	while _attackers.size() > PreyRules.MAX_REMEMBERED_ATTACKERS:
		_attackers.erase(_attackers.keys()[0])


## Oportunista: se um dino "muito maior" (que nÃ£o o atacou, nem estÃ¡ indefeso ou ferido) chega
## perto, ele se afasta em vez de ficar rondando. SÃ³ em IDLE ou WANDER, a cada SCAN_INTERVAL.
func _look_for_big_threat(delta: float) -> void:
	_threat_left -= delta
	if not _is_skittish() or _threat_left > 0.0:
		return
	if not _state in [State.IDLE, State.WANDER]:
		return
	_threat_left = SCAN_INTERVAL
	var nearest: Dino = null
	var nearest_distance := INF
	for being: Node3D in get_tree().get_nodes_in_group(BEINGS_GROUP):
		if being == self or not being is Dino:
			continue
		var other := being as Dino
		var distance := global_position.distance_to(other.global_position)
		if distance >= nearest_distance:
			continue
		var is_near_bigger := species.avoid_mass_ratio > 0.0 and distance < species.avoid_distance and _should_avoid(other)
		if is_near_bigger or (distance < other.species.menace_radius and _is_terrified_of(other)):
			nearest = other
			nearest_distance = distance
	if nearest:
		_target = nearest
		_enter(State.FLEE)


## Selvagem arisco: foge de quem assusta, e o oportunista também evita porte maior.
func _is_skittish() -> bool:
	return not taming.is_tamed() and (species.avoid_mass_ratio > 0.0 or species.flees_when_attacked)


## Um caçador de meter medo (menace_radius), solto, vivo e acordado. Sem contar distância.
func _is_terrified_of(other: Node3D) -> bool:
	var dino := other as Dino
	return (
		dino != null and dino.species != species and dino.species.menace_radius > 0.0 and _is_skittish()
		and not dino.taming.is_tamed() and not dino.health.is_dead() and not dino.taming.is_asleep()
	)


func _should_avoid(other: Dino) -> bool:
	if other.health.is_dead():
		return false
	return PreyRules.should_avoid(species, other.species, _was_attacked_by(other), other.is_helpless(), other.health.get_fraction())


## Se o jogador perseguido montou, a briga passa a ser com a montaria.
func _retarget_mounted_player() -> void:
	if not is_instance_valid(_target) or not _target is Player:
		return
	var rider := (_target as Player).rider
	if rider.is_mounted() and rider.get_mount() != self:
		_target = rider.get_mount()


## Dá uns passos para longe dos vizinhos; primeiro vira, para não andar contra eles.
func _walk_apart(direction: Vector3, delta: float) -> void:
	_play("Walk")
	if (-global_basis.z).dot(direction.normalized()) < 0.5:
		_stop()
		_turn_to(direction, delta)
		return
	_move_towards(direction, species.walk_speed, delta)


func _process_idle(delta: float) -> void:
	var spacing := get_spacing()
	spacing.refresh(delta)
	# A mãe no ninho não sai dele para dar espaço.
	if spacing.is_stepping and not nest_spot.is_finite() and not spacing.push.is_zero_approx():
		_walk_apart(spacing.push, delta)
	else:
		_stop()
		_play("Idle")
		_look_around(delta)
	var leader := _get_herd_leader()
	# Quem ficou para trás não espera o fim do descanso para ir atrás do bando.
	var is_left_behind := leader != null and _state_time > 0.5 \
			and _flat(leader.global_position - global_position).length() > species.herd_radius
	# Fora do território ou perto demais de uma base: não espera o fim do descanso.
	if _state_time > 0.5 and (_is_out_of_territory() or _is_crowding_base(delta)):
		is_left_behind = true
	# A mãe que ficou longe do ninho volta logo.
	if _state_time > 0.5 and _is_far_from_nest():
		is_left_behind = true
	if _state_time >= _idle_duration or is_left_behind:
		_destination = _next_wander_point(leader)
		_enter(State.WANDER)


## O ninho acabou de ser dela: larga o passeio em curso, que pode ir para longe dele.
func settle_on_nest() -> void:
	if _state == State.WANDER and not taming.is_tamed():
		_enter(State.IDLE)


func _is_far_from_nest() -> bool:
	return nest_spot.is_finite() and not taming.is_tamed() and _flat(global_position - nest_spot).length() > nest_radius


## Na pausa do passeio, vira devagar para olhar em volta.
func _look_around(delta: float) -> void:
	if is_nan(_look_yaw) or _state_time < 1.0 or _ai_far:
		return
	rotation.y = rotate_toward(rotation.y, _look_yaw, LOOK_SPEED * delta)
	# Parado, o dino pode pular o move_and_slide, então o rumo é publicado aqui.
	net_yaw = rotation.y
	if absf(angle_difference(rotation.y, _look_yaw)) < 0.02:
		_look_yaw = NAN


## Quem guia este dino. Null se ele anda sozinho ou é o próprio líder.
func _get_herd_leader() -> Dino:
	# A mãe com ninho não segue o líder.
	if herd == null or taming.is_tamed() or nest_spot.is_finite():
		return null
	var leader := herd.get_leader()
	return null if leader == self else leader


## O líder (e o sozinho) escolhe em volta de casa; os outros, perto de para onde o líder vai.
func _next_wander_point(leader: Dino) -> Vector3:
	var nearest := 3.0
	var farthest := species.wander_radius
	var anchor := _home
	if leader != null:
		_home = leader._home
		anchor = leader._destination if leader.get_state() == State.WANDER else leader.global_position
	if not taming.is_tamed():
		if nest_spot.is_finite():
			anchor = nest_spot
			nearest = 1.5
			farthest = nest_radius
		elif leader == null and herd != null and herd.nest_spot.is_finite():
			anchor = herd.nest_spot
	# O seguidor vai para o lugar dele em volta do líder, não para o mesmo ponto que os outros.
	if leader != null:
		var others := herd.get_members().filter(func(d: Dino) -> bool: return d != leader)
		return _limit_wander_point(anchor + get_spacing().get_slot_offset(others.find(self) + 1, herd.id * 1.7))
	var offset := Vector2.from_angle(randf() * TAU) * randf_range(nearest, farthest)
	return _limit_wander_point(anchor + Vector3(offset.x, 0.0, offset.y))


## O destino do passeio respeita o território e a distância das bases.
func _limit_wander_point(point: Vector3) -> Vector3:
	if _is_leashed():
		if _is_out_of_territory():
			return get_leash_origin()
		var origin := get_leash_origin()
		var from_origin := _flat(point - origin)
		var limit := species.leash_radius * 0.9
		if from_origin.length() > limit:
			point = origin + from_origin.normalized() * limit + Vector3.UP * (point.y - origin.y)
	if species.avoid_foundation_radius <= 0.0 or taming.is_tamed():
		return point
	for foundation in _get_foundations():
		var base := _flat(foundation - global_position)
		var gap := base.length()
		var closest := Geometry2D.get_closest_point_to_segment(
				Vector2(base.x, base.z), Vector2.ZERO, Vector2(point.x - global_position.x, point.z - global_position.z))
		# O caminho não pode entrar no raio (nem chegar mais perto, se ele já está dentro).
		if closest.distance_to(Vector2(base.x, base.z)) < minf(species.avoid_foundation_radius + 2.0, gap - 0.5):
			return global_position - base.normalized() * 15.0
	return point


func _get_foundations() -> Array[Vector3]:
	var found: Array[Vector3] = []
	var reach := species.avoid_foundation_radius + species.wander_radius * 2.0
	for node: Node in get_tree().get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var piece := node as Structure
		if piece != null and piece.is_foundation() and piece.global_position.distance_to(global_position) < reach:
			found.append(piece.global_position)
	return found


## Gigante selvagem com uma fundação dentro do raio de afastamento. Confere 1 vez por segundo.
func _is_crowding_base(delta: float) -> bool:
	if species.avoid_foundation_radius <= 0.0 or taming.is_tamed():
		return false
	_foundation_check_left -= delta
	if _foundation_check_left > 0.0:
		return false
	_foundation_check_left = 1.0
	for foundation in _get_foundations():
		if _flat(foundation - global_position).length() < species.avoid_foundation_radius + 2.0:
			return true
	return false


func _is_leashed() -> bool:
	return species.leash_radius > 0.0 and not taming.is_tamed()


## O ponto de origem do território: o centro da zona do bando, ou onde ele nasceu.
func get_leash_origin() -> Vector3:
	if herd != null and not herd.zone_id.is_empty():
		return herd.home
	return _home


func _is_out_of_territory() -> bool:
	return _is_leashed() and _flat(global_position - get_leash_origin()).length() > species.leash_radius


## Larga a perseguição e volta andando para o território.
func _return_to_territory() -> void:
	_interest_target = null
	_target = null
	_destination = get_leash_origin()
	_enter(State.WANDER)


## Gigante que ficou empacado no passeio troca de destino, em vez de empurrar.
func _is_stuck(delta: float) -> bool:
	if species.footprint_radius <= 0.0:
		return false
	_stuck_left -= delta
	if _stuck_left > 0.0:
		return false
	var moved := _flat(global_position - _stuck_spot).length()
	_stuck_spot = global_position
	_stuck_left = STUCK_SECONDS
	return _state_time > STUCK_SECONDS and moved < STUCK_DISTANCE


func _process_wander(delta: float) -> void:
	if _is_crowding_base(delta):
		_destination = _limit_wander_point(_destination)
	if _is_stuck(delta):
		_enter(State.IDLE)
		return
	var to_destination := _flat(_destination - global_position)
	var spacing := get_spacing()
	spacing.refresh(delta)
	# Espécie miúda para mais perto do ponto, senão a folga de chegada a junta aos outros.
	var arrival := clampf(species.herd_spacing * 0.3, 0.5, 1.5)
	if to_destination.length() < arrival or (_state_time > WANDER_TIMEOUT and not _is_out_of_territory()):
		_enter(State.IDLE)
		return
	var speed := species.walk_speed
	var leader := _get_herd_leader()
	# Muito longe do líder, corre para alcançar.
	if leader != null and _flat(leader.global_position - global_position).length() > species.herd_radius * 2.0:
		speed = species.run_speed
		_play("Run")
	else:
		_play("Walk")
	_move_towards(spacing.steer(to_destination), speed, delta)


func _process_chase(delta: float) -> void:
	if _has_lost_target() or _has_given_up(delta) or _is_out_of_leash():
		_calm_down()
		return
	if _egg_thief == null and _is_out_of_territory() \
			and _flat(_target.global_position - global_position).length() > LEASH_GRAPPLE:
		_return_to_territory()
		return
	# O curioso não persegue para longe de casa (senão acampa onde o jogador nasce).
	if species.curious_range > 0.0 and not taming.is_tamed() and _egg_thief == null and _is_beyond_leash():
		_wary_left = WARY_SECONDS
		_target = null
		_provoker = null
		_destination = _home
		_enter(State.WANDER)
		return
	# O curioso só ataca jogador e enquanto o grupo se mantém.
	if species.curious_range > 0.0 and not taming.is_tamed():
		_curious_left -= delta
		if _curious_left <= 0.0:
			_curious_left = SCAN_INTERVAL
			if not _target is Player:
				_calm_down()
				return
			if not _is_pack_ready(_target, CURIOUS_PACK_RADIUS * 2.0):
				_enter(State.CURIOUS)
				return
	_update_interest(delta)
	# O interesse esgotado pode ter largado a perseguição (alvo nulo, estado IDLE).
	if _state != State.CHASE or _target == null:
		return
	var to_target := _flat(_target.global_position - global_position)
	_update_obstacle(delta, _get_reach(_target, to_target))
	if _give_up_if_covered(delta):
		return
	if _obstacle != null:
		_process_obstacle(delta)
		return
	if to_target.length() > _get_reach(_target, to_target):
		_play("Run")
		_move_towards(to_target, species.run_speed, delta)
		return
	_stop()
	_play("Idle")
	# Quem golpeia com a cauda vira as costas ao alvo em vez de encará-lo. A pisada pega em volta.
	var aim := -to_target if species.strikes_behind else to_target
	var is_all_around := species.strike_arc <= -1.0 and not species.strikes_behind
	if not is_all_around:
		_turn_to(aim, delta)
	if _cooldown_left <= 0.0 and (is_all_around or _is_facing(aim)):
		_enter(State.ATTACK)


## Confere de tempos em tempos se uma construção barra o caminho até o alvo (StructureDamage).
func _update_obstacle(delta: float, target_reach: float) -> void:
	_obstacle_left -= delta
	if not _has_obstacle():
		_obstacle = null
	if _obstacle_left > 0.0:
		return
	_obstacle_left = StructureDamage.SCAN_SECONDS
	var found := StructureDamage.find_obstacle(self, _target, target_reach)
	_obstacle = found.get("piece")
	_obstacle_point = found.get("point", Vector3.ZERO)


func _has_obstacle() -> bool:
	return is_instance_valid(_obstacle) and _obstacle.is_inside_tree() and not taming.is_tamed()


## Alvo perto, coberto por peça que este dino não fere (inclusive domado): depois de
## COVER_GIVE_UP_SECONDS sem acertar, larga o alvo. Devolve true se largou.
func _give_up_if_covered(delta: float) -> bool:
	if _target != _cover_target:
		_reset_cover()
		_cover_target = _target
	_cover_scan_left -= delta
	if _cover_scan_left <= 0.0:
		_cover_scan_left = StructureDamage.SCAN_SECONDS
		_is_target_covered = _is_cover_unbreakable()
	if not _is_target_covered:
		_cover_clear_time += delta
		if _cover_clear_time >= COVER_CLEAR_SECONDS:
			_cover_time = 0.0
		return false
	_cover_clear_time = 0.0
	_cover_time += delta
	if _cover_time < COVER_GIVE_UP_SECONDS:
		return false
	_given_up_foe = _target
	_given_up_until_frame = Engine.get_physics_frames() \
			+ int(COVER_IGNORE_SECONDS * Engine.physics_ticks_per_second)
	# Caçador descansa da caçada; domado volta à ordem e os outros apenas se acalmam.
	if taming.is_tamed() or species.sight_range <= 0.0:
		_calm_down()
	else:
		_give_up_chase()
	return true


func _is_cover_unbreakable() -> bool:
	if _obstacle != null:
		return false
	var to_target := _flat(_target.global_position - global_position)
	# De longe ele ainda está chegando: só conta quando já devia estar brigando.
	if to_target.length() > _get_reach(_target, to_target) + look_ahead:
		return false
	var blocker := StructureDamage.find_blocker(self, _target)
	return not blocker.is_empty() and not StructureDamage.can_damage(self, (blocker["piece"] as Structure).tier)


func _is_given_up_on(other: Node3D) -> bool:
	return other == _given_up_foe and Engine.get_physics_frames() < _given_up_until_frame \
			and StructureDamage.is_covered(self, other)


func _reset_cover() -> void:
	_cover_target = null
	_cover_time = 0.0
	_cover_clear_time = 0.0
	_cover_scan_left = 0.0
	_is_target_covered = false


## Vai direto à peça (sem contornar) e, encostado, golpeia como golpearia o alvo.
func _process_obstacle(delta: float) -> void:
	var to_piece := _flat(_obstacle_point - global_position)
	if to_piece.length() > StructureDamage.get_reach(self):
		var band := get_carry_band()
		_turn_to(to_piece.normalized(), delta)
		var forward := -global_basis.z
		if not CarryRules.can_walk(band) or not _has_headroom(forward):
			_stop()
			_play("Idle")
			return
		_play("Run")
		var speed := species.run_speed if CarryRules.can_run(band) else species.walk_speed
		velocity.x = forward.x * speed
		velocity.z = forward.z * speed
		return
	_stop()
	_play("Idle")
	var aim := -to_piece if species.strikes_behind else to_piece
	var is_all_around := species.strike_arc <= -1.0 and not species.strikes_behind
	if not is_all_around:
		_turn_to(aim, delta)
	if _cooldown_left <= 0.0 and (is_all_around or _is_facing(aim)):
		_enter(State.ATTACK)


## O golpe na peça: o mesmo golpe e a mesma cadência, mas só a construção é ferida.
func _strike_obstacle() -> void:
	if not _has_obstacle():
		return
	var to_piece := _flat(_obstacle_point - global_position)
	if to_piece.length() > StructureDamage.get_reach(self) + 0.5 or not _is_in_strike_arc(to_piece):
		return
	var damage := 0.0
	if _obstacle is Durability:
		damage = StructureDamage.strike_furniture(self, _obstacle as Durability, _obstacle_point)
	else:
		damage = StructureDamage.strike(self, _obstacle as Structure, _obstacle_point)
	if damage > 0.0:
		# Quem ainda derruba a parede não se cansou do alvo.
		_interest_target = null


func _process_attack(delta: float) -> void:
	_stop()
	if species.attack_lunge and not _has_hit and _obstacle == null:
		_lunge(delta)
	_since_provoked += delta
	if is_instance_valid(_target) and _give_up_if_covered(delta):
		return
	if not _has_hit and _state_time >= species.attack_hit_time:
		_has_hit = true
		_has_killed_target = false
		_killed_victim = null
		if _obstacle != null:
			_strike_obstacle()
		else:
			_strike_area()
		if _has_killed_target:
			_hunt_rest_left = species.hunt_rest
			_calm_down()
			# Selvagem carnÃ­voro devora a carcaÃ§a da presa que acabou de matar.
			if _killed_victim != null and regeneration != null:
				regeneration.devour_kill(_killed_victim)
	if _state == State.ATTACK and not _animation.is_playing():
		_cooldown_left = species.attack_cooldown
		_enter(State.CHASE)


## O bote: até o instante do golpe, segue correndo no alvo enquanto não encosta nele.
func _lunge(delta: float) -> void:
	if not is_instance_valid(_target):
		return
	var to_target := _flat(_target.global_position - global_position)
	if to_target.length() > _get_reach(_target, to_target) * LUNGE_STOP:
		_move_towards(to_target, species.run_speed, delta)


func _process_flee(delta: float) -> void:
	# Só para depois do tempo mínimo da fuga (FleeRoute), e então quando despista quem o ataca ou
	# o torpor baixa. A espécie que foge ao ser atacada só para quando despista (forget_distance).
	var route := get_flee_route()
	if not is_instance_valid(_target) or Health.of(_target).is_dead() \
			or (route.is_over() and (_has_lost_target() or not (_is_groggy() or _is_scared_of(_target)))):
		_calm_down()
		return
	if not route.tick(delta):
		_stop()
		_play("Idle")
		return
	var spacing := get_spacing()
	spacing.refresh(delta)
	var heading := route.steer(_flat(global_position - _target.global_position), spacing.push, delta)
	var speed := species.run_speed * route.speed_factor
	if is_dazed():
		_daze_left -= delta
		speed *= species.club_daze_speed
	_play("Walk" if is_dazed() else "Run")
	_move_towards(heading, speed, delta)


func get_flee_route() -> FleeRoute:
	if _flee_route == null:
		_flee_route = FleeRoute.new()
	return _flee_route


## Ainda foge de quem persegue: a espécie que foge, sempre; o oportunista, enquanto perto.
func _is_scared_of(other: Node3D) -> bool:
	if _flees_from_attack():
		return true
	if other is Dino and _is_terrified_of(other):
		return global_position.distance_to(other.global_position) < (other as Dino).species.menace_radius * 1.5
	# O oportunista foge do dino muito maior atÃ© se afastar 1,5 x a distÃ¢ncia de evitar.
	return (
		species.avoid_mass_ratio > 0.0
		and not taming.is_tamed()
		and other is Dino
		and global_position.distance_to(other.global_position) < species.avoid_distance * 1.5
		and _should_avoid(other as Dino)
	)


## Em "ficar": parado no posto. Se uma briga o levou para longe, volta ao ponto onde ficou.
func _process_stay(delta: float) -> void:
	var spot: Variant = defender.get_return_target(delta)
	if spot == null:
		_stop()
		return
	var to_spot := _flat((spot as Vector3) - global_position)
	# Longe, corre de volta; perto, anda.
	var is_far := to_spot.length() > Defender.RETURN_RUN_DISTANCE
	_play("Run" if is_far else "Walk")
	_move_towards(to_spot, species.run_speed if is_far else species.walk_speed, delta)


## Troca o modo de comportamento (só no host; quem pede é conferido no Defender). Virar
## passivo no meio de uma briga larga a briga.
func set_behavior(mode: Defender.Mode) -> void:
	if mode == behavior:
		return
	behavior = mode
	if mode == Defender.Mode.PASSIVE and _state in [State.CHASE, State.ATTACK, State.FLEE] and taming.is_tamed():
		_calm_down()
	_refresh_nameplate()


## O defensor pode sair para uma briga agora? Só seguindo ou parado em "ficar": montado,
## trabalhando, nocauteado, filhote, zonzo ou sem golpe, ele não age.
func can_defend() -> bool:
	return (
		taming.is_tamed() and behavior == Defender.Mode.DEFENDER
		and not health.is_dead() and not taming.is_asleep() and not is_cared
		and get_growth_stage() != GrowthStage.BABY and not _is_groggy()
		and get_strike_power() > 0.0 and _state in [State.FOLLOW, State.STAY]
	)


## Começa a luta contra `foe` em defesa de um aliado (só no host).
func start_defense(foe: Dino) -> void:
	# Aliado ferido de novo não manda de volta contra a parede de quem ele acabou de largar.
	if _is_given_up_on(foe):
		return
	defender.begin_fight()
	_target = foe
	_since_provoked = 0.0
	_enter(State.CHASE)


func _process_follow(delta: float) -> void:
	var tamer := taming.get_tamer()
	# O dono saiu da partida: espera por ele aqui.
	if tamer == null:
		_stop()
		_play("Idle")
		return
	var to_tamer := _flat(tamer.global_position - global_position)
	var distance := to_tamer.length()
	var spacing := get_spacing()
	spacing.refresh(delta)
	var climbs := distance <= species.follow_distance and _is_missing_storey(tamer)
	# O destino é o lugar dele em volta do dono; em outro andar, vai direto atrás.
	var to_goal := to_tamer
	if not climbs and absf(tamer.global_position.y - global_position.y) <= FOLLOW_STOREY_HEIGHT:
		to_goal = _flat(tamer.global_position + spacing.get_follow_offset(tamer) - global_position)
	if climbs:
		if distance <= FOLLOW_UNDER_DISTANCE:
			_stop()
			_play("Idle")
			return
	elif _is_at_follow_spot(distance, to_goal.length()):
		spacing.is_arrived = true
		_is_catching_up = false
		if spacing.is_stepping and not spacing.push.is_zero_approx():
			_walk_apart(spacing.push, delta)
			return
		_stop()
		_play("Idle")
		return
	spacing.is_arrived = false
	# Se ficou para trás, corre até alcançar, em vez de alternar toda hora.
	var run_beyond := species.follow_distance + 3.0 if spacing.slot <= 0 else 3.0
	if to_goal.length() > run_beyond:
		_is_catching_up = true
	# Carga cheia: fica parado onde está (ver CarryRules), sem andar no lugar.
	if not CarryRules.can_walk(get_carry_band()):
		_stop()
		_play("Idle")
		return
	var runs := _is_catching_up and CarryRules.can_run(get_carry_band())
	_play("Run" if runs else "Walk")
	_move_towards(spacing.steer(to_goal), species.run_speed if runs else species.walk_speed, delta)


## Já está no lugar de seguidor? O primeiro (e o único) para na distância de seguir, como sempre;
## os outros, no lugar da espiral, com folga para o dono se mexer sem a fila toda andar.
func _is_at_follow_spot(to_owner: float, to_spot: float) -> bool:
	var spacing := get_spacing()
	if spacing.slot <= 0:
		return to_owner <= species.follow_distance
	var margin := clampf(species.herd_spacing * 0.35, 0.5, 2.0)
	if spacing.is_arrived:
		margin += FOLLOW_SLACK
	return to_spot <= margin


## O dono está num andar de cima (teto ou escada) e o dino ainda não chegou lá?
func _is_missing_storey(tamer: Player) -> bool:
	# Quem vai montado fica alto, mas está no mesmo chão.
	if tamer.rider.is_mounted():
		return false
	var above := _piece_under(tamer.global_position)
	if above == null or not (above.kind == StructureRules.ROOF or StructureRules.is_stairs(above.kind)):
		return false
	if absf(tamer.global_position.y - global_position.y) > FOLLOW_STOREY_HEIGHT:
		return true
	# Na mesma altura, mas com o meio do corpo ainda na escada: falta terminar de subir.
	var below := _piece_under(global_position)
	return below == null or StructureRules.is_stairs(below.kind)


func _piece_under(at: Vector3) -> Structure:
	var hit := _hits_solid(at + Vector3.UP * 0.3, at + Vector3.DOWN * FOLLOW_FLOOR_PROBE)
	return null if hit.is_empty() else hit.collider as Structure


## Começa a colher: o Forager escolheu o arbusto e o dino deixa o posto de "ficar".
func begin_forage() -> void:
	_target = null
	_enter(State.FORAGE)


## Termina a colheita e volta à ordem do dono (o posto de "ficar").
func end_forage() -> void:
	if _state == State.FORAGE:
		_enter(_order)


## Colhendo: anda até o arbusto, fica de pé em frente a ele enquanto colhe e volta ao
## posto. Quem decide para onde ir e quando colher é o Forager; aqui só se move.
func _process_forage(delta: float) -> void:
	if forager == null:
		end_forage()
		return
	forager.update(delta)
	if _state != State.FORAGE:
		return
	var to_goal := _flat(forager.get_goal() - global_position)
	if forager.is_walking():
		_play("Walk")
		_move_towards(to_goal, species.walk_speed, delta)
		return
	_stop()
	_turn_to(to_goal, delta)
	_play(forager.get_action())


func _process_mounted(delta: float) -> void:
	if _is_striking:
		_process_strike()
		return
	var is_moving := not _ride_direction.is_zero_approx()
	var band := get_carry_band()
	# Carga cheia: o dino montado não anda; pesada: não corre (o sprint do jogador é ignorado).
	is_moving = is_moving and CarryRules.can_walk(band)
	var is_running := is_moving and _ride_wants_run and stamina.can_sprint() and CarryRules.can_run(band)
	_ride_is_running = is_running
	stamina.update_stamina(is_running, delta)
	_turn_to(_ride_direction, delta)
	var forward := -global_basis.z
	var wanted_speed := 0.0
	# Ele se recusa a andar para um precipício, mas desce degraus pequenos.
	if is_moving and _has_headroom(forward) and _has_ground(global_position + forward * (species.body_length * 0.5 + 0.5)):
		wanted_speed = species.run_speed if is_running else species.ride_speed
	if wanted_speed == 0.0 and is_moving:
		_ride_current_speed = 0.0
	_ride_current_speed = move_toward(
		_ride_current_speed, wanted_speed, RIDE_ACCELERATION * delta
	)
	velocity.x = forward.x * _ride_current_speed
	velocity.z = forward.z * _ride_current_speed
	if wanted_speed > 0.0:
		_try_step_up(forward)
	if _ride_current_speed < 0.2:
		_play("Idle")
	else:
		# A animação acompanha a velocidade, para os pés não patinarem.
		_play("Run", maxf(_ride_current_speed / species.run_speed, 0.4))


## Altura do degrau que a montaria sobe andando (o montado não pula): proporcional ao corpo.
## O Nychus passa de um bloco de 1 m; o teto de RIDE_STEP_MAX fica abaixo da cerca (1,9 m).
func get_mount_step_height() -> float:
	return clampf(species.body_length * RIDE_STEP_PER_LENGTH, RIDE_STEP_MIN, RIDE_STEP_MAX) * get_growth_scale()


## Encostada num degrau baixo, com o topo livre e firme logo à frente, a montaria dá um salto
## do tamanho dele. Parede, porta e corpo de dino continuam barrando.
func _try_step_up(forward: Vector3) -> void:
	if not is_on_floor() or not is_on_wall() or get_wall_normal().dot(forward) > -0.3:
		return
	var step := get_mount_step_height()
	var lift := Vector3.UP * (step + 0.05)
	if test_move(global_transform, lift) or test_move(global_transform.translated(lift), forward * RIDE_STEP_REACH):
		return
	var nose := global_position + forward * (species.body_length * 0.5 * get_growth_scale() + RIDE_STEP_REACH * 0.5)
	var top := _hits_solid(nose + lift, nose + Vector3.UP * 0.05)
	if top.is_empty() or top.collider is Dino or (top.normal as Vector3).y < 0.7:
		return
	var rise: float = top.position.y - global_position.y
	velocity.y = sqrt(2.0 * get_gravity().length() * (rise + RIDE_STEP_CLEARANCE))


func _process_strike() -> void:
	_stop()
	_ride_current_speed = 0.0
	_ride_is_running = false
	if not _has_hit and _state_time >= species.attack_hit_time:
		_has_hit = true
		_strike_area()
	if not _animation.is_playing():
		_is_striking = false
		_cooldown_left = species.attack_cooldown


## Golpe em área: fere todos que estão perto e na frente, não só o alvo.
## Quem apanha por tabela também revida, então um golpe pode abrir outra briga.
## Dá para esquivar saindo da frente a tempo.
func _strike_area() -> void:
	_strike_xp_credit = minf(
			_strike_xp_credit + species.strike_power_scale, 1.0 + species.strike_power_scale)
	# Antes da coleta: o golpe que acaba com a fonte também soa.
	if multiplayer.is_server() and taming.is_tamed():
		StrikeGatherer.report_impacts(self)
	# O mesmo golpe pode coletar de uma fonte e ferir quem está no arco.
	if gatherer != null:
		var gained := gatherer.gather()
		if _strike_xp_credit >= 0.9999 and not gained.is_empty():
			training.on_gather(gained)
			_strike_xp_credit -= 1.0
		_report_gathered(gained)
		if multiplayer.is_server() and not gained.is_empty():
			PlayerProgress.on_dino_gathered(self, gained)
	var damage := get_strike_power()
	if damage <= 0.0:
		return
	# Alvo atrás de peça sólida: o golpe não passa, e vai para a peça.
	var cover := {}
	for being: Node3D in get_tree().get_nodes_in_group(BEINGS_GROUP):
		if not _can_hurt(being):
			continue
		var to_being := _flat(being.global_position - global_position)
		var height_gap := absf(being.global_position.y - global_position.y)
		if to_being.length() > _get_reach(being, to_being) + 0.5 or height_gap > STRIKE_HEIGHT:
			continue
		if being is Player and _is_jumped_over(being as Player):
			continue
		if not _is_in_strike_arc(to_being):
			continue
		var blocker := StructureDamage.find_blocker(self, being)
		if not blocker.is_empty():
			if being == _target:
				cover = blocker
			continue
		var target_health := Health.of(being)
		var rewards_xp := training.can_reward_strike(being)
		var before := target_health.get_fraction()
		var dealt := damage
		if being is Player and not taming.is_tamed():
			dealt *= species.player_damage_multiplier
		var killed := target_health.take_damage(dealt, self)
		if rewards_xp:
			training.on_strike(being as Dino, before - target_health.get_fraction(), killed)
		if being == _target:
			# Acertou: a briga renova o interesse. Só se cansa de quem não consegue morder.
			_interest_target = null
			_cover_time = 0.0
		if killed and being == _target:
			_has_killed_target = true
			_killed_victim = being as Dino
	_strike_furniture_around()
	# Só fere o material que a espécie fere (domado, nada).
	if not cover.is_empty() and StructureDamage.strike(self, cover["piece"], cover["point"]) > 0.0:
		_interest_target = null


## O golpe também quebra o que está no arco: móveis baixos (cama, saco) não barram o caminho.
## Parede entre os dois protege. Domado nunca fere.
func _strike_furniture_around() -> void:
	if taming.is_tamed():
		return
	var reach := StructureDamage.get_reach(self)
	for furniture: Durability in get_tree().get_nodes_in_group(Durability.GROUP):
		if not furniture.is_inside_tree():
			continue
		var point := furniture.closest_point(global_position)
		var to_point := _flat(point - global_position)
		if to_point.length() > reach or absf(furniture.global_position.y - global_position.y) > STRIKE_HEIGHT:
			continue
		if not _is_in_strike_arc(to_point) or StructureDamage.is_covered(self, furniture):
			continue
		if StructureDamage.strike_furniture(self, furniture, point) > 0.0:
			_interest_target = null


## Poder real do golpe: Força x peso do golpe (strike_power_scale) x estágio de crescimento x
## bônus de causar (BonusRules). É o único ponto que diz quanto o golpe vale: o dano em combate
## e a coleta (StrikeGatherer) usam este valor, então um bônus novo entra em get_cause_bonuses e
## vale nos dois. A defesa do alvo, a Aptidão e o rendimento da espécie entram depois, em quem
## usa o valor.
func get_strike_power() -> float:
	return (_strength * species.strike_power_scale * get_damage_multiplier()
			* BonusRules.cause_multiplier(get_cause_bonuses()))


## Bônus de causar de agora (+0,10 = +10%), que se somam com teto: casal e vínculo.
func get_cause_bonuses() -> Array[float]:
	var bonuses: Array[float] = []
	if has_mate:
		bonuses.append(species.pair_damage_dealt - 1.0)
	var bond_bonus := BonusRules.bond_cause_bonus(taming.bond)
	if bond_bonus > 0.0:
		bonuses.append(bond_bonus)
	return bonuses


## O golpe desta espécie pega esta direção (plana, do dino até o alvo)?
func is_in_strike_arc(to_target: Vector3) -> bool:
	return _is_in_strike_arc(to_target)


## A direção está dentro do que o golpe pega? Mordida e chifrada pegam a frente;
## a cauda pega tudo menos o cone da frente.
func _is_in_strike_arc(to_being: Vector3) -> bool:
	var facing := (-global_basis.z).dot(to_being.normalized())
	if species.strikes_behind:
		return facing < TAIL_BLIND_ARC
	return species.strike_arc <= -1.0 or facing >= species.strike_arc


## Regra do autor: saltar sobre um bicho pequeno (Comp, dodô, filhote) escapa do golpe dele. Só no
## ar e com os pés acima do corpo: de pé num degrau, o jogador segue ao alcance (STRIKE_HEIGHT).
func _is_jumped_over(player: Player) -> bool:
	return is_pushable() and not player.net_grounded \
			and player.global_position.y - global_position.y > get_body_height()


## Quem o golpe pode ferir. O alvo sempre pode; os outros dependem do lado.
func _can_hurt(being: Node3D) -> bool:
	if being == self or Health.of(being).is_dead():
		return false
	if being == _target:
		return true
	# Dinos domados nunca ferem jogadores nem dinos de outros jogadores.
	if being is Player:
		return not taming.is_tamed() and not (being as Player).rider.is_mounted()
	var dino := being as Dino
	if taming.is_tamed():
		return not dino.taming.is_tamed()
	# Selvagens da mesma espécie não se ferem por acidente: senão um bando se mataria.
	return dino.species != species


## Distância em que o golpe alcança o alvo. Um alvo comprido é alcançado antes.
func _get_reach(target: Node3D, to_target: Vector3) -> float:
	if target is Dino:
		return species.attack_range + (target as Dino).get_extent(to_target)
	# Bicho miúdo (Comp) encosta no jogador antes de chegar ao alcance: os dois corpos contam.
	if species.attack_range >= SMALL_REACH:
		return species.attack_range
	return maxf(species.attack_range, get_extent(to_target) + PLAYER_RADIUS + REACH_SLACK)


## Um pacífico desiste de quem parou de atacar. Quem caça não desiste.
func _has_given_up(delta: float) -> bool:
	# Domado luta pela regra do modo (defensor), com o limite do Defender, não pelo cansaço.
	# O curioso larga a briga quando o grupo se desfaz (_process_chase), não pelo cansaço.
	if species.sight_range > 0.0 or species.curious_range > 0.0 or species.calm_seconds <= 0.0 \
			or taming.is_tamed() or _egg_thief != null:
		return false
	_since_provoked += delta
	return _since_provoked >= species.calm_seconds


func _has_lost_target() -> bool:
	# Com raiva do ladrão, quem persegue não o esquece: quem manda é o raio de guarda.
	if _egg_thief != null and not _flees_from_attack():
		return not is_instance_valid(_target) or Health.of(_target).is_dead()
	return (
		not is_instance_valid(_target)
		or Health.of(_target).is_dead()
		or (_target is Player and (_target as Player).is_spawn_protected())
		or global_position.distance_to(_target.global_position) > _get_forget_distance()
	)


## Até onde o alvo é lembrado. O selvagem atacado de longe não esquece no mesmo instante:
## foge ou revida até se afastar além de onde estava quem atacou.
func _get_forget_distance() -> float:
	if _target == _provoker and not taming.is_tamed():
		return maxf(species.forget_distance, _provoked_reach)
	return species.forget_distance


## Domado que se afastou demais do dono (ou do ponto onde ficou) desiste da briga.
func _is_out_of_leash() -> bool:
	return taming.is_tamed() and defender.is_out_of_leash()


func _calm_down() -> void:
	_target = null
	_provoker = null
	_egg_thief = null
	defender.end_fight()
	# Passa a morar onde parou, em vez de atravessar o mapa de volta. O territorial não muda,
	# nem o curioso selvagem (Comp), que volta para o bando.
	if not _is_leashed() and (taming.is_tamed() or species.curious_range <= 0.0):
		_home = global_position
	_enter(_order if taming.is_tamed() else State.IDLE)


func _enter(state: State) -> void:
	var previous := _state
	if state != State.FOLLOW and _spacing != null:
		_spacing.release_slot()
	_state = state
	_state_time = 0.0
	if state != State.CHASE and state != State.ATTACK:
		_obstacle = null
		_obstacle_left = 0.0
		_reset_cover()
	if forager != null:
		# Qualquer saída da colheita (ordem, montaria, ferida, nocaute, morte) solta o arbusto.
		if previous == State.FORAGE and state != State.FORAGE:
			forager.stop()
		# O posto de "ficar" é onde a ordem foi dada; voltar da colheita não o desloca.
		if state == State.STAY and previous != State.FORAGE:
			forager.post = global_position
	_is_ceiling_blocked = false
	if state in EXACT_ANIMATION_STATES and _animation != null:
		_set_animation_step(0.0)
	match state:
		State.STAY, State.MATE:
			_play("Idle")
		State.EAT:
			# O pacote de modelos nÃ£o tem animaÃ§Ã£o de comer: fica na de parado, atÃ© a arte fazer uma.
			_play("Idle")
		State.FORAGE:
			_play("Idle")
		State.IDLE:
			_idle_duration = randf_range(5.0, 9.0) if randf() < GRAZE_CHANCE else randf_range(2.0, 5.0)
			if species.footprint_radius > 0.0:
				_idle_duration = randf_range(GIANT_IDLE_MIN, GIANT_IDLE_MAX)
			_look_yaw = rotation.y + randf_range(-1.6, 1.6) if randf() < LOOK_CHANCE else NAN
			_play("Idle")
		State.WANDER:
			_stuck_spot = global_position
			_stuck_left = STUCK_SECONDS
			_play("Walk")
		State.FLEE:
			# Já fugindo e apanhou de novo: segue no mesmo trajeto. Novo: demora um instante a reagir.
			if previous == State.FLEE:
				get_flee_route().extend(species)
				_play("Run")
			else:
				get_flee_route().start(species)
				_play("Idle")
		State.CHASE:
			_play("Run")
		State.WARN:
			_play("Warn")
		State.ATTACK:
			_has_hit = false
			_play("Attack", species.attack_speed)
		State.WORK:
			_work_left = get_work_seconds()
			_work_spot_left = 0.0
		State.DEAD, State.UNCONSCIOUS:
			_play("Death")


func _move_towards(direction: Vector3, speed: float, delta: float) -> void:
	# Regra do autor (peso da carga): cheio (100%) não anda; pesado (80%) não corre.
	var band := get_carry_band()
	if not CarryRules.can_walk(band):
		_stop()
		return
	if not CarryRules.can_run(band):
		speed = minf(speed, species.walk_speed)
	_turn_to(_find_clear_direction(direction.normalized()), delta)
	# Anda sempre para a própria frente: um bicho pesado faz a curva, não desliza.
	var forward := -global_basis.z
	# Sem caminho livre à frente, vira parado. Senão cairia do mapa na curva.
	# Alto demais para o teto à frente: para na borda, sem atravessar.
	var is_too_tall := not _has_headroom(forward)
	# Barrado pelo teto, fica na animação de parado (sem andar no lugar).
	_set_ceiling_blocked(is_too_tall)
	if not _is_clear(forward) or is_too_tall:
		_stop()
		return
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed


## Altura do corpo no tamanho atual, sem o cavaleiro.
func get_body_height() -> float:
	var height := species.body_height if species.body_height > 0.0 else species.body_radius * 2.0
	return height * get_growth_scale()


## Altura atual, com o cavaleiro se montado.
func get_standing_height() -> float:
	var height := get_body_height()
	if _state == State.MOUNTED:
		height = maxf(height, get_seat_position().y - global_position.y + RIDER_HEIGHT)
	return height


func _has_headroom(forward: Vector3) -> bool:
	var size := get_growth_scale()
	return StructureRules.has_headroom(
		get_tree(), global_position, forward,
		species.body_length * 0.5 * size, species.body_radius * size, get_standing_height()
	)


func _turn_to(direction: Vector3, delta: float) -> void:
	if direction.is_zero_approx():
		return
	var angle := atan2(-direction.x, -direction.z)
	rotation.y = rotate_toward(rotation.y, angle, deg_to_rad(turn_speed) * delta)


func _stop() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _is_facing(direction: Vector3) -> bool:
	return (-global_basis.z).dot(direction.normalized()) > 0.8


func _find_clear_direction(wanted: Vector3) -> Vector3:
	for degrees in DETOURS:
		var direction := wanted.rotated(Vector3.UP, deg_to_rad(degrees))
		if _is_clear(direction):
			return direction
	return wanted


## Um caminho é livre se não tem obstáculo à frente e tem chão para pisar.
func _is_clear(direction: Vector3) -> bool:
	# O raio sai baixo para enxergar também a borda de uma fundação baixa. Se ele bate
	# em algo, pode ser só uma subida: aí o relevo decide.
	var start := global_position + Vector3.UP * LOW_RAY_HEIGHT
	if not _hits_solid(start, start + direction * look_ahead).is_empty() and not _can_walk_over(direction):
		return false
	# O corpo largo do gigante em pé também confere as duas bordas.
	if species.footprint_radius > 0.0:
		var side := direction.cross(Vector3.UP) * species.footprint_radius * 0.9
		for edge: Vector3 in [start + side + Vector3.UP, start - side + Vector3.UP]:
			if not _hits_solid(edge, edge + direction * look_ahead).is_empty():
				return false
	return _has_ground(global_position + direction * look_ahead)


## Segue o relevo passo a passo: ladeira e rampa passam; degrau alto e parede, não.
func _can_walk_over(direction: Vector3) -> bool:
	var spot := global_position
	var steps := ceili(look_ahead / PROFILE_STEP)
	for i in steps:
		var next := spot + direction * PROFILE_STEP
		var ground := _hits_solid(next + Vector3.UP * PROFILE_PROBE, next + Vector3.DOWN * PROFILE_PROBE)
		if ground.is_empty():
			# Beirada: quem confere se há chão no fim do caminho é _has_ground.
			return true
		next.y = ground.position.y
		if next.y - spot.y > PROFILE_MAX_RISE:
			return false
		# Entre um ponto e outro não pode haver parede nem porta fechada.
		var lift := Vector3.UP * PROFILE_MAX_RISE
		if not _hits_solid(spot + lift, next + lift).is_empty():
			return false
		spot = next
	return true


func _hits_solid(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, SOLID_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query)


## Se há chão para pisar num ponto à frente. Perto da altura dos pés vale qualquer chão (piso,
## rampa, ladeira). Fora dessa faixa só o relevo natural vale: terreno e pedregulho não têm
## precipício, então numa encosta sempre se desce (bloco 170: os grandes, apoiados só na ponta
## da cápsula, ficavam altos demais para "ver" o chão à frente e travavam no alto do vulcão).
## De cima de uma construção, a beirada continua recusada.
func _has_ground(spot: Vector3) -> bool:
	if not _hits_solid(spot + Vector3.UP * 1.5, spot + Vector3.DOWN * 2.2).is_empty():
		return true
	return _is_natural_ground(global_position + Vector3.UP * 0.5) \
			and _is_natural_ground(spot + Vector3.UP * SLOPE_PROBE_HEIGHT)


## Se a primeira coisa sólida abaixo do ponto é terreno ou pedregulho.
func _is_natural_ground(from: Vector3) -> bool:
	var hit := _hits_solid(from, from + Vector3.DOWN * SLOPE_PROBE_DEPTH)
	return not hit.is_empty() and (hit.collider is Terrain or hit.collider is Boulder)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


## Pequeno o bastante para um jogador passar empurrando (ver DinoSqueeze): vivo, sem cavaleiro e
## de corpo até PUSHABLE_HEIGHT no tamanho atual (filhote conta pelo tamanho que tem).
func is_pushable() -> bool:
	if species == null or health.is_dead() or _state == State.MOUNTED:
		return false
	return get_body_height() <= PUSHABLE_HEIGHT


## Os corpos já não se tocam? `radius`: o do corpo em `point`. Só no plano do chão.
func is_clear_of(point: Vector3, radius: float) -> bool:
	var capsule := _shape.shape as CapsuleShape3D
	if capsule == null:
		return true
	var ends := _get_flat_axis()
	var closest := Geometry3D.get_closest_point_to_segment(_flat(point), ends[0], ends[1])
	return _flat(point).distance_to(closest) > capsule.radius + radius + CLEAR_MARGIN


## Folga entre este corpo e o de outro dino, vista de cima (negativa: sobrepostos).
## INF se algum já não tem cápsula (corpo caído).
func get_gap_to(other: Dino) -> float:
	var mine := _shape.shape as CapsuleShape3D
	var theirs := other._shape.shape as CapsuleShape3D
	if mine == null or theirs == null:
		return INF
	var a := _get_flat_axis()
	var b := other._get_flat_axis()
	var closest := Geometry3D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
	return closest[0].distance_to(closest[1]) - mine.radius - theirs.radius


## As pontas do miolo da cápsula no plano do chão. No gigante em pé as duas coincidem.
func _get_flat_axis() -> PackedVector3Array:
	var capsule := _shape.shape as CapsuleShape3D
	var half := maxf(capsule.height * 0.5 - capsule.radius, 0.0)
	var axis := _shape.global_basis.y.normalized() * half
	var center := _shape.global_position
	return PackedVector3Array([_flat(center - axis), _flat(center + axis)])


## Só no host: sai de perto de quem empurra, escorregando pela parede se houver uma.
func shove(from: Vector3, delta: float) -> void:
	var away := _flat(global_position - from)
	away = global_basis.x if away.length_squared() < 0.0001 else away.normalized()
	var hit := move_and_collide(away * SHOVE_SPEED * delta)
	if hit != null:
		move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	_publish_motion()
	defender.update_cell()


## Cápsula, placa e modelo, no tamanho atual (filhote ou adulto).
func _setup_body() -> void:
	var size := get_growth_scale()
	_shown_scale = size
	var capsule := CapsuleShape3D.new()
	capsule.radius = species.body_radius * size
	capsule.height = species.body_length * size
	_shape.shape = capsule
	_shape.position.y = capsule.radius
	if species.footprint_radius > 0.0:
		var standing := CapsuleShape3D.new()
		standing.radius = species.footprint_radius * size
		standing.height = maxf(species.body_height, species.footprint_radius * 2.0) * size
		_shape.shape = standing
		_shape.rotation = Vector3.ZERO
		_shape.position.y = standing.height * 0.5
	_interaction_shape.shape = capsule
	_interaction_shape.position.y = capsule.radius
	_nameplate.position.y = species.get_nameplate_height() * size
	_visual.scale = Vector3.ONE * size
	_refresh_hurtbox(size)


## A área de flecha depende do modelo: sem ele ainda, _setup_model a monta.
func _refresh_hurtbox(size: float) -> void:
	if _skeleton == null:
		return
	var area := DinoHurtbox.build(self, _skeleton, size)
	if _is_corpse:
		area.collision_layer = 0


func _setup_model() -> void:
	var model := species.model.instantiate() as Node3D
	model.scale = Vector3.ONE * species.model_scale
	_visual.add_child(model)
	_model = model
	_wounds.setup(model)
	_apply_mutation_tint()
	_animation = model.get_node("AnimationPlayer") as AnimationPlayer
	if species.strikes_behind or species.strike_arc <= -1.0:
		_strike_warning = StrikeWarning.new()
		add_child(_strike_warning)
		# A pisada desenha o círculo inteiro; a cauda deixa a frente livre.
		_strike_warning.setup(species.attack_range + 0.5, TAIL_BLIND_ARC if species.strikes_behind else 1.0)
		_animation.animation_started.connect(_on_animation_started)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	DinoHorns.attach(model, _skeleton, species)
	_refresh_hurtbox(_shown_scale)
	if _is_dedicated_server():
		_keep_only_animation_timing()
	else:
		_lod_visual = true
		# A coçada é montada para os ossos dos modelos com ombros; o dodô não tem (e não coça).
		if _skeleton.find_bone("Shoulders") >= 0:
			_scratch = Scratching.new(self)
		_anim_eval_left = randf() * DinoLod.ANIM_EVAL_SECONDS
	for action: String in ["Idle", "Walk", "Run"]:
		_animation.get_animation(_get_clip(action)).loop_mode = Animation.LOOP_LINEAR
	_still_the_legs(_animation.get_animation(_get_clip("Idle")))
	_refresh_saddle()


## Servidor dedicado: ninguém vê o corpo, mas o ciclo do golpe e da morte esperam o fim da
## animação (is_playing, animation_finished). As faixas de ossos são tiradas e fica só a duração:
## o tempo corre igual e o servidor deixa de calcular o esqueleto de cada dino a cada quadro
## (cerca de 8 ms por quadro com 240 dinos). As animações vêm do modelo, compartilhadas entre
## os dinos da espécie, então isto vale para todos eles de uma vez.
func _keep_only_animation_timing() -> void:
	for animation_name in _animation.get_animation_list():
		var clip := _animation.get_animation(animation_name)
		for track in range(clip.get_track_count() - 1, -1, -1):
			clip.remove_track(track)



## Sem tela e sem jogador local. Pelo caminho do nó, e não pelo nome do autoload, para o script
## continuar compilando em testes que carregam o Dino antes de os autoloads existirem.
func _is_dedicated_server() -> bool:
	var network := get_node_or_null("/root/Network")
	return network != null and network.get("is_dedicated") == true


func _set_ceiling_blocked(is_blocked: bool) -> void:
	if is_blocked == _is_ceiling_blocked:
		return
	_is_ceiling_blocked = is_blocked
	_play(_wanted_action, _wanted_action_speed)


func _play(action: String, speed_scale: float = 1.0) -> void:
	_wanted_action = action
	_wanted_action_speed = speed_scale
	if _is_ceiling_blocked and (action == "Walk" or action == "Run"):
		action = "Idle"
		speed_scale = 1.0
	_action = action
	_action_speed = speed_scale
	_show_clip()


## Toca a ação pedida, menos o passo de quem não saiu do lugar (parede, beira, outro corpo,
## carga cheia). A ação sincronizada continua a pedida; cada computador filtra a sua.
func _show_clip() -> void:
	var action := get_action()
	if _scratch != null and _scratch.is_active:
		if _action == "Idle":
			_animation.play(_get_scratch_clip(), 0.25)
			return
		_scratch.stop()
	# O segundo valor é a mistura: 0.2 s de transição entre uma animação e outra.
	_animation.play(_get_clip(action), 0.2, _action_speed if action == _action else 1.0)


## A animação de se coçar, montada na primeira vez (ScratchClip) e guardada na biblioteca do
## modelo, que os dinos da espécie compartilham. O nome leva o jeito de coçar porque duas
## espécies podem usar o mesmo modelo.
func _get_scratch_clip() -> StringName:
	var suffix := Scratching.CLIP_SUFFIX + ("Foot" if species.scratches_with_foot else "Rub")
	var clip_name := StringName(species.animation_prefix + suffix)
	if not _animation.has_animation(clip_name):
		var idle := _animation.get_animation(_get_clip("Idle"))
		var clip := ScratchClip.build(idle, _skeleton, species.scratches_with_foot)
		_animation.get_animation_library(&"").add_animation(clip_name, clip)
	return clip_name


## Parado de verdade: sem andar, sem passo pedido e fora de golpe.
func is_standing_still() -> bool:
	return _action == "Idle" and not _gait.is_moving


func _update_gait(delta: float) -> void:
	if _gait.tick(global_position, delta) and _is_step(_action):
		_show_clip()


func _is_step(action: String) -> bool:
	return action == "Walk" or action == "Run"


## O Idle dos modelos balança o corpo e mexe as pernas, e parado o dino não move as pernas
## (pedido do autor): o corpo e as pernas ficam na pose do primeiro quadro; cauda, pescoço e
## cabeça continuam. A animação é do modelo, compartilhada, então vale para a espécie toda.
func _still_the_legs(clip: Animation) -> void:
	for track in clip.get_track_count():
		var bone := String(clip.track_get_path(track).get_concatenated_subnames())
		if bone != "Body" and not bone.contains("Leg") and not bone.contains("Foot"):
			continue
		for key in range(clip.track_get_key_count(track) - 1, 0, -1):
			clip.track_remove_key(track, key)


func _get_clip(action: String) -> StringName:
	if action == "Death" and not species.death_animation.is_empty():
		return species.death_animation
	var clip := StringName(species.animation_prefix + action)
	# Modelo sem pose de aviso (Deinonychus): fica parado, encarando, e o som avisa.
	if action == "Warn" and not _animation.has_animation(clip):
		return species.animation_prefix + "Idle"
	return clip


## A ação da animação de agora (Idle, Walk, Run...): a que chegou de quem hospeda, com o
## passo trocado por Idle se o corpo não anda neste computador.
func get_action() -> String:
	return "Idle" if _is_step(_action) and not _gait.is_moving else _action


## Em todos os computadores: ao armar o golpe de cauda, acende o aviso no chão.
func _on_animation_started(animation_name: StringName) -> void:
	if animation_name == species.animation_prefix + "Attack":
		_strike_warning.flash(species.attack_hit_time)


func _publish_motion() -> void:
	net_position = global_position
	net_yaw = rotation.y


## Nos outros computadores: mostra o que chegou de quem hospeda.
func _on_state_received() -> void:
	if _state == State.DEAD and not _is_corpse:
		_become_corpse.call_deferred()
	_refresh_growth_body()
	_nameplate.visible = _state != State.MOUNTED
	_refresh_nameplate()
	if _shown_action != _action or not is_equal_approx(_shown_speed, _action_speed):
		_shown_action = _action
		_shown_speed = _action_speed
		_show_clip()
	health.notify_changed()
	stamina.notify_changed()
	taming.changed.emit()


## Só no host: a doma mudou. Ser adotado (filhote, mundo de teste) não passa por `tamed`,
## então a placa confere aqui se o dono mudou e pinta o nome de novo.
func _on_taming_changed() -> void:
	health.bond_multiplier = BonusRules.bond_receive_factor(taming.bond)
	if taming.is_tamed() != _nameplate_tamed:
		defender.refresh_membership()
		_refresh_nameplate()


func _refresh_nameplate() -> void:
	_nameplate_tamed = taming.is_tamed()
	_nameplate.show_identity(get_title(), genes.sex, has_mate, is_cared, taming.is_tamed(), taming.is_tamed() and behavior == Defender.Mode.DEFENDER)
	_nameplate.show_watch(taming.is_tamed() and watch_mode)


func _is_groggy() -> bool:
	return taming.get_torpor_fraction() >= species.flee_torpor_fraction


func _react_to(attacker: Node3D, alert_herd: bool = true) -> void:
	# Filhote não revida: fica onde está, na ordem que tinha.
	if get_growth_stage() == GrowthStage.BABY:
		return
	_target = attacker
	_since_provoked = 0.0
	_provoker = attacker
	_provoked_reach = global_position.distance_to(attacker.global_position) + species.forget_distance * 0.5
	if taming.is_tamed():
		defender.begin_fight()
	if alert_herd:
		_call_herd(attacker)
	if _flees_from_attack() or _is_groggy() or _is_terrified_of(attacker):
		_wary_left = WARY_SECONDS
		_enter(State.FLEE)
	elif _state != State.ATTACK:
		_enter(State.CHASE)


## Só no host. Uma vez por segundo, reavalia o bônus de casal. O dino perde o bônus
## em até 1 s depois que o parceiro sai do raio, morre ou é nocauteado.
func _process_pair(delta: float) -> void:
	_pair_check_left -= delta
	if _pair_check_left > 0.0:
		return
	_pair_check_left += PAIR_CHECK_SECONDS
	_refresh_mate()
	_tell_owner_freed()


## Só no host: avisa no registro quem monta o dino (ou, sem ninguém montado, o dono perto)
## o que o golpe coletou. O HUD junta golpes seguidos do mesmo item numa linha só.
func _report_gathered(gained: Dictionary) -> void:
	if gained.is_empty() or not multiplayer.is_server():
		return
	var receiver := _find_gather_receiver()
	if receiver == null:
		return
	for item: ItemData in gained:
		var arg := "%s|%s|%d" % [species.name_key, item.name_key, int(gained[item])]
		if arg.length() <= GATHER_ARG_MAX:
			receiver.send_activity(&"gain", "LOG_DINO_GATHERED", arg)


func _find_gather_receiver() -> Player:
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.rider.get_mount() == self:
			return player
	var owner_player := taming.get_tamer()
	if owner_player != null and owner_player.global_position.distance_to(global_position) <= GATHER_REPORT_RANGE:
		return owner_player
	return null


## Só no host: o dono do dino que o load liberou de um posto avisa-se uma vez, assim que
## ele estiver na partida (o dino carrega antes de os jogadores entrarem).
func _tell_owner_freed() -> void:
	if not _freed_notice_pending:
		return
	var owner_player := taming.get_tamer()
	if owner_player != null:
		_freed_notice_pending = false
		owner_player.send_activity(&"info", FREED_NOTICES.get(species.id, "LOG_TRIKE_FREED"))


func _refresh_mate() -> void:
	var value := _find_mate() != null
	health.pair_multiplier = species.pair_damage_taken if value else 1.0
	if value == has_mate:
		return
	has_mate = value
	_refresh_nameplate()


## Parceiro: mesma espécie, sexo oposto, vivo, acordado, jovem ou adulto, dentro do
## raio, e do mesmo lado da doma (domado com domado, selvagem com selvagem). Os dois
## precisam estar aptos (filhote não dá nem recebe o bônus).
func _find_mate() -> Dino:
	if not _can_pair():
		return null
	var radius := maxf(PAIR_MIN_RADIUS, species.body_length * species.pair_radius_mult)
	for being: Node3D in get_tree().get_nodes_in_group(BEINGS_GROUP):
		var other := being as Dino
		if other == null or other == self or other.species != species or other.genes.sex == genes.sex:
			continue
		# Casal domado com selvagem não existe: os dois têm de estar do mesmo lado da doma.
		if other.taming.is_tamed() != taming.is_tamed():
			continue
		if other._can_pair() and other.global_position.distance_to(global_position) <= radius:
			return other
	return null


func _can_pair() -> bool:
	return not health.is_dead() and not taming.is_asleep() and get_growth_stage() != GrowthStage.BABY


## Chama os companheiros de bando que estão por perto e tranquilos.
func _call_herd(attacker: Node3D) -> void:
	if herd == null or taming.is_tamed():
		return
	if attacker is Dino and (attacker as Dino).species == species:
		return
	for dino in herd.get_members():
		if dino == self or dino.taming.is_tamed():
			continue
		if dino.health.is_dead() or dino.taming.is_asleep() or not dino._can_answer_call():
			continue
		if dino.global_position.distance_to(global_position) <= Herd.ALERT_RANGE:
			dino._react_to(attacker, false)


## Atende ao chamado do bando: quem está calmo e, na espécie que foge, também quem já atacava.
func _can_answer_call() -> bool:
	if _state in [State.IDLE, State.WANDER, State.EAT, State.CURIOUS]:
		return true
	# Quem ainda está no aviso de caça entra na briga junto.
	if _state == State.WARN and species.hunt_warn_seconds > 0.0:
		return true
	return _flees_from_attack() and _state in [State.CHASE, State.ATTACK]


## Selvagem adulto, vivo e acordado: quem pode se irritar com o ladrão de ovo.
func can_defend_egg() -> bool:
	return not taming.is_tamed() and not taming.is_asleep() and not health.is_dead() and is_adult() \
			and _state != State.UNCONSCIOUS


## Só no host: levaram o ovo do ninho em `center`. É o mesmo que ter apanhado (quem foge,
## foge; os outros partem para cima), mas a perseguição dura até `seconds`, o ladrão sair do
## raio de guarda ou morrer, sem o cansaço (`calm_seconds`) nem a coleira da espécie.
func defend_egg(thief: Player, center: Vector3, seconds: float) -> void:
	if not can_defend_egg() or thief == null or thief.is_dead():
		return
	# O bando é avisado por quem chama (NestManager), que alcança também quem estava ocupado.
	_react_to(thief, false)
	_egg_thief = thief
	_anger_left = seconds
	_anger_center = center
	_anger_radius = species.egg_guard_radius


func is_defending_egg() -> bool:
	return _egg_thief != null


func _process_egg_anger(delta: float) -> void:
	# Saiu da briga por outro motivo (desmaio, morte, alvo coberto): a raiva acaba ali.
	if not _state in [State.CHASE, State.ATTACK, State.FLEE]:
		_egg_thief = null
		return
	_anger_left -= delta
	var is_over := not is_instance_valid(_egg_thief) or _egg_thief.is_dead() or _anger_left <= 0.0 \
			or _flat(_egg_thief.global_position - _anger_center).length() > _anger_radius
	if is_over:
		_calm_down()
		return
	# Outro agressor tomou a atenção: daí em diante vale a briga comum. A montaria do ladrão
	# continua sendo o ladrão.
	var mount := _egg_thief.rider.get_mount() if _egg_thief.rider.is_mounted() else null
	if _target != _egg_thief and (mount == null or _target != mount):
		_egg_thief = null


## Só no host: entra num bando. A placa se refaz porque o sexo pode ter sido escolhido agora.
func join_herd(new_herd: Herd) -> void:
	herd = new_herd
	new_herd.add(self)
	_refresh_nameplate()


## Só no host: sai do bando (doma, corpo que some). A vaga só abre quando o bando acaba;
## selvagem sem bando abre a vaga dele mesmo.
func leave_herd() -> void:
	var left := herd
	herd = null
	if left != null:
		left.remove(self)
		if not left.is_empty():
			return
	var spot := left.home if left != null and not left.zone_id.is_empty() else _home
	wild_place_vacated.emit(species, spot)


func _on_health_changed(_current: float, _maximum: float) -> void:
	_wounds.show_damage(health.get_fraction())


func _on_damaged(source: Node3D) -> void:
	# Ferido, ele larga a colheita e volta à ordem (se a briga pedir, _react_to muda de novo).
	end_forage()
	if source != null:
		_since_hit = 0.0
		if source is Dino and (species.avoid_mass_ratio > 0.0 or species.prey_max_health > 0.0):
			_remember_attacker(source)
	# Dino domado ferido por outro dino chama os defensores do dono que estão perto.
	if taming.is_tamed() and source is Dino:
		Defender.report_hurt(self, source)
	# Golpe de dino mais rápido tira menos eficiência por golpe.
	var hit_weight := (source as Dino).species.strike_power_scale if source is Dino else 1.0
	# Na doma sem nocaute, apanhar também custa, e o bicho ainda foge.
	if species.passive_taming and not taming.is_asleep() and not taming.is_tamed() and taming.get_progress() > 0.0:
		taming.register_hit(hit_weight)
	if taming.is_asleep():
		taming.register_hit(hit_weight)
	# Montado, ele espera a ordem do cavaleiro para revidar.
	elif _state == State.MOUNTED:
		return
	# Passivo nunca revida.
	elif taming.is_tamed() and behavior == Defender.Mode.PASSIVE:
		return
	# Um dino domado se defende de outros dinos, nunca do jogador.
	elif source is Dino or (source is Player and not taming.is_tamed()):
		_react_to(source)


## Um golpe matou de uma vez: `damaged` não saiu, mas os defensores do dono ainda entram na briga.
func _on_fatal_hit(source: Node3D) -> void:
	if taming.is_tamed() and source is Dino:
		Defender.report_hurt(self, source)
	elif not taming.is_tamed() and source != null:
		_call_herd(source)


func _on_knocked_out() -> void:
	_daze_left = 0.0
	_target = null
	_enter(State.UNCONSCIOUS)


## A eficiência da doma vira níveis extras, com pontos sorteados.
func _on_tamed() -> void:
	leave_herd()
	# Comeu durante a doma: começa com a barriga pela metade.
	food = get_food_capacity() * 0.5
	genes.add_random_points(taming.get_tamed_level() - genes.get_level())
	# O que ele tem ao ser domado é o que os filhotes herdam.
	genes.freeze_base()
	defender.refresh_membership()
	_order = State.FOLLOW
	_enter(_order)
	_apply_genes()
	_interaction.refresh()


## Calcula Vida, Vigor e Força pelo nível e pelos pontos sorteados (DinoStats). Por padrão enche
## as barras (doma, save); com `keep_bars`, o máximo sobe e a barra soma só o ganho.
func _apply_genes(keep_bars: bool = false) -> void:
	_strength = DinoStats.get_strength(species, genes)
	if keep_bars:
		stamina.raise_max(DinoStats.get_stamina(species, genes))
		health.raise_max(DinoStats.get_health(species, genes))
	else:
		stamina.reset(DinoStats.get_stamina(species, genes))
		health.reset(DinoStats.get_health(species, genes))
	_refresh_nameplate()
	genes_changed.emit()


## Só no host: um nível de treino entrou. Refaz os atributos sem encher as barras e avisa a
## bolsa (a Carga pode ter subido) e a interface (placa, painel de montaria, painel [I]).
func apply_training_gain() -> void:
	_apply_genes(true)
	if bag != null:
		bag.refresh_capacity()


## Fração de vida (0 a 1) que o save guardou. Save novo traz a fração; save
## antigo trazia o valor, que se divide pelo máximo que a espécie tinha na época.
func _get_saved_health_fraction(data: Dictionary) -> float:
	if data.has("health_fraction"):
		return _get_saved_fraction(data["health_fraction"], 1.0)
	var levels := genes.get_level() - 1
	var legacy_max: float = LEGACY_MAX_HEALTH.get(species.id, species.max_health) * (
		1.0 + LEGACY_HEALTH_PER_LEVEL * levels
		+ LEGACY_HEALTH_PER_POINT * genes.get_points(DinoGenes.Attribute.HEALTH)
	)
	var value: Variant = data.get("health")
	if not (value is float or value is int) or not is_finite(float(value)):
		return 1.0
	return clampf(float(value) / legacy_max, 0.0, 1.0)


## Valor de save que deve ser uma fração: número finito, preso entre 0 e 1.
func _get_saved_fraction(value: Variant, fallback: float) -> float:
	if not (value is float or value is int) or not is_finite(float(value)):
		return fallback
	return clampf(float(value), 0.0, 1.0)


func _on_died() -> void:
	if multiplayer.is_server():
		PlayerProgress.on_dino_killed(self)
	_target = null
	_enter(State.DEAD)
	# Morto não é cuidado: tira o "+" do corpo (o bool também vai aos clientes).
	if is_cared:
		is_cared = false
		_refresh_nameplate()
	carcass.start_rotting()
	taming.set_physics_process(false)
	_interaction.refresh()
	_become_corpse()


## O corpo vira parte do terreno: bloqueia a passagem e as flechas, dá para
## subir nele e ninguém o arrasta. Ele só sente o chão: se sentisse quem encosta,
## seria empurrado para fora a cada passo.
func _become_corpse() -> void:
	_is_corpse = true
	collision_layer = 0
	var hurtbox := get_node_or_null(^"Hurtbox") as Area3D
	if hurtbox != null:
		hurtbox.collision_layer = 0
	collision_mask = WORLD_MASK
	if _animation.is_playing():
		await _animation.animation_finished
	_fit_shape_to_body()
	collision_layer = WORLD_MASK


## Troca a cápsula do dino em pé por uma caixa do tamanho do corpo deitado,
## medida pelos ossos depois da animação de morte.
func _fit_shape_to_body() -> void:
	var to_local := global_transform.affine_inverse() * _skeleton.global_transform
	var bounds := AABB(to_local * _skeleton.get_bone_global_pose(0).origin, Vector3.ZERO)
	for bone in _skeleton.get_bone_count():
		bounds = bounds.expand(to_local * _skeleton.get_bone_global_pose(bone).origin)
	var box := BoxShape3D.new()
	# Cauda e chifres esticados ficam de fora: o volume é o do tronco.
	var footprint := bounds.size * 0.75
	# Pescoço e cauda compridos não passam do comprimento do corpo.
	var longest := species.body_length * get_growth_scale()
	box.size = Vector3(
		clampf(footprint.x, species.body_radius, longest),
		minf(maxf(bounds.size.y, 0.3), CORPSE_MAX_HEIGHT),
		clampf(footprint.z, species.body_radius, longest)
	)
	_shape.shape = box
	_shape.rotation = Vector3.ZERO
	_shape.position = Vector3(bounds.get_center().x, box.size.y * 0.5, bounds.get_center().z)


## O que o save guarda de um dino vivo.
func get_save_data() -> Dictionary:
	var data := {
		"species": String(species.id),
		"name": String(name),
		"position": SaveGame.from_vector(global_position),
		"yaw": rotation.y,
		"home": SaveGame.from_vector(_home),
		"sex": genes.sex,
		"points": Array(genes.points),
		"values": Array(genes.values),
		"base_points": Array(genes.get_base_points()),
		"base_values": Array(genes.get_base_values()),
		"potential": Array(genes.potential),
		"xp": genes.xp,
		"trained": genes.trained,
		"training": training.get_save_data(),
		"health_fraction": health.get_fraction(),
		"stamina_fraction": stamina.get_fraction(),
		"order": _order,
		"food": food,
		"taming": taming.get_save_data(),
		"mutations": genes.mutations,
		"mutated_attr": genes.mutated_attr,
		"growth_age": growth_age,
		"breeding": breeding.get_save_data(),
		"saddle_level": saddle_level,
		"saddle_kind": ItemData.SaddleKind.find_key(saddle_kind).to_lower(),
		"behavior": Defender.mode_name(behavior),
		"watch": watch_mode,
		"bag": bag.get_save_data() if bag != null else {},
		"bag_spoil": bag.get_spoil_save_data() if bag != null else {},
		"herd": herd.to_dict() if herd != null else {},
	}
	if ground_layer != null:
		data["egg_timer"] = ground_layer.left
	if health.is_dead():
		data["dead"] = true
		data.merge(carcass.get_save_data())
	return data


## Devolve o dino ao estado salvo. Roda só em quem hospeda, logo depois do
## _ready, que já sorteou genes novos: aqui eles são trocados pelos salvos.
func load_save_data(data: Dictionary) -> void:
	genes.sex = int(data["sex"]) as DinoGenes.Sex
	genes.points = DinoGenes.sanitize_points(data["points"])
	# Save antigo não tem a qualidade: cada ponto vale o cheio, e os atributos ficam como eram.
	genes.values = DinoGenes.sanitize_values(data.get("values"), genes.points)
	# Sem potencial no save (dino antigo), os níveis futuros sorteiam uniforme.
	genes.potential = DinoGenes.sanitize_potential(data.get("potential"))
	# Treino: ausente (save antigo) vale zero. load_base acerta os níveis de XP pelos status
	# iniciais, e só então o XP é limitado ao que o próximo nível pede.
	genes.trained = DinoGenes.sanitize_trained(data.get("trained"))
	genes.load_base(data)
	genes.xp = DinoGenes.sanitize_xp(data.get("xp"), genes.trained)
	training.load_save_data(data.get("training"))
	# Saves antigos não têm estes campos: sem mutação e adulto.
	genes.mutations = clampi(DinoGenes.to_int(data.get("mutations"), 0), 0, DinoGenes.MAX_MUTATIONS)
	var attribute := DinoGenes.to_int(data.get("mutated_attr"), -1)
	genes.mutated_attr = attribute if attribute >= 0 and attribute < DinoGenes.Attribute.size() else -1
	var saved_age: Variant = data.get("growth_age", ADULT_SECONDS)
	growth_age = clampf(float(saved_age), 0.0, ADULT_SECONDS) if (saved_age is float or saved_age is int) and is_finite(float(saved_age)) else ADULT_SECONDS
	_setup_body()
	_apply_mutation_tint()
	breeding.load_save_data(data.get("breeding", {}))
	# Save antigo não tem sela: o dino volta sem ela. O setter limita ao que a espécie tem.
	# Save antigo não tem o tipo: a sela que havia é a de combate, no mesmo nível.
	saddle_kind = ItemData.SaddleKind.CARGO if str(data.get("saddle_kind", "")) == "cargo" else ItemData.SaddleKind.COMBAT
	saddle_level = DinoGenes.to_int(data.get("saddle_level"), 0)
	rotation.y = data["yaw"]
	_home = SaveGame.to_vector(data["home"])
	taming.setup(species, genes)
	_apply_genes()
	health.set_health(_get_saved_health_fraction(data) * health.max_health)
	stamina.set_fraction(_get_saved_fraction(data.get("stamina_fraction"), 1.0))
	taming.load_save_data(data["taming"])
	# Save antigo não tem o modo: o dino volta defensor, como um domado novo.
	behavior = Defender.mode_from_name(data.get("behavior"))
	defender.refresh_membership()
	# Save antigo não tem o modo vigilante: volta desligado. Só vale em domado que tem vigia.
	var saved_watch: Variant = data.get("watch")
	watch_mode = saved_watch is bool and saved_watch and species.alert_radius > 0.0 and taming.is_tamed()
	# Save de antes do teto por idade pode ter um filhote com mais comida do que cabe.
	var saved_food: Variant = data.get("food", get_food_capacity())
	var food_is_number := (saved_food is float or saved_food is int) and is_finite(float(saved_food))
	food = clampf(float(saved_food), 0.0, get_food_capacity()) if food_is_number else get_food_capacity()
	# Save antigo não tem bolsa: ela volta vazia. Depois dos genes, que dão a capacidade.
	if bag != null:
		bag.load_save_data(data.get("bag"), data.get("bag_spoil"))
	if ground_layer != null:
		ground_layer.load_left(data.get("egg_timer"))
	if data.get("dead") == true or health.is_dead():
		_restore_corpse(data)
	elif taming.is_tamed():
		# Só estas ordens existem: um save adulterado não pode pôr o dino em outro estado.
		var saved_order := DinoGenes.to_int(data["order"], State.FOLLOW)
		# Colher sozinho acabou: quem estava colhendo (FORAGE) fica no posto de "ficar".
		if saved_order == State.FORAGE:
			saved_order = State.STAY
		# Quem trabalhava numa função que a espécie não tem mais (Trike na serraria, que agora
		# é do jogador) é liberado e volta a seguir o dono. Checagem explícita, com aviso.
		if saved_order == State.WORK and species.work_kind.is_empty():
			saved_order = State.FOLLOW
			_freed_notice_pending = true
			print("[dino] %s liberado do posto: a espécie não trabalha mais em posto" % species.id)
		_order = saved_order as State if saved_order in [State.FOLLOW, State.STAY, State.WORK] else State.FOLLOW
		_enter(_order)
	elif taming.is_asleep():
		_on_knocked_out()
	_interaction.refresh()
	_publish_motion()


## Corpo salvo: volta deitado, com o estoque e o relógio de apodrecer que o save guardou.
## Não dispara `died`: a vida já está em zero e ninguém reage a uma morte que já aconteceu.
func _restore_corpse(data: Dictionary) -> void:
	health.set_health(0.0)
	_target = null
	_enter(State.DEAD)
	taming.set_physics_process(false)
	carcass.load_save_data(data, true)
	_become_corpse()


## Filhote que acabou de nascer: já é do dono, com a barriga no teto da idade, e o segue.
func _adopt_newborn() -> void:
	var bond := BonusRules.BOND_BROODED if birth_data.get("brooded") == true else BonusRules.BOND_NEWBORN
	taming.adopt(String(birth_data.get("owner", "")), bond)
	food = get_food_capacity()
	_order = State.FOLLOW
	_enter(_order)


## Só dinos domados crescem. O corpo é refeito a cada 1% de tamanho, e a placa
## e o aviso mudam na virada de estágio.
func _process_growth(delta: float) -> void:
	if is_adult():
		if is_cared:
			is_cared = false
			_refresh_nameplate()
		return
	var before := get_growth_stage()
	var care := get_care_multiplier()
	if (care > 1.0) != is_cared:
		is_cared = care > 1.0
		_refresh_nameplate()
		_interaction.refresh()
	growth_age = minf(growth_age + delta * care, ADULT_SECONDS)
	_refresh_growth_body()
	if get_growth_stage() != before:
		_refresh_nameplate()
		_interaction.refresh()


## Quanto o crescimento acelera agora: o do cuidador (Parasauro) que atende este dino, ou 1.
## De barriga vazia não há cuidado (nem bônus, nem "+"): Parasauro sem comida não ajuda.
func get_care_multiplier() -> float:
	if food > 0.0 and caretaker != null and is_instance_valid(caretaker) and caretaker.holds(self):
		return caretaker.dino.species.care_growth_mult
	return 1.0


## Refaz o corpo se a escala mudou mais que SCALE_STEP, ou ao chegar em 100%.
func _refresh_growth_body() -> void:
	var difference := absf(get_growth_scale() - _shown_scale)
	if difference >= SCALE_STEP or (difference > 0.0 and is_adult()):
		_setup_body()
		# A bolsa cresce junto com o corpo.
		if bag != null:
			bag.refresh_capacity()


## Pinta o modelo da cor da espécie (model_tint) e da do atributo que mutou. Sem nenhuma, tira a cor.
func _apply_mutation_tint() -> void:
	if _model == null:
		return
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.get_parent().name == DinoHorns.NODE_NAME:
			continue
		for surface in part.mesh.get_surface_count():
			part.set_surface_override_material(surface, null)
			if genes.mutated_attr < 0 and species.model_tint == Color.WHITE:
				continue
			var base := part.get_active_material(surface) as BaseMaterial3D
			if base == null:
				continue
			var tint := species.model_tint
			if genes.mutated_attr >= 0:
				tint *= MUTATION_TINTS[genes.mutated_attr]
			part.set_surface_override_material(surface, _get_tinted_material(base, tint))


## Cópia de base na cor pedida, uma só para todos os dinos. Não pode morrer com o dino: liberar
## um modelo que é o único dono do material da superfície gera "Parameter material is null".
static func _get_tinted_material(base: BaseMaterial3D, tint: Color) -> BaseMaterial3D:
	var key := [base, tint]
	if not _tinted_materials.has(key):
		var tinted := base.duplicate() as BaseMaterial3D
		tinted.albedo_color *= tint
		_tinted_materials[key] = tinted
	return _tinted_materials[key]


## Quanto cabe na barriga agora: cresce com a idade até species.max_food no adulto. Sai da
## idade, que já vai pela rede e pelo save.
func get_food_capacity() -> float:
	return species.max_food * lerpf(BABY_FOOD_CAPACITY_FRACTION, 1.0, _get_age_fraction())


## Quantas vezes mais rápido que o adulto a barriga esvazia nesta idade.
func get_hunger_mult() -> float:
	return lerpf(BABY_HUNGER_MULT, 1.0, _get_age_fraction())


## Fração da vida máxima perdida por minuto sem comida nesta idade.
func get_starve_per_minute() -> float:
	return lerpf(BABY_STARVE_PER_MINUTE, species.starve_per_minute, pow(_get_age_fraction(), BABY_STARVE_CURVE))


## Quão cheia está a barriga em relação ao que cabe agora (0 a 1). É o que as regras usam
## (cura, cria, carcaça); a tela mostra em relação ao adulto.
func get_food_fraction() -> float:
	return minf(food / get_food_capacity(), 1.0)


func _get_age_fraction() -> float:
	return clampf(growth_age / ADULT_SECONDS, 0.0, 1.0)


## A barriga esvazia; perto de um comedouro, o dino come sozinho, e sem cocho come da própria
## bolsa (BagMeal). O filhote não come do cocho: come da bolsa e na mão. Sem comida, perde vida
## aos poucos até morrer.
func _process_hunger(delta: float) -> void:
	var rate := get_hunger_mult()
	if brooder != null and brooder.is_brooding():
		rate *= EggRules.BROOD_HUNGER_MULT
	food = clampf(food - species.max_food / species.food_seconds * rate * delta, 0.0, get_food_capacity())
	_feed_check_left -= delta
	if _feed_check_left <= 0.0:
		_feed_check_left = FEED_CHECK_SECONDS
		if can_eat_from_feeders():
			_eat_from_feeders()
		BagMeal.eat(self)
		_check_hunger_warning()
	if food <= 0.0:
		health.take_damage(health.max_health * get_starve_per_minute() / 60.0 * delta, null)


## Só no host: liga ou desliga o aviso de fome e conta ao dono quando a comida cai a
## HUNGRY_FRACTION e de novo quando zera, uma vez cada (como a sede do jogador). O
## filhote com Parasauro cuidando não avisa: quem o alimenta é o cuidador.
func _check_hunger_warning() -> void:
	var hungry := get_food_fraction() <= HUNGRY_FRACTION and not is_cared and not BagMeal.has_bag_food(self) \
			and not (can_eat_from_feeders() and BagMeal.has_feeder_food(self))
	is_hungry = hungry
	var level := 0
	if hungry:
		level = 2 if food <= 0.0 else 1
	if level <= _hunger_warned:
		_hunger_warned = level
		return
	# Sem o dono na partida, o aviso fica para quando ele voltar.
	var owner_player := taming.get_tamer()
	if owner_player == null:
		return
	_hunger_warned = level
	owner_player.send_activity(&"warn", "LOG_DINO_STARVING" if level == 2 else "LOG_DINO_HUNGRY", species.name_key)


## Este dino come de comedouro? Só o domado vivo, e o filhote não (come da bolsa ou na mão). Vale
## também no cliente (dono, vida e crescimento vêm pela rede): o ícone do cocho usa isto.
func can_eat_from_feeders() -> bool:
	return taming.is_tamed() and not health.is_dead() and get_growth_stage() != GrowthStage.BABY


func is_in_feed_range(spot: Vector3) -> bool:
	return spot.distance_to(global_position) <= FEED_RANGE


## Altura da placa sobre o dino, em metros (os ícones por cima partem dela).
func get_plate_height() -> float:
	return _nameplate.position.y


## O que este dino pega do comedouro: a dieta (na ordem da espécie) e, por último, a ração
## da mesma dieta. A ração fica fora de `diet_foods` para a tecla V não gastá-la na mão.
func get_feeder_foods() -> Array[ItemData]:
	var foods: Array[ItemData] = species.diet_foods.duplicate()
	for item: ItemData in Catalog.get_items():
		if species.is_own_ration(item):
			foods.append(item)
	return foods


## Come enquanto o item couber inteiro na barriga (BagMeal.fits) e houver comida da dieta
## por perto.
func _eat_from_feeders() -> void:
	var foods := get_feeder_foods()
	for feeder: Feeder in get_tree().get_nodes_in_group(Feeder.FEEDERS_GROUP):
		if not is_in_feed_range(feeder.global_position):
			continue
		while food < get_food_capacity():
			var fitting := foods.filter(func(food_item: ItemData) -> bool: return BagMeal.fits(self, food_item))
			var item := feeder.take_food(fitting)
			if item == null:
				break
			food = minf(food + item.food_value, get_food_capacity())


## Segundos entre uma unidade e outra no posto, já com o ganho da Aptidão.
func get_work_seconds() -> float:
	var points := genes.get_effective_points(DinoGenes.Attribute.APTITUDE)
	return species.work_seconds / (1.0 + minf(points * species.work_bonus_per_point, species.work_bonus_max))


## Trabalhando: circula em volta do posto (ninhal) e, a cada work_seconds, guarda
## uma unidade nele. Com o posto cheio, espera.
func _process_work(delta: float) -> void:
	if not is_instance_valid(_work_station):
		# Depois de carregar o mundo, procura o posto de novo.
		_work_station = find_work_station()
		if _work_station == null:
			_order = State.STAY
			_enter(_order)
			return
	_work_at_station(delta)


## Anda até um ponto do anel em volta do posto, fica ali um tempo e troca de
## ponto. O relógio da produção corre também enquanto ele anda.
func _work_at_station(delta: float) -> void:
	if _work_spot_left <= 0.0:
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(WORK_RING_MIN, WORK_RING_MAX)
		_work_spot = _work_station.global_position + Vector3(offset.x, 0.0, offset.y)
		_work_spot_left = randf_range(WORK_SPOT_MIN_SECONDS, WORK_SPOT_MAX_SECONDS)
	_work_spot_left -= delta
	var to_spot := _flat(_work_spot - global_position)
	if to_spot.length() > WORK_SPOT_TOLERANCE:
		_play("Walk")
		_move_towards(to_spot, species.walk_speed, delta)
	else:
		_stop()
		_play("Idle")
	if _work_station.is_full():
		return
	_work_left -= delta
	if _work_left <= 0.0:
		_work_left = get_work_seconds()
		_work_station.add_product(1)
		training.on_work()
