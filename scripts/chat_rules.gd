class_name ChatRules
extends RefCounted
## Regras do chat, sem nada de rede nem de tela (dá para testar sozinha).
##
## Tudo o que chega de um cliente é dado não confiável: o host usa `sanitize`
## para limpar o texto e `allow` para limitar a frequência de cada jogador.

## Tamanho máximo de uma mensagem, em caracteres.
const MAX_LENGTH: int = 200
## No máximo MAX_MESSAGES mensagens a cada WINDOW_MSEC, por jogador.
const MAX_MESSAGES: int = 3
const WINDOW_MSEC: int = 2000

## Quando cada jogador mandou as mensagens recentes (ms), por id de conexão.
var _recent: Dictionary[int, PackedInt64Array] = {}


## Limpa o texto. Devolve "" se não sobrar nada para mostrar (ou se passar do tamanho).
## Remove caracteres de controle e quebras de linha (viram espaço), marcas que invertem
## o sentido da leitura e neutraliza BBCode trocando "[" e "]" por "(" e ")".
static func sanitize(text: String) -> String:
	if text.length() > MAX_LENGTH:
		return ""
	var clean := ""
	for index in text.length():
		var code := text.unicode_at(index)
		if code == 10 or code == 13 or code == 9:
			clean += " "
		elif _is_forbidden(code):
			continue
		elif code == 91:
			clean += "("
		elif code == 93:
			clean += ")"
		else:
			clean += text[index]
	return clean.strip_edges()


## Pode este jogador mandar uma mensagem agora? Conta a tentativa se puder.
## `now_msec` é passado de fora para o teste controlar o relógio.
func allow(sender_id: int, now_msec: int) -> bool:
	var times: PackedInt64Array = _recent.get(sender_id, PackedInt64Array())
	var kept := PackedInt64Array()
	for time in times:
		if now_msec - time < WINDOW_MSEC:
			kept.append(time)
	var allowed := kept.size() < MAX_MESSAGES
	if allowed:
		kept.append(now_msec)
	_recent[sender_id] = kept
	return allowed


## Quem saiu não precisa mais ficar na memória.
func forget(sender_id: int) -> void:
	_recent.erase(sender_id)


static func _is_forbidden(code: int) -> bool:
	return (
		code < 32 or code == 127
		or (code >= 0x80 and code <= 0x9F)
		or (code >= 0x200B and code <= 0x200F)
		or (code >= 0x202A and code <= 0x202E)
		or (code >= 0x2066 and code <= 0x2069)
		or code == 0xFEFF
	)
