class_name FirstSteps
extends Node
## Os primeiros passos de um jogador: quais objetivos iniciais já foram cumpridos.
## Spec: `docs/specs/primeiros-passos.md`; os passos ficam em FirstStepsConfig.
##
## Só quem hospeda decide, ouvindo os fatos do jogo (fabricar, comer, instalar, domar, montar);
## o cliente nunca informa conclusão. O dono recebe a lista e calcula sozinho o contador, com a
## mochila que ele já tem.

## A lista de passos feitos mudou (ou chegou do host).
signal changed

@export var player: Player

var _config: FirstStepsConfig = FirstStepsConfig.get_default()
var _done: Dictionary[StringName, bool] = {}
## No cliente, falso até o estado chegar (para não piscar o passo 1).
var _synced: bool = false


func _ready() -> void:
	# Quem hospeda já sabe o estado; o cliente espera a lista chegar.
	_synced = multiplayer.is_server()
	# Os nós irmãos só estão prontos depois do _ready do Player.
	player.ready.connect(_connect_player, CONNECT_ONE_SHOT)


func _connect_player() -> void:
	if multiplayer.is_server():
		player.progress.recipe_crafted.connect(_on_recipe_crafted)
		player.progress.scene_built.connect(_on_scene_built)
		player.progress.dino_tamed.connect(_on_dino_tamed)
		player.rider.mounted.connect(_on_mounted)
		player.needs.ate.connect(_on_ate)
	elif player.is_multiplayer_authority():
		_request_state.rpc_id(1)


func get_config() -> FirstStepsConfig:
	return _config


func is_synced() -> bool:
	return _synced


func is_done(id: StringName) -> bool:
	return _done.has(id)


## O primeiro passo pendente, ou null se acabaram.
func get_current() -> FirstStep:
	for step: FirstStep in _config.steps:
		if not _done.has(step.id):
			return step
	return null


# --- Fatos do jogo (só no host) ---------------------------------------------------------------


func _on_recipe_crafted(recipe: RecipeData) -> void:
	_complete(_steps_proved_by_recipe(recipe))


func _on_scene_built(scene_path: String) -> void:
	var built := scene_path.get_file().get_basename()
	_complete(_config.steps.filter(func(step: FirstStep) -> bool: return step.builds.has(built) and not step.fills_feeder))


## O comedouro avisa: este jogador pôs comida nele (só no host).
func notify_feeder_filled() -> void:
	if multiplayer.is_server():
		_complete(_config.steps.filter(func(step: FirstStep) -> bool: return step.fills_feeder))


func _on_dino_tamed(dino: Dino) -> void:
	var rideable := dino.species.saddle != null
	_complete(_config.steps.filter(func(step: FirstStep) -> bool:
		return step.tame == FirstStep.Tame.ANY or (step.tame == FirstStep.Tame.MOUNT and rideable)))


func _on_mounted(_dino: Dino) -> void:
	_complete(_config.steps.filter(func(step: FirstStep) -> bool: return step.mount))


func _on_ate(_item: ItemData) -> void:
	_complete(_config.steps.filter(func(step: FirstStep) -> bool: return step.eats))


## Os passos que fabricar esta receita cumpre.
func _steps_proved_by_recipe(recipe: RecipeData) -> Array:
	var at_bench := _config.bench_stations.has(recipe.requires_station)
	return _config.steps.filter(func(step: FirstStep) -> bool:
		return step.crafts.has(recipe.result_item.id) or (at_bench and _config.bench_proves.has(step.id)))


## Marca os passos que faltavam e paga o XP de cada um.
func _complete(steps: Array) -> void:
	var count := 0
	for step: FirstStep in steps:
		if not _done.has(step.id):
			_done[step.id] = true
			count += 1
	if count == 0:
		return
	player.progress.add_xp(_config.xp_per_step * count)
	_publish()


# --- Save ------------------------------------------------------------------------------------


func get_save_data() -> Array:
	var result: Array = []
	for step: FirstStep in _config.steps:
		if _done.has(step.id):
			result.append(String(step.id))
	return result


## Restaura do save do jogador (o dicionário inteiro dele, já aplicado). Só no host. Save de
## antes dos primeiros passos não tem a chave: os passos já cumpridos são marcados, sem XP.
func restore(saved: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	if saved.has("first_steps"):
		_done = _clean(saved["first_steps"])
		_mark_passed_new_steps(saved.get("first_steps_version"))
	else:
		_mark_from_old_save()
	_publish()


## Passos que entraram depois do save: quem tem algum passo posterior feito já passou deles e não
## volta atrás (sem XP). Save sem a chave de versão é da versão 1.
func _mark_passed_new_steps(value: Variant) -> void:
	var version := int(value) if (value is float or value is int) and is_finite(float(value)) else 1
	var later_done := false
	for index in range(_config.steps.size() - 1, -1, -1):
		var step := _config.steps[index]
		if _done.has(step.id):
			later_done = true
		elif later_done and step.since > version:
			_done[step.id] = true


func _mark_from_old_save() -> void:
	_done.clear()
	var owned: Array[Dino] = []
	for being: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino != null and dino.taming.is_owned_by(player):
			owned.append(dino)
	if not owned.is_empty() or player.progress.level >= _config.veteran_level:
		for step: FirstStep in _config.steps:
			_done[step.id] = true
		return
	var proved: Array = []
	# Receitas já fabricadas e o que está na mochila.
	var crafted := player.progress.get_crafted_ids()
	for recipe: RecipeData in Catalog.get_recipes():
		var id := recipe.result_item.id
		if crafted.has(String(id)) or (not recipe.is_building() and player.inventory.get_amount(recipe.result_item) > 0):
			proved.append_array(_steps_proved_by_recipe(recipe))
	# Peças no mundo: a da grade que ele pôs (tem dono) ou, sem dono anotado (bancada, saco),
	# a de um kit que ele fabricou.
	for piece: Node in get_tree().get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var built := piece.scene_file_path.get_file().get_basename()
		var structure := piece as Structure
		if (structure != null and structure.built_by == player.player_name) or crafted.has("kit_" + built):
			proved.append_array(_config.steps.filter(func(step: FirstStep) -> bool: return step.builds.has(built)))
	# Quem chegou a um passo passou pelos anteriores.
	var last := -1
	for step: FirstStep in proved:
		last = maxi(last, _config.steps.find(step))
	for index in last + 1:
		_done[_config.steps[index].id] = true


## Lista vinda de arquivo ou rede: só ids conhecidos.
func _clean(value: Variant) -> Dictionary[StringName, bool]:
	var result: Dictionary[StringName, bool] = {}
	if not value is Array:
		return result
	for step: FirstStep in _config.steps:
		if (value as Array).has(String(step.id)):
			result[step.id] = true
	return result


# --- Rede ------------------------------------------------------------------------------------


func _publish() -> void:
	changed.emit()
	var owner_id := player.get_multiplayer_authority()
	# Quem está entrando ainda não tem este nó; ele pede o estado quando nascer (ver ReadyPeers).
	if owner_id != multiplayer.get_unique_id() and ReadyPeers.can_receive(self, owner_id):
		_receive_state.rpc_id(owner_id, get_save_data())


@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	var sender := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and sender == player.get_multiplayer_authority():
		_receive_state.rpc_id(sender, get_save_data())


@rpc("authority", "call_remote", "reliable")
func _receive_state(ids: Array) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_done = _clean(ids)
	_synced = true
	changed.emit()
