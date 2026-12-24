class_name Pickup
extends Interactable
## Item no chão, pronto para ser coletado. A forma vem do ItemData.
##
## Perecível (carne) ganha idade enquanto está no chão (só no host): ao pegar, entra fresca, velha
## ou podre conforme a idade, a mesma conta da carcaça (SpoilRules, spec A3).

## Só no host: o último pedaço foi para a mochila de alguém.
signal emptied

@export var item: ItemData
@export var amount: int = 1
## Segundos no chão (só perecível, só no host). Vai ao save e ao pickup que se cria de novo.
var age: float = 0.0
## Segundos até sumir (ovo largado no chão). 0 = não some. Só no host; vai ao save.
var life_left: float = 0.0
## Zona do ovo selvagem, para o teto por zona.
var zone_id: StringName = &""
## Vaga do mapa (PickupReturns). Vazia = item largado no chão, que não volta. Só no host.
var slot: StringName = &""

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	_mesh.mesh = item.world_mesh
	$StateSync.delta_synchronized.connect(prompt_changed.emit)
	set_physics_process(multiplayer.is_server() and (item.is_perishable() or life_left > 0.0))


func _physics_process(delta: float) -> void:
	tick(delta)


## Só quem hospeda: o perecível envelhece e o ovo selvagem some. Público para os testes.
func tick(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if life_left > 0.0:
		life_left -= delta
		if life_left <= 0.0:
			queue_free()
			return
	if item != null and item.is_perishable():
		age = minf(age + delta, item.spoil_epoch_seconds * 2.0)


func get_prompt() -> String:
	return tr("PROMPT_PICK_UP").format({"item": tr(item.name_key), "amount": amount})


## Solto no chão: não se pega através de parede.
func is_gathering() -> bool:
	return true


func interact(player: Player) -> void:
	# Só sai do chão o que coube no inventário.
	amount -= player.inventory.add_item_aged(item, amount, age)
	if amount == 0:
		emptied.emit()
		queue_free()
	else:
		prompt_changed.emit()
