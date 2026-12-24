extends Node
## Ponte de teste em /root/H: o host pede, o cliente executa e responde.
var client_id := 0
var _answers := {}
var _seq := 0
var runner: Object

@rpc("any_peer", "reliable")
func hello() -> void:
	client_id = multiplayer.get_remote_sender_id()

@rpc("any_peer", "reliable")
func run_cmd(seq: int, cmd: String, args: Array) -> void:
	var result: Variant = await runner.call("c_" + cmd, args)
	answer.rpc_id(1, seq, result)

@rpc("any_peer", "reliable")
func answer(seq: int, result: Variant) -> void:
	_answers[seq] = result

func ask(cmd: String, args: Array = []) -> Variant:
	_seq += 1
	var s := _seq
	run_cmd.rpc_id(client_id, s, cmd, args)
	var t := Time.get_ticks_msec()
	while not _answers.has(s):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t > 30000:
			print("TIMEOUT ", cmd)
			return null
	return _answers[s]
