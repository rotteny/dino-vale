extends SceneTree
## Protege a regra do autor (bloco 110): a coleta de cada dino é pelo menos 5x a do melhor humano
## (ferramenta de ferro, sem pausa). Roda sem janela:
##   godot --headless --path . -s tests/gather_ratio_check.gd
## Tudo é calculado dos dados reais (data/itens, data/especies, o clipe de golpe do modelo e o
## tufo de grama), sem simular: dino no nível 1, sem pontos nem bônus, sem andar, carga sem limite.
## Árvore, rocha e veio comparam por minuto; arbusto e carcaça, também pelo que sai de cada fonte.
## Sai com código 1 se algo falhar.

const MIN_RATIO: float = 5.0
const EPSILON: float = 0.001
const FPS: float = 60.0
## Quadros que se perdem entre um golpe montado e o seguinte (fim do clipe e da recarga),
## além do clipe e da recarga em si. Confere com a simulação do bloco 110.
const RIDE_EXTRA_FRAMES: int = 2
## Corpo de referência da taxa de carcaça (a presa principal; maiores rendem mais).
const REF_BODY: String = "res://data/especies/parasaurolophus.tres"
const GRASS_SCENE: String = "res://scenes/mundo/grass.tscn"
## Fontes com reserva: o grupo do alvo na ferramenta de cada uma.
const GROUPS: Dictionary = {
	GatherRule.Source.TREE: &"trees",
	GatherRule.Source.ROCK: &"rocks",
	GatherRule.Source.VEIN: &"ore_veins",
}
## Itens que precisam ter sido conferidos: sem isto, apagar uma regra deixaria o teste verde.
const REQUIRED: Array[StringName] = [&"wood", &"flint", &"ore", &"thatch", &"hide"]


class ErrorCounter extends Logger:
	var count: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


var _fails: int = 0
var _checks: int = 0
var _checked_items: Dictionary = {}
var _errors := ErrorCounter.new()


func _initialize() -> void:
	OS.add_logger(_errors)
	_run.call_deferred()


func _run() -> void:
	var items: Array[ItemData] = []
	for path in _resources("res://data/itens"):
		items.append(load(path) as ItemData)
	var hand := _hand_rates()
	for path in _resources("res://data/especies"):
		var species := load(path) as DinoSpecies
		if not species.gather_rules.is_empty():
			_check_species(species, items, hand)
	for id in REQUIRED:
		if not _checked_items.has(id):
			_fail("nenhum dino teve a coleta de '%s' conferida (regra de coleta sumiu?)" % id)
	if _errors.count > 0:
		_fail("%d erro(s) no log durante o teste" % _errors.count)
	print("FINAL gather_ratio checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check_species(species: DinoSpecies, items: Array[ItemData], hand: Dictionary) -> void:
	var clip := _attack_clip_seconds(species)
	if clip <= 0.0:
		_fail("%s: animação de golpe não encontrada" % species.id)
		return
	var cycles: Dictionary = {"solto": clip / species.attack_speed + species.attack_cooldown}
	if species.is_rideable:
		cycles["montado"] = (ceilf(clip / species.attack_speed * FPS)
				+ ceilf(species.attack_cooldown * FPS) + RIDE_EXTRA_FRAMES) / FPS
	# O mesmo poder de Dino.get_strike_power num adulto de nível 1.
	var power := species.strength * species.strike_power_scale
	for rule in species.gather_rules:
		match rule.source:
			GatherRule.Source.BUSH_FRUIT, GatherRule.Source.BUSH_FIBER:
				# O jogador leva o arbusto inteiro com um [E]: a razão é o próprio yield_mult.
				_compare(rule.yield_mult, 1.0, "%s: itens por unidade do arbusto" % species.id)
			GatherRule.Source.CARCASS:
				_compare(rule.yield_mult, 1.0, "%s: itens por unidade da carcaça" % species.id)
				var body := load(REF_BODY) as DinoSpecies
				var fraction := minf(rule.get_units(power, 0.0),
						1.0 / StrikeGatherer.CARCASS_MIN_STRIKES)
				var total: float = (_amount(body.meat_item, body.meat_amount)
						+ _amount(body.hide_item, body.hide_amount)
						+ _amount(body.chitin_item, body.chitin_amount))
				var per_strike: float = fraction * total * rule.yield_mult
				var human := _best_tool_rate(items, Carcass.GROUP, &"hide")
				for mode: String in cycles:
					_checked_items[&"hide"] = true
					_compare(per_strike * 60.0 / cycles[mode], human,
							"%s %s: couro/carne por minuto" % [species.id, mode])
			_:
				var id: StringName = rule.item.id
				var human := maxf(_best_tool_rate(items, GROUPS[rule.source], id), hand.get(id, 0.0))
				for mode: String in cycles:
					_checked_items[id] = true
					_compare(rule.get_units(power, 0.0) * 60.0 / cycles[mode], human,
							"%s %s: %s por minuto" % [species.id, mode, id])


## Unidades de um material num corpo cheio (sem item, não há nada a tirar).
func _amount(item: ItemData, amount: int) -> int:
	return amount if item != null else 0


## Melhor humano com ferramenta, em unidades por minuto, golpeando sem pausa (Vigor sempre cheio).
## Varre todas as ferramentas: uma nova, melhor que a de ferro, também entra na conta.
func _best_tool_rate(items: Array[ItemData], group: StringName, item_id: StringName) -> float:
	var best := 0.0
	for tool in items:
		var gain := tool.get_tool_yield(group)
		if gain != null and gain.item.id == item_id:
			best = maxf(best, 60.0 / (tool.tool_cooldown * gain.hits))
	return best


## Colheita à mão sem ferramenta (tufo de grama): item -> unidades por minuto.
func _hand_rates() -> Dictionary:
	var grass := (load(GRASS_SCENE) as PackedScene).instantiate()
	var picker := grass.get_node("Picker") as GrassPicker
	var rates := {picker.item.id: 60.0 / picker.cooldown_seconds}
	grass.free()
	return rates


func _attack_clip_seconds(species: DinoSpecies) -> float:
	var model := species.model.instantiate()
	var players := model.find_children("*", "AnimationPlayer", true, false)
	var clip_name := species.animation_prefix + "Attack"
	var seconds := 0.0
	if not players.is_empty() and (players[0] as AnimationPlayer).has_animation(clip_name):
		seconds = (players[0] as AnimationPlayer).get_animation(clip_name).length
	model.free()
	return seconds


func _compare(dino: float, human: float, label: String) -> void:
	_checks += 1
	if human <= 0.0:
		_fail("%s: não há referência humana para comparar" % label)
		return
	var ratio := dino / human
	print("  %s = %.1f, humano %.1f, razão %.2f" % [label, dino, human, ratio])
	if ratio < MIN_RATIO - EPSILON:
		_fail("%s: razão %.2f, abaixo de %.0fx (dino %.1f, melhor humano %.1f). Suba o rendimento "
				% [label, ratio, MIN_RATIO, dino, human]
				+ "do dino (data/coleta, data/especies) ou reveja a ferramenta (data/itens).")


func _resources(dir: String) -> Array[String]:
	var paths: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".tres"):
			paths.append(dir + "/" + file)
	return paths


func _fail(message: String) -> void:
	_fails += 1
	print("FAIL ", message)
