extends Logger
## Contador de erros comum dos testes: conta o que a engine registra e imprime cada um com
## mensagem, arquivo e linha.
## uso: const ErrorCounter = preload("res://tests/error_counter.gd") e OS.add_logger(...)

## Aviso da própria engine, emitido uma vez quando a fila de trabalhos do Jolt enche (o passo de
## física espera e segue). Depende da carga da máquina, não do jogo: aparece no log, não conta.
const ENGINE_LOAD_WARNING: String = "Jolt Physics job system exceeded the maximum number of jobs"

var count: int = 0
## Ligue para contar só erros, deixando os avisos (warnings) de fora.
var skip_warnings: bool = false


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, backtraces: Array) -> void:
	var is_warning := error_type == ERROR_TYPE_WARNING
	# Em avisos e em vários erros da engine a mensagem vem em `code` e `rationale` fica vazio.
	var message := code if rationale.is_empty() else "%s (%s)" % [rationale, code]
	var report := "%s | %s:%d em %s" % [message, file, line, function]
	for backtrace: ScriptBacktrace in backtraces:
		if not backtrace.is_empty():
			report += "\n" + backtrace.format(4)
	if is_warning and (skip_warnings or code.begins_with(ENGINE_LOAD_WARNING)):
		print("  AVISO IGNORADO: ", report)
		return
	count += 1
	print("  ERRO CAPTURADO: ", report)
