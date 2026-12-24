class_name StrikeGatherer
extends Node
## Coleta no golpe: quando o golpe de um dino domado acerta uma fonte que a espécie
## coleta (GatherRule), o material vai para a carga dele (DinoBag) e só então sai da
## reserva da fonte. Ninguém coleta sozinho: vale o golpe do cavaleiro, a luta ou o
## acerto por acidente, montado ou não. Spec: docs/specs/coleta-no-golpe.md, seção 3.
##
## Só quem hospeda cria este nó (o golpe só roda lá). Selvagem, filhote, dormindo ou
## nocauteado não coleta e não gasta reserva. O dano do golpe não é daqui: o Dino segue
## ferindo quem estiver no arco, e o mesmo golpe pode ferir e coletar.

const MAX_TARGETS: int = 3
## Fontes com reserva (ResourceNode) e o grupo de cada uma.
const NODE_SOURCES: Dictionary = {
	GatherRule.Source.TREE: MeleeAttack.TREES_GROUP,
	GatherRule.Source.ROCK: MeleeAttack.ROCKS_GROUP,
	GatherRule.Source.VEIN: MeleeAttack.VEINS_GROUP,
}
## Folga contra erro de ponto flutuante ao arredondar unidades (0,03 x 20 x 10 golpes).
const UNIT_EPSILON: float = 0.0001
## Menor número de golpes para esvaziar uma carcaça inteira: nenhum golpe tira mais que 1/3.
const CARCASS_MIN_STRIKES: int = 3
## Quantos restos guardar antes de esquecer todos (fontes que sumiram não voltam).
const MAX_REMAINDERS: int = 128

var dino: Dino

## Resto fracionário por fonte (id da instância): o que sobra de um golpe soma ao seguinte
## na mesma fonte. Não vai ao save (perde-se menos de 1 unidade ao recarregar).
var _remainders: Dictionary[String, float] = {}


## Fontes que a espécie coleta ao alcance do golpe: {node, distance, in_arc}, da mais
## perto para a mais longe. Alcance: do centro do dino ao centro da fonte, até
## attack_range + raio da fonte e a 2 m de altura; in_arc diz se está no arco do golpe.
## Estático porque o contorno de mira (GatherAim) também usa, no computador do cavaleiro.
static func scan(from: Dino) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var species := from.species
	var tree := from.get_tree()
	for kind: GatherRule.Source in NODE_SOURCES:
		if not species.has_gather_source(kind):
			continue
		for node: Node in tree.get_nodes_in_group(NODE_SOURCES[kind]):
			var source := node as ResourceNode
			if source != null and source.is_harvestable():
				_add_if_reached(found, from, source, source.get_hit_radius())
	if species.has_gather_source(GatherRule.Source.BUSH_FRUIT) or species.has_gather_source(GatherRule.Source.BUSH_FIBER):
		for node: Node in tree.get_nodes_in_group(Bush.BUSHES_GROUP):
			var bush := node as Bush
			if bush != null and _bush_has_material(bush, species):
				_add_if_reached(found, from, bush, Bush.HIT_RADIUS)
	if species.has_gather_source(GatherRule.Source.CARCASS):
		_scan_carcasses(found, from)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	return found


## Só quem hospeda: o som do que o golpe de um dino domado acertou no cenário, colete a espécie
## ou não. Um por material (madeira, pedra e carcaça), o mais perto no arco. O golpe em ser vivo
## soa pelo Health.struck e o arbusto esvaziado continua com as folhas.
static func report_impacts(from: Dino) -> void:
	var tree := from.get_tree()
	var wood: Array[Dictionary] = []
	var stone: Array[Dictionary] = []
	var flesh: Array[Dictionary] = []
	for group: StringName in [MeleeAttack.TREES_GROUP, MeleeAttack.ROCKS_GROUP, MeleeAttack.VEINS_GROUP]:
		for node: Node in tree.get_nodes_in_group(group):
			var source := node as ResourceNode
			if source != null and source.is_harvestable():
				_add_if_reached(wood if group == MeleeAttack.TREES_GROUP else stone, from, source, source.get_hit_radius())
	for node: Node in tree.get_nodes_in_group(Bush.BUSHES_GROUP):
		var bush := node as Bush
		if bush != null and not bush.is_harvested():
			_add_if_reached(wood, from, bush, Bush.HIT_RADIUS)
	_scan_carcasses(flesh, from)
	var size := HitSounds.size_for_species(from.species.id)
	# O golpe do próprio cavaleiro passa do teto de efeitos por segundo.
	var rider: Array = tree.get_nodes_in_group(Player.PLAYERS_GROUP).filter(
			func(player: Player) -> bool: return player.rider.get_mount() == from)
	for found: Array[Dictionary] in [wood, stone, flesh]:
		var best: Node3D = null
		var best_distance := INF
		for entry in found:
			if entry["in_arc"] and float(entry["distance"]) < best_distance:
				best = entry["node"] as Node3D
				best_distance = entry["distance"]
		if best == null:
			continue
		var sound := HitEffects.get_sound_code(from, Vector3.INF, best) if best is Dino \
				else HitEffects.get_scenery_code(best, size)
		# Na borda do alvo virada para o dino, na altura do golpe.
		var point := from.global_position.lerp(best.global_position, 0.75) + Vector3.UP
		HitEffects.report_impact(from, point, sound, rider)


## Carcaças ao alcance: dinos mortos com o relógio andando e algo a tirar (carne, couro ou
## quitina). O raio é o tamanho do corpo deitado na direção do golpe.
static func _scan_carcasses(found: Array[Dictionary], from: Dino) -> void:
	for node: Node in from.get_tree().get_nodes_in_group(Carcass.GROUP):
		var body := node as Dino
		if body == null or body == from or body.is_queued_for_deletion() or not body.carcass.has_stock():
			continue
		var flat := body.global_position - from.global_position
		flat.y = 0.0
		_add_if_reached(found, from, body, body.get_extent(flat))


static func _add_if_reached(found: Array[Dictionary], from: Dino, node: Node3D, radius: float) -> void:
	var offset := node.global_position - from.global_position
	if absf(offset.y) > Dino.STRIKE_HEIGHT:
		return
	offset.y = 0.0
	if offset.length() > from.species.attack_range + radius:
		return
	# Fonte ou carcaça do outro lado de uma parede não se coleta (nem ganha contorno de mira).
	if StructureDamage.is_covered(from, node):
		return
	found.append({"node": node, "distance": offset.length(), "in_arc": from.is_in_strike_arc(offset)})


static func _bush_has_material(bush: Bush, species: DinoSpecies) -> bool:
	return (
		(bush.fruit_left > 0 and species.has_gather_source(GatherRule.Source.BUSH_FRUIT))
		or (bush.fiber_left > 0 and species.has_gather_source(GatherRule.Source.BUSH_FIBER))
	)


## Este dino coleta com o golpe agora? Domado, vivo, adulto, acordado e em golpe
## (montado ou na luta). Público para os testes.
func can_gather() -> bool:
	return (
		is_instance_valid(dino) and dino.bag != null and not dino.species.gather_rules.is_empty()
		and dino.taming.is_tamed() and not dino.health.is_dead() and not dino.taming.is_asleep()
		and dino.is_adult() and dino.get_state() in [Dino.State.MOUNTED, Dino.State.ATTACK]
	)


## Chamado a cada golpe, no impacto. Devolve o que entrou na carga: {ItemData: unidades}.
func gather() -> Dictionary:
	var gained: Dictionary = {}
	if not can_gather():
		return gained
	var targets: Array[Node3D] = []
	for entry in scan(dino):
		if entry["in_arc"]:
			targets.append(entry["node"] as Node3D)
			if targets.size() == MAX_TARGETS:
				break
	if targets.is_empty():
		return gained
	# A potência do golpe se divide entre os alvos: agrupar não rende mais, só poupa a mira.
	var share := 1.0 / float(targets.size())
	for target in targets:
		if target is Bush:
			_gather_bush(target as Bush, gained)
		elif target is Dino:
			_gather_carcass(target as Dino, share, gained)
		else:
			_gather_node(target as ResourceNode, share, gained)
	return gained


## Árvore, rocha e veio: a regra da fonte diz o item e o rendimento.
func _gather_node(node: ResourceNode, share: float, gained: Dictionary) -> void:
	var rule: GatherRule = null
	for kind: GatherRule.Source in NODE_SOURCES:
		if node.is_in_group(NODE_SOURCES[kind]):
			rule = _find_rule(kind)
			break
	if rule == null or rule.item == null:
		return
	var units := rule.get_units(dino.get_strike_power(), dino.genes.get_effective_points(DinoGenes.Attribute.APTITUDE)) * share
	var item := rule.item
	_deliver(node, item, units, rule.yield_mult, gained, node.is_harvestable, func() -> void: node.consume(item, dino.global_position, dino))


## Um golpe esvazia e remove o arbusto: sai de uma vez tudo o que a espécie coleta nele (Força,
## Aptidão e divisão entre alvos não contam). Cada unidade do arbusto entrega `yield_mult`
## itens. O que a carga não comporta fica no arbusto; só a última unidade pode entregar menos
## que o rendimento (carga quase cheia). A fruta levada pode dar semente para a carga.
func _gather_bush(bush: Bush, gained: Dictionary) -> void:
	var bag := dino.bag
	var total := 0
	for rule in dino.species.gather_rules:
		if rule == null or not rule.source in [GatherRule.Source.BUSH_FRUIT, GatherRule.Source.BUSH_FIBER]:
			continue
		var is_fruit := rule.source == GatherRule.Source.BUSH_FRUIT
		var item := bush.fruit_item if is_fruit else bush.fiber_item
		var left := bush.fruit_left if is_fruit else bush.fiber_left
		if left <= 0 or not bag.is_allowed(item):
			continue
		var room := bag.get_room_for(item)
		var units := mini(left, maxi(floori(room / rule.yield_mult), 1))
		var count := mini(floori(units * rule.yield_mult + UNIT_EPSILON), room)
		if count > 0:
			count = bag.add(item, count)
		if count <= 0 or units < left:
			bag.notify_full()
		if count <= 0:
			continue
		if is_fruit:
			bush.harvest_fruit(units, dino.bag, gained)
		else:
			bush.harvest_fiber(units)
		gained[item] = int(gained.get(item, 0)) + count
		total += count
	if total > 0:
		HitEffects.report_leaves(bush, total)
		# Levado tudo o que a espécie coleta, o arbusto sai inteiro e renasce cheio. Se a
		# carga encheu antes, o resto fica para o próximo golpe.
		if not _bush_has_material(bush, dino.species):
			bush.remove_harvested()


## Põe na carga e tira da fonte, uma unidade da reserva por vez; cada uma entrega `yield_mult`
## itens (carga quase cheia: o que couber). Carga sem espaço: nada entra, nada sai da reserva
## e o cavaleiro é avisado. `is_available` diz se a fonte ainda tem o que dar (o último ponto
## de uma árvore a derruba); `take` tira da fonte. `source` guarda os restos fracionários.
func _deliver(source: Node3D, item: ItemData, units: float, yield_mult: float, gained: Dictionary, is_available: Callable, take: Callable) -> void:
	var bag := dino.bag
	if not bag.is_allowed(item):
		return
	if bag.get_room_for(item) <= 0:
		bag.notify_full()
		return
	var key := "%d:%s" % [source.get_instance_id(), item.id]
	if _remainders.size() > MAX_REMAINDERS:
		_remainders.clear()
	var total: float = _remainders.get(key, 0.0) + units
	var whole := floori(total + UNIT_EPSILON)
	_remainders[key] = maxf(total - float(whole), 0.0)
	var yield_key := key + ":yield"
	for i in whole:
		if not is_available.call():
			break
		var due: float = _remainders.get(yield_key, 0.0) + yield_mult
		var count := floori(due + UNIT_EPSILON)
		var added := bag.add(item, mini(count, bag.get_room_for(item)))
		if added < count:
			bag.notify_full()
		if added == 0:
			break
		_remainders[yield_key] = maxf(due - float(count), 0.0)
		take.call()
		gained[item] = int(gained.get(item, 0)) + added


func _find_rule(source: GatherRule.Source) -> GatherRule:
	for rule in dino.species.gather_rules:
		if rule != null and rule.source == source:
			return rule
	return null


## Cada golpe tira uma fração da carcaça cheia (carne + couro + quitina) proporcional ao poder
## do golpe (GatherRule.per_strength = fração por ponto de poder), nunca mais que 1/3: o mais
## forte leva CARCASS_MIN_STRIKES golpes e os fracos, mais.
## Carnívoro domado golpeando uma carcaça (do selvagem, do domado ou do que ele mesmo matou):
## tira carne, couro e quitina, sempre o tipo que tem mais sobrando que a carga aceita e que
## cabe. O corpo pode acabar no meio do golpe (outro dino ou jogador levou o resto): cada
## unidade confere antes. O rendimento da espécie (GatherRule.yield_mult) multiplica o que cada
## unidade da reserva entrega (_take_with_yield). Sela e carga do corpo nunca saem por aqui, só pelo [E] (Dino.harvest).
func _gather_carcass(body: Dino, share: float, gained: Dictionary) -> void:
	var rule := _find_rule(GatherRule.Source.CARCASS)
	if rule == null:
		return
	var bag := dino.bag
	var fraction := rule.get_units(dino.get_strike_power(), dino.genes.get_effective_points(DinoGenes.Attribute.APTITUDE))
	var units := body.carcass.get_full_total() * minf(fraction, 1.0 / CARCASS_MIN_STRIKES) * share
	var key := "%d:carcass" % body.get_instance_id()
	if _remainders.size() > MAX_REMAINDERS:
		_remainders.clear()
	var total: float = _remainders.get(key, 0.0) + units
	var whole := floori(total + UNIT_EPSILON)
	_remainders[key] = maxf(total - float(whole), 0.0)
	for i in whole:
		if body.is_queued_for_deletion() or not body.carcass.has_stock():
			break
		var kind := body.carcass.pick_for(bag)
		if kind < 0:
			bag.notify_full()
			break
		var item := body.carcass.get_item(kind as Carcass.Kind)
		if not _take_with_yield(body, kind as Carcass.Kind, item, rule.yield_mult, gained):
			bag.notify_full()
			break
	# Acabou a carcaça de um selvagem (ou de um domado sem sela nem carga): o corpo some.
	if not body.is_queued_for_deletion() and not body.carcass.has_stock():
		body.clear_corpse_if_empty()


## Tira uma unidade da reserva do corpo e entrega `yield_mult` itens do tipo (rendimento da
## espécie): vai para a carga o que couber e o que sobrar (fração, ou carga quase cheia) fica
## guardado, por corpo e tipo, para a próxima unidade. Assim o golpe nunca cria item, e uma
## carga pequena (Comp, 3 kg) ainda recebe parte do rendimento; o guardado só se perde se o
## corpo acabar antes. Devolve false, sem tirar nada, se não coube nada.
func _take_with_yield(body: Dino, kind: Carcass.Kind, item: ItemData, yield_mult: float, gained: Dictionary) -> bool:
	var key := "%d:yield:%d" % [body.get_instance_id(), kind]
	var total: float = _remainders.get(key, 0.0) + yield_mult
	var bag := dino.bag
	var count := mini(floori(total + UNIT_EPSILON), bag.get_room_for_aged(item, body.carcass.get_age_seconds()))
	if count <= 0 or not body.carcass.take_one(kind):
		return false
	# A carne leva a idade do corpo, como na mochila (os outros materiais não estragam).
	if bag.add_aged(item, count, body.carcass.get_age_seconds()) != count:
		# Não deve acontecer (a sobra foi conferida): se acontecer, o erro aparece em vez de sumir item.
		push_error("StrikeGatherer: a carga recusou %d de %s depois de conferir o espaço" % [count, item.id])
	_remainders[key] = maxf(total - float(count), 0.0)
	gained[item] = int(gained.get(item, 0)) + count
	return true
