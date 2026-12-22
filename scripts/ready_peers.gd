class_name ReadyPeers
extends Node
## Quem já tem os jogadores na tela e, portanto, pode receber RPC não confiável.
##
## O jogador nasce pelo MultiplayerSpawner, num canal confiável; efeitos (golpe, braço)
## vão por outro canal, que não espera a fila. Quem está entrando tem essa fila cheia
## (o mundo todo), e o efeito chegava antes do nó: "Node not found: TestWorld/Players/<id>".
## Por isso o cliente confirma quando o próprio jogador nasceu (tudo que foi enviado antes
## dele já chegou), o host avisa os outros, e só então ele entra nas listas de envio.

const GROUP := &"ready_peers"

## O host pergunta a este nó se a conexão que confirma já tem jogador.
var players: Node

var _ready_ids: Dictionary[int, bool] = {}


func _ready() -> void:
	add_to_group(GROUP)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


## O próprio computador e o host estão sempre prontos.
func is_ready_peer(peer_id: int) -> bool:
	if peer_id == multiplayer.get_unique_id():
		return true
	return peer_id in multiplayer.get_peers() and (peer_id == 1 or _ready_ids.has(peer_id))


## Só no cliente: o jogador deste computador acabou de nascer aqui.
func confirm() -> void:
	_confirm.rpc_id(1)


## Chama um RPC "call_local" de `node` aqui e em quem já está pronto (no lugar de `.rpc()`).
static func send(node: Node, method: StringName, args: Array = []) -> void:
	var me := node.multiplayer.get_unique_id()
	node.callv(&"rpc_id", [me, method] + args)
	for peer_id in node.multiplayer.get_peers():
		if can_receive(node, peer_id):
			node.callv(&"rpc_id", [peer_id, method] + args)


## Se `peer_id` pode receber um RPC de um nó de jogador.
static func can_receive(node: Node, peer_id: int) -> bool:
	var registry := node.get_tree().get_first_node_in_group(GROUP) as ReadyPeers
	# Sem o registro (cena de teste solta) vale só a conexão.
	if registry == null:
		return peer_id == node.multiplayer.get_unique_id() or peer_id in node.multiplayer.get_peers()
	return registry.is_ready_peer(peer_id)


@rpc("any_peer", "call_remote", "reliable")
func _confirm() -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	# Dado de rede: só quem já tem jogador, e uma vez só.
	if _ready_ids.has(sender) or players == null or not players.has_node(str(sender)):
		return
	var others := PackedInt32Array()
	for peer_id: int in _ready_ids:
		others.append(peer_id)
		_add_ready.rpc_id(peer_id, PackedInt32Array([sender]))
	_ready_ids[sender] = true
	_add_ready.rpc_id(sender, others)


@rpc("authority", "call_remote", "reliable")
func _add_ready(peer_ids: PackedInt32Array) -> void:
	for peer_id in peer_ids:
		_ready_ids[peer_id] = true


func _on_peer_disconnected(peer_id: int) -> void:
	_ready_ids.erase(peer_id)
