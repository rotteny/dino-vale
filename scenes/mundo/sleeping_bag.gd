class_name SleepingBag
extends Interactable
## Saco de dormir e cama instalados: o jogador que os escolhe renasce neles ao morrer.
##
## Cada jogador tem um só ponto de renascimento. Escolher outro (saco ou cama, eles
## dividem o mesmo vínculo) solta o anterior. O vínculo é o nome do jogador (como o dono
## de um dino), então vale depois de sair e voltar à partida. Sem ponto (destruído,
## removido) o jogador renasce num lugar aleatório.
## O saco tem 1 vaga; a cama de madeira (outra cena, este mesmo script) tem 2.

const GROUP: StringName = &"sleeping_bags"
## Tamanho máximo aceito para o nome vindo do save.
const MAX_NAME_LENGTH: int = 40
## Teto de vagas aceito (o `slots` vem da cena, mas o save não é confiável).
const MAX_SLOTS: int = 8
## Altura acima do ponto onde o jogador reaparece, em metros.
const RESPAWN_HEIGHT: float = 0.4

## Quantas pessoas podem se vincular a este ponto.
@export_range(1, 8) var slots: int = 1
## Tipo na tela de morte (ver RespawnRules.POINT_KINDS).
@export var respawn_kind: StringName = &"sleeping_bag"

## Nomes dos jogadores que renascem aqui (vazio = livre). Replicado pela rede.
var bound_names: PackedStringArray = PackedStringArray():
	set(value):
		bound_names = value
		prompt_changed.emit()

## Atalho para o primeiro nome (compatível com o saco de 1 vaga). Escrever "" libera tudo.
var bound_name: String:
	get:
		return bound_names[0] if not bound_names.is_empty() else ""
	set(value):
		bound_names = PackedStringArray() if value.is_empty() else PackedStringArray([value])


## O ponto (saco ou cama) onde este jogador renasce, ou null se ele não tem (ou foi removido).
static func find_for(tree: SceneTree, wanted_name: String) -> SleepingBag:
	if wanted_name.is_empty():
		return null
	for bag: SleepingBag in tree.get_nodes_in_group(GROUP):
		if bag.owns(wanted_name) and not bag.is_queued_for_deletion():
			return bag
	return null


func _ready() -> void:
	add_to_group(GROUP)
	# Também é um ponto de renascimento genérico (a tela de morte pergunta ao grupo).
	add_to_group(RespawnRules.GROUP)


func owns(player_name: String) -> bool:
	return not player_name.is_empty() and bound_names.has(player_name)


func is_full() -> bool:
	return bound_names.size() >= slots


## Vincula o jogador. Solta antes o ponto anterior dele. Falso se o nome é vazio ou a cama está cheia.
func bind(player_name: String) -> bool:
	if player_name.is_empty() or player_name.length() > MAX_NAME_LENGTH:
		return false
	if owns(player_name):
		return true
	if is_full():
		return false
	if get_tree() != null:
		for other: SleepingBag in get_tree().get_nodes_in_group(GROUP):
			if other != self:
				other.unbind(player_name)
	var names := bound_names.duplicate()
	names.append(player_name)
	bound_names = names
	return true


func unbind(player_name: String) -> void:
	var index := bound_names.find(player_name)
	if index < 0:
		return
	var names := bound_names.duplicate()
	names.remove_at(index)
	bound_names = names


## Que tipo de ponto de renascimento é este (ver RespawnRules.POINT_KINDS).
func get_respawn_kind() -> StringName:
	return respawn_kind


## O primeiro jogador que renasce aqui (vazio = livre).
func get_respawn_owner() -> String:
	return bound_name


## Este jogador renasce aqui? (a cama tem mais de um nome)
func is_respawn_owner(player_name: String) -> bool:
	return owns(player_name)


## Onde o jogador reaparece.
func get_respawn_position() -> Vector3:
	return global_position + Vector3(0.0, RESPAWN_HEIGHT, 0.0)


func get_prompt() -> String:
	var local := Player.get_local(get_tree())
	if local != null and owns(local.player_name):
		return tr("PROMPT_SPAWN_MINE")
	if is_full():
		var key := "PROMPT_SPAWN_OTHER" if slots == 1 else "PROMPT_BED_FULL"
		return tr(key).format({"name": ", ".join(bound_names)})
	return tr("PROMPT_SET_SPAWN")


## Só quem hospeda chega aqui. O ponto de outro jogador não é tomado.
func interact(player: Player) -> void:
	if player.player_name.is_empty() or owns(player.player_name):
		return
	if not bind(player.player_name):
		player.send_activity(&"warn", "LOG_BED_FULL")
		return
	player.send_activity(&"info", "LOG_SPAWN_SET")


func get_save_data() -> Dictionary:
	# "owner" continua para quem lê o save antigo; "owners" guarda todos.
	return {"owner": bound_name, "owners": Array(bound_names)}


## Dado de arquivo não é confiável: o que não for texto é ignorado e a lista respeita as vagas.
func load_save_data(data: Dictionary) -> void:
	var names := PackedStringArray()
	var saved: Variant = data.get("owners")
	if saved is Array:
		for entry: Variant in saved:
			_add_saved_name(names, entry)
	else:
		_add_saved_name(names, data.get("owner", ""))
	bound_names = names


func _add_saved_name(names: PackedStringArray, entry: Variant) -> void:
	if not entry is String:
		return
	var clean := (entry as String).left(MAX_NAME_LENGTH)
	if not clean.is_empty() and not names.has(clean) and names.size() < mini(slots, MAX_SLOTS):
		names.append(clean)
