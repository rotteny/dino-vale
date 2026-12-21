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
	refresh()


func get_prompt() -> String:
	var dino_name := tr(dino.species.name_key)
	if dino.health.is_dead():
		return _get_carcass_prompt(dino_name)
	if dino.taming.is_tamed():
		var key := "PROMPT_OWNED"
		var is_mine := dino.taming.is_owned_by(Player.get_local(get_tree()))
		var station_name := ""
		if is_mine:
			match dino.get_next_order():
				Dino.State.STAY:
					key = "PROMPT_STAY"
				Dino.State.WORK:
					key = "PROMPT_WORK"
					station_name = tr(dino.find_work_station().name_key)
				_:
					key = "PROMPT_FOLLOW"
		var prompt := tr(key).format({"dino": dino_name, "owner": dino.taming.get_owner_name(), "station": station_name})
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
			prompt += "\n" + tr("PROMPT_FOOD").format({"percent": roundi(dino.get_food_fraction() * 100.0)})
			prompt += "\n" + tr("PROMPT_STATS")
			prompt += _get_breeding_line()
			if dino.bag != null and dino.is_adult():
				prompt += "\n" + tr("PROMPT_BAG")
			if dino.get_growth_stage() == Dino.GrowthStage.BABY:
				prompt += "\n" + tr("PROMPT_FEED_BABY")
		return prompt + _get_mount_lines(is_mine)
	if dino.taming.is_digesting():
		return tr("PROMPT_DIGESTING").format({"dino": dino_name})
	# Com a ração certa no inventário, o aviso mostra ela no lugar da comida comum.
	var food := dino.taming.find_ration(Player.get_local(get_tree()))
	if food == null:
		food = dino.taming.get_food()
	return tr("PROMPT_FEED").format({"dino": dino_name, "item": tr(food.name_key)})


func interact(player: Player) -> void:
	if dino.health.is_dead():
		dino.harvest(player)
	elif dino.taming.is_asleep():
		dino.taming.feed(player)
	elif dino.taming.is_owned_by(player):
		dino.change_order()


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
	return prompt


func _local_has_axe() -> bool:
	var local := Player.get_local(get_tree())
	var tool := local.hotbar.get_equipped_tool() if local != null else null
	return tool != null and tool.tool_kind == &"axe"


## Só dá para interagir com dino dormindo, domado ou morto.
func refresh() -> void:
	var can_interact := (
		dino.taming.is_asleep() or dino.taming.is_tamed() or dino.health.is_dead()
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
	for level in range(1, dino.species.saddle.get_max_level() + 1):
		var item := dino.species.saddle.get_item(level)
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
