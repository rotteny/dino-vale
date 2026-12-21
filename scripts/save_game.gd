class_name SaveGame
extends RefCounted
## Lê e grava o mundo salvo num arquivo JSON, legível num editor de texto.
##
## Só quem hospeda salva: é ele quem guarda o estado de verdade do mundo.

const VERSION: int = 1
const DEFAULT_PATH: String = "user://saves/mundo.json"
## A variável de ambiente troca o arquivo, para os testes não mexerem no mundo
## do jogador.
const PATH_VARIABLE: String = "DINO_VALE_SAVE"
## O mundo de teste tem arquivo próprio: nunca lê nem grava o mundo do jogador.
const TEST_WORLD_PATH: String = "user://saves/mundo_de_teste.json"

## Ligado pelo menu ao abrir o mundo de teste.
static var is_test_world: bool = false


## Não se chama get_path: esse nome já existe em todo script e devolveria o
## caminho do próprio save_game.gd.
static func get_file_path() -> String:
	var custom := OS.get_environment(PATH_VARIABLE)
	if not custom.is_empty():
		return custom
	return TEST_WORLD_PATH if is_test_world else DEFAULT_PATH


static func exists() -> bool:
	return FileAccess.file_exists(get_file_path())


## Devolve o mundo salvo, ou vazio se não houver um que dê para usar.
static func read() -> Dictionary:
	if not exists():
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(get_file_path()))
	if not data is Dictionary or int((data as Dictionary).get("version", 0)) != VERSION:
		push_warning("Mundo salvo ilegível ou de outra versão: %s" % get_file_path())
		return {}
	return data


## Grava num arquivo temporário e só então troca pelo definitivo: se o jogo
## fechar no meio, o save antigo continua inteiro.
static func write(data: Dictionary) -> bool:
	var path := get_file_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_error("Não deu para salvar em %s" % temporary)
		return false
	data["version"] = VERSION
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return DirAccess.rename_absolute(temporary, path) == OK


## Começa um mundo novo guardando o atual como cópia de segurança.
static func start_new() -> void:
	if exists():
		var backup := get_backup_path()
		DirAccess.remove_absolute(backup)
		DirAccess.rename_absolute(get_file_path(), backup)


static func get_backup_path() -> String:
	return get_file_path().get_basename() + ".anterior.json"


static func from_vector(vector: Vector3) -> Array:
	return [vector.x, vector.y, vector.z]


static func to_vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


## O giro (em radianos) de uma entrada do save. Saves antigos não têm o campo
## "yaw", e dado de rede ou de arquivo não é confiável: o que não for número
## finito vira 0.
static func get_yaw(data: Dictionary) -> float:
	var value: Variant = data.get("yaw", 0.0)
	if (value is float or value is int) and is_finite(float(value)):
		return wrapf(float(value), -PI, PI)
	return 0.0
