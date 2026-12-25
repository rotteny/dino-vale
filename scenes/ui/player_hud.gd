class_name PlayerHud
extends CanvasLayer
## Interface do jogador. Só mostra o que os nós do Player informam.

## O jogador pediu para sair para o menu (o mundo salva e sai).
signal quit_requested

const PAUSE_SCENE: PackedScene = preload("res://scenes/ui/pause_menu.tscn")
const DEATH_SCENE: PackedScene = preload("res://scenes/ui/death_screen.tscn")
const RESET_CONFIRM_SCENE: PackedScene = preload("res://scenes/ui/reset_confirm_panel.tscn")
const DINO_SCREEN_SCENE: PackedScene = preload("res://scenes/ui/dino_screen.tscn")

const STORAGE_PANEL_SCENE: PackedScene = preload("res://scenes/ui/storage_panel.tscn")

## Altura de uma linha do texto de interação, em pixels.
const PROMPT_LINE_HEIGHT: float = 34.0
## Linhas de detalhe (todas depois da primeira) saem pequenas e apagadas.
const PROMPT_DETAIL_LINE_HEIGHT: float = 17.0
## Chave de registro da coleta do dino (o texto é só o prefixo "{dino}: ").
const GATHER_LOG_KEY: String = "LOG_DINO_GATHERED"
const BASE_LOG_KEY: String = "LOG_BASE_ATTACKED"
## Distância da borda de baixo da tela até o texto de interação.
const PROMPT_BOTTOM: float = -150.0

## Segundos que um aviso fica na tela antes de sumir.
@export var notice_seconds: float = 2.0

## Registros de fome de um domado, que também aparecem no centro.
const DINO_HUNGER_KEYS: Array[String] = ["LOG_DINO_HUNGRY", "LOG_DINO_STARVING"]
## Avisos de fome e sede que também entram no registro.
const NEED_WARNINGS: Array[String] = [
	"NOTICE_HUNGRY", "NOTICE_STARVING", "NOTICE_THIRSTY", "NOTICE_VERY_THIRSTY", "NOTICE_DEHYDRATED",
]
## Abaixo desta fração da Vida, o registro diz que ela não volta sozinha.
const SLOW_HEAL_FRACTION: float = 0.5

var _notice_tween: Tween
## A chave do aviso na tela ("" quando é um texto montado): diz o que pode sumir antes da hora.
var _notice_key: String = ""
var _target: Interactable
var _player: Player
## Vida na última leitura, para perceber que caiu.
var _last_health: float = -1.0
## Já avisou nesta vida que a Vida não volta sozinha (rearma com a Vida cheia).
var _told_slow_heal: bool = false
var _damage_flash: Panel
var _flash_tween: Tween
var _ammo_label: AmmoLabel
var _weight_label: WeightLabel
var _activity_log: ActivityLog
var _alert_overlay: AlertOverlay
## Bloco central (estados, Vida, Vigor, barra rápida, XP) e cartão do dino do canto direito.
var _center: CenterHud
var _dino_card: DinoCard
var _bag_marker: DeathBagMarker
var _first_steps_hint: FirstStepsHint
## Dino montado e dino próprio sob a mira: o cartão mostra o montado, ou senão o mirado.
var _mounted_dino: Dino
var _aimed_dino: Dino
var _card_clock: float = 0.0
var _pause_menu: PauseMenu
var _death_screen: DeathScreen
## Painéis dos dinos (criados ao ligar o jogador), para fechar na morte.
var _dino_screen: DinoScreen
var _chat: ChatRelay
## Contorno de mira da coleta no golpe, enquanto monta um dino que coleta.
var _aim: GatherAim
## Inventário na última leitura, para o log perceber o que entrou e saiu.
var _known_amounts: Dictionary[ItemData, int] = {}
var _log_resync: bool = false
var _log_bound_msec: int = 0
## Pedido de criação em andamento: até lá o log não conta o resultado nem os ingredientes.
var _craft_until_msec: int = 0
## No máximo um aviso de "sem espaço" a cada tanto.
const NO_SPACE_MSEC: int = 5000
var _next_reject_msec: int = 0
var _craft_item: ItemData
var _bench_panel: BenchPanel
var _seed_panel: SeedPanel
## Logo depois de ligar ao jogador o inventário chega de uma vez (save, rede): não é ganho.
var log_grace_msec: int = 1500
## Dica e barra de desmontar peças da grade (criadas em _bind_dismantler).
var _dismantle_hint: Label
var _dismantle_bar: ProgressBar
## Vida da peça mirada (só aparece quando ela está ferida).
var _piece_health_bar: ProgressBar

@onready var _prompt_label: Label = %PromptLabel
@onready var _prompt_detail_label: Label = %PromptDetailLabel
@onready var _notice_label: Label = %NoticeLabel
@onready var _inventory_panel: InventoryPanel = %InventoryPanel
@onready var _crosshair: Crosshair = %Crosshair
@onready var _taming_panel: TamingPanel = %TamingPanel
@onready var _build_hint_label: Label = %BuildHintLabel


func _ready() -> void:
	_build_damage_flash()
	_center = CenterHud.new()
	add_child(_center)
	_dino_card = DinoCard.new()
	add_child(_dino_card)
	# Atrás de tudo: barras e painéis ficam por cima do marcador.
	_bag_marker = DeathBagMarker.new()
	add_child(_bag_marker)
	move_child(_bag_marker, 0)
	_first_steps_hint = FirstStepsHint.new()
	add_child(_first_steps_hint)
	_ammo_label = AmmoLabel.new()
	add_child(_ammo_label)
	_weight_label = WeightLabel.new()
	add_child(_weight_label)
	_activity_log = ActivityLog.new()
	add_child(_activity_log)
	_alert_overlay = AlertOverlay.new()
	add_child(_alert_overlay)
	_pause_menu = PAUSE_SCENE.instantiate() as PauseMenu
	add_child(_pause_menu)
	_pause_menu.opened.connect(_on_pause_toggled.bind(true))
	_pause_menu.closed.connect(_on_pause_toggled.bind(false))
	_pause_menu.quit_requested.connect(quit_requested.emit)
	_death_screen = DEATH_SCENE.instantiate() as DeathScreen
	add_child(_death_screen)
	_death_screen.opened.connect(_on_death_opened)
	_death_screen.closed.connect(_on_death_closed)
	_death_screen.respawn_chosen.connect(_on_respawn_chosen)
	_death_screen.quit_requested.connect(quit_requested.emit)
	_dino_card.cargo_full.connect(_on_cargo_full)
	_aim = GatherAim.new()
	add_child(_aim)
	_activity_log.typing_changed.connect(_on_typing_changed)
	_activity_log.message_submitted.connect(_on_chat_submitted)
	# O chat continua usável com a tela de morte aberta: fica por cima dela.
	move_child(_activity_log, -1)




## Moldura vermelha que pisca na borda da tela quando o jogador leva dano com o
## inventário aberto. Fica atrás de tudo e não recebe cliques.
func _build_damage_flash() -> void:
	_damage_flash = Panel.new()
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	box.border_color = Color(0.85, 0.1, 0.08, 0.85)
	box.set_border_width_all(36)
	box.border_blend = true
	_damage_flash.add_theme_stylebox_override("panel", box)
	_damage_flash.modulate.a = 0.0
	add_child(_damage_flash)
	move_child(_damage_flash, 0)


## Aviso fixo, até o jogador aparecer no mundo.
func show_connecting() -> void:
	_notice_label.text = tr("NET_CONNECTING")
	_notice_label.modulate.a = 1.0


## Liga a interface a um jogador.
func bind_player(player: Player) -> void:
	_player = player
	player.menu_toggled.connect(_on_menu_toggled)
	_notice_label.text = ""
	player.health.changed.connect(_on_health_changed)
	_last_health = player.health.get_health()
	# O aviso "Você morreu" agora é o título da tela de morte (DeathScreen).
	_on_health_changed(player.health.get_health(), player.health.max_health)
	_death_screen.bind_player(player)
	_bag_marker.bind_player(player)
	player.interactor.target_changed.connect(_on_target_changed)
	player.inventory.item_rejected.connect(_on_item_rejected)
	player.builder.build_failed.connect(_show_notice)
	_bind_dismantler(player.dismantler)
	player.builder.placement_started.connect(_on_placement_started)
	player.builder.placement_ended.connect(_build_hint_label.hide)
	player.builder.placement_started.connect(_clear_stale_notice.unbind(1))
	player.builder.placement_ended.connect(_clear_stale_notice)
	player.builder.placement_started.connect(_refresh_prompt.unbind(1))
	player.builder.placement_ended.connect(_refresh_prompt)
	player.builder.rise_changed.connect(_on_rise_changed)
	player.builder.placement_exhausted.connect(_show_notice.bind("NOTICE_KITS_OVER"))
	# A dica do posicionamento mostra quantas cópias faltam.
	player.builder.copies_changed.connect(_refresh_build_hint)
	player.rider.mounted.connect(_on_mounted)
	player.rider.dismounted.connect(_on_dismounted)
	player.hotbar.equipped_changed.connect(_refresh_gather_aim)
	player.crafter.craft_failed.connect(_show_notice)
	player.melee_attack.notice.connect(_show_notice)
	player.interactor.mate_failed.connect(_show_notice)
	player.interactor.feed_failed.connect(_show_notice)
	player.interactor.saddle_notice.connect(_show_notice)
	player.rider.mount_failed.connect(_show_notice)
	# O aviso de sela no dino depende do que o jogador carrega.
	player.inventory.changed.connect(_refresh_prompt)
	player.crafter.crafted.connect(_on_crafted)
	player.crafter.crafted_elsewhere.connect(_on_crafted_elsewhere)
	player.bow_shooter.shoot_failed.connect(_show_notice)
	_inventory_panel.install_requested.connect(player.builder.start_placement)
	_inventory_panel.craft_requested.connect(player.crafter.craft)
	_inventory_panel.visibility_changed.connect(_on_inventory_visibility_changed)
	_inventory_panel.bind_inventory(player.inventory)
	_inventory_panel.set_level_source(func() -> int: return player.progress.level)
	_inventory_panel.bind_hotbar(player.hotbar)
	_first_steps_hint.bind_player(player, [_dino_card, _taming_panel])
	_inventory_panel.set_pinned_source(_first_steps_hint.get_pinned_recipe)
	player.first_steps.changed.connect(_inventory_panel.refresh_pinned)
	_inventory_panel.bind_equipment(player.equipment)
	_inventory_panel.bind_player_stats(player.health, player.stamina, player.equipment, player.progress, player.inventory, player.needs)
	_inventory_panel.use_requested.connect(_on_use_requested.bind(player))
	_inventory_panel.drop_requested.connect(player.inventory.request_drop)
	_inventory_panel.arrange_requested.connect(player.inventory.request_arrange)
	player.narcotic_applier.result.connect(_on_narcotic_result)
	player.needs.notice.connect(_on_needs_notice)
	_inventory_panel.equip_requested.connect(player.equipment.toggle_item)
	_inventory_panel.unequip_requested.connect(player.equipment.unequip_slot)
	player.equipment.notice.connect(_on_equipment_notice)
	player.stance.aiming_changed.connect(_crosshair.set_aiming)
	_inventory_panel.hotbar_assign_requested.connect(player.hotbar.assign)
	_inventory_panel.hotbar_clear_requested.connect(player.hotbar.clear_slot)
	_center.bind_player(player)
	_ammo_label.bind_hotbar(player.hotbar)
	_weight_label.bind_player(player)
	_bind_activity_log(player)
	_center.hotbar_bar.assign_requested.connect(player.hotbar.assign)
	_center.hotbar_bar.clear_requested.connect(player.hotbar.clear_slot)
	player.hotbar.assign_failed.connect(_show_notice)
	player.hotbar.use_failed.connect(_show_notice)
	player.melee_attack.gathered.connect(_on_gathered)
	_bind_dino_screen(player)
	_bind_machine_panels(player)
	_bind_storage_panel(player)
	_bind_reset_confirm(player)
	_taming_panel.bind_inventory(player.inventory)


func _on_health_changed(current: float, maximum: float) -> void:
	var lost := current < _last_health
	_last_health = current
	if current >= maximum:
		_told_slow_heal = false
	elif lost and current > 0.0 and current < maximum * SLOW_HEAL_FRACTION and not _told_slow_heal:
		_told_slow_heal = true
		_activity_log.push(tr("LOG_SLOW_HEAL"), &"warn")
	# Com o inventário aberto o jogador não vê o mundo direito: avisa que está apanhando.
	if lost and current > 0.0 and _inventory_panel.visible:
		flash_damage()


## Sede e fome: o aviso do centro dura pouco, então os de alerta ficam também no registro.
func _on_needs_notice(text_key: String) -> void:
	_show_notice(text_key)
	if text_key in NEED_WARNINGS:
		_activity_log.push(tr(text_key), &"warn")


## Pisca a borda da tela e mostra o aviso de dano. Não mexe no painel aberto.
func flash_damage() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_damage_flash.modulate.a = 1.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(_damage_flash, "modulate:a", 0.0, 0.6)
	_show_notice("NOTICE_UNDER_ATTACK")


## Intensidade atual do flash (0 a 1), para os testes.
func get_damage_flash_alpha() -> float:
	return _damage_flash.modulate.a


func get_notice_text() -> String:
	return _notice_label.text


## O painel do dino montado (para os testes).
func get_death_bag_marker() -> DeathBagMarker:
	return _bag_marker


func get_dino_card() -> DinoCard:
	return _dino_card


## O bloco central do HUD (para os testes).
func get_first_steps_hint() -> FirstStepsHint:
	return _first_steps_hint


func get_center_hud() -> CenterHud:
	return _center


## O log de atividades (para os testes).
func get_activity_log() -> ActivityLog:
	return _activity_log


## O indicador de munição do arco (para os testes).
func get_ammo_label() -> AmmoLabel:
	return _ammo_label


## O jogador local já está ligado à interface.
func has_player() -> bool:
	return _player != null


func get_pause_menu() -> PauseMenu:
	return _pause_menu


## A pausa não pausa a árvore: só deixa o jogador local parado e com o mouse livre.
func _on_pause_toggled(open: bool) -> void:
	_crosshair.visible = not open
	if _player:
		_player.set_menu_open(open)


func get_inventory_panel() -> InventoryPanel:
	return _inventory_panel



func _on_target_changed(target: Interactable) -> void:
	if is_instance_valid(_target):
		_target.prompt_changed.disconnect(_refresh_prompt)
	_target = target
	if _target:
		_target.prompt_changed.connect(_refresh_prompt)
	_refresh_prompt()
	var dino_target := target as DinoInteraction
	_aimed_dino = dino_target.dino if dino_target != null and _player != null and dino_target.dino.taming.is_owned_by(_player) else null
	_watch_dino(_aimed_dino)
	_refresh_dino_card()
	_taming_panel.bind_taming(dino_target.dino.taming if dino_target else null)


func _refresh_prompt() -> void:
	# O alvo despawnado continua válido até o fim do quadro, já fora da árvore.
	var has_target := is_instance_valid(_target) and _target.is_inside_tree()
	# Instalando, Q e E giram a peça: o [E] de interação some.
	var is_placing := _player != null and _player.builder.is_placing()
	var full := _target.get_prompt() if has_target and not _is_dead() and not is_placing else ""
	set_prompt_text(full)
	# O texto da interação cresce para cima; o aviso passageiro fica sempre acima dele.
	_notice_label.offset_bottom = _prompt_label.offset_bottom - PROMPT_LINE_HEIGHT - 10.0
	_notice_label.offset_top = _notice_label.offset_bottom - PROMPT_LINE_HEIGHT


## Separa o texto de interação: a primeira linha é a ação principal (tamanho normal) e as
## outras são detalhes, pequenos e apagados, logo abaixo dela.
func set_prompt_text(full: String) -> void:
	var parts := full.split("\n", false, 1)
	_prompt_label.text = parts[0] if parts.size() > 0 else ""
	_prompt_detail_label.text = parts[1] if parts.size() > 1 else ""
	var detail_lines := _prompt_detail_label.text.count("\n") + 1 if not _prompt_detail_label.text.is_empty() else 0
	_prompt_detail_label.offset_bottom = PROMPT_BOTTOM
	_prompt_detail_label.offset_top = PROMPT_BOTTOM - detail_lines * PROMPT_DETAIL_LINE_HEIGHT
	_prompt_label.offset_bottom = _prompt_detail_label.offset_top
	_prompt_label.offset_top = _prompt_label.offset_bottom - PROMPT_LINE_HEIGHT + 4.0


## Texto da interação inteiro (título e detalhes), para os testes.
func get_prompt_text() -> String:
	if _prompt_detail_label.text.is_empty():
		return _prompt_label.text
	return _prompt_label.text + "\n" + _prompt_detail_label.text


func _set_prompt_visible(shown: bool) -> void:
	_prompt_label.visible = shown
	_prompt_detail_label.visible = shown


func _on_mounted(dino: Dino) -> void:
	_mounted_dino = dino
	_watch_dino(dino)
	_refresh_dino_card()
	_refresh_gather_aim()
	_show_notice("NOTICE_MOUNTED_TAIL" if dino.species.strikes_behind else "NOTICE_MOUNTED")


## Esquece o dino quando ele sai da árvore (o cartão e os contornos se soltam sozinhos).
func _watch_dino(dino: Dino) -> void:
	if dino != null and not dino.tree_exiting.is_connected(_forget_dino.bind(dino)):
		dino.tree_exiting.connect(_forget_dino.bind(dino))


func _forget_dino(dino: Dino) -> void:
	if _aimed_dino == dino:
		_aimed_dino = null
	if _mounted_dino == dino:
		_mounted_dino = null


## Os contornos de coleta só fazem sentido quando o botão é do golpe do dino, não do arco.
func _refresh_gather_aim() -> void:
	var tool := _player.hotbar.get_equipped_tool() if _player != null else null
	var has_bow := tool != null and tool.tool_kind == &"bow"
	_aim.bind_dino(_mounted_dino if is_instance_valid(_mounted_dino) and not has_bow else null)


## O golpe do dino montado não coletou: a carga dele está cheia.
func _on_cargo_full(dino_title: String) -> void:
	_show_text(tr("NOTICE_CARGO_FULL").format({"dino": dino_title}))


func _on_crafted(item: ItemData, amount: int) -> void:
	_activity_log.push(tr("LOG_CRAFTED").format({"item": tr(item.name_key), "amount": amount}), &"craft")
	if item.is_kit():
		# Kit novo: já fica selecionado no painel, com o botão Instalar à vista.
		_inventory_panel.select_new_item(item)
		_show_text(tr("NOTICE_KIT_CRAFTED").format({"item": tr(item.name_key)}))
		_notice_key = "NOTICE_KIT_CRAFTED"
		return
	_show_text(tr("NOTICE_CRAFTED").format({"item": tr(item.name_key), "amount": amount}))


## Fabricado numa bancada: diz onde ficou (depois do aviso de criação).
func _on_crafted_elsewhere(item: ItemData, in_bench: int, dropped: int) -> void:
	var lines := PackedStringArray()
	if in_bench > 0:
		lines.append(tr("NOTICE_CRAFT_IN_BENCH").format({"item": tr(item.name_key)}))
	if dropped > 0:
		lines.append(tr("NOTICE_CRAFT_ON_GROUND").format({"item": tr(item.name_key)}))
	var text := "\n".join(lines)
	_show_text(text)
	# Ficar na bancada é o normal e o registro já tem a criação; só o que caiu entra nele.
	if dropped > 0:
		_activity_log.push(text, &"warn")


## O golpe de ferramenta rendeu material: "+1 Madeira".
func _on_gathered(item: ItemData, amount: int) -> void:
	_show_text(tr("NOTICE_CRAFTED").format({"item": tr(item.name_key), "amount": amount}))


## Não coube: com peso livre, só faltou lugar. No máximo um aviso a cada NO_SPACE_SECONDS.
func _on_item_rejected(_item: ItemData) -> void:
	var now := Time.get_ticks_msec()
	if now < _next_reject_msec:
		return
	_next_reject_msec = now + NO_SPACE_MSEC
	var key := "NOTICE_INVENTORY_FULL" if _player.inventory.allow_overweight else "NOTICE_TOO_HEAVY"
	_activity_log.push(tr(key), &"warn")
	_show_notice(key)


func _show_notice(text_key: String) -> void:
	_show_text(tr(text_key))
	_notice_key = text_key


## A ação deu certo: o convite a instalar e o erro da tentativa anterior não valem mais.
## Outros avisos (ataque, cópias esgotadas) ficam até o tempo deles.
func _clear_stale_notice() -> void:
	var is_stale := _notice_key in ["NOTICE_KIT_CRAFTED", "NOTICE_NO_SPACE", "NOTICE_NO_KIT"] \
			or _notice_key.begins_with("NOTICE_STRUCT_") or _notice_key.begins_with("NOTICE_GARDEN_") \
			or _notice_key == "NOTICE_NEEDS_STONE_FLOOR"
	if not is_stale:
		return
	if _notice_tween:
		_notice_tween.kill()
	_notice_label.text = ""
	_notice_key = ""


func _show_text(text: String) -> void:
	if _notice_tween:
		_notice_tween.kill()
	_notice_key = ""
	_notice_label.text = text
	_notice_label.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(notice_seconds)
	_notice_tween.tween_property(_notice_label, "modulate:a", 0.0, 0.5)
	# Apaga de verdade: quem lê a tela (leitor, ponte de teste) não vê aviso velho.
	_notice_tween.tween_callback(_notice_label.set_text.bind(""))


## O painel abriu ou fechou: avisa o jogador (mouse livre, comandos do mundo parados).
## Liga o log aos eventos do jogador. Coleta, criação e consumo saem da diferença do
## inventário (que já chega ao dono); o resto o host manda por Player.send_activity.
func _bind_activity_log(player: Player) -> void:
	_log_bound_msec = Time.get_ticks_msec()
	_known_amounts = player.inventory.get_items()
	player.inventory.restored.connect(func() -> void: _log_resync = true)
	player.inventory.spoiled.connect(_on_item_spoiled)
	player.inventory.changed.connect(_on_inventory_changed_for_log)
	player.crafter.craft_started.connect(_on_craft_started)
	player.crafter.craft_failed.connect(_log_warning)
	player.bow_shooter.shoot_failed.connect(_log_warning)
	player.activity.connect(_on_activity)
	player.alerted.connect(_on_alerted)
	player.dino_leveled_up.connect(_on_dino_leveled_up)


func _log_warning(text_key: String) -> void:
	_activity_log.push(tr(text_key), &"warn")


func _on_craft_started(item: ItemData) -> void:
	_craft_item = item
	_craft_until_msec = Time.get_ticks_msec() + 1500


func _on_activity(kind: StringName, text_key: String, arg: String) -> void:
	if text_key == GATHER_LOG_KEY:
		_push_dino_gathered(kind, arg)
		return
	if text_key == BASE_LOG_KEY:
		_push_base_attacked(kind, arg)
		return
	if text_key == "LOG_INSTALLED":
		_clear_stale_notice()
	if (text_key.begins_with("LOG_EGG_WARN_") or text_key.begins_with("LOG_EGG_LOST_") \
			or text_key == "LOG_EGG_HATCHED") and Catalog.has_species(StringName(arg)):
		_push_egg_news(kind, text_key, Catalog.get_species(StringName(arg)))
		return
	var shown := tr(arg) if arg.begins_with("SPECIES_") or arg.begins_with("ITEM_") else arg
	var text := tr(text_key).format({"name": shown, "item": shown})
	_activity_log.push(text, kind)
	# Domado passando fome pode morrer: além do registro, um aviso curto no centro, como a sede.
	if text_key in DINO_HUNGER_KEYS:
		_show_text(text)

## Ovo em perigo, perdido ou chocado. `arg` do host é o id da espécie, de onde saem o nome e a
## faixa de calor. Vai ao registro e ao centro da tela, para não passar batido.
func _push_egg_news(kind: StringName, text_key: String, species: DinoSpecies) -> void:
	var text := tr(text_key).format({
		"name": tr(species.name_key),
		"min": roundi(species.egg_heat_min),
		"max": roundi(species.egg_heat_max),
	})
	_activity_log.push(text, kind)
	_show_text(text)


## Base atacada ("Base atacada: Parede de madeira, 40 m atrás"). `arg` vem do host como
## "chave do kit|ângulo|distância"; o rumo é dito pelo olhar da câmera, como no alerta do vigia.
## Sem `arg` válido, fica o aviso simples.
func _push_base_attacked(kind: StringName, arg: String) -> void:
	var parts := arg.split("|")
	if parts.size() != 3 or not parts[0].begins_with("ITEM_KIT_") \
			or not parts[1].is_valid_int() or not parts[2].is_valid_int() \
			or not AlertRules.is_valid(0, int(parts[1]), int(parts[2])):
		_activity_log.push(tr(BASE_LOG_KEY), kind)
		return
	var camera := get_viewport().get_camera_3d()
	var yaw := AlertRules.get_yaw(-camera.global_basis.z) if camera != null else 0.0
	var direction := AlertRules.get_direction_key(AlertRules.get_sector(int(parts[1]), yaw))
	_activity_log.push(tr("LOG_BASE_ATTACKED_AT").format(
			{"name": tr(parts[0]), "m": int(parts[2]), "dir": tr(direction)}), kind)


## Coleta de um dino ("Stego: +3 Madeira"). `arg` vem do host como "espécie|item|quantidade";
## entrada malformada é descartada. Golpes seguidos do mesmo dino e item viram uma linha.
func _push_dino_gathered(kind: StringName, arg: String) -> void:
	var parts := arg.split("|")
	if parts.size() != 3 or not parts[0].begins_with("SPECIES_") or not parts[1].begins_with("ITEM_"):
		return
	var amount := clampi(int(parts[2]), 1, 999)
	var prefix := tr(GATHER_LOG_KEY).format({"dino": tr(parts[0])})
	_activity_log.push_amount(tr(parts[1]), amount, kind, prefix)


## Um dino do jogador subiu de nível pelo treino: aviso na tela e uma linha no registro.
func _on_dino_leveled_up(species_key: String, level: int, count: int) -> void:
	var key := "NOTICE_DINO_LEVEL_UP" if count == 1 else "NOTICE_DINO_LEVELS_UP"
	var text := tr(key).format({"dino": tr(species_key), "level": level, "count": count})
	_show_text(text)
	_activity_log.push(text, &"gain")


## Aviso do vigia: o leve vai ao log com uma nota; o alarme, ao texto vermelho e à seta.
## O texto nunca traz espécie, sexo ou nível, só classe, direção e distância.
func _on_alerted(kind: int, bearing: int, distance: int) -> void:
	var camera := get_viewport().get_camera_3d()
	var yaw := AlertRules.get_yaw(-camera.global_basis.z) if camera != null else 0.0
	var text := AlertRules.get_text(kind, AlertRules.get_sector(bearing, yaw), distance)
	if AlertRules.is_alarm(kind):
		_alert_overlay.show_alarm(text, bearing)
	else:
		_activity_log.push(text, &"info")
		_alert_overlay.play_note()



func _on_inventory_changed_for_log() -> void:
	var now := _player.inventory.get_items()
	var quiet := _log_resync or Time.get_ticks_msec() - _log_bound_msec < log_grace_msec
	_log_resync = false
	var crafting := Time.get_ticks_msec() < _craft_until_msec
	if not quiet:
		for item: ItemData in now:
			_log_delta(item, now[item] - _known_amounts.get(item, 0), crafting)
		for item: ItemData in _known_amounts:
			if not now.has(item):
				_log_delta(item, -_known_amounts[item], crafting)
	_known_amounts = now


func _log_delta(item: ItemData, delta: int, crafting: bool) -> void:
	if delta > 0:
		if not (crafting and item == _craft_item):
			_activity_log.push_amount(tr(item.name_key), delta, &"gain")
	elif delta < 0 and not crafting:
		if item.get_kind() in [ItemData.Kind.FOOD, ItemData.Kind.RATION]:
			_activity_log.push_amount(tr(item.name_key), delta, &"info")


func _on_inventory_visibility_changed() -> void:
	_player.set_menu_open(_inventory_panel.visible)
	# A mira é um ponto no centro da tela: com o painel aberto ela caía em cima do texto.
	_crosshair.visible = not _inventory_panel.visible
	# Abrir o menu desiste de uma construção que estava sendo posicionada.
	if _inventory_panel.visible:
		_player.builder.cancel_placement()


## Dica e barra de "segure X para desmontar", logo abaixo da mira.
func _bind_dismantler(dismantler: Dismantler) -> void:
	_dismantle_hint = Label.new()
	_dismantle_hint.text = tr("DISMANTLE_HINT")
	_dismantle_hint.visible = false
	_dismantle_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dismantle_hint.set_anchors_preset(Control.PRESET_CENTER)
	_dismantle_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dismantle_hint.offset_top = 28.0
	_dismantle_hint.offset_bottom = 54.0
	_dismantle_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_dismantle_hint.add_theme_constant_override("outline_size", 6)
	add_child(_dismantle_hint)
	_dismantle_bar = ProgressBar.new()
	_dismantle_bar.max_value = 1.0
	_dismantle_bar.show_percentage = false
	_dismantle_bar.visible = false
	_dismantle_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dismantle_bar.set_anchors_preset(Control.PRESET_CENTER)
	_dismantle_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dismantle_bar.offset_left = -50.0
	_dismantle_bar.offset_right = 50.0
	_dismantle_bar.offset_top = 58.0
	_dismantle_bar.offset_bottom = 68.0
	add_child(_dismantle_bar)
	_piece_health_bar = _dismantle_bar.duplicate() as ProgressBar
	_piece_health_bar.offset_top = 72.0
	_piece_health_bar.offset_bottom = 78.0
	_piece_health_bar.modulate = Color(1.0, 0.45, 0.35)
	add_child(_piece_health_bar)
	dismantler.target_changed.connect(_on_dismantle_target)
	dismantler.bed_target_changed.connect(func(bed: GardenBed) -> void:
		# A mira pode ter passado do canteiro para uma peça: aí quem manda na dica é a peça.
		if bed != null:
			_dismantle_hint.visible = true
			_dismantle_hint.text = tr("DISMANTLE_HINT")
		elif dismantler.get_target() == null and dismantler.get_furniture_target() == null:
			_dismantle_hint.visible = false)
	dismantler.furniture_target_changed.connect(_on_furniture_target)
	dismantler.progress_changed.connect(_on_dismantle_progress)
	dismantler.dismantle_notice.connect(_show_notice)


## Mira numa peça: mostra a dica; se for um piso com construções em cima, avisa que elas quebram.
func _on_dismantle_target(piece: Structure) -> void:
	_dismantle_hint.visible = piece != null
	if piece == null:
		return
	_dismantle_hint.text = _piece_hint(piece)


## Dica da peça na mira: desmontar e, se ferida, o custo do reparo antes.
func _piece_hint(piece: Structure) -> String:
	var breaks := not StructureRules.get_items_on(get_tree(), piece).is_empty()
	var text := tr("DISMANTLE_HINT_BREAKS" if breaks else "DISMANTLE_HINT")
	var cost := piece.get_repair_cost()
	if not cost.is_empty():
		text = _repair_hint(cost) + "  ·  " + text
	return text


func _repair_hint(cost: Dictionary[ItemData, int]) -> String:
	var parts := PackedStringArray()
	for item in cost:
		parts.append("%s x%d" % [tr(item.name_key), cost[item]])
	return tr("REPAIR_HINT").format({"cost": ", ".join(parts)})


## Móvel só entra na mira ferido: mostra o custo do reparo. Ao sair, a peça ou o canteiro
## assumem a dica pelos próprios sinais.
func _on_furniture_target(furniture: Durability) -> void:
	_dismantle_hint.visible = furniture != null
	if furniture != null:
		_dismantle_hint.text = _repair_hint(furniture.get_repair_cost())


func _update_piece_health() -> void:
	if _piece_health_bar == null or _player == null:
		return
	var piece := _player.dismantler.get_target()
	var furniture := _player.dismantler.get_furniture_target()
	# A vida muda com a mira parada (golpe ou reparo): a dica acompanha.
	var ratio := 1.0
	var hint := ""
	if is_instance_valid(furniture):
		ratio = furniture.health / furniture.max_health
		if furniture.is_damaged():
			hint = _repair_hint(furniture.get_repair_cost())
		_dismantle_hint.visible = furniture.is_damaged()
	elif is_instance_valid(piece):
		ratio = piece.health / piece.max_health
		hint = _piece_hint(piece)
	if not hint.is_empty() and _dismantle_hint.visible and _dismantle_hint.text != hint:
		_dismantle_hint.text = hint
	_piece_health_bar.visible = ratio < 1.0 - 0.00001
	_piece_health_bar.value = ratio


func _on_dismantle_progress(ratio: float) -> void:
	_dismantle_bar.value = ratio
	_dismantle_bar.visible = ratio > 0.0


## Entrou no modo de posicionamento: fecha o painel e mostra a dica de comandos.
func _on_placement_started(_kit: ItemData) -> void:
	_inventory_panel.set_open(false)
	_refresh_build_hint()
	_build_hint_label.show()


## O item, quantas cópias dá para instalar (mochila e bancada de origem) e os comandos do modo.
func _refresh_build_hint() -> void:
	var kit := _player.builder.get_placing_kit()
	if kit == null:
		return
	var is_grid := kit != null and StructureRules.is_grid_kind(kit.grid_piece)
	var is_floor := is_grid and kit.grid_piece == StructureRules.FLOOR
	var hint := tr("BUILD_HINT_FLOOR" if is_floor else ("BUILD_HINT_GRID" if is_grid else "BUILD_HINT"))
	if is_floor:
		hint = hint.format({"height": _format_rise(_player.builder.get_rise())})
	if not Input.get_connected_joypads().is_empty():
		hint += "\n" + tr("BUILD_HINT_GRID_PAD" if is_grid else "BUILD_HINT_PAD")
	_build_hint_label.text = "%s x%d\n%s" % [tr(kit.name_key), _player.builder.get_copies(), hint]


func _format_rise(rise: float) -> String:
	return "%.1f" % rise


## A roda mudou a altura da fundação: atualiza o valor na dica.
func _on_rise_changed(_rise: float) -> void:
	_refresh_build_hint()


## Liga o chat da partida: mensagens e avisos de quem entra e sai vão para o log, e
## o que o jogador digita sai pelo relé (que cuida da rede).
func bind_chat(chat: ChatRelay) -> void:
	_chat = chat
	chat.message_received.connect(_activity_log.push_chat)
	chat.notice_received.connect(_on_chat_notice)


func _on_chat_notice(text_key: String, player_name: String) -> void:
	_activity_log.push(tr(text_key).format({"name": player_name}), &"system")


func _on_chat_submitted(text: String) -> void:
	if _chat:
		_chat.send(text)


## T ou Enter abrem a digitação, só com o mundo livre: sem inventário, pausa nem construção abertos.
## Fica em _unhandled_input para o T digitado depois não passar por aqui.
## T (a ação "chat") ou Enter abrem a digitação.
static func _is_chat_key(event: InputEvent) -> bool:
	if event.is_action_pressed(&"chat"):
		return true
	var key := event as InputEventKey
	return key != null and key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_chat_key(event) or _player == null or _chat == null:
		return
	# Morto também se conversa: só menus, construção e a própria digitação seguram o T.
	if _player.is_menu_open() or _player.builder.is_input_locked() or _activity_log.is_typing():
		return
	_activity_log.begin_typing()
	get_viewport().set_input_as_handled()


## Digitando, o jogador fica parado e com o mouse livre (o mundo não pausa), e o
## inventário ignora o Tab para a tecla não abrir a mochila por baixo do texto.
func _on_typing_changed(is_typing: bool) -> void:
	_crosshair.visible = not is_typing and not _is_dead()
	_inventory_panel.set_process_input(not is_typing and not _is_dead())
	if _player:
		_player.set_menu_open(is_typing)
	if not is_typing and _is_dead():
		_death_screen.focus_first.call_deferred()


## Tela única do dino (carga, atributos e ordens): [E] no próprio dino abre, e [B]/[I] mirando nele.
## Ela cuida do próprio estado; aqui entram só a mira e o texto de interação (que somem com ela aberta).
func _bind_dino_screen(player: Player) -> void:
	var screen := DINO_SCREEN_SCENE.instantiate() as DinoScreen
	_dino_screen = screen
	add_child(screen)
	screen.bind_player(player)
	player.interactor.local_ui_requested.connect(_on_local_ui_requested)
	screen.visibility_changed.connect(func() -> void:
		_crosshair.visible = not screen.visible
		_set_prompt_visible(not screen.visible))


## O [E] foi num alvo com tela local: hoje só o dino do próprio jogador.
func _on_local_ui_requested(target: Interactable) -> void:
	if target is DinoInteraction:
		_dino_screen.open_for((target as DinoInteraction).dino)
	elif target is GardenBed:
		var notice := _seed_panel.plant_or_ask(target as GardenBed)
		if not notice.is_empty():
			_show_notice(notice)


## Telas abertas pelo [E], no molde da tela de dois lados: máquinas, bancadas e canteiro.
func _bind_machine_panels(player: Player) -> void:
	var machine_panel := MachinePanel.new()
	_bench_panel = BenchPanel.new()
	_seed_panel = SeedPanel.new()
	for panel: ScreenPanel in [machine_panel, _bench_panel, _seed_panel]:
		add_child(panel)
		panel.bind_player(player)
		panel.notice.connect(_show_notice)
		panel.visibility_changed.connect(func() -> void:
			_crosshair.visible = not panel.visible
			_set_prompt_visible(not panel.visible))
	_bench_panel.bind_first_steps(_first_steps_hint)


## Painel das caixas (geladeira, comedouro, baú e armário): um só, no molde do da forja.
func _bind_storage_panel(player: Player) -> void:
	var panel := STORAGE_PANEL_SCENE.instantiate() as StoragePanel
	add_child(panel)
	panel.bind_player(player)
	panel.notice.connect(_show_notice)
	panel.visibility_changed.connect(func() -> void:
		_crosshair.visible = not panel.visible
		_set_prompt_visible(not panel.visible))


## Aviso do equipamento ("Camisa equipada", "Guarda quebrada"...). O nome do item entra em {item}.
func _on_equipment_notice(text_key: String, item_name_key: String) -> void:
	_show_text(tr(text_key).format({"item": tr(item_name_key) if not item_name_key.is_empty() else ""}))


func _is_dead() -> bool:
	return _player != null and _player.is_dead()


## O jogador morreu: fecha tudo o que estava aberto (mochila, pausa, painéis de dino, construção)
## e deixa só a tela de morte e o chat. O mundo continua rodando.
func _on_death_opened() -> void:
	_inventory_panel.set_open(false)
	_inventory_panel.set_process_input(false)
	_pause_menu.close()
	_pause_menu.set_process_unhandled_input(false)
	if _dino_screen != null:
		_dino_screen.close()
	_taming_panel.bind_taming(null)
	_player.builder.cancel_placement()
	_crosshair.visible = false
	set_prompt_text("")
	_refresh_covered()
	_death_screen.focus_first.call_deferred()


## Renasceu: o mundo volta ao normal.
func _on_death_closed() -> void:
	_crosshair.visible = not _activity_log.is_typing()
	_inventory_panel.set_process_input(not _activity_log.is_typing())
	_pause_menu.set_process_unhandled_input(true)
	_refresh_covered()
	_refresh_prompt()


func _on_respawn_chosen(kind: StringName) -> void:
	if _player != null:
		_player.request_respawn(kind)


## Com um menu aberto, o texto de interação e o alerta de selvagem saem da frente da tela.
func _on_menu_toggled(open: bool) -> void:
	_set_prompt_visible(not open)
	_alert_overlay.visible = not open
	_refresh_covered()


## Com uma tela aberta (inventário, dino, pausa, estação, morte), os cartões do canto saem:
## são desenhados acima dela. As placas e os números no mundo já ficam atrás da interface.
func _refresh_covered() -> void:
	var covered := _player != null and (_player.is_menu_open() or _is_dead())
	_dino_card.set_covered(covered)
	_taming_panel.set_covered(covered)


## Desmontou: o cartão volta a depender só da mira.
func _on_dismounted() -> void:
	_mounted_dino = null
	_refresh_gather_aim()
	_refresh_dino_card()


## O cartão mostra o dino montado ou, a pé, o dino do jogador sob a mira (sem nenhum, some).
func _refresh_dino_card() -> void:
	if is_instance_valid(_mounted_dino):
		_dino_card.bind_dino(_mounted_dino, true)
	else:
		var near := is_instance_valid(_aimed_dino) and _player != null and _player.global_position.distance_to(_aimed_dino.global_position) <= Player.MAX_INTERACT_DISTANCE * 2.0
		_dino_card.bind_dino(_aimed_dino if near else null, false)


## O dino mirado pode ficar longe sem a mira avisar (a lista de sobreposição demora): de
## tempos em tempos o cartão confere a distância.
func _process(delta: float) -> void:
	_update_piece_health()
	_card_clock += delta
	if _card_clock >= 0.25:
		_card_clock = 0.0
		_weight_label.refresh()
		if is_instance_valid(_aimed_dino) and not is_instance_valid(_mounted_dino):
			_refresh_dino_card()




## Chá da memória: pergunta antes de gastar o item e mostra o resultado (o host devolve os pontos).
func _bind_reset_confirm(player: Player) -> void:
	var confirm := RESET_CONFIRM_SCENE.instantiate() as ResetConfirmPanel
	add_child(confirm)
	confirm.bind_player(player)
	player.progress.reset_result.connect(_on_reset_result)


func _on_reset_result(notice_key: String) -> void:
	_show_notice("NOTICE_RESET_DONE" if notice_key.is_empty() else notice_key)


## Painel da fogueira: abre com [E] nela (ela chama o painel pelo grupo). Esconde a mira e o
## texto de interação com o painel aberto.
## Perecível do inventário apodreceu: "2 Carne crua apodreceram" no registro de atividades.
func _on_item_spoiled(item: ItemData, amount: int) -> void:
	var key := "LOG_EGG_SPOILED" if item.is_egg() else "LOG_ROTTED"
	_activity_log.push(tr(key).format({"n": amount, "item": tr(item.name_key)}), &"warn")


## Usar um item da mochila: narcótico vai ao aplicador (dino dormindo perto); o resto, comer ou beber.
func _on_use_requested(item: ItemData, player: Player) -> void:
	if item.resets_points:
		player.progress.ask_reset(item)
	elif item.narcotic_torpor > 0.0:
		player.narcotic_applier.request_apply(item)
	else:
		player.needs.request_use(item)


func _on_narcotic_result(notice_key: String) -> void:
	_show_notice("NOTICE_NARCOTIC_APPLIED" if notice_key.is_empty() else notice_key)
