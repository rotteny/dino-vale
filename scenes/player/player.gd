class_name Player
extends CharacterBody3D
## Personagem do jogador: andar, correr e pular.
##
## O corpo em si nunca gira, só o nó Visual. Assim a câmera, que é filha do
## corpo, não é arrastada quando o personagem vira.
##
## No co-op, o nome do nó é o número do computador do jogador. Cada computador
## move o próprio personagem; vida, itens e montaria são de quem hospeda.

## Emitido só no computador de quem morreu.
signal died
## Só no host: o dono do jogador morto escolheu como renascer (o mundo decide e confere).
signal respawn_requested(kind: StringName)
## No computador do dono: o host recusou o pedido de renascer (chave do motivo).
signal respawn_refused(reason_key: String)
## Emitido no computador do dono quando o host manda um aviso para o log de atividades.
signal activity(kind: StringName, text_key: String, arg: String)
## Emitido no computador do dono quando ele usa uma estação de trabalho (E).
signal station_opened(station_id: StringName)
## O vigia (Parasauro) avisou de um selvagem: classe, ângulo e distância arredondada.
signal alerted(kind: int, bearing: int, distance: int)
## Um dino do jogador subiu de nível pelo treino (só no computador do dono).
signal dino_leveled_up(species_key: String, level: int, count: int)
## Um menu (inventário, tela do dino, serraria...) abriu ou fechou.
signal menu_toggled(open: bool)

const PLAYERS_GROUP: StringName = &"players"
## Distância máxima aceita por quem hospeda para interagir, em metros. Folgada,
## porque um dino grande é alcançado longe do centro dele.
const MAX_INTERACT_DISTANCE: float = 6.0
## Segundos sem levar golpe de dino ao entrar no mundo e ao renascer.
const SPAWN_PROTECTION_SECONDS: float = 5.0
## Segundos em que o cavaleiro fica virado para onde atirou.
const SHOT_HOLD: float = 0.5
## No host, para o jogador de um cliente: quanto esperar o aviso do dono depois de ver o pouso,
## e quanto um aviso adiantado espera o host ver o pouso.
const FALL_REPORT_WAIT_SECONDS: float = 0.5
const FALL_HINT_SECONDS: float = 1.0

@export_group("Movimento")
## Velocidades em metros por segundo. São fixas: não sobem de nível (GDD).
@export var walk_speed: float = 4.0
@export var sprint_speed: float = 7.0
@export var acceleration: float = 20.0
## Aceleração no ar: menor, para o pulo ter peso.
@export var air_acceleration: float = 8.0
## Rapidez com que o personagem vira para onde anda.
@export var turn_speed: float = 12.0
## Altura do pulo, em metros.
@export var jump_height: float = 1.1
## Quantas vezes a gravidade normal puxa o personagem na subida e na queda.
## Com 1.0 o pulo é realista, mas parece flutuar; cair mais rápido dá peso.
@export var rise_gravity_scale: float = 2.0
@export var fall_gravity_scale: float = 2.6

## Nome escolhido pelo jogador. Marca de quem é cada dino.
var player_name: String = ""
## Falso no servidor dedicado: ninguém vê o boneco ali, então ele não é carregado nem animado.
var show_avatar: bool = true
## Modelo do boneco (masculino ou feminino). Vem de quem hospeda no spawn; valor
## desconhecido vira o padrão.
var gender: StringName = PlayerAppearance.DEFAULT:
	set(value):
		gender = PlayerAppearance.sanitize(value)
## Posição e direção enviadas pelo dono deste personagem aos outros.
var net_position: Vector3
var net_yaw: float = 0.0
## Se o corpo está no chão. Serve só para animar o boneco nos outros computadores.
var net_grounded: bool = true
## Quantos teleportes o dono já recebeu. Posições enviadas antes do último
## teleporte chegam atrasadas e são ignoradas, senão puxariam o corpo de volta.
var net_teleports: int = 0
## Vigor e cansaço do dono, para quem hospeda decidir o escudo (o Vigor é calculado no
## computador do dono). Só quem hospeda confia nisto, e só para o escudo.
var net_stamina: float = 100.0
var net_exhausted: bool = false
## O dono está mirando em primeira pessoa. Serve só para o boneco dos outros.
var net_aiming: bool = false
var _teleports: int = 0
## Quanto falta da proteção ao nascer (só conta em quem hospeda).
var _protection_left: float = 0.0
## Quanto falta sem dano de queda (só conta em quem hospeda).
var _fall_grace_left: float = 0.0
## Passagem entre dinos pequenos (ver DinoSqueeze).
var _squeeze: DinoSqueeze
## Queda livre do corpo (só no dono, que é quem o move).
var _fall := FallTracker.new()
## Só no host, para o jogador de um cliente: a queda que o host mesmo mede.
var _remote_fall := RemoteFallEstimator.new()
## Altura vista pelo host à espera do aviso do dono, e o aviso à espera do host.
var _seen_height: float = 0.0
## Falso se o host não viu a queda por inteiro: aí a altura vista só limita o aviso do dono.
var _seen_certain: bool = true
var _seen_left: float = 0.0
var _hint_height: float = 0.0
var _hint_left: float = 0.0
## Depois de um tiro montado: por quanto tempo e para que lado o boneco ainda aponta.
var _shot_left: float = 0.0
var _shot_yaw: float = 0.0
## Verdadeiro com o menu do Tab aberto: o mouse fica livre e o jogador não age no mundo.
var _menu_open: bool = false
## Se a última leitura da vida era de morto (para o mouse mudar só na virada).
var _was_dead: bool = false
## Números de dano e sangue: só existe no computador do dono.
var _hit_effects: HitEffects
var _effect_window_start: int = 0
var _effects_sent: int = 0

@onready var stamina: Stamina = $Stamina
@onready var inventory: Inventory = $Inventory
@onready var interactor: Interactor = $Interactor
@onready var builder: Builder = $Builder
@onready var health: Health = $Health
@onready var crafter: Crafter = $Crafter
@onready var bow_shooter: BowShooter = $BowShooter
@onready var rider: Rider = $Rider
@onready var whistle: Whistle = $Whistle
@onready var melee_attack: MeleeAttack = $MeleeAttack
@onready var hotbar: Hotbar = $Hotbar
@onready var equipment: Equipment = $Equipment
@onready var stance: Stance = $Stance
@onready var dismantler: Dismantler = $Dismantler
@onready var progress: PlayerProgress = $Progress
@onready var needs: PlayerNeeds = $Needs
@onready var first_steps: FirstSteps = $FirstSteps
@onready var narcotic_applier: NarcoticApplier = $NarcoticApplier
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _visual: Node3D = $Visual
@onready var _avatar: PlayerAvatar = $Visual/Avatar
@onready var _name_label: Label3D = $NameLabel
@onready var _state_sync: MultiplayerSynchronizer = $StateSync


## O jogador deste computador, ou null num servidor dedicado.
static func get_local(tree: SceneTree) -> Player:
	for player: Player in tree.get_nodes_in_group(PLAYERS_GROUP):
		if player.is_multiplayer_authority():
			return player
	return null


## O jogador com este nome, ou null se ele não estiver na partida.
static func find_by_name(tree: SceneTree, wanted: String) -> Player:
	for player: Player in tree.get_nodes_in_group(PLAYERS_GROUP):
		if player.player_name == wanted:
			return player
	return null


## Antes do _ready dos filhos, que já perguntam quem manda neste personagem.
func _enter_tree() -> void:
	set_multiplayer_authority(maxi(String(name).to_int(), 1))
	for node: Node in [$Health, $Inventory, $StateSync, $Progress, $Needs, $FirstSteps]:
		node.set_multiplayer_authority(1)


func _ready() -> void:
	if multiplayer.is_server():
		start_spawn_protection()
		_fall_grace_left = FallRules.GRACE_SECONDS
	add_to_group(Dino.BEINGS_GROUP)
	add_to_group(PLAYERS_GROUP)
	_squeeze = DinoSqueeze.new()
	_squeeze.setup(self, ($CollisionShape3D.shape as CapsuleShape3D).radius)
	add_child(_squeeze)
	health.caps_dino_hits = true
	health.changed.connect(_on_health_for_cursor)
	health.struck.connect(HitEffects.report.bind(self))
	if is_multiplayer_authority():
		_hit_effects = HitEffects.new()
		add_child(_hit_effects)
	health.damaged.connect(_report_hurt)
	health.fatal_hit.connect(_report_hurt)
	net_position = global_position
	_name_label.text = player_name
	_name_label.visible = not is_multiplayer_authority()
	_state_sync.delta_synchronized.connect(health.notify_changed)
	melee_attack.swung.connect(_avatar.play_swing)
	# O boneco guarda a vida de agora como base: só uma queda a partir daqui é um golpe sofrido.
	_avatar.on_health_changed(health.get_health(), health.max_health)
	health.changed.connect(_avatar.on_health_changed)
	hotbar.equipped_changed.connect(_refresh_held_tool)
	rider.mounted.connect(stance.release.unbind(1))
	rider.dismounted.connect(stance.release)
	bow_shooter.shot.connect(_on_shot)
	equipment.changed.connect(_refresh_gear)
	_avatar.set_enabled(show_avatar)
	_camera_rig.arm_close_changed.connect(_on_camera_close_changed)
	_camera_rig.first_person_changed.connect(_on_first_person_changed)
	_avatar.set_gender(gender)
	_refresh_held_tool()
	_refresh_gear()


func _physics_process(delta: float) -> void:
	tick_spawn_protection(delta)
	_fall_grace_left -= delta
	if multiplayer.is_server() and not is_multiplayer_authority():
		_judge_remote_fall(delta)
	_simulate(delta)
	_avatar.tick(delta)


## Só no host: ao entrar no mundo e ao renascer, golpes de dino não valem por uns segundos.
func start_spawn_protection() -> void:
	_protection_left = SPAWN_PROTECTION_SECONDS
	health.immune_to_dinos = true


## Acaba antes da hora: quem ataca perde a proteção.
func end_spawn_protection() -> void:
	_protection_left = 0.0
	health.immune_to_dinos = false


func tick_spawn_protection(delta: float) -> void:
	if _protection_left <= 0.0:
		return
	_protection_left -= delta
	if _protection_left <= 0.0:
		end_spawn_protection()


func is_spawn_protected() -> bool:
	return _protection_left > 0.0


## Move o corpo: o dono lê os comandos, os outros seguem a posição que chega pela rede.
func _simulate(delta: float) -> void:
	rider.catch_up()
	_shot_left = maxf(_shot_left - delta, 0.0)
	if rider.is_mounted():
		rider.follow_mount()
		_turn_rider()
	if not is_multiplayer_authority():
		_avatar.set_aiming_pose(net_aiming)
		if not rider.is_mounted() and net_teleports == _teleports:
			NetMotion.follow_position(self, net_position, delta)
			NetMotion.follow_yaw(_visual, net_yaw, delta)
		return
	# Com o menu aberto o analógico e as setas navegam pelos botões, então o corpo fica parado.
	var input := Vector2.ZERO if _menu_open or is_dead() else Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var direction := _camera_rig.get_move_direction(input)
	if rider.is_mounted():
		stamina.update_stamina(false, delta)
		# Mirando se anda, mas não se corre, como a pé.
		rider.drive(direction, Input.is_action_pressed("sprint") and not _menu_open and not is_aiming())
	else:
		_process_on_foot(direction, delta)
	net_position = global_position
	net_yaw = _visual.rotation.y
	net_teleports = _teleports
	net_grounded = is_on_floor()
	net_stamina = stamina.get_stamina()
	net_exhausted = not stamina.can_sprint()


func _process_on_foot(direction: Vector3, delta: float) -> void:
	# Regra do autor (peso): pesado (80%) não corre nem pula; cheio (100%) não anda.
	var band := inventory.get_load_band()
	if not CarryRules.can_walk(band):
		direction = Vector3.ZERO
	# Com o escudo erguido não se corre, e o Vigor escorre devagar com a regeneração parada.
	var is_guarding := equipment.is_blocking
	var is_sprinting := _wants_to_sprint(direction) and CarryRules.can_run(band) and stamina.can_sprint() and not is_guarding and not is_aiming()
	# Morto, o Vigor não corre nem se regenera.
	if not is_dead():
		stamina.update_stamina(is_sprinting, delta, is_guarding)
	_apply_vertical_motion(delta, CarryRules.can_jump(band))
	_apply_horizontal_motion(direction, sprint_speed if is_sprinting else walk_speed, delta)
	# Com o escudo erguido (ou mirando) o corpo olha para onde a câmera olha.
	_face_direction(_get_view_direction() if is_guarding or is_aiming() else direction, delta)
	move_and_slide()
	_squeeze.tick(direction, delta)
	# O corpo é movido pelo dono, então só ele sente o pouso; quem hospeda decide o dano.
	var impact := _fall.step(self, get_gravity().length() * fall_gravity_scale, delta)
	if is_on_floor():
		rider.end_air_fall()
	if FallRules.get_player_fraction(_get_fall_height(impact)) > 0.0:
		_report_fall.rpc_id(1, impact)


func _get_fall_height(impact_speed: float) -> float:
	return FallRules.get_height(impact_speed, get_gravity().length() * fall_gravity_scale)


## No host: o dono pousou com esta velocidade vertical. Dado de cliente: valor inválido não faz
## nada. De um cliente é só uma dica, limitada ao que o host viu (ver _judge_remote_fall).
## Montado, quem conta é o pouso do dino.
@rpc("authority", "call_local", "reliable")
func _report_fall(impact_speed: float) -> void:
	if not multiplayer.is_server() or rider.is_mounted() or not can_take_fall_damage():
		return
	var height := _get_fall_height(impact_speed)
	if is_multiplayer_authority():
		FallRules.apply(self, FallRules.get_player_fraction(height))
	elif height > 0.0:
		_hint_height = height
		_hint_left = FALL_HINT_SECONDS
		if _seen_left > 0.0:
			_resolve_remote_fall()


## Só no host: mede a queda do jogador de um cliente pelas posições que chegam. Ao ver o pouso,
## espera um pouco o aviso do dono (mais exato); sem ele, vale o que o host viu.
func _judge_remote_fall(delta: float) -> void:
	_hint_left -= delta
	if _seen_left > 0.0:
		_seen_left -= delta
		if _seen_left <= 0.0:
			_resolve_remote_fall()
	if rider.is_mounted() or is_dead():
		clear_fall()
		return
	# Posição de antes do último teleporte: chegou atrasada.
	if net_teleports != _teleports:
		return
	var height := _remote_fall.step(self, net_position, get_gravity().length() * fall_gravity_scale)
	if _remote_fall.is_supported():
		rider.end_air_fall()
	if height <= 0.0:
		return
	if _seen_left > 0.0:
		_resolve_remote_fall()
	_seen_height = height
	_seen_certain = _remote_fall.is_certain()
	_seen_left = FALL_REPORT_WAIT_SECONDS if _seen_certain else FALL_HINT_SECONDS
	if _hint_left > 0.0:
		_resolve_remote_fall()


func _resolve_remote_fall() -> void:
	var hint := _hint_height if _hint_left > 0.0 else 0.0
	var floor_height := _seen_height if _seen_certain else 0.0
	var height := clampf(hint, floor_height, _seen_height + FallRules.REPORT_TOLERANCE)
	_seen_height = 0.0
	_seen_left = 0.0
	_hint_left = 0.0
	if not rider.is_mounted() and can_take_fall_damage():
		FallRules.apply(self, FallRules.get_player_fraction(height))


## Esquece a queda em andamento (teleporte, sela, morte).
func clear_fall() -> void:
	_fall.reset()
	_remote_fall.reset()
	_seen_height = 0.0
	_seen_left = 0.0
	_hint_left = 0.0


## Só no host: o dono saltou da sela no ar, depois de já ter caído desde `peak_y`.
func watch_fall_from(peak_y: float, dino: Dino) -> void:
	_remote_fall.seed(peak_y, net_position, dino.get_rid())


## No dono: saltou da sela no ar. Sai para o lado sem perder a queda e segue com a velocidade
## que a montaria tinha.
func fall_from_saddle(fall_velocity: Vector3, peak_y: float, aside: Vector3) -> void:
	if not test_move(global_transform, aside):
		global_position += aside
	net_position = global_position
	velocity = Vector3(fall_velocity.x, minf(fall_velocity.y, 0.0), fall_velocity.z)
	var gravity := get_gravity().length() * fall_gravity_scale
	var speed := -velocity.y
	_fall.seed(speed, peak_y - global_position.y - FallRules.get_height(speed, gravity))


## Só no host: fora da carência de teleporte e da proteção ao nascer.
func can_take_fall_damage() -> bool:
	return _fall_grace_left <= 0.0 and not is_spawn_protected()


## Na sela o boneco olha para a frente do dino; mirando ou logo depois de um tiro, para o
## alvo. Vale em todos os computadores (os outros recebem a mira por `net_yaw`).
func _turn_rider() -> void:
	var wanted: float
	if _shot_left > 0.0:
		wanted = _shot_yaw
	elif is_multiplayer_authority() and is_aiming():
		var view := _get_view_direction()
		wanted = atan2(-view.x, -view.z)
	elif not is_multiplayer_authority() and net_aiming:
		wanted = net_yaw
	else:
		return
	_visual.rotation.y = rider.limit_yaw(wanted)


## Uma flecha saiu deste jogador (avisado por quem hospeda).
func _on_shot(direction: Vector3) -> void:
	_shot_left = SHOT_HOLD
	_shot_yaw = atan2(-direction.x, -direction.z)
	_avatar.play_shot()


## O boneco some da vista do dono quando a câmera está dentro dele (colada por uma parede, num
## abrigo). Em primeira pessoa só o corpo some: a arma continua na mão, à frente da câmera.
func _on_camera_close_changed(_is_close: bool) -> void:
	_refresh_avatar_visibility()


func _on_first_person_changed(_on: bool) -> void:
	_refresh_avatar_visibility()


func _refresh_avatar_visibility() -> void:
	var first_person := _camera_rig.is_first_person()
	_avatar.visible = show_avatar and (first_person or not _camera_rig.is_close())
	_avatar.set_body_hidden(first_person or _camera_rig.is_close())


## Entra ou sai da mira em primeira pessoa (quem chama é a Stance, só no dono). Mirando se
## anda, mas não se corre.
func set_aiming(on: bool) -> void:
	net_aiming = on
	_camera_rig.set_first_person(on)
	_avatar.set_aiming_pose(on)


func is_aiming() -> bool:
	return stance.is_aiming()


## Coloca o jogador num lugar, sem deslizar até lá.
func place_at(to: Vector3) -> void:
	velocity = Vector3.ZERO
	_fall.reset()
	global_position = to
	net_position = to


## O menu abriu ou fechou. Aberto, o mouse fica livre e os comandos do mundo
## (golpe, disparo, interagir, pular, montar) ficam parados.
func set_menu_open(open: bool) -> void:
	_menu_open = open
	_update_cursor()
	menu_toggled.emit(open)


func is_menu_open() -> bool:
	return _menu_open


## Morto: fica caído até escolher como renascer. A vida zerada chega a todos pela rede.
func is_dead() -> bool:
	return health.is_dead()


## O mouse fica livre com um menu aberto e também enquanto o jogador está morto.
func _update_cursor() -> void:
	# Ao sair do jogo, o jogador deixa a árvore antes dos dinos, e a tela do dino ainda fecha.
	if is_inside_tree() and is_multiplayer_authority():
		_camera_rig.set_cursor_free(_menu_open or is_dead())


## O jogador apanhou de um dino: os defensores dele por perto entram na briga (só no host).
func _report_hurt(source: Node3D) -> void:
	Defender.report_hurt(self, source)


func _on_health_for_cursor(_current: float, _maximum: float) -> void:
	var dead := is_dead()
	if dead != _was_dead:
		_was_dead = dead
		_update_cursor()


## Menu aberto, posicionando uma construção ou morto: os comandos do mundo não valem.
func is_ui_busy() -> bool:
	return _menu_open or builder.is_input_locked() or is_dead()


## O primeiro corpo que a mira acerta nas camadas pedidas (vazio se nenhum).
func get_aim_hit(mask: int, max_distance: float, with_areas: bool = false) -> Dictionary:
	return _camera_rig.get_aim_hit(mask, max_distance, with_areas)


## Ponto do mundo para onde a mira aponta.
func get_aim_point(area_mask: int = 0) -> Vector3:
	# Montado, a mira atravessa a própria montaria (a flecha também).
	var exclude: Array[RID] = []
	if rider.is_mounted():
		exclude.append(rider.get_mount().get_rid())
		var area := rider.get_mount().get_node_or_null(DinoHurtbox.NODE_NAME) as Area3D
		if area != null:
			exclude.append(area.get_rid())
	return _camera_rig.get_aim_point(60.0, exclude, area_mask)


func is_near(node: Node3D) -> bool:
	return global_position.distance_to(node.global_position) <= MAX_INTERACT_DISTANCE


## Só em quem hospeda: leva o jogador a um lugar em todos os computadores.
func move_to(to: Vector3) -> void:
	clear_fall()
	_teleports += 1
	_fall_grace_left = FallRules.GRACE_SECONDS
	_teleport.rpc(to, _teleports)


## Só quem hospeda (sempre o número 1) pode mandar estas duas.
@rpc("any_peer", "call_local", "reliable")
func _teleport(to: Vector3, count: int) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_teleports = count
		place_at(to)



## Só no host: avisa o dono que o jogador morreu (a tela de morte abre pelo estado da vida;
## isto solta a mira, o escudo e mostra o aviso). Dono que já saiu da partida: nada a avisar.
func send_death() -> void:
	var owner_id := get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id() or owner_id in multiplayer.get_peers():
		show_death.rpc_id(owner_id)


@rpc("any_peer", "call_local", "reliable")
func show_death() -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		died.emit()


## No dono: pede para renascer neste tipo de ponto (saco de dormir, lugar aleatório...).
## Quem hospeda confere tudo: só o próprio dono, só se está morto, só tipos conhecidos.
func request_respawn(kind: StringName) -> void:
	_request_respawn.rpc_id(1, String(kind))


@rpc("authority", "call_local", "reliable")
func _request_respawn(kind: String) -> void:
	if not multiplayer.is_server() or not is_dead() or is_queued_for_deletion():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != get_multiplayer_authority():
		return
	if kind.length() > 24 or not RespawnRules.is_known_kind(StringName(kind)):
		push_warning("Renascer: tipo inválido descartado")
		return
	respawn_requested.emit(StringName(kind))


## Só no host: o mundo recusou o pedido; o dono recebe o motivo e a tela continua aberta.
func refuse_respawn(reason_key: String) -> void:
	var owner_id := get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id() or owner_id in multiplayer.get_peers():
		_receive_respawn_refused.rpc_id(owner_id, reason_key)


@rpc("any_peer", "call_local", "reliable")
func _receive_respawn_refused(reason_key: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1] and reason_key.begins_with("DEATH_"):
		respawn_refused.emit(reason_key)


## Só no host: revive o jogador num lugar, com vida e Vigor cheios.
func revive_at(spot: Vector3) -> void:
	health.reset(health.max_health)
	start_spawn_protection()
	needs.reset_for_respawn()
	_receive_revive.rpc()
	move_to(spot)


@rpc("any_peer", "call_local", "reliable")
func _receive_revive() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if is_multiplayer_authority():
		stamina.reset(stamina.max_stamina)


## Só em quem hospeda: quadro de física a partir do qual este dono pode receber outro aviso de
## base atacada, e as bases já avisadas (ponto -> quadro em que o silêncio acaba).
var next_base_alert_frame: int = 0
var warned_bases: Dictionary[Vector3, int] = {}


## Só em quem hospeda: avisa o dono do jogador de algo para o log de atividades.
## `text_key` é uma chave de texts.csv; `arg` entra em {name} (um nome, por exemplo).
func send_activity(kind: StringName, text_key: String, arg: String = "") -> void:
	var owner_id := get_multiplayer_authority()
	# Dono que já saiu da partida: nada a avisar.
	if owner_id == multiplayer.get_unique_id() or owner_id in multiplayer.get_peers():
		log_activity.rpc_id(owner_id, kind, text_key, arg)


## Só em quem hospeda: manda abrir o painel da estação no computador do dono.
func send_station_opened(station_id: StringName) -> void:
	var owner_id := get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id() or owner_id in multiplayer.get_peers():
		open_station.rpc_id(owner_id, station_id)


@rpc("any_peer", "call_local", "reliable")
func log_activity(kind: StringName, text_key: String, arg: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1] and text_key.begins_with("LOG_"):
		activity.emit(kind, text_key, arg.left(60))


## Só em quem hospeda: manda o aviso do vigia ao dono do jogador. Leva só a classe
## (AlertRules.Kind), o ângulo e a distância arredondada; nunca espécie, sexo ou nível.
func send_alert(kind: int, bearing: int, distance: int) -> void:
	var owner_id := get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id() or owner_id in multiplayer.get_peers():
		receive_alert.rpc_id(owner_id, kind, bearing, distance)


@rpc("any_peer", "call_local", "reliable")
func receive_alert(kind: int, bearing: int, distance: int) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1] and AlertRules.is_valid(kind, bearing, distance):
		alerted.emit(kind, bearing, distance)


## Só em quem hospeda: manda ao dono do jogador o efeito de um golpe que aconteceu perto dele.
## Numa briga enorme, o que passa do teto por segundo é descartado, menos os golpes dele mesmo.
func send_hit_effect(point: Vector3, amount: float, kind: int, key: int, own: bool, sound: int = -1) -> void:
	var owner_id := get_multiplayer_authority()
	# Não confiável: quem está entrando ainda não tem este nó (ver ReadyPeers).
	if not ReadyPeers.can_receive(self, owner_id):
		return
	var frame := Engine.get_physics_frames()
	if frame - _effect_window_start >= Engine.physics_ticks_per_second:
		_effect_window_start = frame
		_effects_sent = 0
	if _effects_sent >= HitEffects.MAX_PER_SECOND and not own:
		return
	_effects_sent += 1
	receive_hit_effect.rpc_id(owner_id, point, amount, kind, key, sound)


## Só efeito: perder um pacote não muda nada, por isso não é confiável.
@rpc("any_peer", "call_local", "unreliable")
func receive_hit_effect(point: Vector3, amount: float, kind: int, key: int, sound: int = -1) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1] or _hit_effects == null:
		return
	if DamageRules.is_valid(point, amount, kind):
		_hit_effects.show_hit(point, amount, kind, key, sound)


## Só em quem hospeda: avisa o dono que um dos dinos dele subiu de nível. Leva só a chave do nome
## da espécie, o nível novo e quantos níveis subiram juntos.
func send_dino_level_up(species_key: String, level: int, count: int) -> void:
	var owner_id := get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id() or owner_id in multiplayer.get_peers():
		receive_dino_level_up.rpc_id(owner_id, species_key, level, count)


@rpc("any_peer", "call_local", "reliable")
func receive_dino_level_up(species_key: String, level: int, count: int) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if not species_key.begins_with("SPECIES_") or species_key.length() > 40:
		return
	if level < 1 or level > DinoGenes.MAX_LEVEL or count < 1 or count >= DinoGenes.MAX_LEVEL:
		return
	dino_leveled_up.emit(species_key, level, count)


@rpc("any_peer", "call_local", "reliable")
func open_station(station_id: StringName) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		station_opened.emit(station_id)


## Há uma estação de trabalho deste tipo (bancada...) ao alcance do jogador?
func is_near_station(station_id: StringName) -> bool:
	return CraftingStation.is_in_reach(get_tree(), station_id, global_position)


## Direção para onde o personagem está olhando.
func get_facing() -> Vector3:
	return -_visual.global_basis.z


## Vira o personagem na hora para uma direção, como ao mirar.
func face(direction: Vector3) -> void:
	_visual.rotation.y = atan2(-direction.x, -direction.z)


func set_camera_distance(distance: float, mounted: bool = false) -> void:
	_camera_rig.set_distance(distance, mounted)


## Direção de um ponto do corpo até onde a mira do arco aponta.
func get_aim_direction(from: Vector3) -> Vector3:
	var to_aim := get_aim_point(Dino.HURTBOX_LAYER) - from
	# Alvo colado no corpo daria uma direção torta; usa a da câmera.
	return to_aim.normalized() if to_aim.length() > 1.0 else _camera_rig.get_forward()


func _wants_to_sprint(direction: Vector3) -> bool:
	return Input.is_action_pressed("sprint") and not _menu_open and is_on_floor() and not direction.is_zero_approx()


func _apply_vertical_motion(delta: float, can_jump: bool = true) -> void:
	if not is_on_floor():
		var gravity_scale := rise_gravity_scale if velocity.y > 0.0 else fall_gravity_scale
		velocity += get_gravity() * gravity_scale * delta
	elif can_jump and Input.is_action_just_pressed("jump") and not is_ui_busy():
		# Velocidade inicial necessária para alcançar jump_height: v = raiz(2 * g * h).
		var gravity := get_gravity().length() * rise_gravity_scale
		velocity.y = sqrt(2.0 * gravity * jump_height)


func _apply_horizontal_motion(direction: Vector3, speed: float, delta: float) -> void:
	var rate := acceleration
	if not is_on_floor():
		rate = air_acceleration
		# Pular correndo mantém o embalo, em vez de frear para a velocidade de andar.
		speed = maxf(speed, Vector2(velocity.x, velocity.z).length())
	var target := direction * speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _face_direction(direction: Vector3, delta: float) -> void:
	if direction.is_zero_approx():
		return
	# Na Godot, a "frente" de um nó é o eixo -Z.
	var target_angle := atan2(-direction.x, -direction.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, 1.0 - exp(-turn_speed * delta))


## O que o save guarda de um jogador, pelo nome dele.
func get_save_data() -> Dictionary:
	return {
		"position": SaveGame.from_vector(global_position),
		"health": health.get_health(),
		"inventory": inventory.get_save_data(),
		"inventory_slots": inventory.get_slot_save_data(),
		"eggs": inventory.get_egg_save_data(),
		"hotbar": hotbar.get_save_data(),
		"equipment": equipment.get_save_data(),
		"progress": progress.get_save_data(),
		"needs": needs.get_save_data(),
		"first_steps": first_steps.get_save_data(),
		"first_steps_version": first_steps.get_config().get_version(),
	}


## Põe na mão do boneco a ferramenta equipada; sem ferramenta, a mão fica livre.
## Roda em todos os computadores, então os outros jogadores também veem.
func _refresh_held_tool() -> void:
	var item := Catalog.find_item(hotbar.equipped_id) if hotbar.equipped_id != &"" else null
	_avatar.set_held_item(item)


## Põe no boneco a roupa e o escudo do Equipment. Roda em todos os computadores.
func _refresh_gear() -> void:
	_avatar.set_worn(
		equipment.get_in_slot(EquipmentRules.Slot.CHEST),
		equipment.get_in_slot(EquipmentRules.Slot.LEGS),
		equipment.get_in_slot(EquipmentRules.Slot.FEET),
	)
	_avatar.set_shield(equipment.get_shield(), equipment.is_blocking, equipment.is_shield_suspended())


## Para onde a câmera olha, no plano do chão.
func _get_view_direction() -> Vector3:
	var forward := _camera_rig.get_forward()
	forward.y = 0.0
	return forward.normalized() if forward.length() > 0.001 else Vector3.ZERO
