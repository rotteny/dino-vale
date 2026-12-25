class_name DinoInteraction
extends Interactable
## O que o jogador pode fazer com um dino: alimentar dormindo, dar ordens
## ou coletar a carne do corpo.

## Camada de física "interactable".
const INTERACTABLE_LAYER: int = 4

@export var dino: Dino

var _last_prompt: String = ""


## Chamado pelo Dino. Não pode ser no _ready daqui: os filhos ficam prontos
## antes do pai, e o Dino ainda não teria encontrado a Vida e a Doma.
func setup() -> void:
	dino.taming.changed.connect(refresh)
	dino.genes_changed.connect(refresh)
	refresh()


func get_prompt() -> String:
	var dino_name := tr(dino.species.name_key)
	if dino.health.is_dead():
		return _get_carcass_prompt(dino_name)
	if dino.taming.is_tamed():
		var key := "PROMPT_OWNED"
		var is_mine := dino.taming.is_owned_by(Player.get_local(get_tree()))
		# O dono abre a tela do dino com o [E]: carga, atributos e ordens ficam nela.
		if is_mine:
			key = "PROMPT_OPEN"
		var prompt := tr(key).format({"dino": _get_tag(), "owner": dino.taming.get_owner_name()})
		# Filhote e jovem mostram o estágio para todos.
		var stage_key := dino.get_growth_stage_key()
		if not stage_key.is_empty():
			prompt += "\n" + tr(stage_key)
		if dino.is_cared:
			prompt += "\n" + tr("PROMPT_CARED")
		if dino.species.cares_for_young and dino.is_adult():
			prompt += "\n" + tr("PROMPT_CARES")
		if dino.species.alert_radius > 0.0 and dino.is_adult():
			var radius := AlertRules.get_radius(dino.species.alert_radius, dino.genes.get_effective_points(DinoGenes.Attribute.APTITUDE))
			prompt += "\n" + tr("PROMPT_ALERTS").format({"m": roundi(radius)})
		# O dono vê quanto o dino ainda tem na barriga.
		if is_mine:
			prompt += "\n" + _get_food_line()
			if dino.is_hungry:
				prompt += "\n" + tr("PROMPT_HUNGRY")
			prompt += _get_breeding_line()
			if dino.get_growth_stage() == Dino.GrowthStage.BABY:
				prompt += "\n" + tr("PROMPT_FEED_BABY")
		return prompt + _get_mount_lines(is_mine)
	if not dino.species.tameable:
		return tr("NOTICE_TAME_NOT_YET")
	if dino.taming.is_digesting():
		return tr("PROMPT_DIGESTING").format({"dino": _get_tag()})
	# Com a ração ou a preferida no inventário, o aviso mostra ela no lugar da comida comum.
	var local := Player.get_local(get_tree())
	var food := dino.taming.get_next_food(local)
	# Sem a comida, o [E] não faria nada: o aviso diz o que falta, sem a tecla.
	var feed_key := "PROMPT_FEED" if local == null or local.inventory.get_amount(food) > 0 else "PROMPT_FEED_NONE"
	return tr(feed_key).format({"dino": _get_tag(), "item": tr(food.name_key)})


## Espécie, sexo e nível de quem está na mira ("Dodô ♀ nv 6"), para não alimentar o dino errado.
func _get_tag() -> String:
	var mark := "♀" if dino.genes.sex == DinoGenes.Sex.FEMALE else "♂"
	return tr("PROMPT_DINO_TAG").format({"dino": tr(dino.species.name_key), "sex": mark, "level": dino.genes.get_level()})


## Este jogador pode domar este dino dando agora a comida que carrega?
func wants_food_from(player: Player) -> bool:
	if dino.health.is_dead() or not dino.species.tameable or not dino.taming.can_take_food() \
			or dino.taming.is_digesting():
		return false
	var food := dino.taming.get_next_food(player)
	return food != null and player.inventory.get_amount(food) > 0


## Comida na barriga em % da barriga de adulto; quem cresce mostra também o teto da idade.
func _get_food_line() -> String:
	var max_food := dino.species.max_food
	var capacity := dino.get_food_capacity()
	var percent := roundi(minf(dino.food, capacity) / max_food * 100.0)
	if dino.is_adult():
		return tr("PROMPT_FOOD").format({"percent": percent})
	return tr("PROMPT_FOOD_YOUNG").format({"percent": percent, "max": roundi(capacity / max_food * 100.0)})


func get_aim_radius() -> float:
	return dino.species.body_length * 0.5 * dino.get_growth_scale()


## Selvagem vivo sem a comida dele na mochila: o [E] não faria nada.
func is_useful_to(player: Player) -> bool:
	if dino.health.is_dead() or dino.taming.is_tamed():
		return true
	var food := dino.taming.get_next_food(player)
	return food != null and player.inventory.get_amount(food) > 0


func is_companion() -> bool:
	return not dino.health.is_dead() and dino.taming.is_tamed() \
			and dino.get_state() in [Dino.State.FOLLOW, Dino.State.STAY]


func get_aim_penalty() -> float:
	return 20.0 if is_companion() else 0.0


## Só o corpo é coleta; o dino vivo (alimentar, tela) não passa por esta regra.
func is_gathering() -> bool:
	return dino.health.is_dead()


func interact(player: Player) -> void:
	if dino.health.is_dead():
		dino.harvest(player)
	elif dino.taming.can_take_food():
		dino.taming.feed(player)
	# Dono: o [E] abre a tela do dino no jogador local (opens_local_ui); nada a fazer no host.


## O [E] no próprio dino (vivo e acordado) abre a tela do dino, só no jogador local.
func opens_local_ui(player: Player) -> bool:
	return not dino.health.is_dead() and not dino.taming.is_asleep() and dino.taming.is_owned_by(player)


## Pedido do dono (botões da tela do dino) para dar uma ordem. No host aplica direto; no
## cliente pede ao host, que confere tudo de novo.
func request_order(order: Dino.State) -> void:
	if multiplayer.is_server():
		apply_order_request(multiplayer.get_unique_id(), order)
	else:
		_request_order.rpc_id(1, order)


## Só no host: aplica a ordem de `sender` se ele é o dono, está perto e o valor é válido.
## Dado de rede não é confiável: tipo, faixa e dono são conferidos. Devolve true se aplicou.
func apply_order_request(sender: int, value: Variant) -> bool:
	if typeof(value) != TYPE_INT or not multiplayer.is_server() or not is_instance_valid(dino):
		return false
	var owner_player := dino.taming.get_tamer()
	if owner_player == null or owner_player.get_multiplayer_authority() != sender:
		return false
	if owner_player.is_dead() or not owner_player.is_near(dino):
		return false
	return dino.set_owner_order(value as Dino.State)


@rpc("any_peer", "call_remote", "reliable")
func _request_order(value: int) -> void:
	if multiplayer.is_server():
		apply_order_request(multiplayer.get_remote_sender_id(), value)


## [E] no corpo: o que dá para pegar agora (carne, couro, sela). O couro só sai com o machado
## na mão, e a linha avisa quando ele está no corpo e o jogador local não tem machado.
func _get_carcass_prompt(dino_name: String) -> String:
	var items := dino.carcass.describe_stock()
	if dino.saddle_level > 0:
		items += (", " if not items.is_empty() else "") + tr("CARCASS_SADDLE")
	if items.is_empty():
		return tr("PROMPT_CARCASS_LOOT").format({"dino": dino_name})
	var prompt := tr("PROMPT_CARCASS").format({"items": items})
	if dino.carcass.hide_left > 0 and not _local_has_axe():
		prompt += "\n" + tr("PROMPT_CARCASS_HIDE_AXE")
	if dino.carcass.has_stock() and dino.species.hide_item != null:
		prompt += "\n" + tr("PROMPT_CARCASS_TOOLS")
	return prompt


func _local_has_axe() -> bool:
	var local := Player.get_local(get_tree())
	var tool := local.hotbar.get_equipped_tool() if local != null else null
	return tool != null and tool.tool_kind == &"axe"


## Só dá para interagir com dino dormindo, domado, morto ou de doma sem nocaute.
func refresh() -> void:
	var can_interact := (
		dino.taming.is_asleep() or dino.taming.is_tamed() or dino.health.is_dead()
		or dino.species.passive_taming
	)
	collision_layer = INTERACTABLE_LAYER if can_interact else 0
	var prompt := get_prompt()
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit()


## Linhas de montaria e sela. "Montar" só aparece com sela; "Selar" e "Tirar sela"
## só quando o dono pode mesmo fazer isso agora.
func _get_mount_lines(is_mine: bool) -> String:
	if not dino.species.is_rideable or dino.species.saddle == null or not dino.is_adult():
		return ""
	var lines := ""
	if dino.saddle_level > 0:
		lines += "\n" + tr("PROMPT_MOUNT")
	elif not _can_put_on_saddle(is_mine):
		lines += "\n" + tr("PROMPT_NEEDS_SADDLE")
	if is_mine and dino.get_state() != Dino.State.MOUNTED:
		if dino.saddle_level > 0 and dino.get_state() != Dino.State.WORK:
			lines += "\n" + tr("PROMPT_SADDLE_OFF")
		elif _can_put_on_saddle(is_mine):
			lines += "\n" + tr("PROMPT_SADDLE_ON")
	return lines


## O dono carrega uma sela desta espécie e o dino ainda está sem?
func _can_put_on_saddle(is_mine: bool) -> bool:
	var local := Player.get_local(get_tree())
	if not is_mine or dino.saddle_level > 0 or local == null:
		return false
	for kind: ItemData.SaddleKind in [ItemData.SaddleKind.COMBAT, ItemData.SaddleKind.CARGO]:
		for level in range(1, dino.species.saddle.get_max_level(kind) + 1):
			var item := dino.species.saddle.get_item(level, kind)
			if item != null and local.inventory.get_amount(item) > 0:
				return true
	return false


## Linha extra da fêmea adulta do dono: acasalar, ou o que ela está passando.
func _get_breeding_line() -> String:
	if dino.genes.sex != DinoGenes.Sex.FEMALE or not dino.is_adult() or dino.species.mate_radius <= 0.0:
		return ""
	match dino.breeding.status:
		Breeding.Status.READY:
			return "\n" + tr("PROMPT_MATE")
		Breeding.Status.MATING:
			return "\n" + tr("PROMPT_MATING")
		Breeding.Status.PREGNANT:
			return "\n" + tr("PROMPT_PREGNANT")
		Breeding.Status.RESTING:
			return "\n" + tr("PROMPT_MATE_RESTING")
	return ""
