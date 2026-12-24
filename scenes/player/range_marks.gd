class_name RangeMarks
extends Node
## Ícones sobre a cabeça e anéis de alcance. Só visual, local e sem rede.
##
## Cocho: os dinos que comem de um cocho ganham o ícone enquanto o jogador posiciona um cocho
## (prévia e cochos já feitos) ou mira ou está perto de um cocho.
## Cuidado: perto ou mirando um Parasauro seu em modo vigilante, aparece o anel dele e o ícone
## sobre os filhotes que ele cuida (o cuidado vale sempre; o modo só decide o que se vê).
## Choco: perto ou mirando um Citipati seu na ordem "ficar", aparece o anel dele e o ícone
## sobre os ovos que ele aquece. A conta roda num tique lento, nunca por quadro.
## Barrinhas do ovo: só a até 6 m do jogador ou com a mira em cima (tela limpa).

const TICK_SECONDS: float = 0.3
## Distância do jogador a um cocho (ou à borda do corpo do cuidador) para contar como perto.
const NEAR_DISTANCE: float = 4.0
## Distância do ponto da mira ao cocho para contar como mirado, em metros.
const AIM_DISTANCE: float = 1.0
## Distâncias para mostrar as barrinhas de um ovo: do jogador, e do ponto da mira.
const EGG_BARS_DISTANCE: float = 6.0
const EGG_AIM_DISTANCE: float = 0.6
const FEED_ICON: Texture2D = preload("res://assets/ui/feeder_mark.svg")
const CARE_ICON: Texture2D = preload("res://assets/ui/care_mark.svg")
const FEED_COLOR := Color(1.0, 0.82, 0.35)
const CARE_COLOR := Color(0.5, 0.85, 1.0)
const CARE_RING_COLOR := Color(0.5, 0.85, 1.0, 0.5)
const FEED_MARK: String = "FeederMark"
const CARE_MARK: String = "CareMark"
const BROOD_COLOR := Color(1.0, 0.6, 0.3)
const BROOD_RING_COLOR := Color(1.0, 0.6, 0.3, 0.5)
const BROOD_MARK: String = "BroodMark"
## Altura do ícone sobre o ovo, em metros (acima das barrinhas dele).
const EGG_MARK_HEIGHT: float = 1.35
## Altura acima da placa do dino, em metros.
const HEIGHT_OVER_PLATE: float = 0.55
## Quanto o ícone de cuidado sobe quando o dino também tem o do cocho (pixels da textura).
const STACK_OFFSET: float = 40.0

var builder: Builder
var _left: float = 0.0
## Dinos com o ícone ligado, por id de instância.
var _fed: Dictionary[int, Sprite3D] = {}
var _cared: Dictionary[int, Sprite3D] = {}
## Anéis dos cuidadores em foco, por id de instância.
var _care_rings: Dictionary[int, RangeRing] = {}
## Ícones dos ovos aquecidos e anéis dos chocadores em foco.
var _brooded: Dictionary[int, Sprite3D] = {}
var _brood_rings: Dictionary[int, RangeRing] = {}
## Ovos com as barrinhas ligadas, por id de instância.
var _barred: Dictionary[int, FertileEgg] = {}


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		refresh()


## Recalcula já os ícones e os anéis.
func refresh() -> void:
	_left = TICK_SECONDS
	var player := builder.player
	var kit := builder.get_placing_kit()
	var aim := player.get_aim_point()
	var anchors := _get_feeder_anchors(player, kit, aim)
	var dinos: Array[Dino] = []
	var carers: Array[Dino] = []
	var sitters: Array[Dino] = []
	for node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := node as Dino
		if dino == null:
			continue
		dinos.append(dino)
		if kit != null or player.is_dead():
			continue
		if dino.watch_mode and Caretaker.is_able(dino) and _is_focused(dino, player, aim):
			carers.append(dino)
		if Brooder.is_able(dino) and _is_focused(dino, player, aim):
			sitters.append(dino)

	var fed: Dictionary[int, Sprite3D] = {}
	var cared: Dictionary[int, Sprite3D] = {}
	for dino in dinos:
		if not anchors.is_empty() and dino.can_eat_from_feeders():
			for anchor in anchors:
				if dino.is_in_feed_range(anchor):
					fed[dino.get_instance_id()] = _show_mark(dino, FEED_MARK, FEED_ICON, FEED_COLOR)
					break
		for carer in carers:
			if _is_cared_by(dino, carer):
				var mark := _show_mark(dino, CARE_MARK, CARE_ICON, CARE_COLOR)
				mark.offset.y = STACK_OFFSET if fed.has(dino.get_instance_id()) else 0.0
				cared[dino.get_instance_id()] = mark
				break
	_hide_missing(_fed, fed)
	_hide_missing(_cared, cared)
	_fed = fed
	_cared = cared
	_care_rings = _update_rings(_care_rings, carers, CARE_RING_COLOR, func(dino: Dino) -> float: return dino.species.care_radius)
	_brood_rings = _update_rings(_brood_rings, sitters, BROOD_RING_COLOR, func(dino: Dino) -> float: return dino.species.brood_radius)
	_update_egg_marks(sitters)
	_update_egg_bars(player, aim)


## Quem está com cada ícone e os anéis de cuidado, para o teste.
func get_fed_ids() -> Array[int]:
	return _fed.keys()


func get_cared_ids() -> Array[int]:
	return _cared.keys()


func get_care_rings() -> Array[RangeRing]:
	return _care_rings.values()


func get_brooded_ids() -> Array[int]:
	return _brooded.keys()


func get_brood_rings() -> Array[RangeRing]:
	return _brood_rings.values()


## Liga as barrinhas dos ovos perto do jogador ou na mira e desliga as outras.
func _update_egg_bars(player: Player, aim: Vector3) -> void:
	var shown: Dictionary[int, FertileEgg] = {}
	if not player.is_dead():
		for spot: Array in [[player.global_position, EGG_BARS_DISTANCE], [aim, EGG_AIM_DISTANCE]]:
			var center: Vector3 = spot[0]
			var reach: float = spot[1]
			for egg: FertileEgg in FertileEgg.find_near(center, reach):
				if egg.global_position.distance_to(center) <= reach:
					shown[egg.get_instance_id()] = egg
	for id in _barred:
		# O ovo pode ter chocado ou sido pego.
		if not shown.has(id) and is_instance_valid(_barred[id]):
			_barred[id].set_bars_visible(false)
	for id in shown:
		shown[id].set_bars_visible(true)
	_barred = shown


## De onde medir o alcance dos cochos: nenhum ponto = nenhum ícone.
func _get_feeder_anchors(player: Player, kit: ItemData, aim: Vector3) -> Array[Vector3]:
	var anchors: Array[Vector3] = []
	var placing := kit != null and kit.placement_range_group == Feeder.FEEDERS_GROUP
	if placing:
		anchors.append(builder.get_ghost().global_position)
	elif kit != null or player.is_dead():
		return anchors
	for feeder: Feeder in get_tree().get_nodes_in_group(Feeder.FEEDERS_GROUP):
		var at := feeder.global_position
		if placing or at.distance_to(player.global_position) <= NEAR_DISTANCE or at.distance_to(aim) <= AIM_DISTANCE:
			anchors.append(at)
	return anchors


## Um dino do próprio jogador, perto ou na mira. (Com a tela do dino aberta o jogador está perto.)
func _is_focused(dino: Dino, player: Player, aim: Vector3) -> bool:
	if not dino.taming.is_owned_by(player):
		return false
	var half := dino.species.body_length * 0.5
	return (
		dino.global_position.distance_to(player.global_position) - half <= NEAR_DISTANCE
		or dino.global_position.distance_to(aim) <= half
	)


## `is_cared` vem do host e já respeita o limite do cuidador. O raio e o dono dizem de qual
## cuidador; quando este computador sabe quem segura o filhote, vale ele.
func _is_cared_by(young: Dino, carer: Dino) -> bool:
	if young == carer or not young.is_cared or young.is_adult() or young.health.is_dead():
		return false
	if young.taming.get_owner_name() != carer.taming.get_owner_name():
		return false
	if young.global_position.distance_to(carer.global_position) > carer.species.care_radius:
		return false
	var holder := young.caretaker
	return holder == null or not is_instance_valid(holder) or holder.dino == carer


## Ícone sobre cada ovo que um dos chocadores em foco está aquecendo (`is_brooded` vem do host).
func _update_egg_marks(sitters: Array[Dino]) -> void:
	var brooded: Dictionary[int, Sprite3D] = {}
	if not sitters.is_empty():
		for egg: FertileEgg in get_tree().get_nodes_in_group(FertileEgg.EGGS_GROUP):
			if not egg.is_brooded:
				continue
			for sitter in sitters:
				if egg.global_position.distance_to(sitter.global_position) <= sitter.species.brood_radius:
					var mark := _get_mark(egg, BROOD_MARK, CARE_ICON, BROOD_COLOR)
					mark.position.y = EGG_MARK_HEIGHT
					brooded[egg.get_instance_id()] = mark
					break
	_hide_missing(_brooded, brooded)
	_brooded = brooded


## Um anel por dino em foco; devolve os anéis de agora e apaga os que sobraram.
func _update_rings(before: Dictionary[int, RangeRing], dinos: Array[Dino], color: Color, radius_of: Callable) -> Dictionary[int, RangeRing]:
	var rings: Dictionary[int, RangeRing] = {}
	for dino in dinos:
		var id := dino.get_instance_id()
		var ring: RangeRing = before.get(id)
		if ring == null:
			ring = RangeRing.new(radius_of.call(dino))
			ring.set_color(color)
			add_child(ring)
		ring.place(dino.global_position)
		rings[id] = ring
	for id in before:
		if not rings.has(id):
			before[id].queue_free()
	return rings


func _hide_missing(before: Dictionary[int, Sprite3D], now: Dictionary[int, Sprite3D]) -> void:
	for id in before:
		# O dino pode ter sido removido, e o ícone junto com ele.
		if not now.has(id) and is_instance_valid(before[id]):
			before[id].visible = false


func _show_mark(dino: Dino, mark_name: String, texture: Texture2D, color: Color) -> Sprite3D:
	var mark := _get_mark(dino, mark_name, texture, color)
	mark.position.y = dino.get_plate_height() + HEIGHT_OVER_PLATE
	return mark


## O ícone `mark_name` deste nó, criado na primeira vez, já visível.
func _get_mark(target: Node3D, mark_name: String, texture: Texture2D, color: Color) -> Sprite3D:
	var mark := target.get_node_or_null(mark_name) as Sprite3D
	if mark == null:
		mark = Sprite3D.new()
		mark.name = mark_name
		mark.texture = texture
		mark.modulate = color
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		# Mesmo tamanho na tela a qualquer distância: o alcance passa de 20 m.
		mark.fixed_size = true
		mark.pixel_size = 0.0009
		mark.render_priority = 3
		target.add_child(mark)
	mark.visible = true
	return mark
