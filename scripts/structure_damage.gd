class_name StructureDamage
extends RefCounted
## Dano de dino selvagem em construção (docs/decisoes.md, bloco 109). Só regra: quem pode ferir o
## quê, quanto, qual peça barra o caminho e o que cai junto. Quem hospeda é quem chama.
##
## Domado nunca fere construção, de ninguém. Dano por golpe = poder do golpe do dino
## (`Dino.get_strike_power`) x fator do material. Nada aqui varre todas as peças: o caminho é
## visto por raios curtos e a queda em cadeia olha só a vizinhança no índice da grade.

## Fator por material (`Structure.tier`): palha, madeira, pedra. Metal (3 em diante) não leva dano.
const FACTORS: Array[float] = [1.0, 0.5, 0.25]

## Tipos que um dino golpeia quando barram o caminho. Escada e teto ficam de fora.
const TARGET_KINDS: Array[StringName] = [&"floor", &"wall", &"door", &"fence", &"gate", &"gate_giant", &"column"]

## De quanto em quanto tempo quem persegue confere o caminho, em segundos.
const SCAN_SECONDS: float = 0.25
## Quantos obstáculos que não contam (escada, degrau baixo) um raio atravessa antes de desistir.
const MAX_SKIPS: int = 3
## Altura do raio de "tem parede no meio?", acima dos pés de quem está mais alto. Baixo o bastante
## para a cabeça de um gigante não passar por cima, alto o bastante para a fundação sob os pés do
## alvo não contar.
const COVER_HEIGHT: float = 0.8
## Intervalo mínimo entre dois avisos de base atacada ao mesmo dono, em segundos.
const ALERT_SECONDS: float = 30.0


## Este dino fere este material? Domado nunca; pedra só quem é marcado na espécie.
static func can_damage(dino: Dino, tier: int) -> bool:
	if dino.taming.is_tamed() or tier < 0 or tier >= FACTORS.size():
		return false
	return tier < StructureRules.TIER_STONE or dino.species.breaks_stone


static func get_damage(dino: Dino, tier: int) -> float:
	return dino.get_strike_power() * FACTORS[tier] if can_damage(dino, tier) else 0.0


## A distância (do centro do dino até a face da peça) de onde o golpe alcança. Um bicho comprido
## encosta o focinho antes de o centro chegar ao alcance do golpe.
static func get_reach(dino: Dino) -> float:
	return maxf(dino.species.attack_range, dino.species.body_length * 0.5 * dino.get_growth_scale() + 0.6)


## A peça que barra a linha reta até o alvo e que este dino sabe ferir: {"piece", "point"}, ou
## vazio. Raios no meio e nas laterais do corpo, em três alturas. Parede, porta, cerca, portão e
## coluna vêm antes da fundação; a fundação só conta se o alvo não está ao alcance.
static func find_obstacle(dino: Dino, target: Node3D, target_reach: float) -> Dictionary:
	if dino.taming.is_tamed() or StructureRules.build_index(dino.get_tree()).count == 0:
		return {}
	var offset := target.global_position - dino.global_position
	var height_gap := absf(offset.y)
	offset.y = 0.0
	var distance := offset.length()
	if distance < 0.01:
		return {}
	var direction := offset / distance
	var length := minf(distance, get_reach(dino) + dino.look_ahead)
	var side := direction.cross(Vector3.UP) * dino.species.body_radius * dino.get_growth_scale() * 0.8
	var tall := dino.get_standing_height()
	var space := dino.get_world_3d().direct_space_state
	var target_out_of_reach := distance > target_reach or height_gap > Dino.STRIKE_HEIGHT
	var best := {}
	var best_floor := {}
	# Com o alvo já ao alcance, só o que está entre os dois conta (a parede ao lado, não).
	var laterals: Array[Vector3] = [Vector3.ZERO]
	if target_out_of_reach:
		laterals.append_array([side, -side])
	for height: float in [Dino.LOW_RAY_HEIGHT, tall * 0.5, tall * 0.9]:
		for lateral: Vector3 in laterals:
			var from := dino.global_position + lateral + Vector3.UP * height
			var query := PhysicsRayQueryParameters3D.create(
					from, from + direction * length, StructureRules.STRUCTURE_LAYER)
			var excluded: Array[RID] = []
			for i in MAX_SKIPS:
				query.exclude = excluded
				var hit := space.intersect_ray(query)
				if hit.is_empty():
					break
				var piece := hit.collider as Structure
				if piece == null:
					break
				# Escada e o degrau que dá para subir não barram: o raio segue.
				if not piece.kind in TARGET_KINDS or (piece.is_foundation() and
						StructureRules.surface_of(piece) - dino.global_position.y <= Dino.PROFILE_MAX_RISE):
					excluded.append(hit.rid)
					continue
				if can_damage(dino, piece.tier):
					var found := {"piece": piece, "point": hit.position,
							"distance": from.distance_to(hit.position)}
					var slot := best_floor if piece.is_foundation() else best
					if slot.is_empty() or float(found["distance"]) < float(slot["distance"]):
						slot.assign(found)
				break
	if not best.is_empty():
		return best
	return best_floor if target_out_of_reach else {}


## A primeira peça sólida (parede, porta ou portão fechado, cerca, coluna, fundação) entre um
## atacante e o alvo do golpe: {"piece", "point"}, ou vazio. Um raio só, na horizontal. Vale para
## dino e para jogador; porta aberta não tem caixa na folha e o raio passa.
static func find_blocker(attacker: Node3D, target: Node3D) -> Dictionary:
	if StructureRules.build_index(attacker.get_tree()).count == 0:
		return {}
	var from := attacker.global_position
	var to := target.global_position
	from.y = maxf(from.y, to.y) + COVER_HEIGHT
	to.y = from.y
	var query := PhysicsRayQueryParameters3D.create(from, to, StructureRules.STRUCTURE_LAYER)
	var space := attacker.get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	# Escada e rampa não protegem: o raio atravessa. Cada volta tira um corpo, então termina.
	for i in MAX_SKIPS + 1:
		query.exclude = excluded
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return {}
		var piece := hit.collider as Structure
		if piece != null and piece.kind in TARGET_KINDS:
			return {"piece": piece, "point": hit.position}
		excluded.append(hit.rid)
	return {}


## Há parede (ou outra peça sólida) entre os dois? Vale para golpe, coleta e esfola.
static func is_covered(from: Node3D, target: Node3D) -> bool:
	return not find_blocker(from, target).is_empty()


## Um golpe na peça (só quem hospeda). Devolve o dano aplicado; a peça sem vida cai pelo mundo.
static func strike(dino: Dino, piece: Structure, point: Vector3) -> float:
	var damage := get_damage(dino, piece.tier)
	if damage <= 0.0 or not dino.multiplayer.is_server() or piece.health <= 0.0:
		return 0.0
	var kind := DamageRules.Kind.CHIPS_STONE if piece.tier >= StructureRules.TIER_STONE else DamageRules.Kind.CHIPS_WOOD
	HitEffects.report_chips(dino, point, damage, kind)
	piece.mark_damaged()
	_warn_owner(piece)
	piece.health = maxf(piece.health - damage, 0.0)
	if piece.health <= 0.0:
		var world := dino.get_tree().get_first_node_in_group(Network.WORLD_GROUP)
		if world != null and world.has_method("destroy_structure"):
			world.destroy_structure(piece)
	return damage


## Aviso discreto a quem instalou a peça, se estiver na partida: no máximo um a cada ALERT_SECONDS.
## O relógio é o da física (tempo de jogo) e fica no próprio jogador, só em quem hospeda.
static func _warn_owner(piece: Structure) -> void:
	if piece.built_by.is_empty():
		return
	var now := Engine.get_physics_frames()
	for player: Player in piece.get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.player_name != piece.built_by or now < player.next_base_alert_frame:
			continue
		player.next_base_alert_frame = now + int(ALERT_SECONDS * Engine.physics_ticks_per_second)
		player.send_activity(&"warn", "LOG_BASE_ATTACKED")
