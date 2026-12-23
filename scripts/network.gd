extends Node
## Abre, entra e sai de partidas. É um Autoload: sobrevive à troca de cena.
##
## Três formas de jogar, com o mesmo mundo:
## - sozinho: sem rede;
## - hospedando: este computador simula o mundo e também joga;
## - servidor dedicado: só simula, sem jogador, câmera nem interface.
##
## Opções da linha de comando, depois de "--":
##   --server | --host | --join=ENDEREÇO   --port=N   --name=NOME
##   --max-connections=N   --bind=IP   --gender=male|female

## Grupo do nó do mundo, para salvar antes de sair.
const WORLD_GROUP: StringName = &"world"
const DEFAULT_PORT: int = 24545
## Teto técnico da ENet. O limite de verdade é o hardware de quem hospeda.
const MAX_CONNECTIONS: int = 4095
## Segundos até desistir de entrar numa partida.
const JOIN_TIMEOUT: float = 10.0
const WORLD_SCENE: String = "res://scenes/mundo/test_world.tscn"
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"

## Nome pedido ao entrar. Quem hospeda pode mudar, se já estiver em uso.
var player_name: String = ""
## Modelo do boneco escolhido no menu (veja PlayerAppearance).
var player_gender: StringName = PlayerAppearance.DEFAULT
var is_dedicated: bool = false
## Chave do texto que explica por que a partida acabou, para o menu mostrar.
var last_error_key: String = ""

var _join_time_left: float = 0.0
var _has_read_command_line: bool = false


func _ready() -> void:
	PadUiActions.apply()
	multiplayer.connected_to_server.connect(set_process.bind(false))
	multiplayer.connection_failed.connect(leave.bind("NET_FAILED"))
	multiplayer.server_disconnected.connect(leave.bind("NET_CLOSED"))
	set_process(false)


## Só funciona enquanto tenta entrar, para desistir se ninguém responder.
func _process(delta: float) -> void:
	_join_time_left -= delta
	if _join_time_left <= 0.0:
		leave("NET_FAILED")


## Obedece às opções da linha de comando, só na primeira vez. Ao voltar de uma
## partida, o menu espera o jogador. Devolve false se não houver nada a fazer.
func run_command_line() -> bool:
	if _has_read_command_line:
		return false
	_has_read_command_line = true
	var options := _parse_options(OS.get_cmdline_user_args())
	var port := int(options.get("port", str(DEFAULT_PORT)))
	var max_connections := int(options.get("max-connections", str(MAX_CONNECTIONS)))
	player_name = options.get("name", player_name)
	player_gender = PlayerAppearance.sanitize(options.get("gender", player_gender))
	if options.has("new-world"):
		SaveGame.start_new()
	if options.has("join"):
		return join(options["join"], port) == OK
	if options.has("host") or options.has("server") or OS.has_feature("dedicated_server"):
		is_dedicated = not options.has("host")
		return host(port, max_connections, options.get("bind", "*")) == OK
	return false


func play_alone() -> void:
	_open_world()


func host(port: int = DEFAULT_PORT, max_connections: int = MAX_CONNECTIONS, bind_ip: String = "*") -> Error:
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	var error := peer.create_server(port, clampi(max_connections, 1, MAX_CONNECTIONS))
	if error != OK:
		last_error_key = "NET_PORT_BUSY"
		printerr("Não foi possível hospedar na porta %d." % port)
		return error
	multiplayer.multiplayer_peer = peer
	if is_dedicated:
		print("Servidor dedicado na porta %d." % port)
	_open_world()
	return OK


## Abre o mundo antes de a conexão terminar: ele precisa já existir quando
## quem hospeda começar a mandar os dinos e os jogadores.
func join(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		last_error_key = "NET_FAILED"
		return error
	multiplayer.multiplayer_peer = peer
	_join_time_left = JOIN_TIMEOUT
	set_process(true)
	_open_world()
	return OK


## Fecha a conexão e volta ao menu.
func leave(reason_key: String = "") -> void:
	set_process(false)
	# Quem hospeda salva antes de fechar a partida. Com a conexão já caída,
	# nem dá para perguntar quem é o servidor: aí é um cliente, que não salva.
	var peer := multiplayer.multiplayer_peer
	if peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and multiplayer.is_server():
		get_tree().call_group(WORLD_GROUP, "save_world")
	LoadingScreen.dismiss(get_tree())
	last_error_key = reason_key
	WorldMusic.release_all(get_tree())
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().change_scene_to_file(MENU_SCENE)


func _open_world() -> void:
	last_error_key = ""
	# Depois de uma partida, as opções da linha de comando já foram usadas.
	_has_read_command_line = true
	# Pela linha de comando isto roda no _ready do menu, quando a árvore ainda está sendo
	# montada e não aceita trocar de cena: espera o fim do quadro.
	_show_world.call_deferred()


func _show_world() -> void:
	# Servidor dedicado não tem tela. Os outros veem o carregamento por cima do mundo.
	if is_dedicated:
		get_tree().change_scene_to_file(WORLD_SCENE)
	else:
		LoadingScreen.begin(get_tree(), WORLD_SCENE)


## Transforma ["--port=1", "--host"] em {"port": "1", "host": ""}.
func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument in arguments:
		var parts := argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
