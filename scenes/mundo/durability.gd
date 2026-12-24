class_name Durability
extends Area3D
## Vida de um móvel, bancada ou baú instalado (tudo o que não é peça da grade). É filho da
## construção e a própria caixa onde a mira e o golpe o alcançam.
##
## Só dino selvagem fere (StructureDamage); o jogador repara com os materiais do kit
## (Dismantler). Quem hospeda decide; os outros recebem a vida pela sincronização.

## Emitido em quem hospeda quando a vida acaba.
signal broken

const GROUP: StringName = &"durables"
## Camada de física 10: só a mira de reparo e o raio do dino a procuram.
const LAYER: int = 512
const NODE_NAME: String = "Durability"

## Vida atual. Replicada pela rede.
var health: float = 0.0
var max_health: float = 1.0
var tier: int = 0
var built_by: String = ""
## Tem corpo que barra o passo (cama e saco de dormir não têm).
var is_solid: bool = false

var _kit: ItemData
var _size: Vector3 = Vector3.ONE
var _damaged_frame: int = -1


## A vida de uma construção, ou null (peça da grade, ninho).
static func of(node: Node) -> Durability:
	return node.get_node_or_null(NODE_NAME) as Durability


## Antes de entrar na árvore: os dados vêm do kit.
func setup(kit: ItemData, owner_name: String, solid: bool) -> void:
	_kit = kit
	built_by = owner_name
	is_solid = solid
	max_health = kit.durability
	health = max_health
	tier = kit.durability_tier
	_size = kit.durability_size


func _ready() -> void:
	add_to_group(GROUP)
	var shape_node := $CollisionShape3D as CollisionShape3D
	var box := BoxShape3D.new()
	box.size = _size
	shape_node.shape = box
	shape_node.position.y = _size.y / 2.0


func get_kit() -> ItemData:
	return _kit


func is_damaged() -> bool:
	return health < max_health - 0.001


## Só quem hospeda: apanhou há pouco e ainda não aceita reparo?
func is_under_attack() -> bool:
	return _damaged_frame >= 0 and Engine.get_physics_frames() - _damaged_frame \
			< int(Structure.REPAIR_COMBAT_SECONDS * Engine.physics_ticks_per_second)


func get_repair_cost() -> Dictionary[ItemData, int]:
	return RepairRules.get_cost(_kit, health, max_health)


## O ponto da caixa (no plano) mais perto de `from`.
func closest_point(from: Vector3) -> Vector3:
	var local := to_local(from)
	local.x = clampf(local.x, -_size.x / 2.0, _size.x / 2.0)
	local.z = clampf(local.z, -_size.z / 2.0, _size.z / 2.0)
	local.y = _size.y / 2.0
	return to_global(local)


## Só quem hospeda chama. Quem decide se este atacante pode ferir é o StructureDamage.
func apply_damage(amount: float) -> void:
	if health <= 0.0 or amount <= 0.0 or not is_finite(amount):
		return
	_damaged_frame = Engine.get_physics_frames()
	health = maxf(health - amount, 0.0)
	if health <= 0.0:
		broken.emit()


## Inteiro e sem dono não grava nada: o save de antes segue igual.
func has_save_data() -> bool:
	return is_damaged() or not built_by.is_empty()


func get_save_data() -> Dictionary:
	return {"health": health, "built_by": built_by}


## Dado de save não é confiável. Vida zerada ou inválida volta cheia; não dispara `broken`.
func load_save_data(data: Variant) -> void:
	if not data is Dictionary:
		return
	var saved: Variant = (data as Dictionary).get("health")
	if (saved is float or saved is int) and is_finite(float(saved)) and float(saved) > 0.0:
		health = minf(float(saved), max_health)
	var saved_name: Variant = (data as Dictionary).get("built_by")
	if saved_name is String:
		built_by = (saved_name as String).strip_edges().left(40)
