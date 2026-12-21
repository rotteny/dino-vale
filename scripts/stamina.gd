class_name Stamina
extends Node
## Vigor de um jogador ou de um dino montado.
##
## Cada um tem o seu, como filho da própria cena. No co-op, o do jogador é
## calculado no computador dele, junto com o movimento; o do dino, por quem hospeda.

## Emitido quando o Vigor muda. A interface escuta isso para se atualizar.
signal stamina_changed(current: float, maximum: float)

@export_group("Vigor")
@export var max_stamina: float = 100.0
## Vigor gasto por segundo correndo.
@export var sprint_cost: float = 15.0
## Vigor recuperado por segundo em descanso.
@export var stamina_regen: float = 20.0
## Segundos sem gastar Vigor até ele começar a voltar.
@export var regen_delay: float = 1.0
## Depois de zerar, só volta a correr ao passar desta fração do máximo.
@export_range(0.0, 1.0) var recovery_fraction: float = 0.25

var _stamina: float = 0.0
var _rest_time: float = 0.0
var _is_exhausted: bool = false


func _ready() -> void:
	if is_multiplayer_authority():
		_stamina = max_stamina


## Define o máximo e enche o Vigor.
func reset(maximum: float) -> void:
	max_stamina = maximum
	_stamina = maximum
	_is_exhausted = false
	stamina_changed.emit(_stamina, max_stamina)


## Sobe o máximo e soma ao Vigor atual só o ganho: subir de nível não recupera Vigor.
func raise_max(maximum: float) -> void:
	var gain := maxf(maximum - max_stamina, 0.0)
	max_stamina = maximum
	_stamina = minf(_stamina + gain, max_stamina)
	stamina_changed.emit(_stamina, max_stamina)


## Troca o Vigor máximo para um valor exato (o nível do jogador manda): sobe como raise_max;
## se desce, o Vigor atual é cortado no novo máximo.
func set_max(maximum: float) -> void:
	if maximum >= max_stamina:
		raise_max(maximum)
		return
	max_stamina = maximum
	_stamina = minf(_stamina, max_stamina)
	stamina_changed.emit(_stamina, max_stamina)


func get_fraction() -> float:
	return _stamina / max_stamina


## Põe o Vigor numa fração do máximo (0 a 1). Usado ao carregar o mundo.
func set_fraction(fraction: float) -> void:
	_stamina = clampf(fraction, 0.0, 1.0) * max_stamina
	_is_exhausted = false
	stamina_changed.emit(_stamina, max_stamina)


## Avisa a interface depois que o Vigor chega pela rede.
func notify_changed() -> void:
	stamina_changed.emit(_stamina, max_stamina)


func get_stamina() -> float:
	return _stamina


func can_sprint() -> bool:
	return not _is_exhausted and _stamina > 0.0


## Gasta Vigor de uma vez, como num golpe. Devolve false se não houver o bastante.
func spend_stamina(amount: float) -> bool:
	if _is_exhausted or _stamina < amount:
		return false
	_rest_time = 0.0
	_set_stamina(_stamina - amount)
	return true


## Gasto do escudo ao absorver um golpe. Sem Vigor suficiente a guarda quebra: o Vigor vai
## a zero (e só volta a valer depois da fração de recuperação) e devolve false.
func spend_guard(amount: float) -> bool:
	if not _is_exhausted and _stamina >= amount:
		_rest_time = 0.0
		_set_stamina(_stamina - amount)
		return true
	_rest_time = 0.0
	_set_stamina(0.0)
	# Já em zero, _set_stamina não muda nada: a trava precisa ser marcada aqui.
	_is_exhausted = true
	return false


## Chamado a cada passo de física por quem corre. Com o escudo erguido (`is_guarding`) o
## Vigor escorre devagar e a regeneração fica parada.
func update_stamina(is_sprinting: bool, delta: float, is_guarding: bool = false) -> void:
	if is_guarding and not is_sprinting:
		_rest_time = 0.0
		_set_stamina(_stamina - EquipmentRules.GUARD_VIGOR_PER_SECOND * delta)
		return
	if is_sprinting:
		_rest_time = 0.0
		_set_stamina(_stamina - sprint_cost * delta)
		return
	_rest_time += delta
	if _rest_time >= regen_delay:
		_set_stamina(_stamina + stamina_regen * delta)


func _set_stamina(value: float) -> void:
	var new_value := clampf(value, 0.0, max_stamina)
	if is_equal_approx(new_value, _stamina):
		return
	_stamina = new_value
	# Sem esta trava, o jogador correria aos soluços com o Vigor perto de zero.
	if is_zero_approx(_stamina):
		_is_exhausted = true
	elif _stamina >= max_stamina * recovery_fraction:
		_is_exhausted = false
	stamina_changed.emit(_stamina, max_stamina)
