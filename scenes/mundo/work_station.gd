class_name WorkStation
extends Interactable
## Posto de trabalho: um dino domado da função certa trabalha perto dele e o
## que ele produz fica guardado aqui, até o jogador pegar.
##
## Hoje só o ninhal (galinheiro) usa este script. A serraria é uma máquina do
## jogador (Sawmill): nenhum dino trabalha nela.

const STATIONS_GROUP: StringName = &"work_stations"

## Função do posto. Só trabalha nele a espécie com a mesma work_kind.
@export var kind: StringName
@export var name_key: String
@export var product: ItemData
@export var capacity: int = 100

## Quanto produto está guardado. Só quem hospeda altera; os outros recebem.
var stored: int = 0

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


func is_full() -> bool:
	return stored >= capacity


func add_product(amount: int) -> void:
	stored = mini(stored + maxi(amount, 0), capacity)
	_refresh()


func get_prompt() -> String:
	return tr("PROMPT_TAKE_PRODUCT").format({
		"station": tr(name_key),
		"item": tr(product.name_key),
		"count": stored,
		"capacity": capacity,
	})


## Passa para o inventário o que couber.
func interact(player: Player) -> void:
	stored -= player.inventory.add_item(product, stored)
	_refresh()


## O que está guardado, como {id: quantidade}, para cair no chão se o posto quebrar.
func get_drop_contents() -> Dictionary:
	var drops := {}
	if product != null and stored > 0:
		drops[String(product.id)] = stored
	return drops


func get_save_data() -> Dictionary:
	return {"stored": stored}


func load_save_data(data: Dictionary) -> void:
	stored = clampi(int(data["stored"]), 0, capacity)
	_refresh()


func _refresh() -> void:
	_count_label.text = "%s %d/%d" % [tr(product.name_key), stored, capacity]
	prompt_changed.emit()
