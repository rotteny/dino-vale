class_name MusicRelease
extends RefCounted
## Fechar o jogo com música tocando: o AudioServer ainda segura a reprodução e a engine acusa
## "resources still in use at exit". Chame no NOTIFICATION_PREDELETE de quem tem o player.

## Tempo para a mixagem (outra thread) largar a reprodução parada. Só é gasto ao fechar o jogo.
const MIX_WAIT_MSEC: int = 100


## `owner` apagado sem queue_free() é o jogo fechando (no fim normal do fade ele se apaga com
## queue_free e não há espera).
static func on_predelete(owner: Node, player: AudioStreamPlayer) -> void:
	if owner.is_queued_for_deletion() or not is_instance_valid(player) or player.stream == null:
		return
	player.stop()
	player.stream = null
	OS.delay_msec(MIX_WAIT_MSEC)
