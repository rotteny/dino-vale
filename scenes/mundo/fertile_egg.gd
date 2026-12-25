class_name FertileEgg
extends Node3D
## Ovo fértil no mundo. Choca onde está, na temperatura ideal da espécie: o calor é o do
## lugar somado ao de todas as fontes acesas (ver Climate e EggRules). Dá para
## pegar ([E]) e colocar em outro lugar: aí ele vira item do inventário com o mesmo estado.
##
## Na temperatura ideal a incubação avança até virar filhote. Frio ou quente demais, a
## integridade cai até o ovo estragar. Passado spoil_seconds de idade, estraga de qualquer jeito.
## Um chocador (Brooder, o Citipati) estabiliza a temperatura no meio da faixa, sem limite:
## com ou sem fogo e em qualquer lugar, mais
## rápido com Aptidão e recuperando integridade.
##
## Só quem hospeda roda a lógica (tick). Os outros computadores recebem o estado pelo StateSync e
## só desenham as barrinhas (EggBars), que o RangeMarks liga perto do jogador local ou na mira.

## Emitido ao chocar. Quem escuta (o mundo) cria o filhote com estes dados.
signal hatched(birth: Dictionary)
## Emitido quando o ovo estraga. Ele some sem virar item (o motivo está em get_loss_key).
signal spoiled
## Só no host: o ovo está a caminho de estragar. `key` é o aviso do registro (LOG_EGG_WARN_*).
signal warned(key: String)

## Todos os ovos no mundo, para os chocadores e os ícones.
const EGGS_GROUP: StringName = &"fertile_eggs"
## Lado da célula da grade de ovos, em metros.
const CELL_SIZE: float = 4.0
## De quanto em quanto o calor é recalculado, em segundos.
const HEAT_INTERVAL: float = 0.5
## O calor replicado é arredondado, para não gastar rede com variação pequena.
const HEAT_STEP: float = 5.0
## O tempo até estragar replicado também é arredondado.
const SPOIL_STEP: float = 5.0
## Integridade em que o frio ou o calor demais são avisados (uma vez cada).
const WARN_INTEGRITY: Array[float] = [75.0, 30.0]
## Altura das barrinhas sobre o ovo, em metros.
const BARS_HEIGHT: float = 0.9

## Segundos de incubação no calor até nascer.
@export var hatch_seconds: float = EggRules.HATCH_SECONDS
## Segundos de idade até estragar.
@export var spoil_seconds: float = EggRules.SPOIL_SECONDS
## Integridade perdida por segundo no frio ou no calor demais (100 em 300 s).
@export var integrity_loss_per_second: float = EggRules.BAD_TEMPERATURE_LOSS

var species_id: StringName
var child_points: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var child_values: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var child_potential: PackedInt32Array = PackedInt32Array()
var child_sex: DinoGenes.Sex = DinoGenes.Sex.FEMALE
var mutations: int = 0
var mutated_attr: int = -1
## Nome do dono, no mesmo formato da doma (ver Taming).
var owner_name: String = ""
var age: float = 0.0
var incubation: float = 0.0
## De 0 a 100.
var integrity: float = 100.0
## Temperatura agora. Replicada só para quem desenha.
var temperature: EggRules.Temperature = EggRules.Temperature.COLD
## Calor que o ovo recebe, de 5 em 5. Replicado para a barrinha (bloco 191b).
var heat: float = 0.0
## Segundos que restam sem perder integridade (só o host; ovo vindo de um save antigo).
var grace: float = 0.0
## Segundos de incubação feitos por um chocador (decide o vínculo do filhote).
var brooded: float = 0.0
## Quem choca este ovo (só no host; confirme com get_brooder).
var brooder: Brooder
## Há um chocador agora. Replicado para as barrinhas e o ícone.
var is_brooded: bool = false
## Segundos até estragar se nada mudar, de 5 em 5 (replicado).
var spoil_left: float = EggRules.SPOIL_SECONDS
## Quem acaba primeiro é a integridade, não a idade (replicado).
var spoil_by_integrity: bool = false
## Assim como está, não vai nascer a tempo (replicado).
var is_doomed: bool = false

var _is_finished: bool = false
## Quantos avisos de temperatura já saíram, e se o de velhice já saiu.
var _heat_warnings: int = 0
var _has_warned_age: bool = false
var _cell: Vector2i
## Quanto falta para recalcular o calor (0: já no próximo passo).
var _heat_wait: float = 0.0
var _has_read_heat: bool = false
var _bars: Sprite3D
var _bars_image: Image
## O que está desenhado agora: só redesenha quando muda.
var _bars_key: Array = []

## Ovos na árvore, por célula do chão: o chocador só olha as células do seu raio.
static var _grid: Dictionary[Vector2i, Array] = {}

@onready var _mesh: MeshInstance3D = $Mesh


func _enter_tree() -> void:
	_cell = _cell_of(global_position)
	_grid.get_or_add(_cell, []).append(self)
	set_notify_transform(true)


func _exit_tree() -> void:
	_leave_cell()


func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSFORM_CHANGED or not is_inside_tree():
		return
	_heat_wait = 0.0
	if _cell_of(global_position) == _cell:
		return
	_leave_cell()
	_cell = _cell_of(global_position)
	_grid.get_or_add(_cell, []).append(self)


## Ovos das células que o raio alcança. Vêm também alguns de fora dele: meça a distância.
static func find_near(at: Vector3, radius: float) -> Array:
	var found: Array = []
	var from := _cell_of(at - Vector3(radius, 0.0, radius))
	var to := _cell_of(at + Vector3(radius, 0.0, radius))
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			found.append_array(_grid.get(Vector2i(x, z), []))
	return found


static func _cell_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL_SIZE), floori(at.z / CELL_SIZE))


func _leave_cell() -> void:
	var cell: Array = _grid.get(_cell, [])
	cell.erase(self)
	if cell.is_empty():
		_grid.erase(_cell)


func _ready() -> void:
	add_to_group(EGGS_GROUP)
	_paint()
	_bars = EggBars.make_sprite()
	_bars.position.y = BARS_HEIGHT
	_bars.visible = false
	add_child(_bars)
	if is_multiplayer_authority():
		_update_spoil(null)
		return
	set_physics_process(false)
	$StateSync.delta_synchronized.connect(_refresh_bars)


func _physics_process(delta: float) -> void:
	tick(delta)


## Avança um passo. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if _is_finished:
		return
	age += delta
	# Uma fonte só: o chocador nunca é mais lento que o fogo, então ele vale primeiro.
	var sitter := get_brooder()
	is_brooded = sitter != null
	_update_heat(delta, is_brooded)
	# Carência da migração: o trecho do passo que ainda está nela não estraga.
	var spared := minf(grace, delta)
	grace -= spared
	if is_brooded:
		var step := delta * sitter.get_speed()
		sitter.dino.training.on_brood(clampf(hatch_seconds - incubation, 0.0, step))
		incubation += step
		brooded += step
		integrity = minf(integrity + EggRules.BROOD_RECOVERY * delta, 100.0)
	elif temperature == EggRules.Temperature.IDEAL:
		incubation += delta
	else:
		integrity = maxf(integrity - integrity_loss_per_second * (delta - spared), 0.0)
	_update_spoil(sitter)
	_refresh_bars()
	if incubation >= hatch_seconds:
		_finish()
		# Quem fez mais da metade leva o bônus: o último chocador, mesmo que já tenha saído.
		if brooded > hatch_seconds * 0.5 and is_instance_valid(brooder):
			brooder.dino.training.on_hatch()
		hatched.emit(get_birth_data())
	elif age >= spoil_seconds or integrity <= 0.0:
		_finish()
		spoiled.emit()
	else:
		_warn_owner(sitter != null)


## Por que este ovo estragou (chave do aviso): velhice, ou o calor fora da faixa.
func get_loss_key() -> String:
	if age >= spoil_seconds:
		return "LOG_EGG_LOST_OLD"
	return "LOG_EGG_LOST_HOT" if temperature == EggRules.Temperature.HOT else "LOG_EGG_LOST_COLD"


## Avisa antes de perder o ovo: fora da faixa, quando a integridade cruza WARN_INTEGRITY;
## e uma vez quando a idade já não deixa nascer.
func _warn_owner(is_sat_on: bool) -> void:
	if not is_sat_on and temperature != EggRules.Temperature.IDEAL:
		var due := 0
		for limit: float in WARN_INTEGRITY:
			if integrity <= limit:
				due += 1
		if due > _heat_warnings:
			_heat_warnings = due
			var is_hot := temperature == EggRules.Temperature.HOT
			warned.emit("LOG_EGG_WARN_HOT" if is_hot else "LOG_EGG_WARN_COLD")
	if is_doomed and not spoil_by_integrity and not _has_warned_age:
		_has_warned_age = true
		warned.emit("LOG_EGG_WARN_OLD")


## Quem decide é o RangeMarks do computador local (perto do ovo ou mirando nele).
func set_bars_visible(shown: bool) -> void:
	if _bars.visible == shown:
		return
	_bars.visible = shown
	_refresh_bars()


func are_bars_visible() -> bool:
	return _bars.visible


## A imagem desenhada por último (null se as barrinhas nunca apareceram).
func get_bars_image() -> Image:
	return _bars_image


## A temperatura da espécie com o calor deste instante, sem contar o chocador.
func read_temperature() -> EggRules.Temperature:
	return EggRules.temperature_at(Catalog.get_species(species_id), read_heat())


## Calor do lugar somado ao das fontes. O abrigo (bloco 194j) reduz só a parcela do lugar:
## é aqui que ele entra.
func read_heat() -> float:
	return Climate.ambient_at(global_position) + Climate.sources_at(global_position)


## Recalcula o calor a cada HEAT_INTERVAL; sob o chocador fica no meio da faixa.
func _update_heat(delta: float, is_sat_on: bool) -> void:
	var species := Catalog.get_species(species_id)
	if is_sat_on:
		temperature = EggRules.Temperature.IDEAL
		heat = snappedf(EggRules.ideal_heat(species), HEAT_STEP)
		_heat_wait = 0.0
		return
	_heat_wait -= delta
	if _heat_wait > 0.0:
		return
	var current := read_heat()
	temperature = EggRules.temperature_at(species, current)
	heat = snappedf(current, HEAT_STEP)
	_heat_wait = HEAT_INTERVAL
	if not _has_read_heat:
		# Fase própria de cada ovo, para não recalcularem todos no mesmo quadro.
		_heat_wait *= float(get_instance_id() % 31 + 1) / 31.0
		_has_read_heat = true


## Só no host: o tempo até estragar com a perda de agora e se ainda dá para nascer.
func _update_spoil(sitter: Brooder) -> void:
	var is_safe := sitter != null or temperature == EggRules.Temperature.IDEAL
	var loss := 0.0 if is_safe else integrity_loss_per_second
	var left := EggRules.spoil_left(age, integrity, loss, grace, spoil_seconds)
	spoil_left = snappedf(left, SPOIL_STEP)
	spoil_by_integrity = EggRules.spoils_by_integrity(age, integrity, loss, grace, spoil_seconds)
	var pace: float = sitter.get_speed() if sitter != null else 1.0
	is_doomed = EggRules.is_doomed(left, incubation, pace, hatch_seconds)


## O chocador que aquece o ovo agora, ou null (só no host).
func get_brooder() -> Brooder:
	if brooder != null and is_instance_valid(brooder) and brooder.holds(self):
		return brooder
	return null


## Só quem hospeda: o ovo vai para o inventário e sai do mundo, tudo no mesmo passo.
func pick_up(player: Player) -> void:
	if _is_finished or not is_multiplayer_authority():
		return
	if player.inventory.add_egg(get_save_data()):
		_finish()


func get_child_genes() -> DinoGenes:
	var genes := DinoGenes.new()
	genes.sex = child_sex
	genes.points = child_points
	genes.values = child_values
	genes.potential = child_potential
	genes.mutations = mutations
	genes.mutated_attr = mutated_attr
	return genes


## O que o mundo precisa para criar o filhote (ver Dino.birth_data).
func get_birth_data() -> Dictionary:
	return {
		"species": String(species_id),
		"genes": get_child_genes().to_dict(),
		"owner": owner_name,
		# Vínculo maior: o chocador fez mais da metade da incubação.
		"brooded": brooded > hatch_seconds * 0.5,
	}


## Preenche o ovo com dados do pedido de spawn ou do save. É dado de fora, então
## cada campo é conferido e limitado. Devolve false se a espécie não existe.
func load_data(data: Dictionary) -> bool:
	var egg := EggRules.sanitize(data)
	if egg.is_empty():
		return false
	species_id = StringName(egg["species"])
	var genes := DinoGenes.from_dict(egg["genes"])
	child_points = genes.points
	child_values = genes.values
	child_potential = genes.potential
	child_sex = genes.sex
	mutations = genes.mutations
	mutated_attr = genes.mutated_attr
	owner_name = egg["owner"]
	age = minf(egg["age"], spoil_seconds)
	incubation = minf(egg["incubation"], hatch_seconds)
	integrity = egg["integrity"]
	brooded = minf(egg["brooded"], incubation)
	grace = EggRules.sanitize_grace(data.get("grace"))
	return true


## Tudo que o save guarda do ovo, menos a posição (o mundo cuida dela).
func get_save_data() -> Dictionary:
	return {
		"species": String(species_id),
		"genes": get_child_genes().to_dict(),
		"owner": owner_name,
		"age": age,
		"incubation": incubation,
		"integrity": integrity,
		"brooded": brooded,
		# Só vale no chão: o ovo que vai para o inventário perde (EggRules.sanitize).
		"grace": grace,
	}


func get_incubation_fraction() -> float:
	return clampf(incubation / hatch_seconds, 0.0, 1.0)


func _finish() -> void:
	_is_finished = true
	queue_free()


func _paint() -> void:
	if not Catalog.has_species(species_id):
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Catalog.get_species(species_id).egg_color
	_mesh.material_override = material


## Escondidas, não custam nada; visíveis, só redesenham quando algo muda na tela.
func _refresh_bars() -> void:
	if not _bars.visible or not Catalog.has_species(species_id):
		return
	var species := Catalog.get_species(species_id)
	var is_advancing := is_brooded or temperature == EggRules.Temperature.IDEAL
	var hatch := get_incubation_fraction()
	var spoil := clampf(spoil_left / spoil_seconds, 0.0, 1.0)
	var spoil_color := EggBars.spoil_color(is_doomed, spoil_by_integrity)
	var key: Array = [
		EggBars.heat_x(heat), roundi(hatch * EggBars.SCALE_WIDTH), is_advancing,
		roundi(spoil * EggBars.SCALE_WIDTH), spoil_color,
	]
	if key == _bars_key:
		return
	_bars_key = key
	_bars_image = EggBars.stack(
		EggBars.temperature_bar(species.egg_heat_min, species.egg_heat_max, heat),
		EggBars.fill_bar(hatch, EggBars.HATCH_GLOW_COLOR if is_advancing else EggBars.HATCH_COLOR),
		EggBars.fill_bar(spoil, spoil_color),
	)
	_bars.texture = ImageTexture.create_from_image(_bars_image)
