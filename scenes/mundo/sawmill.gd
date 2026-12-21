class_name Sawmill
extends Interactable
## Serraria: máquina que converte madeira em tábua. Ninguém além do jogador mexe nela:
## nenhum dino corta nem leva madeira. O jogador abastece a entrada e recolhe a saída por
## um painel (SawmillPanel); a máquina trabalha sozinha, sem combustível.
##
## Só quem hospeda decide: conversão, relógio, distância e quantidades. Os outros
## computadores recebem `wood`, `planks` e `progress` pela rede (o painel e a serra
## giratória só leem). O relógio anda em `tick`, chamado só pelo physics do host, então
## o mundo fechado não conta tempo; quem entra tarde recebe o estado atual.
##
## A madeira só sai da entrada quando a tábua fica pronta (e volta inteira se o jogador
## a tirar antes), então nada se perde com a conversão pela metade.

## Aviso ou recusa para o jogador (chave de texts.csv).
signal notice(text_key: String)
## O estado mudou (nos dois lados): o painel e o texto se atualizam.
signal changed
## Só ao carregar um save antigo: o que não coube na entrada, como {id: quantidade},
## para o mundo soltar ao lado da serraria.
signal overflowed(contents: Dictionary)

const GROUP: StringName = &"sawmills"
## Os painéis abertos neste computador ouvem este grupo (`open_for`).
const PANEL_GROUP: StringName = &"sawmill_panels"
const KIND_WOOD: String = "wood"
const KIND_PLANKS: String = "planks"
## Maior quantidade aceita em um pedido. Acima disso o pedido é descartado.
const MAX_REQUEST_AMOUNT: int = 1000
## Limite de quantidade que um save ou a rede pode trazer.
const MAX_STORED: int = 100000
## Giro da serra enquanto trabalha, em radianos por segundo.
const SAW_SPEED: float = 14.0
const FULL_COLOR: Color = Color(1.0, 0.45, 0.35)
## Cor da lâmpada: trabalhando, saída cheia e parada.
const LAMP_WORKING: Color = Color(0.3, 1.0, 0.35)
const LAMP_FULL: Color = Color(1.0, 0.3, 0.2)
const LAMP_IDLE: Color = Color(0.25, 0.25, 0.27)

@export var wood_item: ItemData
@export var plank_item: ItemData
## Quantas madeiras uma tábua gasta.
@export var wood_per_plank: int = 2
## Segundos para serrar uma tábua.
@export var seconds_per_plank: float = 4.0
## Até quanta madeira cabe na entrada e quantas tábuas cabem na saída.
@export var input_capacity: int = 40
@export var output_capacity: int = 20

## Madeira na entrada e tábuas na saída. Só quem hospeda altera; os outros recebem.
var wood: int = 0
var planks: int = 0
## Segundos já serrados da tábua atual. Só anda com madeira suficiente e a saída livre.
var progress: float = 0.0

var _shown_wood: int = -1
var _shown_planks: int = -1

@onready var _count_label: Label3D = $CountLabel
@onready var _saw: MeshInstance3D = $Saw
@onready var _dust: CPUParticles3D = $Dust
@onready var _lamp: MeshInstance3D = $Lamp


func _ready() -> void:
	add_to_group(GROUP)
	$StateSync.delta_synchronized.connect(_refresh)
	set_physics_process(multiplayer.is_server())
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)


## Só quem hospeda: anda o relógio da serra. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not multiplayer.is_server() or delta <= 0.0 or not is_finite(delta):
		return
	var left := delta
	var before := [wood, planks, progress]
	while left > 0.0:
		if wood < wood_per_plank:
			# Sem madeira para a próxima tábua: o que estava serrado não vale.
			progress = 0.0
			break
		if planks >= output_capacity:
			# Saída cheia: pausa e guarda o ponto.
			break
		var need := seconds_per_plank - progress
		if left + 0.00001 >= need:
			left = maxf(left - need, 0.0)
			progress = 0.0
			wood -= wood_per_plank
			planks += 1
		else:
			progress += left
			left = 0.0
	if before != [wood, planks, progress]:
		_refresh()


## Há madeira para uma tábua e lugar para ela na saída.
func is_working() -> bool:
	return wood >= wood_per_plank and planks < output_capacity


func is_output_full() -> bool:
	return planks >= output_capacity


func get_prompt() -> String:
	return tr("PROMPT_SAWMILL").format({"wood": wood, "planks": planks})


## Só quem hospeda (o Interactor confere a distância): manda abrir o painel no
## computador de quem apertou E.
func interact(player: Player) -> void:
	if player == null or player.health.is_dead():
		return
	var peer := player.get_multiplayer_authority()
	if peer == multiplayer.get_unique_id():
		open_here()
	elif peer in multiplayer.get_peers():
		_receive_open.rpc_id(peer)


@rpc("authority", "call_remote", "reliable")
func _receive_open() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		open_here()


## Abre o painel deste computador (se o HUD criou um) para esta serraria.
func open_here() -> void:
	get_tree().call_group(PANEL_GROUP, "open_for", self)


## Pedido do jogador para pôr madeira na entrada ou tirar madeira ou tábua. Tudo é
## conferido aqui: quem pede, distância, tipo, quantidade e espaço. O pedido é dado de
## fora; a troca é um passo só (gasta de um lado, soma no outro), então não duplica.
@rpc("any_peer", "call_local", "reliable")
func request_move(kind: String, amount: int, into_sawmill: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	var player := _find_player(sender)
	if player == null or player.health.is_dead() or not player.is_near(self):
		_reply(sender, "NOTICE_SAWMILL_NOT_NOW")
		return
	if amount < 1 or amount > MAX_REQUEST_AMOUNT or kind.length() > 16:
		print("[sawmill] pedido descartado de %d: fora da faixa (quantidade %d)" % [sender, amount])
		return
	match kind:
		KIND_WOOD:
			if into_sawmill:
				_put_wood(player, amount, sender)
			else:
				_take_wood(player, amount)
		KIND_PLANKS:
			if not into_sawmill:
				_take_planks(player, amount)
		_:
			print("[sawmill] pedido descartado de %d: tipo desconhecido" % sender)


func _put_wood(player: Player, amount: int, sender: int) -> void:
	var count := mini(mini(amount, player.inventory.get_amount(wood_item)), input_capacity - wood)
	if count <= 0:
		if player.inventory.get_amount(wood_item) > 0:
			_reply(sender, "NOTICE_SAWMILL_FULL")
		return
	var cost: Dictionary[ItemData, int] = {wood_item: count}
	if player.inventory.spend(cost):
		wood += count
		_refresh()


func _take_wood(player: Player, amount: int) -> void:
	var count := mini(amount, wood)
	if count <= 0:
		return
	# Inventário cheio: só sai o que cabe, o resto fica na entrada.
	wood -= player.inventory.add_item(wood_item, count)
	_refresh()


func _take_planks(player: Player, amount: int) -> void:
	var count := mini(amount, planks)
	if count <= 0:
		return
	planks -= player.inventory.add_item(plank_item, count)
	_refresh()


func _get_sender() -> int:
	var sender := multiplayer.get_remote_sender_id()
	return multiplayer.get_unique_id() if sender == 0 else sender


func _find_player(peer_id: int) -> Player:
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.get_multiplayer_authority() == peer_id:
			return player
	return null


## Avisa quem mexe: no próprio host é direto, nos outros vai pela rede.
func _reply(peer_id: int, text_key: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		notice.emit(text_key)
	elif peer_id in multiplayer.get_peers():
		_receive_notice.rpc_id(peer_id, text_key)


@rpc("authority", "call_remote", "reliable")
func _receive_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and text_key.begins_with("NOTICE_SAWMILL_"):
		notice.emit(text_key)


## O que está guardado, como {id: quantidade}, para cair no chão se a serraria quebrar.
func get_drop_contents() -> Dictionary:
	var drops := {}
	if wood > 0:
		drops[String(wood_item.id)] = wood
	if planks > 0:
		drops[String(plank_item.id)] = planks
	return drops


func get_save_data() -> Dictionary:
	return {"wood": wood, "planks": planks, "progress": progress}


## Dado de fora (save): corta tudo na faixa. O save antigo, de quando a serraria era um
## posto de dino (`stored`, `bonus_stored`), migra sem perder nada: a madeira vai para a
## entrada e o que passar da capacidade, junto da palha de subproduto, sai como `overflowed`.
func load_save_data(data: Dictionary) -> void:
	if data.has("stored") or data.has("bonus_stored"):
		_migrate_old(data)
	else:
		wood = clampi(DinoGenes.to_int(data.get("wood"), 0), 0, input_capacity)
		planks = clampi(DinoGenes.to_int(data.get("planks"), 0), 0, output_capacity)
		var saved_progress: Variant = data.get("progress")
		var seconds := float(saved_progress) if (saved_progress is float or saved_progress is int) else 0.0
		progress = clampf(seconds, 0.0, seconds_per_plank) if is_finite(seconds) else 0.0
	_refresh()


func _migrate_old(data: Dictionary) -> void:
	var stored := clampi(DinoGenes.to_int(data.get("stored"), 0), 0, MAX_STORED)
	var thatch := clampi(DinoGenes.to_int(data.get("bonus_stored"), 0), 0, MAX_STORED)
	wood = mini(stored, input_capacity)
	planks = 0
	progress = 0.0
	var extra := {}
	if stored > wood:
		extra[String(wood_item.id)] = stored - wood
	if thatch > 0:
		extra["thatch"] = thatch
	if not extra.is_empty():
		overflowed.emit(extra)


func _process(delta: float) -> void:
	if is_working():
		_saw.rotate_object_local(Vector3.UP, SAW_SPEED * delta)


## Atualiza texto, poeira e painel. O relógio (`progress`) muda a cada quadro e não conta:
## só uma mudança de madeira ou de tábua refaz tudo (o painel lê o relógio sozinho).
func _refresh() -> void:
	if wood == _shown_wood and planks == _shown_planks:
		return
	_shown_wood = wood
	_shown_planks = planks
	_dust.emitting = is_working()
	_set_lamp(LAMP_WORKING if is_working() else (LAMP_FULL if is_output_full() else LAMP_IDLE))
	_count_label.text = "%s %d/%d\n%s %d/%d" % [
		tr(wood_item.name_key), wood, input_capacity,
		tr(plank_item.name_key), planks, output_capacity,
	]
	_count_label.modulate = FULL_COLOR if is_output_full() else Color.WHITE
	changed.emit()
	prompt_changed.emit()


## Lâmpada de estado: verde trabalhando, vermelha com a saída cheia, apagada parada.
func _set_lamp(color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = color != LAMP_IDLE
	material.emission = color
	_lamp.material_override = material
