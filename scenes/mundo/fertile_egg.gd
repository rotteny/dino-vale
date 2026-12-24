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
## Só quem hospeda roda a lógica (tick). Os outros computadores recebem a
## incubação e a integridade pelo StateSync e só mostram a placa.

## Emitido ao chocar. Quem escuta (o mundo) cria o filhote com estes dados.
signal hatched(birth: Dictionary)
## Emitido quando o ovo estraga. Ele some sem virar item.
signal spoiled

## Todos os ovos no mundo, para os chocadores e os ícones.
const EGGS_GROUP: StringName = &"fertile_eggs"
## Lado da célula da grade de ovos, em metros.
const CELL_SIZE: float = 4.0
## De quanto em quanto o calor é recalculado, em segundos.
const HEAT_INTERVAL: float = 0.5
## O calor replicado é arredondado, para não gastar rede com variação pequena.
const HEAT_STEP: float = 5.0
const TEMPERATURE_KEYS: Array[String] = ["EGG_COLD", "EGG_WARM", "EGG_HOT"]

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
## Temperatura agora. Replicada só para a placa.
var temperature: EggRules.Temperature = EggRules.Temperature.COLD
## Calor que o ovo recebe, de 5 em 5. Replicado para a barrinha (bloco 191b).
var heat: float = 0.0
## Segundos que restam sem perder integridade (só o host; ovo vindo de um save antigo).
var grace: float = 0.0
## Segundos de incubação feitos por um chocador (decide o vínculo do filhote).
var brooded: float = 0.0
## Quem choca este ovo (só no host; confirme com get_brooder).
var brooder: Brooder
## Há um chocador agora. Replicado para a placa e o ícone.
var is_brooded: bool = false

var _is_finished: bool = false
var _cell: Vector2i
## Quanto falta para recalcular o calor (0: já no próximo passo).
var _heat_wait: float = 0.0
var _has_read_heat: bool = false

## Ovos na árvore, por célula do chão: o chocador só olha as células do seu raio.
static var _grid: Dictionary[Vector2i, Array] = {}

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _label: Label3D = $Label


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
	_refresh_label()
	if is_multiplayer_authority():
		return
	set_physics_process(false)
	$StateSync.delta_synchronized.connect(_refresh_label)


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
		incubation += step
		brooded += step
		integrity = minf(integrity + EggRules.BROOD_RECOVERY * delta, 100.0)
	elif temperature == EggRules.Temperature.IDEAL:
		incubation += delta
	else:
		integrity = maxf(integrity - integrity_loss_per_second * (delta - spared), 0.0)
	_refresh_label()
	if incubation >= hatch_seconds:
		_finish()
		hatched.emit(get_birth_data())
	elif age >= spoil_seconds or integrity <= 0.0:
		_finish()
		spoiled.emit()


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


func _refresh_label() -> void:
	_label.text = tr("EGG_LABEL").format({
		"state": tr("EGG_BROODED" if is_brooded else TEMPERATURE_KEYS[temperature]),
		"percent": roundi(get_incubation_fraction() * 100.0),
		"integrity": roundi(integrity),
	})
