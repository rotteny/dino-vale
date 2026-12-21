class_name FertileEgg
extends Node3D
## Ovo fértil no mundo. Não é item: não dá para pegar nem carregar, ele choca
## onde caiu, se houver uma fonte de calor por perto (ver HEAT_GROUP).
##
## Com calor, a incubação avança até virar filhote. No frio, a integridade cai
## até o ovo estragar. Passado spoil_seconds de idade, ele estraga de qualquer jeito.
##
## Só quem hospeda roda a lógica (tick). Os outros computadores recebem a
## incubação e a integridade pelo StateSync e só mostram a placa.

## Emitido ao chocar. Quem escuta (o mundo) cria o filhote com estes dados.
signal hatched(birth: Dictionary)
## Emitido quando o ovo estraga. Ele some sem virar item.
signal spoiled

## Grupo das fontes de calor (a fogueira entra nele). Se a fonte tiver
## is_lit(), só conta acesa.
const HEAT_GROUP: StringName = &"heat_source"
## Distância máxima até uma fonte de calor, em metros.
const HEAT_RADIUS: float = 6.0
const MAX_OWNER_LENGTH: int = 20

## Segundos de incubação no calor até nascer.
@export var hatch_seconds: float = 300.0
## Segundos de idade até estragar.
@export var spoil_seconds: float = 900.0
## Integridade perdida por segundo no frio (100 em 300 s).
@export var integrity_loss_per_second: float = 100.0 / 300.0

var species_id: StringName
var child_points: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var child_values: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var child_potential: PackedInt32Array = PackedInt32Array()
var child_sex: DinoGenes.Sex = DinoGenes.Sex.FEMALE
var mutations: int = 0
var mutated_attr: int = -1
## Nome do dono, no mesmo formato da doma (ver Taming).
var owner_name: String = ""
var age: float = 0.0
var incubation: float = 0.0
## De 0 a 100.
var integrity: float = 100.0
## Se há calor por perto agora. Replicado só para a placa.
var is_warm: bool = false

var _is_finished: bool = false

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _label: Label3D = $Label


func _ready() -> void:
	_paint()
	_refresh_label()
	if is_multiplayer_authority():
		return
	set_physics_process(false)
	$StateSync.delta_synchronized.connect(_refresh_label)


func _physics_process(delta: float) -> void:
	tick(delta)


## Avança um passo. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if _is_finished:
		return
	age += delta
	is_warm = has_heat()
	if is_warm:
		incubation += delta
	else:
		integrity = maxf(integrity - integrity_loss_per_second * delta, 0.0)
	_refresh_label()
	if incubation >= hatch_seconds:
		_finish()
		hatched.emit(get_birth_data())
	elif age >= spoil_seconds or integrity <= 0.0:
		_finish()
		spoiled.emit()


## Há uma fonte de calor acesa a até HEAT_RADIUS.
func has_heat() -> bool:
	for source: Node3D in get_tree().get_nodes_in_group(HEAT_GROUP):
		if source.has_method("is_lit") and not source.is_lit():
			continue
		if source.global_position.distance_to(global_position) <= HEAT_RADIUS:
			return true
	return false


func get_child_genes() -> DinoGenes:
	var genes := DinoGenes.new()
	genes.sex = child_sex
	genes.points = child_points
	genes.values = child_values
	genes.potential = child_potential
	genes.mutations = mutations
	genes.mutated_attr = mutated_attr
	return genes


## O que o mundo precisa para criar o filhote (ver Dino.birth_data).
func get_birth_data() -> Dictionary:
	return {
		"species": String(species_id),
		"genes": get_child_genes().to_dict(),
		"owner": owner_name,
	}


## Preenche o ovo com dados do pedido de spawn ou do save. É dado de fora, então
## cada campo é conferido e limitado. Devolve false se a espécie não existe.
func load_data(data: Dictionary) -> bool:
	var id := StringName(str(data.get("species", "")))
	if not Catalog.has_species(id):
		return false
	species_id = id
	var genes := DinoGenes.from_dict(data.get("genes", {}))
	child_points = genes.points
	child_values = genes.values
	child_potential = genes.potential
	child_sex = genes.sex
	mutations = genes.mutations
	mutated_attr = genes.mutated_attr
	owner_name = str(data.get("owner", "")).strip_edges().left(MAX_OWNER_LENGTH)
	age = _read_number(data.get("age"), 0.0, spoil_seconds)
	incubation = _read_number(data.get("incubation"), 0.0, hatch_seconds)
	integrity = _read_number(data.get("integrity"), 100.0, 100.0)
	return true


## Tudo que o save guarda do ovo, menos a posição (o mundo cuida dela).
func get_save_data() -> Dictionary:
	return {
		"species": String(species_id),
		"genes": get_child_genes().to_dict(),
		"owner": owner_name,
		"age": age,
		"incubation": incubation,
		"integrity": integrity,
	}


func get_incubation_fraction() -> float:
	return clampf(incubation / hatch_seconds, 0.0, 1.0)


func _finish() -> void:
	_is_finished = true
	queue_free()


func _paint() -> void:
	if not Catalog.has_species(species_id):
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Catalog.get_species(species_id).egg_color
	_mesh.material_override = material


func _refresh_label() -> void:
	_label.text = tr("EGG_LABEL").format({
		"state": tr("EGG_WARM" if is_warm else "EGG_COLD"),
		"percent": roundi(get_incubation_fraction() * 100.0),
		"integrity": roundi(integrity),
	})


## Número vindo de fora: só finito e entre 0 e o máximo; senão, o padrão.
func _read_number(value: Variant, fallback: float, maximum: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), 0.0, maximum)
	return fallback
