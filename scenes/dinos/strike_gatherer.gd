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
## Folga contra erro de ponto flutuante ao arredondar unidades (0,03 x 20 x 10 golpes).
const UNIT_EPSILON: float = 0.0001
## Quantos restos guardar antes de esquecer todos (fontes que sumiram não voltam).
const MAX_REMAINDERS: int = 128

var dino: Dino

## Resto fracionário por fonte (id da instância): o que sobra de um golpe soma ao seguinte
## na mesma fonte. Não vai ao save (perde-se menos de 1 unidade ao recarregar).
var _remainders: Dictionary[String, float] = {}
## Arbusto com dois materiais (Parasauro): a cada golpe de arbusto troca fruta e fibra.
var _bush_turn: int = 0


## Fontes que a espécie coleta ao alcance do golpe: {node, distance, in_arc}, da mais
## perto para a mais longe. Alcance: do centro do dino ao centro da fonte, até
## attack_range + raio da fonte e a 2 m de altura; in_arc diz se está no arco do golpe.
## Estático porque o contorno de mira (GatherAim) também usa, no computador do cavaleiro.
static func scan(from: Dino) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var species := from.species
	var tree := from.get_tree()
	if species.has_gather_source(GatherRule.Source.TREE):
		for node: Node in tree.get_nodes_in_group(Dino.TREES_GROUP):
			var source := node as ResourceNode
			if source != null and source.is_harvestable():
				_add_if_reached(found, from, source, source.get_hit_radius())
	if species.has_gather_source(GatherRule.Source.BUSH_FRUIT) or species.has_gather_source(GatherRule.Source.BUSH_FIBER):
		for node: Node in tree.get_nodes_in_group(Bush.BUSHES_GROUP):
			var bush := node as Bush
			if bush != null and _bush_has_material(bush, species):
				_add_if_reached(found, from, bush, Bush.HIT_RADIUS)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	return found


static func _add_if_reached(found: Array[Dictionary], from: Dino, node: Node3D, radius: float) -> void:
	var offset := node.global_position - from.global_position
	if absf(offset.y) > Dino.STRIKE_HEIGHT:
		return
	offset.y = 0.0
	if offset.length() > from.species.attack_range + radius:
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
	var touched_bush := false
	for target in targets:
		if target is Bush:
			touched_bush = true
			_gather_bush(target as Bush, share, gained)
		else:
			_gather_tree(target as ResourceNode, share, gained)
	if touched_bush:
		_bush_turn += 1
	return gained


func _gather_tree(tree: ResourceNode, share: float, gained: Dictionary) -> void:
	var rule := _find_rule(GatherRule.Source.TREE)
	if rule == null or rule.item == null:
		return
	var units := rule.get_units(dino.get_strike_power(), dino.genes.get_effective_points(DinoGenes.Attribute.APTITUDE)) * share
	var item := rule.item
	_deliver(tree, item, units, gained, tree.is_harvestable, func() -> void: tree.consume(item, dino.global_position, dino))


func _gather_bush(bush: Bush, share: float, gained: Dictionary) -> void:
	var rule := _pick_bush_rule(bush)
	if rule == null:
		return
	var is_fruit := rule.source == GatherRule.Source.BUSH_FRUIT
	var item := bush.fruit_item if is_fruit else bush.fiber_item
	var units := rule.get_units(dino.get_strike_power(), dino.genes.get_effective_points(DinoGenes.Attribute.APTITUDE)) * share
	if is_fruit:
		_deliver(bush, item, units, gained, func() -> bool: return bush.fruit_left > 0, func() -> void: bush.harvest_fruit(1))
	else:
		_deliver(bush, item, units, gained, func() -> bool: return bush.fiber_left > 0, func() -> void: bush.harvest_fiber(1))


## Fruta e fibra alternam a cada golpe; se o material da vez acabou no arbusto, vai o outro.
func _pick_bush_rule(bush: Bush) -> GatherRule:
	var rules: Array[GatherRule] = []
	for rule in dino.species.gather_rules:
		if rule != null and rule.source in [GatherRule.Source.BUSH_FRUIT, GatherRule.Source.BUSH_FIBER]:
			rules.append(rule)
	for i in rules.size():
		var rule := rules[(_bush_turn + i) % rules.size()]
		var left := bush.fruit_left if rule.source == GatherRule.Source.BUSH_FRUIT else bush.fiber_left
		if left > 0:
			return rule
	return null


## Põe na carga e tira da fonte, uma unidade por vez. Carga sem espaço: nada entra, nada
## sai da reserva e o cavaleiro é avisado. `is_available` diz se a fonte ainda tem o
## que dar (o último ponto de uma árvore a derruba); `take` tira da fonte. `source` guarda o
## resto fracionário.
func _deliver(source: Node3D, item: ItemData, units: float, gained: Dictionary, is_available: Callable, take: Callable) -> void:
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
	for i in whole:
		if not is_available.call():
			break
		if bag.add(item, 1) == 0:
			bag.notify_full()
			break
		take.call()
		gained[item] = int(gained.get(item, 0)) + 1


func _find_rule(source: GatherRule.Source) -> GatherRule:
	for rule in dino.species.gather_rules:
		if rule != null and rule.source == source:
			return rule
	return null
