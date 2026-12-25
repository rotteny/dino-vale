class_name Builder
extends Node3D
## Instala construções a partir de kits: fogueira, comedouro, serraria, ninhal e panela.
##
## Fluxo: criar e instalar são coisas separadas. A receita (menu do Tab) só gera um
## kit no inventário. Para instalar, o jogador escolhe o kit (botão do Tab, clique direito no slot ou a barra rápida 1 a 9), entra no
## "modo de posicionamento" e vê uma prévia translúcida que segue a mira:
## verde onde cabe, vermelha onde não cabe. Roda do mouse, Q e E giram a prévia;
## clique confirma; botão direito ou Esc cancela.
##
## A instalação é em sequência: confirmar não sai do modo. Ele continua com o mesmo item,
## giro e altura enquanto houver cópia, e sai sozinho quando a última for gasta.
## A recusa de quem hospeda não gasta nada, então o modo continua.
##
## Quem começa pela tela de uma bancada leva a referência dela: as cópias contam da mochila e
## dela, e cada colocação gasta primeiro a mochila. Longe da bancada (ou sem ela), só a mochila.
##
## O dono do jogador confere antes, para avisar na hora, e pede. Quem hospeda
## confere de novo (espaço, distância e se há o kit), gasta 1 kit e avisa o mundo,
## que coloca a construção.

## `depth`: só o piso (quanto o corpo desce abaixo do topo); 0 nas outras construções.
## `shape`: o andar (`level`) e, na escada, `run`, `rise` e `landing`; vazio no térreo comum.
signal structure_built(scene: PackedScene, at: Vector3, yaw: float, depth: float, shape: Dictionary)
## Quem hospeda melhorou uma peça no lugar: o mundo tira a velha e põe a nova com a mesma
## posição, giro, dono e estado. Tudo no mesmo passo.
signal structure_replaced(scene: PackedScene, previous: Structure)
## Quem hospeda tirou um ovo do inventário: o mundo o cria no chão. `egg` leva "position".
signal egg_placed(egg: Dictionary)
## A altura da fundação mudou na roda do mouse (metros acima do ponto mais alto do chão).
signal rise_changed(rise: float)
## Emitido quando não deu para construir, com a chave do texto do motivo.
signal build_failed(reason_key: String)
## O modo de posicionamento começou ou terminou (cancelou ou acabaram as cópias).
signal placement_started(kit: ItemData)
signal placement_ended
## Uma sequência de instalação gastou a última cópia (o modo já vai terminar).
signal placement_exhausted
## Mudou quantas cópias dá para instalar agora (mochila, bancada ou distância até ela).
signal copies_changed

## Camada de física "world".
const WORLD_MASK: int = 1
const EGG_SCENE_PATH: String = "res://scenes/mundo/fertile_egg.tscn"
## Raio livre em volta de um ovo: pequeno, para dar para encostá-lo na fogueira.
const EGG_CLEARANCE: float = 0.25
## Camadas "world", "dino" e "structure": o que impede uma construção.
const OBSTACLE_MASK: int = 41
## Camadas "world" e "structure": onde um kit pode pousar (o piso de palha vale como chão).
const GROUND_MASK: int = 161
## Quanto cada passo de rotação gira a construção, em graus.
const ROTATE_STEP_DEGREES: float = 15.0
## Passo de giro das peças da grade (piso, parede, porta e teto).
const GRID_ROTATE_STEP_DEGREES: float = 90.0
## Distância máxima, em metros, entre o jogador e o ponto que ele pede para construir.
## Folgada em relação a placement_max_distance por causa do atraso da rede.
const MAX_REQUEST_DISTANCE: float = 7.0
## Um caminho de nó maior que isto não é de bancada nenhuma.
const MAX_PATH_LENGTH: int = 200
## Tempo, em ms, em que o jogador ainda é considerado "ocupado" depois de sair do
## modo. Sem isso, o A do controle que confirma também faria o personagem pular.
const AFTERGLOW_MSEC: int = 200

const GHOST_OK_COLOR := Color(0.2, 0.9, 0.3, 0.45)
const GHOST_BLOCKED_COLOR := Color(0.95, 0.2, 0.15, 0.45)
## Prévia de melhoria: a peça nova vai substituir a que já está lá.
const GHOST_REPLACE_COLOR := Color(1.0, 0.55, 0.0, 0.55)
## A prévia de melhoria fica um pouco maior que a peça velha, para não brigar com ela na tela.
const GHOST_REPLACE_SCALE: float = 1.04
## Anel de alcance da prévia (segue o verde/vermelho) e das construções que já existem.
const RING_OK_COLOR := Color(0.2, 0.9, 0.3, 0.55)
const RING_BLOCKED_COLOR := Color(0.95, 0.2, 0.15, 0.55)
const RING_BUILT_COLOR := Color(0.85, 0.95, 0.85, 0.3)
## Altura do rótulo sobre a prévia; no andar de cima fica no meio da peça, para caber na tela.
const GHOST_LABEL_HEIGHT: float = 3.0
const GHOST_LABEL_UPPER_HEIGHT: float = 1.2

@export var player: Player
## Distância mínima e máxima do jogador até a prévia, em metros.
@export var placement_min_distance: float = 1.2
@export var placement_max_distance: float = 4.0
## Raio livre necessário em volta da construção.
@export var clearance: float = 0.5

## Kit que está sendo posicionado, ou null fora do modo.
var _placing: ItemData
## Giro da prévia em graus, de 0 a 360.
var _yaw_degrees: float = 0.0
## Estado da última conferência: se cabe e onde fica o chão.
var _placement_ok: bool = false
var _placement_ground: Vector3 = Vector3.ZERO
## O ponto que vai no pedido ao host (veja Placement.request_spot).
var _placement_request: Vector3 = Vector3.ZERO
## Chave do motivo da recusa na última conferência (vazio quando cabe).
var _placement_reason: String = ""
## Giro encaixado da peça da grade, em radianos.
var _placement_yaw: float = 0.0
var _placement_depth: float = 0.0
## Altura escolhida para o primeiro piso (a roda do mouse). Vem da última escolha da sessão.
var _rise: float = StructureRules.last_rise
## Profundidade da malha que a prévia do piso mostra agora.
var _ghost_depth: float = -1.0
var _ghost_floor_mesh: MeshInstance3D
## A malha e a forma (percurso e altura) que a prévia da escada mostra agora.
var _ghost_stair_mesh: MeshInstance3D
var _ghost_stair_key: String = ""
var _ghost_wall_mesh: MeshInstance3D
var _ghost_wall_source: Mesh
var _ghost: Node3D
var _ghost_material: StandardMaterial3D
## Anel de alcance da prévia e os das construções iguais já instaladas (vazio sem alcance).
var _range_ring: RangeRing
var _built_rings: Array[RangeRing] = []
## Ícones e anéis de alcance sobre os dinos; só no jogador deste computador.
var _range_marks: RangeMarks
## Rótulo 3D sobre a prévia: "Substituir por madeira" ou o motivo de não poder.
var _ghost_label: Label3D
## Barra de temperatura sobre a prévia de um ovo, e o calor desenhado nela.
var _ghost_heat: Sprite3D
var _ghost_heat_value: float = NAN
## A prévia está sobre uma peça que será melhorada?
var _placement_replaces: bool = false
var _ended_msec: int = -AFTERGLOW_MSEC
## Maior número de cópias visto neste modo: só uma sequência avisa que acabou.
var _most_copies: int = 0
var _copies: int = 0
## Bancada de onde o modo começou (null se não foi por uma). Pode ser removida no meio.
var _source: CraftingStation


func _ready() -> void:
	if not is_multiplayer_authority():
		set_process_input(false)
		set_process_unhandled_input(false)
	else:
		_range_marks = RangeMarks.new()
		_range_marks.builder = self
		add_child(_range_marks)
	# A prévia só precisa ser atualizada durante o modo de posicionamento.
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	_refresh_built_rings()
	update_placement()
	# Andar para longe ou para perto da bancada muda a contagem.
	_update_copies()


func _exit_tree() -> void:
	_clear_ghost()


## Durante o posicionamento, ele usa _input (que roda antes de tudo) para
## "engolir" o clique, o Esc e as teclas de giro: assim o clique que confirma
## não vira golpe, nem o Esc solta o mouse.
func _input(event: InputEvent) -> void:
	if not is_placing():
		return
	if event.is_action_pressed("build_confirm"):
		confirm_placement()
	elif event.is_action_pressed("build_cancel"):
		cancel_placement()
	elif event.is_action_pressed("build_rotate_left", true):
		rotate_placement(-1)
	elif event.is_action_pressed("build_rotate_right", true):
		rotate_placement(1)
	elif event.is_action_pressed("build_height_up") and _adjusts_height():
		change_rise(1)
	elif event.is_action_pressed("build_height_down") and _adjusts_height():
		change_rise(-1)
	else:
		return
	get_viewport().set_input_as_handled()


func is_placing() -> bool:
	return _placing != null


## Verdadeiro durante o posicionamento e por um instante depois dele.
func is_input_locked() -> bool:
	return is_placing() or Time.get_ticks_msec() - _ended_msec < AFTERGLOW_MSEC


## O kit que está sendo posicionado (null fora do modo).
func get_placing_kit() -> ItemData:
	return _placing


func get_yaw_degrees() -> float:
	return _yaw_degrees


## A prévia cabe no ponto onde está agora?
func is_placement_ok() -> bool:
	return _placement_ok


## A prévia (nula fora do modo). Só para quem precisa conferir ou testar.
func get_ghost() -> Node3D:
	return _ghost


## O anel de alcance da prévia (nulo fora do modo ou em kit sem alcance).
func get_range_ring() -> RangeRing:
	return _range_ring


func get_built_range_rings() -> Array[RangeRing]:
	return _built_rings


func get_range_marks() -> RangeMarks:
	return _range_marks


## Quantas cópias do item em posicionamento dá para instalar agora (0 fora do modo).
func get_copies() -> int:
	return _count_copies(_placing, _reachable(_source)) if is_placing() else 0


func _count_copies(kit: ItemData, bench: CraftingStation) -> int:
	return player.inventory.get_amount(kit) + (bench.storage.get_amount(kit) if bench != null else 0)


## A bancada, se ainda existe e o jogador está ao alcance dela; senão null.
func _reachable(bench: Variant) -> CraftingStation:
	if not is_instance_valid(bench):
		return null
	var station := bench as CraftingStation
	if station == null or not station.is_inside_tree() or station.is_queued_for_deletion() \
			or station.global_position.distance_to(player.global_position) > CraftingStation.REACH:
		return null
	return station


func _update_copies() -> void:
	var now := get_copies()
	_most_copies = maxi(_most_copies, now)
	if now != _copies:
		_copies = now
		copies_changed.emit()


## Entra no modo de posicionamento de um kit que o jogador tem na mochila, ou na bancada
## `bench` quando o pedido vem da tela dela.
func start_placement(kit: ItemData, bench: CraftingStation = null) -> void:
	if kit == null or not kit.is_placeable():
		return
	if _count_copies(kit, _reachable(bench)) < 1:
		build_failed.emit("NOTICE_NO_KIT")
		return
	cancel_placement()
	# Fecha qualquer menu e prende o mouse de novo: a mira volta a mandar.
	player.set_menu_open(false)
	_placing = kit
	_source = bench
	_copies = get_copies()
	_most_copies = _copies
	player.inventory.changed.connect(_on_stock_changed)
	if bench != null:
		bench.storage.changed.connect(_on_stock_changed)
	_yaw_degrees = 0.0
	_placement_ok = false
	_rise = StructureRules.last_rise
	_make_ghost(load(EGG_SCENE_PATH) as PackedScene if kit.is_egg() else kit.placed_scene)
	_make_range_rings(kit)
	set_physics_process(true)
	update_placement()
	_refresh_range_marks()
	placement_started.emit(kit)


## Sai do modo sem construir nada.
func cancel_placement() -> void:
	if not is_placing():
		return
	_placing = null
	player.inventory.changed.disconnect(_on_stock_changed)
	if is_instance_valid(_source):
		_source.storage.changed.disconnect(_on_stock_changed)
	_source = null
	_ended_msec = Time.get_ticks_msec()
	set_physics_process(false)
	_clear_ghost()
	_refresh_range_marks()
	placement_ended.emit()


## Altura da fundação escolhida (m acima do ponto mais alto do chão).
func get_rise() -> float:
	return _rise


## Só o piso usa a roda: sobe ou desce o topo em passos de 0,1 m, de 0,2 a 1,8 m.
## Nas outras peças a roda fica sem função (o zoom virá depois).
func change_rise(direction: int) -> void:
	if not is_placing() or _placing.grid_piece != StructureRules.FLOOR:
		return
	_rise = snappedf(clampf(_rise + StructureRules.RISE_STEP * signf(direction), StructureRules.RISE_MIN, StructureRules.RISE_MAX), StructureRules.RISE_STEP)
	StructureRules.last_rise = _rise
	rise_changed.emit(_rise)
	update_placement()


## Gira a prévia um passo: -1 para a esquerda, 1 para a direita.
func rotate_placement(direction: int) -> void:
	if not is_placing():
		return
	if _is_grid_kit(_placing):
		_yaw_degrees = fposmod(_yaw_degrees + GRID_ROTATE_STEP_DEGREES * signf(direction), 360.0)
		update_placement()
		return
	_yaw_degrees = fposmod(_yaw_degrees + ROTATE_STEP_DEGREES * signf(direction), 360.0)
	_ghost.rotation.y = deg_to_rad(_yaw_degrees)


## Leva a prévia ao ponto da mira e confere se cabe.
func update_placement() -> void:
	if is_placing():
		set_placement_spot(_get_aim_spot())


## Coloca a prévia num ponto (a posição do chão sob ele, se houver) e a pinta de
## verde ou vermelho. Público para o teste poder escolher o ponto.
func set_placement_spot(spot: Vector3) -> void:
	if not is_placing():
		return
	if _is_grid_kit(_placing):
		var fit := StructureRules.check(
			self, _placing.grid_piece, spot, deg_to_rad(_yaw_degrees), player.global_position,
			MAX_REQUEST_DISTANCE, _rise, _placing.grid_tier
		)
		_placement_ok = fit.is_ok()
		_placement_replaces = fit.replaces != null
		_placement_depth = fit.depth
		var over_bed := _placement_ok and fit.kind == StructureRules.FLOOR and GardenRules.bed_at(get_tree(), fit.position) != null
		if over_bed:
			_placement_ok = false
		_update_ghost_floor(fit.depth)
		_update_ghost_stairs(fit)
		_update_ghost_wall(fit)
		_placement_reason = "NOTICE_GARDEN_UNDER" if over_bed else fit.reason
		_placement_ground = fit.position
		_placement_request = fit.request_spot if fit.request_spot.is_finite() else fit.position
		_placement_yaw = fit.yaw
		# A peça da grade sempre mostra onde ficaria, mesmo vermelha.
		_ghost.global_position = fit.position
		_ghost.rotation.y = fit.yaw
		_ghost.scale = Vector3.ONE * (GHOST_REPLACE_SCALE if _placement_replaces else 1.0)
		_ghost_material.albedo_color = GHOST_OK_COLOR if _placement_ok else GHOST_BLOCKED_COLOR
		if _placement_replaces:
			_ghost_material.albedo_color = GHOST_REPLACE_COLOR
		_update_ghost_label(fit)
		_update_range_ring()
		return
	var ground := _check_spot(spot, _placing)
	_placement_reason = ground.reason
	_placement_ok = ground.reason.is_empty()
	if _placement_ok:
		_placement_ground = ground.position
	# Sem chão livre, a prévia fica onde a mira apontou, só que vermelha.
	_ghost.global_position = _placement_ground if _placement_ok else spot
	if GardenRules.is_garden_kit(_placing):
		# O canteiro mostra a célula onde ficaria, mesmo vermelho, e não gira.
		_ghost.global_position = ground.position
		_yaw_degrees = 0.0
	_ghost.rotation.y = deg_to_rad(_yaw_degrees)
	_ghost_material.albedo_color = GHOST_OK_COLOR if _placement_ok else GHOST_BLOCKED_COLOR
	_update_range_ring()
	_update_ghost_heat()


## O calor mostrado na prévia do ovo, para o teste (NAN se não há prévia de ovo).
func get_ghost_heat() -> float:
	return _ghost_heat_value if is_placing() and _ghost_heat != null else NAN


## O calor do ponto da prévia, antes de colocar: conta feita no computador de quem coloca, com o
## lugar e as fontes acesas. O chocador não entra.
func _update_ghost_heat() -> void:
	if _ghost_heat == null:
		return
	var heat := snappedf(Climate.heat_at(_ghost.global_position), FertileEgg.HEAT_STEP)
	if heat == _ghost_heat_value:
		return
	_ghost_heat_value = heat
	var species := Catalog.get_species(_placing.egg_species)
	_ghost_heat.texture = ImageTexture.create_from_image(
		EggBars.temperature_bar(species.egg_heat_min, species.egg_heat_max, heat)
	)


## Confirma o ponto atual e pede a instalação ao host. O modo continua para a próxima cópia:
## quem encerra é o inventário, quando a última for gasta (no cliente, quando o host responder).
## Cancelar (ou não confirmar) nunca gasta o kit.
func confirm_placement() -> void:
	if not is_placing():
		return
	var kit := _placing
	if get_copies() < 1:
		build_failed.emit("NOTICE_NO_KIT")
		cancel_placement()
		return
	if not _placement_ok:
		# Continua no modo: o jogador só precisa mover a prévia para um lugar livre.
		build_failed.emit(_placement_reason if not _placement_reason.is_empty() else "NOTICE_NO_SPACE")
		return
	var yaw := _placement_yaw if _is_grid_kit(kit) else deg_to_rad(_yaw_degrees)
	var bench := _reachable(_source)
	_request_build.rpc_id(1, kit.id, _placement_request if _is_grid_kit(kit) else _placement_ground, yaw, _rise, _placement_replaces,
			String(bench.get_path()) if bench != null else "")


## A mochila ou a bancada mudou durante o modo: sem cópia do item, não há o que posicionar.
func _on_stock_changed() -> void:
	_update_copies()
	if _copies > 0:
		return
	# Ainda há cópia na bancada, só que longe: o aviso é outro.
	if is_instance_valid(_source) and _source.storage.get_amount(_placing) > 0:
		build_failed.emit("NOTICE_BENCH_KITS_FAR")
	elif _most_copies > 1:
		placement_exhausted.emit()
	cancel_placement()


## Quem hospeda confere tudo de novo: o pedido veio da rede e não é confiável.
## O kit é identificado pelo id do item (curto e estável), nunca por caminho. `bench_path`: a
## bancada de origem, conferida aqui (existe e está ao alcance), ou vazio.
@rpc("authority", "call_local", "reliable")
func _request_build(kit_id: StringName, spot: Vector3, yaw: float, rise: float, expects_replace: bool = false,
		bench_path: String = "") -> void:
	if not multiplayer.is_server() or player.is_dead() or not spot.is_finite() or not is_finite(yaw):
		return
	var kit := Catalog.find_item(kit_id)
	if kit == null or not kit.is_placeable():
		return
	# Não aceita construir longe do jogador (só na horizontal; altura é do chão).
	var offset := spot - player.global_position
	offset.y = 0.0
	if offset.length() > MAX_REQUEST_DISTANCE:
		return
	var bench: CraftingStation = null
	if not bench_path.is_empty() and bench_path.length() <= MAX_PATH_LENGTH:
		bench = _reachable(get_node_or_null(bench_path))
	if _count_copies(kit, bench) < 1:
		if not bench_path.is_empty():
			_report_build_failed.rpc_id(get_multiplayer_authority(), "NOTICE_BENCH_KITS_FAR")
		return
	if _is_grid_kit(kit):
		_build_grid_piece(kit, spot, yaw, bench, rise, expects_replace)
		return
	var ground := _check_spot(spot, kit)
	if GardenRules.is_garden_kit(kit):
		yaw = 0.0
	if not ground.reason.is_empty():
		_report_build_failed.rpc_id(get_multiplayer_authority(), ground.reason)
		return
	if kit.is_egg():
		var egg := player.inventory.take_egg(kit.egg_species)
		if not egg.is_empty():
			egg["position"] = ground.position
			egg_placed.emit(egg)
			_log_installed(kit)
		return
	if _spend_kit(kit, bench):
		structure_built.emit(kit.placed_scene, ground.position, wrapf(yaw, -PI, PI), 0.0, {})
		_log_installed(kit)


## Só quem hospeda: gasta 1 cópia, da mochila se houver, senão da bancada.
func _spend_kit(kit: ItemData, bench: CraftingStation) -> bool:
	if player.inventory.get_amount(kit) > 0:
		return player.inventory.spend({kit: 1} as Dictionary[ItemData, int])
	return bench != null and bench.storage.consume(kit, 1) == 1


## Peça da grade (piso, parede, porta ou teto)? Encaixa em células e gira de 90 em 90.
func _is_grid_kit(kit: ItemData) -> bool:
	return kit != null and StructureRules.is_grid_kind(kit.grid_piece)


## Só quem hospeda: confere a peça da grade com a mesma função da prévia, gasta o kit
## e avisa o mundo. Dois pedidos para o mesmo lugar: o primeiro vence (a peça do
## primeiro já existe quando o segundo é conferido) e o segundo não perde o kit.
func _build_grid_piece(kit: ItemData, spot: Vector3, yaw: float, bench: CraftingStation, rise: float, expects_replace: bool = false) -> void:
	var fit := StructureRules.check(
		self, kit.grid_piece, spot, yaw, player.global_position, MAX_REQUEST_DISTANCE, rise, kit.grid_tier
	)
	if not fit.is_ok():
		_report_build_failed.rpc_id(get_multiplayer_authority(), fit.reason)
		return
	if fit.kind == StructureRules.FLOOR and GardenRules.bed_at(get_tree(), fit.position) != null:
		_report_build_failed.rpc_id(get_multiplayer_authority(), "NOTICE_GARDEN_UNDER")
		return
	# O jogador viu "Substituir" (ou viu uma peça nova) e clicou. Se, no meio do caminho, outro
	# jogador mudou o lugar, a intenção não vale mais: recusa sem gastar nada.
	if (fit.replaces != null) != expects_replace:
		_report_build_failed.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_CHANGED")
		return
	if fit.replaces != null:
		_replace_piece(kit, fit.replaces, bench)
		return
	if _spend_kit(kit, bench):
		var shape := {}
		if fit.level > 0:
			shape["level"] = fit.level
		if StructureRules.is_stairs(fit.kind):
			shape.merge({"run": fit.run, "rise": fit.rise, "landing": fit.landing_level})
		structure_built.emit(kit.placed_scene, fit.position, fit.yaw, fit.depth, shape)
		_log_installed(kit)


## Só quem hospeda: melhora uma peça no lugar, tudo num passo. Confere que o que a peça
## velha devolve cabe na carga DEPOIS de gastar o kit novo (senão recusa, sem gastar nada),
## cobra o kit, devolve o kit (ou os ingredientes) e avisa o mundo para trocar a peça.
## Como tudo roda sem esperar quadro, outro pedido para a mesma peça já a encontra trocada
## ("Já é de madeira") e nada é cobrado nem devolvido duas vezes.
func _replace_piece(kit: ItemData, previous: Structure, bench: CraftingStation) -> void:
	# A peça nova nasce com vida cheia: sob ataque, melhorar contornaria o bloqueio do reparo.
	if previous.is_under_attack():
		_report_build_failed.rpc_id(get_multiplayer_authority(), "NOTICE_UPGRADE_COMBAT")
		return
	var refund := previous.get_refund()
	# Kit que sai da bancada não libera nada na mochila.
	var from_bag: Dictionary[ItemData, int] = {}
	if player.inventory.get_amount(kit) > 0:
		from_bag[kit] = 1
	if not player.inventory.has_room_after_exchange(from_bag, refund):
		_report_build_failed.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_FULL")
		return
	if not _spend_kit(kit, bench):
		return
	for item in refund:
		player.inventory.add_item(item, refund[item])
	structure_replaced.emit(kit.placed_scene, previous)
	_log_installed(kit)


## "Instalado: X" sai só de uma instalação de verdade: o kit também deixa a mochila ao morrer,
## largar no chão ou guardar numa caixa.
func _log_installed(kit: ItemData) -> void:
	player.send_activity(&"info", "LOG_INSTALLED", kit.name_key)


## Quem hospeda avisa quem pediu por que a construção não foi aceita.
@rpc("any_peer", "call_local", "reliable")
func _report_build_failed(reason_key: String) -> void:
	# Só quem hospeda (id 1, ou 0 quando a chamada é local) pode avisar.
	if multiplayer.get_remote_sender_id() in [0, 1] and reason_key.begins_with("NOTICE_"):
		build_failed.emit(reason_key)


## O ponto do chão onde a mira aponta, a no mínimo e no máximo tantos metros do jogador.
## Peça da grade não tem mínimo: dá para mirar na própria célula.
func _get_aim_spot() -> Vector3:
	var offset := player.get_aim_point() - global_position
	offset.y = 0.0
	if offset.length() < 0.01:
		offset = player.get_facing()
	var minimum := 0.0 if _is_grid_kit(_placing) else placement_min_distance
	var distance := clampf(offset.length(), minimum, placement_max_distance)
	return global_position + offset.normalized() * distance


## O canteiro tem regra própria (célula da grade, só terra); o resto é mira livre.
func _check_spot(spot: Vector3, kit: ItemData) -> Dictionary:
	if GardenRules.is_garden_kit(kit):
		return GardenRules.check(self, spot, player.global_position, MAX_REQUEST_DISTANCE)
	var result := _check_free_ground(spot, kit)
	if result.reason.is_empty() and GardenRules.bed_at(get_tree(), result.position) != null:
		result.reason = "NOTICE_NO_SPACE"
	return result


## Confere o ponto de uma construção de mira livre. Devolve {"reason", "position"}:
## reason vazio quando cabe, ou a chave do motivo.
func _check_free_ground(spot: Vector3, kit: ItemData) -> Dictionary:
	var ground := _find_ground(spot)
	if ground.is_empty():
		return {"reason": "NOTICE_NO_SPACE", "position": spot}
	var collider: Object = ground.collider
	# O corpo de um dino é chão para pisar, mas não para construir; só o piso de
	# palha conta como chão entre as peças da grade.
	if collider is Dino or (collider is Node and (collider as Node).is_in_group(&"door_ramps")) or (collider is Structure and not (collider as Structure).is_walkable()):
		return {"reason": "NOTICE_NO_SPACE", "position": ground.position}
	# Sobre a fundação não há fogo; sobre o teto que serve de piso, vale (andar de cima).
	if collider is Structure and (collider as Structure).is_foundation() and kit != null and kit.has_fire:
		return {"reason": "NOTICE_STRUCT_FIRE", "position": ground.position}
	if kit != null and kit.min_foundation_tier > 0 and not (collider is Structure and (collider as Structure).is_foundation() and (collider as Structure).tier >= kit.min_foundation_tier):
		return {"reason": "NOTICE_NEEDS_STONE_FLOOR", "position": ground.position}
	if kit != null and kit.requires_foundation and not (collider is Structure and (collider as Structure).is_walkable()):
		return {"reason": "NOTICE_STRUCT_NEEDS_FOUNDATION", "position": ground.position}
	if not _is_clear(ground.position, EGG_CLEARANCE if kit != null and kit.is_egg() else clearance):
		return {"reason": "NOTICE_NO_SPACE", "position": ground.position}
	return {"reason": "", "position": ground.position}


## Lança um raio para baixo e devolve o ponto do chão, ou vazio se não houver.
func _find_ground(spot: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP, spot + Vector3.DOWN, GROUND_MASK
	)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _is_clear(ground: Vector3, radius: float) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# Um pouco acima do chão, para o próprio chão não contar como obstáculo.
	query.transform.origin = ground + Vector3.UP * (radius + 0.1)
	query.collision_mask = OBSTACLE_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Monta a prévia copiando só as malhas da cena da construção.
##
## Instanciar a cena inteira e colocá-la na árvore rodaria os scripts dela: ela
## entraria nos grupos de postos e comedouros, teria colisão e seria sincronizada
## pela rede. Por isso a cena é instanciada FORA da árvore (os scripts não rodam),
## só as malhas são copiadas para a prévia e a cópia é descartada.
func _make_ghost(scene: PackedScene) -> void:
	_clear_ghost()
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.albedo_color = GHOST_BLOCKED_COLOR
	_ghost = Node3D.new()
	_ghost.name = "PlacementGhost"
	# top_level: a prévia fica no mundo, não anda junto com o jogador.
	_ghost.top_level = true
	var source := scene.instantiate() as Node3D
	_copy_meshes(source, source, _ghost)
	source.free()
	_ghost_depth = -1.0
	_ghost_floor_mesh = null
	_ghost_stair_mesh = null
	_ghost_stair_key = ""
	_ghost_wall_mesh = null
	if _placing != null and _placing.grid_piece == StructureRules.WALL:
		for child in _ghost.get_children():
			if child is MeshInstance3D:
				_ghost_wall_mesh = child
				_ghost_wall_source = _ghost_wall_mesh.mesh
	if _placing != null and StructureRules.is_stairs(_placing.grid_piece):
		for child in _ghost.get_children():
			if child is MeshInstance3D:
				_ghost_stair_mesh = child
	if _placing != null and _placing.grid_piece == StructureRules.FLOOR:
		for child in _ghost.get_children():
			if child is MeshInstance3D:
				_ghost_floor_mesh = child
	if _placing != null and _is_grid_kit(_placing):
		_ghost_label = _make_ghost_label()
		_ghost.add_child(_ghost_label)
	_ghost_heat = null
	_ghost_heat_value = NAN
	if _placing != null and _placing.is_egg():
		_ghost_heat = EggBars.make_sprite()
		_ghost_heat.position.y = FertileEgg.BARS_HEIGHT
		_ghost.add_child(_ghost_heat)
	add_child(_ghost)


## O texto flutuante da prévia: sempre virado para a câmera e visível através das paredes.
func _make_ghost_label() -> Label3D:
	var label := Label3D.new()
	label.name = "ReplaceLabel"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0014
	label.font_size = 32
	label.outline_size = 10
	label.modulate = Color(1.0, 0.85, 0.3)
	label.position = Vector3(0.0, GHOST_LABEL_HEIGHT, 0.0)
	label.visible = false
	return label


## Copia as malhas de "node" (e dos filhos) para "target", mantendo a posição
## de cada uma em relação à raiz da cena.
func _copy_meshes(node: Node, root: Node3D, target: Node3D) -> void:
	for child in node.get_children():
		var mesh_node := child as MeshInstance3D
		if mesh_node and mesh_node.mesh:
			var copy := MeshInstance3D.new()
			copy.mesh = mesh_node.mesh
			copy.transform = _get_transform_in(mesh_node, root)
			copy.material_override = _ghost_material
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			target.add_child(copy)
		_copy_meshes(child, root, target)


## Posição, giro e escala de um nó em relação à raiz da cena.
func _get_transform_in(node: Node3D, root: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current := node
	while current != root and current != null:
		result = current.transform * result
		current = current.get_parent() as Node3D
	return result


## A prévia do piso mostra a base na profundidade que ele terá.
func _update_ghost_floor(depth: float) -> void:
	if _ghost_floor_mesh == null or is_equal_approx(depth, _ghost_depth):
		return
	_ghost_depth = depth
	_ghost_floor_mesh.mesh = ThatchFloor.make_mesh(_placing.grid_tier, depth)


## A prévia da escada mostra o percurso e a altura que ela terá.
func _update_ghost_stairs(fit: StructureRules.Placement) -> void:
	if _ghost_stair_mesh == null or not StructureRules.is_stairs(fit.kind):
		return
	var key := "%d_%.2f" % [fit.run, fit.rise]
	if key == _ghost_stair_key:
		return
	_ghost_stair_key = key
	_ghost_stair_mesh.mesh = WoodStairs.make_mesh(StructureRules.stair_width(fit.kind), fit.run, fit.rise, _placing.grid_tier)


## A prévia da parede de andar de cima tem o tamanho que ela terá (saia, ou cortada pela verga
## do portão).
func _update_ghost_wall(fit: StructureRules.Placement) -> void:
	if fit.kind != StructureRules.WALL or _ghost_wall_mesh == null:
		return
	var bottom := 0.0
	if fit.level > 0:
		bottom = StructureRules.wall_bottom(get_tree(), fit.edge, fit.position.y)
	_ghost_wall_mesh.mesh = (
		_ghost_wall_source if fit.level <= 0 else Structure.make_wall_mesh(_ghost_wall_source, bottom)
	)


## O rótulo sobre a prévia diz o andar de destino (acima do térreo), o que vai acontecer quando
## é uma melhoria ("Substituir por madeira") e por que não dá quando o lugar já tem peça igual ou
## melhor.
func _update_ghost_label(fit: StructureRules.Placement) -> void:
	if _ghost_label == null:
		return
	var text := ""
	if fit.replaces != null:
		var replace_key := "BUILD_REPLACE_STONE" if _placing.grid_tier >= StructureRules.TIER_STONE else "BUILD_REPLACE_WOOD"
		text = tr(replace_key if _placing.grid_tier >= StructureRules.TIER_WOOD else "NOTICE_STRUCT_TAKEN")
	elif fit.reason in ["NOTICE_STRUCT_ALREADY_STONE", "NOTICE_STRUCT_ALREADY_WOOD", "NOTICE_STRUCT_NO_DOWNGRADE"]:
		text = tr(fit.reason)
	if fit.level > 0:
		var storey := tr("BUILD_LEVEL") % fit.level
		text = storey if text.is_empty() else "%s\n%s" % [storey, text]
	_ghost_label.position.y = GHOST_LABEL_UPPER_HEIGHT if fit.level > 0 else GHOST_LABEL_HEIGHT
	_ghost_label.text = text
	_ghost_label.visible = not text.is_empty()


## Kit com alcance: o anel da prévia e um, mais apagado, em cada construção igual já instalada,
## para dar para cobrir a base sem buraco.
func _make_range_rings(kit: ItemData) -> void:
	if kit.placement_range_hint <= 0.0:
		return
	_range_ring = RangeRing.new(kit.placement_range_hint)
	add_child(_range_ring)
	if kit.placement_range_group.is_empty():
		return
	for built: Node3D in get_tree().get_nodes_in_group(kit.placement_range_group):
		var ring := RangeRing.new(kit.placement_range_hint)
		add_child(ring)
		ring.set_color(RING_BUILT_COLOR)
		ring.place(built.global_position)
		_built_rings.append(ring)


## Uma construção igual apareceu (ou sumiu) durante a sequência: refaz os anéis de alcance.
func _refresh_built_rings() -> void:
	if _range_ring == null or _placing.placement_range_group.is_empty():
		return
	if get_tree().get_node_count_in_group(_placing.placement_range_group) == _built_rings.size():
		return
	_clear_range_rings()
	_make_range_rings(_placing)


func _clear_range_rings() -> void:
	if is_instance_valid(_range_ring):
		_range_ring.queue_free()
	_range_ring = null
	for ring in _built_rings:
		if is_instance_valid(ring):
			ring.queue_free()
	_built_rings.clear()


func _update_range_ring() -> void:
	if _range_ring == null:
		return
	_range_ring.set_color(RING_OK_COLOR if _placement_ok else RING_BLOCKED_COLOR)
	_range_ring.place(_ghost.global_position)


func _refresh_range_marks() -> void:
	if _range_marks != null:
		_range_marks.refresh()


func _clear_ghost() -> void:
	_clear_range_rings()
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_ghost_label = null
	_placement_replaces = false


## A roda do mouse só ajusta a altura ao instalar uma fundação. Nas outras peças ela passa
## adiante e dá zoom na câmera.
func _adjusts_height() -> bool:
	return is_placing() and _placing.grid_piece == StructureRules.FLOOR
