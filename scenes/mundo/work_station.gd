class_name WorkStation
extends Interactable
## Posto de trabalho: um dino domado da função certa trabalha perto dele e o
## que ele produz fica guardado aqui, até o jogador pegar.
##
## A serraria e o ninhal usam este mesmo script; mudam só a cena e os dados.

const STATIONS_GROUP: StringName = &"work_stations"

## Função do posto. Só trabalha nele a espécie com a mesma work_kind.
@export var kind: StringName
@export var name_key: String
@export var product: ItemData
@export var capacity: int = 100
## Subproduto: a cada `bonus_every` unidades de `product` produzidas sai 1 de `bonus_product`
## (serraria: 1 palha a cada 3 madeiras). Vazio = sem subproduto.
@export var bonus_product: ItemData
@export var bonus_every: int = 3
## Se verdadeiro, o dino trabalha golpeando uma árvore perto do posto (serraria).
## Senão, ele circula em volta do posto (ninhal).
@export var needs_tree: bool = false

## Quanto produto está guardado. Só quem hospeda altera; os outros recebem.
var stored: int = 0
## Quanto subproduto está guardado (replicado como `stored`).
var bonus_stored: int = 0
## Unidades produzidas desde o último subproduto. Só quem hospeda conta.
var _produced_since_bonus: int = 0
## Verdadeiro enquanto um dino do posto não acha fonte no alcance (replicado como `stored`).
var no_source: bool = false
## Quem avisou que não acha fonte: ids dos dinos. Só quem hospeda conta.
var _starved: Dictionary = {}

@onready var _count_label: Label3D = $CountLabel


## O posto da função pedida mais perto do ponto, dentro do alcance, ou nada.
static func find_nearest(tree: SceneTree, wanted_kind: StringName, spot: Vector3, max_distance: float) -> WorkStation:
	var nearest: WorkStation = null
	var best := max_distance
	for station: WorkStation in tree.get_nodes_in_group(STATIONS_GROUP):
		var distance := station.global_position.distance_to(spot)
		if station.kind == wanted_kind and distance <= best:
			nearest = station
			best = distance
	return nearest


func _ready() -> void:
	add_to_group(STATIONS_GROUP)
	$StateSync.delta_synchronized.connect(_refresh)
	_refresh()


## O dino avisa se achou fonte (`found`) ou não. Só quem hospeda chama.
func report_source(dino: Node, found: bool) -> void:
	if found:
		_starved.erase(dino.get_instance_id())
	else:
		_starved[dino.get_instance_id()] = true
	for id: int in _starved.keys():
		if not is_instance_id_valid(id):
			_starved.erase(id)
	var starved := not _starved.is_empty()
	if starved != no_source:
		no_source = starved
		_refresh()


func is_full() -> bool:
	return stored >= capacity


func add_product(amount: int) -> void:
	for i in maxi(amount, 0):
		if stored >= capacity:
			break
		stored += 1
		if bonus_product == null:
			continue
		_produced_since_bonus += 1
		if _produced_since_bonus >= maxi(bonus_every, 1):
			_produced_since_bonus = 0
			bonus_stored = mini(bonus_stored + 1, capacity)
	_refresh()


func get_prompt() -> String:
	var text := tr("PROMPT_TAKE_PRODUCT").format({
		"station": tr(name_key),
		"item": tr(product.name_key),
		"count": stored,
		"capacity": capacity,
	})
	if bonus_product != null and bonus_stored > 0:
		text += " + %s x%d" % [tr(bonus_product.name_key), bonus_stored]
	if no_source:
		text += "\n" + tr("PROMPT_WORK_NO_SOURCE").format({"station": tr(name_key)})
	return text


## Passa para o inventário o que couber (produto e subproduto).
func interact(player: Player) -> void:
	stored -= player.inventory.add_item(product, stored)
	if bonus_product != null:
		bonus_stored -= player.inventory.add_item(bonus_product, bonus_stored)
	_refresh()


## O que está guardado, como {id: quantidade}, para cair no chão se o posto quebrar.
func get_drop_contents() -> Dictionary:
	var drops := {}
	if product != null and stored > 0:
		drops[String(product.id)] = stored
	if bonus_product != null and bonus_stored > 0:
		drops[String(bonus_product.id)] = int(drops.get(String(bonus_product.id), 0)) + bonus_stored
	return drops


func get_save_data() -> Dictionary:
	return {"stored": stored, "bonus_stored": bonus_stored, "produced_since_bonus": _produced_since_bonus}


func load_save_data(data: Dictionary) -> void:
	stored = clampi(int(data["stored"]), 0, capacity)
	# Saves antigos não têm o subproduto.
	bonus_stored = clampi(int(data.get("bonus_stored", 0)), 0, capacity)
	_produced_since_bonus = maxi(int(data.get("produced_since_bonus", 0)), 0)
	_refresh()


func _refresh() -> void:
	_count_label.text = "%s %d/%d" % [tr(product.name_key), stored, capacity]
	if bonus_product != null and bonus_stored > 0:
		_count_label.text += "\n%s %d" % [tr(bonus_product.name_key), bonus_stored]
	prompt_changed.emit()
