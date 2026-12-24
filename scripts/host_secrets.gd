class_name HostSecrets
extends RefCounted
## Dados que só o host conhece e que nunca podem ir pela rede: o potencial dos genes, os
## status iniciais (nenhuma tela usa ainda) e o treino (XP e níveis de treino) saem de qualquer dicionário que o MultiplayerSpawner
## replica. O host guarda o dicionário inteiro numa gaveta e entrega, no spawn, só um
## recibo (um número); a função de criação do host troca o recibo pelo original.
## O treino chega ao dono por um RPC próprio (DinoTraining).

## Chaves removidas, em qualquer nível do dicionário.
const SECRET_KEYS: Array[String] = [
	"potential", "father_potential", "xp", "trained", "base_points", "base_values"
]
const TOKEN_KEY: String = "secret"

var _drawer: Dictionary[int, Dictionary] = {}
var _next_token: int = 1


## Copia o dicionário sem as chaves secretas (em todos os níveis).
static func strip(data: Dictionary) -> Dictionary:
	var copy := {}
	for key: Variant in data:
		if key is String and SECRET_KEYS.has(key):
			continue
		copy[key] = _strip_value(data[key])
	return copy


static func _strip_value(value: Variant) -> Variant:
	if value is Dictionary:
		return strip(value)
	if value is Array:
		var items: Array = []
		for item: Variant in value:
			items.append(_strip_value(item))
		return items
	return value


## Só no host: guarda o original e devolve o que pode ir pela rede (limpo, com o recibo).
func hide(data: Dictionary) -> Dictionary:
	var clean := strip(data)
	clean[TOKEN_KEY] = _next_token
	_drawer[_next_token] = data
	_next_token += 1
	return clean


## Só no host, na função de criação: troca o recibo pelo original. Sem recibo válido, os
## dados voltam como vieram.
func reveal(data: Dictionary) -> Dictionary:
	var token: Variant = data.get(TOKEN_KEY)
	if token is int and _drawer.has(token):
		var original := _drawer[token]
		_drawer.erase(token)
		return original
	return data
