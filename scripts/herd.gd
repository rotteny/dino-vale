class_name Herd
extends RefCounted
## Um bando selvagem: quem anda junto. Só quem hospeda usa. Cada membro guarda a referência
## (`Dino.herd`), então achar os companheiros custa o tamanho do bando, sem varrer o mundo.
## O líder é o primeiro membro em condição de guiar: escolhe o rumo e os outros o seguem.

## Até que distância um companheiro atacado chama os outros, em metros.
const ALERT_RANGE: float = 40.0

var id: int = 0
var species_id: StringName = &""
## Zona que mantém o bando. Vazio: bando fora de zona (mapa ou save sem zona para a espécie).
var zone_id: StringName = &""
## Ponto que indica a zona: é onde a vaga do bando é anotada quando ele some.
var home: Vector3 = Vector3.ZERO
## Ninho de uma fêmea do bando: enquanto existe, é o centro do passeio. INF = não há.
var nest_spot: Vector3 = Vector3.INF

var _members: Array[Dino] = []


func add(dino: Dino) -> void:
	if not _members.has(dino):
		_members.append(dino)


func remove(dino: Dino) -> void:
	_members.erase(dino)


## Os membros que ainda existem (vivos ou corpos no chão).
func get_members() -> Array[Dino]:
	for index in range(_members.size() - 1, -1, -1):
		if not is_instance_valid(_members[index]) or _members[index].is_queued_for_deletion():
			_members.remove_at(index)
	return _members


func size() -> int:
	return get_members().size()


func is_empty() -> bool:
	return get_members().is_empty()


## O primeiro membro selvagem, vivo e acordado. Null se não há quem guie.
func get_leader() -> Dino:
	for member in get_members():
		if not member.health.is_dead() and not member.taming.is_asleep() and not member.taming.is_tamed():
			return member
	return null


## O que o save de cada membro guarda do bando.
func to_dict() -> Dictionary:
	return {"id": id, "zone": String(zone_id)}
