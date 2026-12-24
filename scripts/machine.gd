class_name Machine
extends Interactable
## Máquina com inventário (fogueira, forja, serraria, composteira, galinheiro, panela e pilão): o
## [E] abre a tela de dois lados (MachinePanel) e tudo o que entra ou sai passa por aqui.
##
## Só quem hospeda altera o estado. Todo pedido do cliente é conferido: máquina aberta por quem
## pede, jogador vivo e ao alcance, quantidade dentro da faixa; o encaixe cada máquina confere em
## `apply_move`. Os outros computadores recebem o estado pelo StateSync da cena.

## Aviso ou recusa para o jogador (chave de texts.csv).
signal notice(text_key: String)
## O estado mudou (nos dois lados): o painel se atualiza.
signal changed

## O painel de máquina deste computador ouve este grupo (`open_for`).
const PANEL_GROUP: StringName = &"machine_panels"
const MAX_REQUEST_AMOUNT: int = 1000
const MAX_ID_LENGTH: int = 40
## Quantos computadores podem estar com a mesma máquina aberta.
const MAX_VIEWERS: int = 16

## Só no host: quem está com a máquina aberta (ids de par). Só esses mexem.
var _viewers: Array[int] = []


func _ready() -> void:
	if multiplayer.is_server():
		multiplayer.peer_disconnected.connect(_on_peer_left)


## Só quem hospeda (o Interactor confere a distância): manda abrir o painel no computador de quem
## apertou E.
func interact(player: Player) -> void:
	if player == null or player.health.is_dead() or not multiplayer.is_server():
		return
	var peer := player.get_multiplayer_authority()
	var is_local := peer == multiplayer.get_unique_id()
	if not is_local and not peer in multiplayer.get_peers():
		return
	if not _viewers.has(peer):
		if _viewers.size() >= MAX_VIEWERS:
			_reply(peer, "NOTICE_MACHINE_NOT_NOW")
			return
		_viewers.append(peer)
	if is_local:
		open_here()
	else:
		_receive_open.rpc_id(peer)


## Abre o painel deste computador (se o HUD criou um) para esta máquina.
func open_here() -> void:
	get_tree().call_group(PANEL_GROUP, "open_for", self)


@rpc("any_peer", "call_local", "reliable")
func request_close() -> void:
	if multiplayer.is_server():
		_viewers.erase(_get_sender())


## Mover `amount` unidades do item: `into` verdadeiro, da mochila para a entrada; falso, da
## entrada ou da saída para a mochila.
@rpc("any_peer", "call_local", "reliable")
func request_move(id: String, amount: int, into: bool) -> void:
	var player := _get_user()
	if player == null:
		return
	if amount < 1 or amount > MAX_REQUEST_AMOUNT or id.length() > MAX_ID_LENGTH:
		print("[maquina] pedido descartado: fora da faixa (quantidade %d)" % amount)
		return
	var item := Catalog.find_item(StringName(id))
	if item == null:
		print("[maquina] pedido descartado: item desconhecido")
		return
	_answer(player, apply_move(player, item, amount, into))


## Os atalhos da tela: pegar tudo o que há na saída (`into` falso) ou depositar tudo o que a
## máquina aceita (só as que têm `has_put_all`).
@rpc("any_peer", "call_local", "reliable")
func request_all(into: bool) -> void:
	var player := _get_user()
	if player == null or (into and not has_put_all()):
		return
	var reason := ""
	if into:
		for item in get_put_all_items():
			var have := player.inventory.get_amount(item)
			if have > 0:
				apply_move(player, item, have, true)
	else:
		for stack: Array in get_output_stacks():
			reason = apply_move(player, stack[0], stack[1], false)
	_answer(player, reason)


## Só no host: faz a troca e devolve "" ou a chave do motivo da recusa. Público para os testes.
func apply_move(_player: Player, _item: ItemData, _amount: int, _into: bool) -> String:
	return ""


## O que o lado do jogador mostra: o que a máquina aceita que entre.
func can_store(_item: ItemData) -> bool:
	return false


func get_title_key() -> String:
	return ""


## Há grade de entrada? (O galinheiro só devolve.)
func has_input_grid() -> bool:
	return true


func get_input_title() -> String:
	return ""


func get_output_title() -> String:
	return ""


## Pilhas [item, quantidade] da entrada e da saída.
func get_input_stacks() -> Array:
	return []


func get_output_stacks() -> Array:
	return []


## Há o botão "Depositar tudo"?
func has_put_all() -> bool:
	return false


func get_put_all_items() -> Array[ItemData]:
	return []


## Barras de progresso da tela: [rótulo, valor, máximo].
func get_bars() -> Array:
	return []


## Frase do estado ("Parada: saída cheia"...), ou "".
func get_state_text() -> String:
	return ""


## Pilhas [item, quantidade] de um dicionário {id: quantidade}, na ordem do Catalog.
static func stacks_of(amounts: Dictionary) -> Array:
	var stacks: Array = []
	for item in Catalog.get_items():
		var amount := int(amounts.get(String(item.id), 0))
		if amount > 0:
			stacks.append([item, amount])
	return stacks


## O jogador que mandou o pedido, se pode mexer: vivo, ao alcance e com a máquina aberta.
func _get_user() -> Player:
	if not multiplayer.is_server():
		return null
	var sender := _get_sender()
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.get_multiplayer_authority() != sender:
			continue
		if not player.health.is_dead() and player.is_near(self) and _viewers.has(sender):
			return player
		break
	_reply(sender, "NOTICE_%s_NOT_NOW" % get_notice_prefix())
	return null


## Começo dos avisos desta máquina em texts.csv ("FORGE" em NOTICE_FORGE_NOT_NOW).
func get_notice_prefix() -> String:
	return "MACHINE"


func _answer(player: Player, reason: String) -> void:
	if not reason.is_empty():
		_reply(player.get_multiplayer_authority(), reason)
	changed.emit()


func _get_sender() -> int:
	var sender := multiplayer.get_remote_sender_id()
	return multiplayer.get_unique_id() if sender == 0 else sender


## Avisa quem mexe: no próprio host é direto, nos outros vai pela rede.
func _reply(peer_id: int, text_key: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		notice.emit(text_key)
	elif peer_id in multiplayer.get_peers():
		_receive_notice.rpc_id(peer_id, text_key)


@rpc("authority", "call_remote", "reliable")
func _receive_open() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		open_here()


@rpc("authority", "call_remote", "reliable")
func _receive_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and text_key.begins_with("NOTICE_"):
		notice.emit(text_key)


func _on_peer_left(peer_id: int) -> void:
	_viewers.erase(peer_id)
