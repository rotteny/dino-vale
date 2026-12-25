class_name MeleeAttack
extends Node3D
## Golpe corpo a corpo do jogador: soco com as mãos ou golpe com a ferramenta equipada.
## Com o arco equipado, o mesmo botão dispara uma flecha (veja BowShooter), também montado.
##
## O dono do jogador gasta o Vigor e pede; quem hospeda decide se acertou.
##
## Com machado ou picareta equipados, o golpe também acha árvores (grupo `trees`)
## rochas (grupo `rocks`) e veios (grupo `ore_veins`) no alcance. O host conta os golpes certos no alvo
## atual e, a cada `hits` do ToolYield da ferramenta para aquele tipo de alvo, entrega
## `amount` unidades ao inventário (machado na árvore = madeira e picareta na rocha = pedra, a
## cada golpe; machado na rocha = sílex, a cada `hits`). Na carcaça, cada golpe de machado ou
## picareta recolhe: o machado puxa couro e a picareta, carne (Carcass.strike_for). Não há
## outro cronômetro de coleta: o ritmo é a recarga do golpe.
## A unidade só sai se a fonte (ResourceNode) ainda tem reserva; o custo cai da reserva
## depois que o item entrou no inventário, e nunca no golpe.
##
## O porrete (tool_torpor) dá pouco dano e soma torpor ao dino selvagem; não coleta madeira, pedra
## nem carcaça.
##
## Na grama alta, todo golpe (mãos ou qualquer ferramenta) colhe 1 palha, quando não pegou antes
## um dino, uma carcaça ou um alvo que a ferramenta colhe.
##
## Segurar o botão repete o golpe (mãos, porrete, machado, picareta e dino montado) no mesmo ritmo do
## clique, só no computador do dono: cada repetição é o mesmo pedido de um clique. Para ao
## soltar, sem Vigor, com a interface aberta ou ao trocar o item da mão; o arco não repete.

## Emitido a cada golpe dado, tenha acertado ou não.
signal swung
## Emitido no dono do jogador quando um golpe rendeu material.
signal gathered(item: ItemData, amount: int)
## Emitido no dono quando o golpe não serve para o alvo (chave de texts.csv).
signal notice(text_key: String)

## Camada de física "dino".
const DINO_MASK: int = 8
## Camada de física "resource": árvores e rochas (também ficam na "world", para bloquear).
const RESOURCE_MASK: int = 16
## Altura de corpo até onde o dino conta como baixo, e o cosseno do arco do golpe nele (60 graus).
const SMALL_DINO_HEIGHT: float = 0.8
const SMALL_DINO_ARC: float = 0.5
const TREES_GROUP: StringName = &"trees"
const ROCKS_GROUP: StringName = &"rocks"
const VEINS_GROUP: StringName = &"ore_veins"
const GRASS_GROUP: StringName = &"grass"
## Fontes que a ferramenta golpeia; cada uma casa com o ToolYield do mesmo grupo.
const RESOURCE_GROUPS: Array[StringName] = [TREES_GROUP, ROCKS_GROUP, VEINS_GROUP]
## Diferença de altura que o golpe ainda alcança numa carcaça, em metros.
const CARCASS_HEIGHT: float = 1.5
## Montado e segurando o botão, de quanto em quanto tempo pede o golpe do dino; quem manda no
## ritmo é o golpe dele (o host ignora o pedido enquanto o golpe corre).
const MOUNTED_REPEAT: float = 0.1
## Segurando o botão na árvore sem machado, o aviso não se repete a cada golpe.
const NO_WOOD_NOTICE_SECONDS: float = 4.0

@export var player: Player
## Golpe sem ferramenta (o soco). Com ferramenta valem os números dela.
@export var damage: float = 10.0
## Vigor gasto por golpe.
@export var stamina_cost: float = 4.0
@export var cooldown: float = 0.5
## Distância do jogador ao centro do golpe e raio dele, em metros.
@export var reach: float = 1.2
@export var radius: float = 0.8

var _cooldown_left: float = 0.0
var _server_cooldown_left: float = 0.0
## Botão de golpe seguro desde um golpe no mundo, e o item que estava na mão.
var _holding: bool = false
var _held_tool: ItemData
## O que o host contabiliza deste jogador: o último alvo de ferramenta atingido e
## quantos golpes certos ele já recebeu.
var _hit_target: Node3D
var _hit_count: int = 0
var _hit_yield: ToolYield
## Só no host: espera até o próximo aviso de árvore sem machado.
var _notice_left: float = 0.0


func _ready() -> void:
	set_physics_process(is_multiplayer_authority() or multiplayer.is_server())
	set_process_unhandled_input(is_multiplayer_authority())


func _physics_process(delta: float) -> void:
	tick(delta)


## Anda as recargas e repete o golpe de quem está segurando o botão.
func tick(delta: float) -> void:
	_cooldown_left -= delta
	_server_cooldown_left -= delta
	_notice_left -= delta
	if _holding:
		_repeat_held()


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_busy():
		return
	if event.is_action_pressed("attack"):
		press()


## O botão de golpe desceu no mundo: golpeia já e fica repetindo enquanto estiver seguro.
func press() -> void:
	_held_tool = player.hotbar.get_equipped_tool()
	_holding = attack()


func _repeat_held() -> void:
	if not Input.is_action_pressed(&"attack") or player.is_ui_busy() \
			or player.hotbar.get_equipped_tool() != _held_tool:
		_holding = false
		return
	if _cooldown_left > 0.0:
		return
	_holding = attack()
	if player.rider.is_mounted():
		_cooldown_left = MOUNTED_REPEAT


## Um golpe (ou disparo). Devolve false quando segurar o botão não deve continuar: com o arco
## (cada flecha pede um clique) ou sem Vigor.
func attack() -> bool:
	var tool := player.hotbar.get_equipped_tool()
	# O arco dispara no lugar do golpe, com o mesmo botão: o seu ou o do dino montado.
	if tool and tool.tool_kind == &"bow":
		player.bow_shooter.shoot()
		return false
	# Montado, quem ataca é o dino.
	if player.rider.is_mounted():
		_request_strike.rpc_id(1)
		return true
	# Na recarga o clique não faz nada, mas quem segura golpeia quando ela acabar.
	if _cooldown_left > 0.0:
		return true
	if not player.stamina.spend_stamina(tool.tool_stamina if tool else stamina_cost):
		return false
	_cooldown_left = tool.tool_cooldown if tool else cooldown
	ReadyPeers.send(self, &"_show_swing")
	_request_hit.rpc_id(1, player.get_facing())
	return true


@rpc("authority", "call_local", "unreliable")
func _show_swing() -> void:
	swung.emit()


@rpc("authority", "call_local", "reliable")
func _request_strike() -> void:
	if not multiplayer.is_server() or not player.rider.is_mounted() or player.is_dead():
		return
	player.end_spawn_protection()
	# Com o arco na mão o dino não golpeia (nem coleta).
	var tool := player.hotbar.get_equipped_tool()
	if tool == null or tool.tool_kind != &"bow":
		player.rider.get_mount().strike()


@rpc("authority", "call_local", "reliable")
func _request_hit(facing: Vector3) -> void:
	if not multiplayer.is_server() or player.is_dead() or _server_cooldown_left > 0.0 or not facing.is_finite():
		return
	# Quem hospeda decide a ferramenta pelo que ele mesmo sabe, não pelo pedido.
	var tool := player.hotbar.get_equipped_tool()
	# Com o arco na mão não há golpe: quem dispara é o BowShooter.
	if tool and tool.tool_kind == &"bow":
		return
	# A folga evita recusar um pedido legítimo que a rede entregou adiantado.
	_server_cooldown_left = (tool.tool_cooldown if tool else cooldown) * 0.8
	player.end_spawn_protection()
	var direction := facing.normalized()
	_forget_spent_target()
	var dino := _find_dino(direction)
	if dino:
		# Ninguém machuca dino domado por engano.
		if not dino.taming.is_tamed():
			# O dano vem primeiro e é real: dino com pouca vida morre em vez de desmaiar.
			dino.health.take_damage(tool.tool_damage if tool else damage, player)
			var torpor := tool.get_tool_torpor(dino.species.body_mass) if tool else 0.0
			if torpor > 0.0:
				dino.receive_torpor(torpor, player)
				dino.daze()
		else:
			_report_impact(direction, HitEffects.get_sound_code(player, Vector3.INF, dino))
		return
	# Antes de coletar: o golpe que acaba com a fonte também soa.
	_report_scenery_impact(direction)
	if tool and _strike_carcass(direction, tool):
		return
	var target := _find_resource(direction)
	if target != null:
		_warn_wrong_tool(target, tool)
		if tool != null and tool.get_tool_yield(_get_resource_group(target)) != null:
			_strike_resource(target, tool, direction)
			return
	_strike_grass(direction)


## Árvore golpeada com a mão ou com ferramenta que não tira madeira: diz o que falta.
func _warn_wrong_tool(target: Node3D, tool: ItemData) -> void:
	if not target.is_in_group(TREES_GROUP) or _notice_left > 0.0 \
			or (tool != null and tool.get_tool_yield(TREES_GROUP) != null):
		return
	_notice_left = NO_WOOD_NOTICE_SECONDS
	var key := "NOTICE_NO_WOOD_HANDS"
	if tool != null and tool.tool_kind == &"pickaxe":
		key = "NOTICE_NO_WOOD_PICKAXE"
	_show_notice.rpc_id(get_multiplayer_authority(), key)


@rpc("any_peer", "call_local", "reliable")
func _show_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		notice.emit(text_key)


## Golpe na grama alta: 1 palha por golpe, sem a recarga do [E] (o ritmo é o do golpe).
func _strike_grass(direction: Vector3) -> void:
	var tuft := _find_grass(direction)
	if tuft != null and tuft.picker.strike(player):
		_confirm_gain.rpc_id(get_multiplayer_authority(), tuft.picker.item.id, 1)


## O tufo de grama com palha mais perto do centro do golpe, ou null (ele não bloqueia nada).
func _find_grass(facing: Vector3) -> ResourceNode:
	var center := global_position + facing * reach
	var best: ResourceNode = null
	var best_distance := INF
	for node: Node in get_tree().get_nodes_in_group(GRASS_GROUP):
		var tuft := node as ResourceNode
		if tuft == null or tuft.picker == null or not tuft.is_harvestable() \
				or absf(tuft.global_position.y - center.y) > CARCASS_HEIGHT:
			continue
		var offset := tuft.global_position - center
		offset.y = 0.0
		var distance := offset.length()
		if distance <= radius + tuft.get_hit_radius() and distance < best_distance \
				and not StructureDamage.is_covered(player, tuft):
			best = tuft
			best_distance = distance
	return best


## O som do que o golpe acertou, mesmo de mãos vazias ou com a ferramenta errada: carcaça,
## árvore ou rocha, arbusto e construção, nesta ordem. Um som por golpe.
func _report_scenery_impact(direction: Vector3) -> void:
	var body := _find_carcass(direction)
	if body != null:
		_report_impact(direction, HitEffects.get_sound_code(player, Vector3.INF, body))
		return
	var target: Node = _find_resource(direction)
	if target == null:
		target = _find_bush(direction)
	if target == null:
		target = _find_building(direction)
	if target != null:
		_report_impact(direction, HitEffects.get_scenery_code(target, HitSounds.MEDIUM))


func _report_impact(direction: Vector3, sound: int) -> void:
	HitEffects.report_impact(player, global_position + direction * reach, sound, [player])


## Golpe de ferramenta num alvo de recurso. Só conta se a ferramenta combina com
## o alvo; o alvo atingido passa a ser o atual (trocar de alvo zera a conta).
func _strike_resource(target: Node3D, tool: ItemData, direction: Vector3) -> void:
	if target != _hit_target:
		_hit_target = target
		_hit_count = 0
	# Fonte que já acabou (outro jogador deu o último golpe) não aceita golpe.
	if target is ResourceNode and not (target as ResourceNode).is_harvestable():
		return
	var group := _get_resource_group(target)
	var gain := tool.get_tool_yield(group) if not group.is_empty() else null
	if gain == null:
		return
	ReadyPeers.send(self, &"_show_hit", [target.get_path(), direction])
	# Trocar de ferramenta no mesmo alvo também zera a conta (cada uma tem a sua).
	if gain != _hit_yield:
		_hit_yield = gain
		_hit_count = 0
	_hit_count = mini(_hit_count + 1, gain.hits)
	if _hit_count < gain.hits:
		return
	# Sem espaço na carga o inventário avisa o peso e a conta fica no máximo:
	# o próximo golpe tenta entregar de novo.
	var got := 0
	for i in gain.amount:
		if target is ResourceNode and not (target as ResourceNode).is_harvestable():
			break
		if player.inventory.add_item(gain.item, 1) <= 0:
			break
		got += 1
		if target is ResourceNode:
			(target as ResourceNode).consume(gain.item, player.global_position, player)
	if got > 0:
		_hit_count = 0
		player.progress.award_gather(gain.item, got, true)
		_confirm_gain.rpc_id(get_multiplayer_authority(), gain.item.id, got)


## Golpe de ferramenta numa carcaça: cada golpe de machado ou picareta recolhe do corpo (o
## tipo da ferramenta é a maior parte). Devolve true se havia carcaça ao alcance e a
## ferramenta serve; senão o golpe segue para árvores e rochas. O host decide tudo e tira do
## estoque do corpo.
func _strike_carcass(direction: Vector3, tool: ItemData) -> bool:
	var gain := tool.get_tool_yield(Carcass.GROUP)
	var target := _find_carcass(direction)
	if gain == null or target == null:
		return false
	if target != _hit_target:
		_hit_target = target
		_hit_count = 0
	if gain != _hit_yield:
		_hit_yield = gain
		_hit_count = 0
	_hit_count = mini(_hit_count + 1, gain.hits)
	if _hit_count < gain.hits:
		return true
	# Sem espaço no inventário a conta fica no máximo e o próximo golpe tenta de novo.
	var main := Carcass.Kind.MEAT if gain.carcass_part == ToolYield.CarcassPart.MEAT else Carcass.Kind.HIDE
	var gained := target.carcass.strike_for(player, main, gain.amount, gain.side_amount)
	if not gained.is_empty():
		_hit_count = 0
		player.progress.award_carcass(target)
		for item: ItemData in gained:
			_confirm_gain.rpc_id(get_multiplayer_authority(), item.id, gained[item])
		target.clear_corpse_if_empty()
	return true


## Esquece o alvo que acabou: quando ele voltar, a contagem recomeça do zero.
func _forget_spent_target() -> void:
	# Objeto liberado é igual a null na Godot 4: só is_instance_valid separa os dois casos.
	if not is_instance_valid(_hit_target):
		_hit_target = null
		_hit_count = 0
		return
	if _hit_target is Dino and not (_hit_target as Dino).carcass.has_stock():
		_hit_target = null
		_hit_count = 0
		return
	if _hit_target is ResourceNode and not (_hit_target as ResourceNode).is_harvestable():
		_hit_target = null
		_hit_count = 0


## Quantos golpes certos o alvo atual já recebeu (para a interface e os testes).
func get_hit_count() -> int:
	return _hit_count


@rpc("any_peer", "call_local", "unreliable")
func _show_hit(target_path: NodePath, direction: Vector3) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1] or not direction.is_finite():
		return
	var target := get_node_or_null(target_path) as Node3D
	if target and (target.is_in_group(TREES_GROUP) or target.is_in_group(ROCKS_GROUP)):
		HitShake.play(target, direction)


@rpc("any_peer", "call_local", "reliable")
func _confirm_gain(item_id: StringName, amount: int) -> void:
	var item := Catalog.find_item(item_id)
	if multiplayer.get_remote_sender_id() in [0, 1] and item != null:
		gathered.emit(item, amount)


func _find_dino(facing: Vector3) -> Dino:
	for hit in _query_sphere(facing, DINO_MASK):
		# Quem está atrás de parede, porta ou portão fechado não é alcançado.
		if hit.collider is Dino and not StructureDamage.is_covered(player, hit.collider as Dino):
			return hit.collider
	return _find_small_dino(facing)


## Bicho baixo (Comp) colado no jogador fica por baixo da esfera do golpe: vale a distância no
## chão, num arco de 60 graus para cada lado da frente. O mais perto primeiro.
func _find_small_dino(facing: Vector3) -> Dino:
	var forward := Vector2(facing.x, facing.z).normalized()
	var best: Dino = null
	var best_distance := INF
	for node: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := node as Dino
		if dino == null or dino.health.is_dead() or dino.species.body_height > SMALL_DINO_HEIGHT \
				or absf(dino.global_position.y - player.global_position.y) > SMALL_DINO_HEIGHT:
			continue
		var offset := Vector2(dino.global_position.x - player.global_position.x, dino.global_position.z - player.global_position.z)
		var distance := offset.length()
		if distance > reach + dino.species.body_radius or distance >= best_distance:
			continue
		if distance > 0.01 and offset.normalized().dot(forward) < SMALL_DINO_ARC:
			continue
		if not StructureDamage.is_covered(player, dino):
			best = dino
			best_distance = distance
	return best


## A árvore ou rocha dentro do alcance do golpe (a primeira achada), ou null.
func _find_resource(facing: Vector3) -> Node3D:
	for hit in _query_sphere(facing, RESOURCE_MASK):
		var body := hit.collider as Node3D
		if body and not _get_resource_group(body).is_empty() and not StructureDamage.is_covered(player, body):
			return body
	return null


func _get_resource_group(node: Node) -> StringName:
	for group in RESOURCE_GROUPS:
		if node.is_in_group(group):
			return group
	return &""


## O arbusto de pé dentro do alcance (ele não tem corpo de física), ou null.
func _find_bush(facing: Vector3) -> Bush:
	var center := global_position + facing * reach
	for node: Node in get_tree().get_nodes_in_group(Bush.BUSHES_GROUP):
		var bush := node as Bush
		if bush == null or bush.is_harvested() or absf(bush.global_position.y - center.y) > CARCASS_HEIGHT:
			continue
		var offset := bush.global_position - center
		offset.y = 0.0
		if offset.length() <= radius + Bush.HIT_RADIUS and not StructureDamage.is_covered(player, bush):
			return bush
	return null


## A peça de construção ou o móvel dentro do alcance, ou null. Só para o som: o golpe do
## jogador não danifica nada.
func _find_building(facing: Vector3) -> Node:
	for hit in _query_sphere(facing, StructureRules.STRUCTURE_LAYER):
		if hit.collider is Structure:
			return hit.collider
	var center := global_position + facing * reach
	for furniture: Durability in get_tree().get_nodes_in_group(Durability.GROUP):
		if furniture.is_inside_tree() and furniture.closest_point(center).distance_to(center) <= radius:
			return furniture
	return null


## A carcaça com estoque mais perto do centro do golpe, ou null. Não usa física: o corpo
## deitado não está na camada dos dinos, e quem procura é o grupo das carcaças.
func _find_carcass(facing: Vector3) -> Dino:
	var center := global_position + facing * reach
	var best: Dino = null
	var best_distance := INF
	for node: Node in get_tree().get_nodes_in_group(Carcass.GROUP):
		var body := node as Dino
		if body == null or body.is_queued_for_deletion() or not body.carcass.has_stock():
			continue
		var offset := body.global_position - center
		if absf(offset.y) > CARCASS_HEIGHT:
			continue
		offset.y = 0.0
		var distance := offset.length()
		if distance <= radius + body.get_extent(offset) and distance < best_distance \
				and not StructureDamage.is_covered(player, body):
			best = body
			best_distance = distance
	return best


func _query_sphere(facing: Vector3, mask: int) -> Array[Dictionary]:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = global_position + facing * reach
	query.collision_mask = mask
	return get_world_3d().direct_space_state.intersect_shape(query)
