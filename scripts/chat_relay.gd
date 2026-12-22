class_name ChatRelay
extends Node
## Leva o chat pela rede. Existe em todos os computadores (inclusive no servidor
## dedicado, que não tem tela) com o mesmo nome dentro do mundo, para o RPC achar o caminho.
##
## O cliente manda o texto ao host; o host confere (`ChatRules`), descobre o nome de quem
## mandou pelo id da conexão e repassa a todos. O nome nunca vem do cliente, e só o host
## pode emitir a mensagem distribuída.

## Uma mensagem de jogador chegou (a tela mostra "autor: texto").
signal message_received(author: String, text: String)
## Um aviso do sistema chegou: chave de tradução e o nome que entra no texto.
signal notice_received(text_key: String, player_name: String)

## Descobre o nome do jogador de uma conexão (o mundo preenche). Devolve "" se não houver.
var name_resolver: Callable = Callable()
## Relógio em ms; o teste troca por um falso.
var clock: Callable = Time.get_ticks_msec

var _rules := ChatRules.new()


## Manda uma mensagem do jogador local. Quem hospeda trata direto; o cliente pede ao host.
func send(text: String) -> void:
	if multiplayer.is_server():
		_handle_submission(1, text)
	else:
		_submit.rpc_id(1, text)


## Só o host chama: avisa a todos (inclusive a si) que um jogador entrou ou saiu.
func announce(text_key: String, player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var clean_name := ChatRules.sanitize(player_name)
	# Um por um e só para quem ainda está conectado: dois clientes saindo juntos faziam o host
	# mandar para quem já estava saindo ("Unable to send packet on channel 0").
	for peer_id in multiplayer.get_peers():
		if _is_reachable(peer_id):
			_receive_notice.rpc_id(peer_id, text_key, clean_name)
	notice_received.emit(text_key, clean_name)


## O par ainda aceita pacotes? (Fora da ENet, vale a lista de pares.)
func _is_reachable(peer_id: int) -> bool:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return true
	var connection := enet.get_peer(peer_id)
	return connection != null and connection.get_state() == ENetPacketPeer.STATE_CONNECTED


## Quem saiu deixa de ocupar memória no limitador.
func forget(peer_id: int) -> void:
	_rules.forget(peer_id)


@rpc("any_peer", "call_remote", "reliable")
func _submit(text: String) -> void:
	if not multiplayer.is_server():
		return
	_handle_submission(multiplayer.get_remote_sender_id(), text)


## Valida e repassa. Mensagem inválida é descartada e registrada, sem aviso ao remetente.
func _handle_submission(sender_id: int, text: String) -> void:
	if not _rules.allow(sender_id, int(clock.call())):
		printerr("Chat: conexão %d mandou mensagens rápido demais; descartada." % sender_id)
		return
	var clean := ChatRules.sanitize(text)
	if clean.is_empty():
		printerr("Chat: mensagem de %d vazia ou fora do limite (%d caracteres); descartada." % [sender_id, text.length()])
		return
	var author := _author_of(sender_id)
	if author.is_empty():
		printerr("Chat: conexão %d não tem jogador; mensagem descartada." % sender_id)
		return
	_receive_message.rpc(author, clean)
	message_received.emit(author, clean)


func _author_of(sender_id: int) -> String:
	if not name_resolver.is_valid():
		return ""
	return ChatRules.sanitize(str(name_resolver.call(sender_id)))


## Só o host (id 1) emite; o motor já recusa outro remetente por causa do "authority".
@rpc("authority", "call_remote", "reliable")
func _receive_message(author: String, text: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var clean_author := ChatRules.sanitize(author)
	var clean := ChatRules.sanitize(text)
	if clean_author.is_empty() or clean.is_empty():
		return
	message_received.emit(clean_author, clean)


@rpc("authority", "call_remote", "reliable")
func _receive_notice(text_key: String, player_name: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if text_key != "CHAT_JOINED" and text_key != "CHAT_LEFT":
		return
	notice_received.emit(text_key, ChatRules.sanitize(player_name))
