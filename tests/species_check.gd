extends SceneTree
## Confere as fichas em data/especies/. Roda sem janela:
##   godot --headless --path . -s tests/species_check.gd
## O Godot não grava no .tres o que é igual ao padrão de DinoSpecies, então o
## arquivo não mostra um valor esquecido. Aqui cada ficha é comparada com
## DinoSpecies.new(): valor igual ao padrão só passa se estiver em ALLOWED, com motivo.
## Sai com código 1 se algo falhar.

## Atributos que toda espécie deve definir de propósito.
const CHECKED: Array[StringName] = [
	&"max_health", &"strength", &"max_stamina", &"max_torpor",
	&"health_per_level", &"health_per_point", &"strength_per_point",
]
## Espécies em ordem de porte, da menor para a maior.
const SIZE_ORDER: Array[StringName] = [&"compsognathus", &"deinonychus", &"stegosaurus", &"triceratops"]
## Valores que coincidem com o padrão de propósito: espécie -> atributo -> motivo.
const ALLOWED: Dictionary = {
	&"triceratops": {
		&"max_torpor": "100 é o padrão e é o que se quer: 4 flechas de sono",
		&"strength_per_point": "0,05 é o ritmo de Força da referência (defesa)",
	},
	&"deinonychus": {
		&"health_per_level": "0,02 é o ritmo de Vida de referência (médio)",
		&"health_per_point": "0,05 é o ritmo de Vida de referência (médio)",
	},
	&"compsognathus": {
		&"strength_per_point": "0,05 é o ritmo de Força da referência",
	},
}
## Atributos cuja base deve crescer com o porte.
const GROWING: Array[StringName] = [&"max_health", &"strength", &"max_stamina", &"max_torpor"]

var _fails: int = 0


func _initialize() -> void:
	var defaults := DinoSpecies.new()
	var species: Dictionary = {}
	for file in DirAccess.get_files_at("res://data/especies"):
		if not file.ends_with(".tres"):
			continue
		var s := load("res://data/especies/" + file) as DinoSpecies
		species[s.id] = s
	_check(species.size() == SIZE_ORDER.size(), "fichas em data/especies = lista de porte (%d)" % species.size())
	for id: StringName in SIZE_ORDER:
		_check(species.has(id), "existe a ficha de %s" % id)
	for id: StringName in species:
		_check_defaults(species[id] as DinoSpecies, defaults)
	for attribute in GROWING:
		_check_growing(species, attribute)
	print("species_check: %s" % ("FALHOU (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)


func _check_defaults(s: DinoSpecies, defaults: DinoSpecies) -> void:
	var allowed: Dictionary = ALLOWED.get(s.id, {})
	for attribute in CHECKED:
		var is_default: bool = is_equal_approx(float(s.get(attribute)), float(defaults.get(attribute)))
		if is_default and allowed.has(attribute):
			print("  permitido: %s.%s = padrão (%s)" % [s.id, attribute, allowed[attribute]])
		else:
			_check(not is_default, "%s.%s não ficou no padrão (%s)" % [s.id, attribute, defaults.get(attribute)])


func _check_growing(species: Dictionary, attribute: StringName) -> void:
	var previous := -INF
	for id: StringName in SIZE_ORDER:
		if not species.has(id):
			continue
		var value := float((species[id] as DinoSpecies).get(attribute))
		_check(value > previous, "%s cresce com o porte: %s = %s" % [attribute, id, value])
		previous = value


func _check(condition: bool, what: String) -> void:
	if not condition:
		_fails += 1
		print("FAIL: ", what)
