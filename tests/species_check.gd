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
	&"regen_per_second",
]
## Todas as espécies que devem ter ficha.
const ALL_SPECIES: Array[StringName] = [
	&"compsognathus", &"deinonychus", &"parasaurolophus", &"stegosaurus", &"triceratops", &"carnotaurus",
	&"tyrannosaurus", &"brontosaurus", &"ankylosaurus",
	&"citipati", &"dodo", &"therizinosaurus", &"doedicurus",
]
## Montáveis abaixo do corte de corpo: o Nychus é a montaria carnívora inicial (pedido do autor,
## 2026-12-23). Lista por id, sem baixar o corte, que abriria também o Citipati (2,4 m).
const RIDE_EXCEPTIONS: Array[StringName] = [&"deinonychus"]
## Ordem crescente da base de cada atributo (a do porte, com as exceções da spec: na Vida o
## Stego é o maior, depois o Trike, e o Carnotauro fica abaixo deles, pedido do autor;
## o Parasaur tem Força menor que a do Nychus e mais Vigor que o Stego, por ser montaria;
## o Doedicurus tem a Vida do Carnotauro, 250, e por isso fica fora da ordem de Vida;
## o Vigor do Carnotauro empata com o do Trike, 200, e o do Anky com o do Parasaur, 180, e por
## isso os dois ficam fora dessa ordem).
const ORDER: Dictionary = {
	&"max_health": [&"dodo", &"compsognathus", &"citipati", &"deinonychus", &"parasaurolophus", &"ankylosaurus", &"carnotaurus", &"triceratops", &"stegosaurus", &"therizinosaurus", &"tyrannosaurus", &"brontosaurus"],
	&"strength": [&"dodo", &"compsognathus", &"citipati", &"parasaurolophus", &"deinonychus", &"stegosaurus", &"ankylosaurus", &"triceratops", &"doedicurus", &"therizinosaurus", &"carnotaurus"],
	&"max_stamina": [&"dodo", &"compsognathus", &"deinonychus", &"citipati", &"doedicurus", &"stegosaurus", &"therizinosaurus", &"parasaurolophus", &"triceratops", &"tyrannosaurus", &"brontosaurus"],
	&"max_torpor": [&"dodo", &"compsognathus", &"citipati", &"deinonychus", &"parasaurolophus", &"stegosaurus", &"triceratops", &"carnotaurus", &"doedicurus", &"ankylosaurus", &"therizinosaurus", &"tyrannosaurus", &"brontosaurus"],
}
## Valores que coincidem com o padrão de propósito: espécie -> atributo -> motivo.
const ALLOWED: Dictionary = {
	&"doedicurus": {
		&"max_stamina": "150 é o padrão e é o número da spec do Doedicurus",
	},
	&"therizinosaurus": {
		&"health_per_level": "0,02 é o ritmo de Vida de referência (spec do Therizino)",
		&"health_per_point": "0,05 é o ritmo de Vida de referência (spec do Therizino)",
	},
	&"tyrannosaurus": {
		&"health_per_level": "0,02 é o ritmo de Vida de referência (médio)",
		&"health_per_point": "0,05 é o ritmo de Vida de referência (médio)",
	},
	&"brontosaurus": {
		&"strength_per_point": "0,05 é o ritmo de Força da referência (dano baixo, pedido do autor)",
	},
	&"ankylosaurus": {
		&"strength_per_point": "0,05 é o ritmo de Força da referência (spec oficinas 2.2)",
	},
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
	&"carnotaurus": {
		&"health_per_level": "0,02 é o ritmo de Vida de referência (médio)",
		&"health_per_point": "0,05 é o ritmo de Vida de referência (médio)",
	},
	&"parasaurolophus": {
		&"strength": "Força 10 é o padrão e é o número da spec (coice leve)",
		&"strength_per_point": "0,05 é o ritmo de Força da referência",
	},
}
## Nível de alerta de cada espécie (spec 6.3): Comp, Trike e Stego leves; Nychus alarme;
## o Parasauro vigia (alert_radius) e não dispara.
const ALERT_LEVELS: Dictionary = {
	&"compsognathus": 1, &"triceratops": 1, &"stegosaurus": 1, &"deinonychus": 2, &"parasaurolophus": 0, &"carnotaurus": 2,
	&"tyrannosaurus": 2, &"brontosaurus": 2, &"ankylosaurus": 1,
	&"citipati": 1, &"dodo": 0, &"therizinosaurus": 2, &"doedicurus": 1,
}
var _fails: int = 0


func _initialize() -> void:
	var defaults := DinoSpecies.new()
	var species: Dictionary = {}
	for file in DirAccess.get_files_at("res://data/especies"):
		if not file.ends_with(".tres"):
			continue
		var s := load("res://data/especies/" + file) as DinoSpecies
		species[s.id] = s
	_check(species.size() == ALL_SPECIES.size(), "fichas em data/especies = lista de porte (%d)" % species.size())
	for id: StringName in ALL_SPECIES:
		_check(species.has(id), "existe a ficha de %s" % id)
	for id: StringName in species:
		_check_defaults(species[id] as DinoSpecies, defaults)
	for attribute: StringName in ORDER:
		_check_growing(species, attribute)
	for id: StringName in species:
		_check_rideable(species[id] as DinoSpecies)
		_check_alert(species[id] as DinoSpecies)
		_check_regen(species[id] as DinoSpecies)
		_check_voice(species[id] as DinoSpecies)
		_check_bag(species[id] as DinoSpecies)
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
	for id: StringName in ORDER[attribute]:
		if not species.has(id):
			continue
		var value := float((species[id] as DinoSpecies).get(attribute))
		_check(value > previous, "%s cresce com o porte: %s = %s" % [attribute, id, value])
		previous = value


func _check(condition: bool, what: String) -> void:
	if not condition:
		_fails += 1
		print("FAIL: ", what)


## Regra do autor: todo dino com corpo de 3,0 m ou mais é montável, os menores não, salvo
## as exceções de RIDE_EXCEPTIONS.
## Montável exige sela da própria espécie; sem corpo suficiente, nem sela.
func _check_rideable(s: DinoSpecies) -> void:
	var big_enough: bool = s.body_length >= DinoSpecies.RIDE_MIN_BODY_LENGTH or RIDE_EXCEPTIONS.has(s.id)
	# Só selvagem (Rex e Bronto até a fase 3): a sela e a montaria entram com a doma.
	if not s.tameable:
		_check(not s.is_rideable and s.saddle == null, "%s: só selvagem, sem montaria e sem sela" % s.id)
		return
	_check(s.is_rideable == big_enough, "%s: montável = corpo >= %s m (corpo %s, montável %s)" % [s.id, DinoSpecies.RIDE_MIN_BODY_LENGTH, s.body_length, s.is_rideable])
	_check(not s.is_rideable or s.saddle != null, "%s: montável tem sela" % s.id)
	_check(s.is_rideable or s.saddle == null, "%s: sem montaria, sem sela" % s.id)


## Alerta: nível por espécie conforme a spec; só vigia tem raio, na faixa segura de 30 a 60 m.
func _check_alert(s: DinoSpecies) -> void:
	_check(s.alert_level == int(ALERT_LEVELS.get(s.id, -1)), "%s: alert_level = %s (esperado %s)" % [s.id, s.alert_level, ALERT_LEVELS.get(s.id, "?")])
	if s.alert_radius > 0.0:
		_check(s.alert_radius >= 30.0 and s.alert_radius <= 60.0, "%s: alert_radius na faixa segura 30 a 60 m (%s)" % [s.id, s.alert_radius])
		_check(s.alert_level == 0, "%s: vigia não dispara o próprio alerta" % s.id)


## Nenhuma espécie muda: passeio, ameaça/alerta e dor; o dodô também tem som de morte.
func _check_voice(s: DinoSpecies) -> void:
	var kinds: Array[StringName] = [DinoVoices.IDLE, DinoVoices.AGGRO, DinoVoices.HURT]
	if s.id == &"dodo":
		kinds.append(DinoVoices.DEATH)
	for kind in kinds:
		var stream := DinoVoices.get_stream(s.id, kind, 0)
		_check(stream != null and stream.data.size() > 0, "%s: tem voz de %s" % [s.id, kind])


## Regeneração (spec docs/specs/regeneracao.md): herbívoro 0,10%/s e pasta; carnívoro 0,15%/s e
## devora; ninguém tem as duas coisas. Só o Nychus é oportunista (evita porte maior).
func _check_regen(s: DinoSpecies) -> void:
	var is_carnivore := s.diet == &"carnivore"
	var expected := 0.0015 if is_carnivore else 0.001
	# O Therizino regenera um pouco mais que os outros herbívoros (docs/specs/therizino.md, 2).
	if s.id == &"therizinosaurus":
		expected = 0.0012
	_check(is_equal_approx(s.regen_per_second, expected), "%s: regen_per_second = %s (esperado %s)" % [s.id, s.regen_per_second, expected])
	_check((s.devour_meat_fraction > 0.0) == is_carnivore, "%s: só carnívoro devora carcaça" % s.id)
	_check((s.graze_bonus_per_second > 0.0) == not is_carnivore, "%s: só herbívoro pasta" % s.id)
	_check(s.body_mass != DinoSpecies.new().body_mass, "%s: body_mass definido de propósito" % s.id)
	_check((s.avoid_mass_ratio > 0.0) == (s.id == &"deinonychus"), "%s: só o Nychus evita porte maior" % s.id)


## Regra do autor: todo dino tem bolsa e ela aceita a comida da dieta (bloco 222).
func _check_bag(s: DinoSpecies) -> void:
	_check(s.bag_capacity > 0.0, "%s: tem bolsa (bag_capacity = %s)" % [s.id, s.bag_capacity])
	_check(s.bag_slots_base >= 4, "%s: ao menos 4 espaços sem sela (%s)" % [s.id, s.bag_slots_base])
	_check(not s.diet_foods.is_empty(), "%s: tem dieta" % s.id)
	for food in s.diet_foods:
		_check(s.accepts_cargo(food), "%s: a bolsa aceita %s" % [s.id, food.id])
		_check(food.weight <= s.bag_capacity, "%s: cabe 1 %s na bolsa" % [s.id, food.id])
