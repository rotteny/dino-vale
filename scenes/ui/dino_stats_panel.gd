class_name DinoStatsPanel
extends PanelContainer
## Painel de atributos do dino domado: por atributo, o valor, os pontos e as estrelas da
## espécie (onde ela é forte e fraca). Só o dono abre; hoje ele vive dentro da tela
## do dino (DinoScreen), no modo `embedded`: a tela abre, fecha e segura o jogador.
## Tudo vem dos genes que o host replica (DinoStats é conta pura): não pede nada ao host.
## A placa do dino nunca mostra as estrelas; só este painel.

## Só embutido: o painel se fechou sozinho (dino morto, longe, montado por outro...).
signal closed

const ACTION: StringName = &"open_dino_stats"
## Largura mínima embutido (a tela do dino divide o espaço com a carga).
const EMBEDDED_WIDTH: float = 450.0
const STAR_FULL: String = "★"
const STAR_EMPTY: String = "☆"
const COLUMN_COLOR: Color = Color(0.6, 0.62, 0.65)
## Por quanto tempo a linha do atributo que ganhou ponto fica destacada, em ms, e a cor dela.
const HIGHLIGHT_MSEC: int = 10000
const HIGHLIGHT_COLOR: Color = Color(0.95, 0.8, 0.4)
const HIGHLIGHT_MARK: String = "▲ "
const QUALITY_COLORS: Array[Color] = [
	Color(0.6, 0.62, 0.65),
	Color(0.85, 0.5, 0.45),
	Color(0.85, 0.8, 0.6),
	Color(0.95, 0.95, 0.95),
	Color(0.55, 0.85, 0.55),
	Color(0.95, 0.8, 0.4),
]

## Ligado antes de entrar na árvore: a tela do dino cuida das teclas, do menu aberto, do cabeçalho
## e do botão de comportamento.
var embedded: bool = false
var _player: Player
var _dino: Dino
## Pontos vistos na última atualização e, por atributo, até quando a linha fica destacada.
var _seen_points: PackedInt32Array = PackedInt32Array()
var _highlight_until: Dictionary = {}

@onready var _title_label: Label = %TitleLabel
@onready var _grid: GridContainer = %Grid
@onready var _training_label: Label = %TrainingLabel
@onready var _xp_bar: ProgressBar = %XpBar
## Botão do modo de comportamento (passivo/defensor). Criado em código: a cena não muda.
var _mode_button: Button
## Nível do vínculo com o dono. Criado em código, como o botão acima.
var _bond_label: Label
## Função da espécie e a explicação do que está sob o mouse ou o foco.
var _function_label: Label
var _hint_label: Label
## O que a grade mostra agora: só se refaz quando muda (senão a dica sob o mouse se perde).
var _grid_state: String = ""


func _ready() -> void:
	hide()
	_bond_label = _make_label("", HIGHLIGHT_COLOR)
	$Rows.add_child(_bond_label)
	$Rows.move_child(_bond_label, $Rows/Grid.get_index() + 1)
	_function_label = _make_label("")
	$Rows.add_child(_function_label)
	$Rows.move_child(_function_label, $Rows/Grid.get_index())
	_hint_label = _make_label("", COLUMN_COLOR)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.custom_minimum_size = Vector2(EMBEDDED_WIDTH - 40.0, 36.0)
	$Rows.add_child(_hint_label)
	_explain(_bond_label, "UI_DINO_BOND_HINT")
	_explain(_training_label, "UI_DINO_TRAINING_HINT")
	if embedded:
		set_process_input(false)
		set_process_unhandled_input(false)
		$Rows/Header.hide()
		$Rows/TitleSeparator.hide()
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		custom_minimum_size.x = EMBEDDED_WIDTH
		return
	_mode_button = Button.new()
	_mode_button.focus_mode = Control.FOCUS_NONE
	_mode_button.tooltip_text = "UI_DINO_MODE_HINT"
	_mode_button.pressed.connect(toggle_mode)
	$Rows.add_child(_mode_button)


## Liga o painel ao jogador local. Só quem controla um jogador usa.
func bind_player(player: Player) -> void:
	_player = player


func get_dino() -> Dino:
	return _dino


## Uma linha por atributo, na ordem de DinoGenes.Attribute: {name, value, points,
## stars (1 a 5, da espécie), quality}. Pura, para o painel e para os testes.
static func build_rows(species: DinoSpecies, genes: DinoGenes, saddle_bonus: float = 0.0) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for attribute in DinoGenes.Attribute.values():
		var stars := DinoStats.get_stars(species, attribute as DinoGenes.Attribute)
		rows.append({
			"name": Dino.ATTRIBUTE_KEYS[attribute],
			"value": format_value(species, genes, attribute as DinoGenes.Attribute, saddle_bonus),
			"points": genes.get_points(attribute as DinoGenes.Attribute),
			"stars": stars,
			"quality": "UI_QUALITY_%d" % stars,
		})
	return rows


## Valor do atributo como texto. A Aptidão só tem número onde já tem efeito
## (alerta e coleta); nas outras espécies, "-".
static func format_value(species: DinoSpecies, genes: DinoGenes, attribute: DinoGenes.Attribute, saddle_bonus: float = 0.0) -> String:
	match attribute:
		DinoGenes.Attribute.HEALTH:
			return str(roundi(DinoStats.get_health(species, genes)))
		DinoGenes.Attribute.STAMINA:
			return str(roundi(DinoStats.get_stamina(species, genes)))
		DinoGenes.Attribute.STRENGTH:
			return "%.1f" % DinoStats.get_strength(species, genes)
		DinoGenes.Attribute.CARRY:
			var capacity := DinoStats.get_bag_capacity(species, genes) * (1.0 + saddle_bonus)
			return "%.1f kg" % capacity
		DinoGenes.Attribute.APTITUDE:
			# Quem trabalha num posto (dodô no galinheiro): a Aptidão apressa a produção.
			if species.work_bonus_per_point > 0.0:
				var points := genes.get_effective_points(attribute)
				return "+%d%%" % roundi(minf(points * species.work_bonus_per_point, species.work_bonus_max) * 100.0)
			# Quem choca ovos: a Aptidão acelera o choco, na mesma regra da coleta.
			if species.brood_radius > 0.0:
				return "+%d%%" % roundi(GatherRule.get_aptitude_bonus(genes.get_effective_points(attribute)) * 100.0)
			if species.alert_radius <= 0.0:
				# Quem coleta por Força (madeira, palha): bônus de rendimento do golpe.
				if not species.gather_rules.any(func(rule: GatherRule) -> bool: return rule != null and rule.per_strength > 0.0):
					return TranslationServer.translate("UI_DINO_APTITUDE_NONE")
				return "+%d%%" % roundi(GatherRule.get_aptitude_bonus(genes.get_effective_points(attribute)) * 100.0)
			return "+%d%%" % roundi((DinoStats.get_alert_radius(species, genes) / species.alert_radius - 1.0) * 100.0)
	return "-"


## A linha "Função: …" da espécie. Pura, para o painel e para os testes.
static func build_function_text(species: DinoSpecies) -> String:
	var function: String = TranslationServer.translate("DINO_FUNCTION_" + String(species.id).to_upper())
	return TranslationServer.translate("UI_DINO_FUNCTION").format({"function": function})


func get_function_text() -> String:
	return _function_label.text


func get_hint_text() -> String:
	return _hint_label.text


## Mouse em cima ou foco (teclado, controle) mostra a explicação embaixo do painel.
func _explain(control: Control, key: String) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	control.focus_mode = Control.FOCUS_ALL
	control.tooltip_text = key
	var show_hint := func() -> void: _hint_label.text = tr(key)
	var clear_hint := func() -> void: _hint_label.text = ""
	control.mouse_entered.connect(show_hint)
	control.focus_entered.connect(show_hint)
	control.mouse_exited.connect(clear_hint)
	control.focus_exited.connect(clear_hint)


## Abre para um dino domado do jogador (conferido de novo aqui, não só na tecla).
func open_for(dino: Dino) -> void:
	if _player == null or visible or dino == null or not dino.taming.is_owned_by(_player):
		return
	_dino = dino
	dino.tree_exiting.connect(close)
	_grid_state = ""
	_hint_label.text = ""
	_seen_points = dino.genes.points.duplicate()
	_highlight_until.clear()
	# O XP e o treino só o host sabe: o dono pede o de agora (e recebe as mudanças depois).
	dino.training.request_progress_from_host()
	show()
	if not embedded:
		_player.set_menu_open(true)
	refresh()


func close() -> void:
	if is_instance_valid(_dino) and _dino.tree_exiting.is_connected(close):
		_dino.tree_exiting.disconnect(close)
	_dino = null
	if visible:
		hide()
		if not embedded:
			_player.set_menu_open(false)
		else:
			closed.emit()


func refresh() -> void:
	if _dino == null or not visible:
		return
	_title_label.text = _dino.get_title()
	_update_highlights()
	_function_label.text = build_function_text(_dino.species)
	_refresh_grid()
	_bond_label.text = build_bond_text(_dino.taming.bond)
	_refresh_training()
	if _mode_button != null:
		_mode_button.text = build_mode_text(_dino.behavior)


func _refresh_grid() -> void:
	var rows := build_rows(_dino.species, _dino.genes, _dino.get_saddle_capacity_bonus())
	var marks := range(rows.size()).map(_is_highlighted)
	var state := str(_dino.get_instance_id(), rows, marks)
	if state == _grid_state:
		return
	_grid_state = state
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for key in ["UI_DINO_COL_ATTRIBUTE", "UI_DINO_COL_VALUE", "UI_DINO_POINTS", "UI_DINO_COL_QUALITY"]:
		_grid.add_child(_make_label(tr(key), COLUMN_COLOR))
	var index := 0
	for row in rows:
		var stars: int = row["stars"]
		var is_marked := _is_highlighted(index)
		var tint: Color = HIGHLIGHT_COLOR if is_marked else Color(1, 1, 1)
		var name_label := _make_label((HIGHLIGHT_MARK if is_marked else "") + tr(row["name"]), tint)
		if index == DinoGenes.Attribute.APTITUDE:
			_explain(name_label, "UI_DINO_APTITUDE_HINT")
		_grid.add_child(name_label)
		_grid.add_child(_make_label(row["value"], tint))
		_grid.add_child(_make_label(str(row["points"]), tint))
		index += 1
		var quality_text := STAR_FULL.repeat(stars) + STAR_EMPTY.repeat(5 - stars) + "  " + tr(row["quality"])
		_grid.add_child(_make_label(quality_text, QUALITY_COLORS[stars]))


## Abre com [I] mirando num dino do jogador, com o mundo livre.
func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not event.is_action_pressed(ACTION) or visible:
		return
	if _player.is_ui_busy():
		return
	# Montado, o [I] abre os atributos do dino que está sendo montado.
	if _player.rider.is_mounted():
		var mount := _player.rider.get_mount()
		if mount != null and mount.taming.is_owned_by(_player):
			open_for(mount)
			get_viewport().set_input_as_handled()
		return
	var target := _player.interactor.get_target() as DinoInteraction
	if target != null and target.dino.taming.is_owned_by(_player):
		open_for(target.dino)
		get_viewport().set_input_as_handled()


## Aberto, I, Tab e Esc fecham (antes do inventário e da pausa, que também ouvem estas teclas).
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(ACTION) or event.is_action_pressed("toggle_inventory") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Fecha se o dino sumiu, morreu, foi montado por outro, o jogador montou outro dino ou ficou longe; atualiza o que mudou
## (a doma e o treino mexem nos atributos com o painel aberto).
func _physics_process(_delta: float) -> void:
	if not visible:
		return
	if _dino == null or not is_instance_valid(_dino) or _dino.health.is_dead() or _player.health.is_dead():
		close()
	elif _player.rider.is_mounted():
		# Montado, só vale o painel do próprio dino montado.
		if _player.rider.get_mount() != _dino:
			close()
		else:
			refresh()
	elif _dino.get_state() == Dino.State.MOUNTED or not _player.is_near(_dino):
		close()
	else:
		refresh()


func _make_label(text: String, color: Color = Color(1, 1, 1)) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	return label


## Texto da linha do vínculo: "Vínculo: Companheiro (50/100)". Pura, para os testes.
static func build_bond_text(bond: int) -> String:
	var level: String = TranslationServer.translate("UI_BOND_%d" % BonusRules.bond_level(bond))
	return TranslationServer.translate("UI_DINO_BOND").format({"level": level, "value": bond, "max": BonusRules.BOND_MAX})


func get_bond_text() -> String:
	return _bond_label.text


## Texto da linha de treino: "Treino 7/20  312/960 XP", ou "Treino completo". Pura, para os testes.
static func build_training_text(genes: DinoGenes) -> String:
	if genes.is_at_level_cap():
		return TranslationServer.translate("UI_DINO_TRAINING_DONE")
	var head: String = TranslationServer.translate("UI_DINO_TRAINING").format({"done": genes.trained, "max": genes.get_level_cap() - genes.get_initial_level()})
	var tail: String = TranslationServer.translate("UI_DINO_TRAINING_XP").format({"xp": genes.xp, "need": TrainingRules.xp_for_next(genes.trained)})
	return head + "   " + tail


func _refresh_training() -> void:
	var genes := _dino.genes
	_training_label.text = build_training_text(genes)
	var complete := genes.is_at_level_cap()
	_xp_bar.max_value = maxf(float(TrainingRules.xp_for_next(genes.trained)), 1.0)
	_xp_bar.value = 0.0 if complete else float(genes.xp)


## Marca por 10 s a linha de cada atributo cujo ponto subiu desde a última atualização.
func _update_highlights() -> void:
	var points := _dino.genes.points
	if _seen_points.size() == points.size():
		for i in points.size():
			if points[i] > _seen_points[i]:
				_highlight_until[i] = Time.get_ticks_msec() + HIGHLIGHT_MSEC
	_seen_points = points.duplicate()


func _is_highlighted(attribute: int) -> bool:
	return Time.get_ticks_msec() < int(_highlight_until.get(attribute, 0))


## A linha deste atributo está destacada agora (subiu de nível há menos de 10 s)? Para os testes.
func is_row_highlighted(attribute: int) -> bool:
	return _is_highlighted(attribute)


## Alterna o modo de comportamento do dino: passivo <-> defensor. Só pede; o host confere o
## dono e aplica, e o novo modo volta pela rede (o texto do botão acompanha em refresh).
func toggle_mode() -> void:
	if _dino == null or not is_instance_valid(_dino) or _player == null:
		return
	if not _dino.taming.is_owned_by(_player):
		return
	var next := Defender.Mode.PASSIVE if _dino.behavior == Defender.Mode.DEFENDER else Defender.Mode.DEFENDER
	_dino.defender.request_mode(next)


## Texto do botão do modo: "Comportamento: Defensor" ou "Comportamento: Passivo".
static func build_mode_text(mode: Defender.Mode) -> String:
	var key := "UI_DINO_MODE_DEFENDER" if mode == Defender.Mode.DEFENDER else "UI_DINO_MODE_PASSIVE"
	var label: String = TranslationServer.translate(key)
	return TranslationServer.translate("UI_DINO_MODE").format({"mode": label})
