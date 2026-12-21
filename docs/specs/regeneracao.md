# Spec: Regeneração de vida dos dinos (SHIRO, 2026-12-21)

(P) = proposta minha. Sem (P) = regra do autor ou fato lido no código.

## 1. Regra do autor (fixa) e o que existe hoje

> "Dinos feridos se regeneram aos poucos. Dinos selvagens se regeneram mais rápido ao comer. Herbívoros demoram mais, mas os carnívoros se recuperam instantaneamente ao devorar uma carcaça."

Lido no código (worktree `bloco-49/regeneracao`):
- `Health` (scripts/health.gd) é o único lugar que altera a vida e não tem cura. Falta `heal(amount)` (P), que não revive morto (`is_dead()` sai sem fazer nada).
- Fome (`food`, `_process_hunger`) roda **só para domado** (`dino.gd:341`). Selvagem não come nem passa fome. Comida zerada tira `max_health x starve_per_minute (0,01) / 60` por segundo (1% da vida por minuto, sem fonte de dano).
- `_eat_from_feeders` (a cada 1 s, raio 20 m) é só de domado adulto; filhote só come na mão. Selvagem não come nada hoje (nem pasta, nem carcaça).
- `_since_hit` (dino.gd:221) zera quando leva dano **com fonte**; fome não zera. Serve de relógio de combate.
- Caça: ao matar o alvo, `_has_killed_target` põe `_hunt_rest_left = hunt_rest` (Carnotauro 90 s, `rest_wake_range` 6 m). Selvagem não faz nada com o corpo.
- `Carcass` (carcass.gd): `meat_left`, `hide_left`, relógio de 600 s; é a reserva que o jogador (E) e o carnívoro domado (golpe) coletam.
- Save já guarda `health_fraction` e `meat_left`/`rot_left`. Doma: dormindo, o dino não age (`is_asleep`).

## 2. Ritmo base (fração da vida máxima por segundo)

| Quem | Taxa base | 10% a 100% (90% / taxa) |
|---|---|---|
| Herbívoro (Parasauro, Stego, Trike) | 0,10%/s (P) | 900 s = 15 min |
| Carnívoro (Comp, Nychus, Carno) | 0,15%/s (P) | 600 s = 10 min |

Em vida absoluta (0,10%/s): Comp 30 vida = 0,03/s; Trike 200 = 0,20/s; Carno 260 x 0,15% = 0,39/s. Para comparar: dano de um golpe do Trike (Força 25) é maior que 60 s inteiros de regeneração dele. A regeneração só aparece fora da luta; **não** compete com o dano.

Domado x selvagem (mesma taxa base, o que muda é a comida):

| Situação | Selvagem | Domado |
|---|---|---|
| Base | taxa da tabela | taxa da tabela x fator de barriga: comida >= 25% = x1; 0 < comida < 25% = x0,5; comida 0 = **0** (e a fome segue tirando vida) |
| Acelerador ao comer | seção 4 (pasto / carcaça) | só carnívoro, na carcaça (seção 5); herbívoro domado **não** acelera |
| Filhote | n/a | taxa x1 (mesma fração), come só na mão: sem comida, não regenera (P) |

## 3. Quando NÃO regenera

| Condição | Regra | Por quê |
|---|---|---|
| Combate | `_since_hit < 10 s` (P, `COMBAT_LOCK`): qualquer dano com fonte trava; fome não trava | Flecha de doma (cadência < 10 s) mantém a trava; "bate e espera" não funciona |
| Comida 0 (domado) | zero | hoje já perde vida; cura e perda não se anulam |
| Dormindo da doma (`is_asleep`) | zero, selvagem e domado | a doma pode durar até 1 h no Rex; sem cura a vida só desce com as flechas |
| Morto | nada; `heal` ignora | morte permanente |
| Montado | regenera normal; só a trava vale | o cavaleiro não é penalizado |

Conta da trava: em 10 s a regeneração base devolve 1% (herbívoro) ou 1,5% (carnívoro) da vida. Um jogador que recua e volta em menos de 10 s não ganha nada; recuando 60 s, o Trike devolve 6% (12 vida), menos que um golpe. Fugir e voltar só vale quando o selvagem pasta (seção 4) e é lento, de propósito.

## 4. Selvagem herbívoro: pastar (P)

Hoje o selvagem não come. Precisa existir **pastar**, sem consumir nada do mundo (não gasta arbusto nem grama; evita briga com `recursos-esgotam`).

| Item | Valor (P) |
|---|---|
| Quando começa | vida < 80%, sem trava de combate, estado IDLE ou WANDER, a cada >= 90 s (`graze_cooldown`) |
| O que faz | para e toca a animação de comer por 20 s (`graze_seconds`); dano ou jogador a menos de 8 m interrompe (o bônus já ganho fica) |
| Efeito | +0,60%/s por 60 s (`graze_bonus_seconds`) somado à base = 0,70%/s, total **36% da vida máxima** por refeição |
| Dado | por espécie: `graze_bonus_per_second`, `graze_seconds`, `graze_cooldown` (padrão 0 = não pasta) |

Conta, herbívoro de 10% a 100%: ciclo de 150 s (60 s de bônus + 90 s de espera). Ciclo 1: 10% + 36% + 0,10% x 150 = 61%. Ciclo 2 fecha em ~55 s. Total **~205 s (3,5 min)** contra 15 min só com a base. Em Trike (200): 0,70%/s = 1,4 vida/s durante o bônus, ainda menor que o dano de um golpe por segundo de luta.

Selvagem carnívoro **não pasta**; só tem a base e a carcaça (seção 5).

## 5. Carnívoro devora a carcaça (cura instantânea)

| Item | Regra (P) |
|---|---|
| Cura | **instantânea e total** (100% da vida máxima), proporcional ao que conseguiu comer: cura = 100% x (carne tirada / carne devida) |
| Carne devida | 25% da carne cheia da vítima (`meat_amount`), mínimo 1: Comp 1, Nychus 1, Parasauro 2, Stego 2, Trike 2 (8 x 0,25) |
| De onde sai | `Carcass.meat_left`, a mesma reserva do jogador e do domado; sem carne sobrando, não cura |
| Tempo | cura e consumo no instante em que começa; depois fica 5 s (`devour_seconds`) parado comendo (animação), contado dentro do `hunt_rest`; jogador a menos de `rest_wake_range` (6 m) ou dano interrompe só a pose, **nada devolve** |
| Condição | vida < 100% e a carcaça ainda não foi devorada **por ele** (marca `devoured_by` no corpo, 1 devorada por dino por carcaça) |

**Selvagem:** só devora a carcaça da **própria presa que acabou de matar** (gatilho no `_has_killed_target`, vítima Dino). Não procura corpo largado, para não haver "fere o Carno, foge, ele cura num cadáver antigo". Morte de jogador não gera carcaça: não come.

**Domado carnívoro (recomendo que valha):** devora carcaça de qualquer origem a menos de 8 m quando está em IDLE, WANDER ou STAY (nunca FOLLOW, MOUNTED, WORK, FORAGE nem em luta), vida < 100% ou comida < 60%, sem trava de combate. Cura total pela mesma conta e ainda soma comida: carne tem `food_value` 25, então 2 un = +50 comida. Custo real: 2 unidades de carne que o jogador não leva. Carcaça de 8 (Trike) alimenta 1 Nychus e deixa 6; o jogador decide se prefere o corpo antes.

Conversa com o resto:
- **Coleta (`StrikeGatherer`):** o golpe tira `Força x 0,10` por golpe; devorar tira a carne devida de uma vez. Quem chega primeiro leva a carne; sem carne sobrando, o dino não cura e o jogador vê "sem carne" na interação.
- **Descanso pós-caça:** devorar acontece dentro dos 90 s do `hunt_rest`, sem somar tempo.
- **Couro e quitina:** intocados.
- **Contra ele:** Carno ferido mata uma presa e volta com 100% da vida. É a regra do autor; a defesa do jogador é a trava e a carcaça dele (só 1 devorada por corpo).

## 6. Recomendações para não quebrar

| Sistema | Regra |
|---|---|
| Doma (torpor) | dormindo não regenera; a trava de 10 s impede cura entre flechas. Doma do Rex (até 1 h) não é desfeita por cura |
| Luta do jogador | trava de 10 s; pasto leva 20 s parado + bônus de 36% só a cada 150 s; carnívoro cura cheio só ao matar. **A jogar** se o Carno curando 100% após matar ainda deixa a caça tensa |
| Morte permanente | `heal` nunca revive; `is_dead` primeiro |
| Co-op | só o host calcula (`is_multiplayer_authority`, como `_process_hunger`); a vida já viaja replicada como no dano; cliente não calcula |
| Desempenho (centenas de dinos) | **sem trabalho por quadro**: um tick de 1 s por dino, defasado por `get_instance_id() % 10` para não juntar 300 dinos no mesmo quadro; sai cedo se vida cheia. 300 dinos = ~300 somas/s. Carcaça é achada pelo grupo `carcasses` (já existe), só na hora de matar/ocioso, nunca varrida por quadro. `Health.changed` 1x/s só quando mudou (nameplate já ouve) |
| Save | nada novo no save: `health_fraction`, `meat_left` e `food` já estão. Trava, bônus de pasto e `devoured_by` são voláteis (perder 10 s de trava ao carregar é aceitável). `devoured_by` é por vida da carcaça (600 s) |
| Dados | `DinoSpecies`: `regen_per_second`, `graze_*`, `devour_meat_fraction`, `devour_seconds`; constantes globais `COMBAT_LOCK`, `BELLY_LOW` (0,25). Sem padrão esquecido: padrão 0 não regenera |

## 7. Critérios de teste

1. Herbívoro domado a 10%, comida cheia, sem dano por 900 s a `--fixed-fps 60`: chega a 100% (+/- 2%).
2. Carnívoro: 10% a 100% em 600 s.
3. Dano a cada 9 s por 100 s: vida nunca sobe (trava).
4. Domado com comida 20%: taxa metade; com comida 0: vida só desce (fome).
5. Dino dormindo da doma: vida fixa por 120 s.
6. Dino morto: `heal` não muda nada, `is_dead` continua true.
7. Trike selvagem a 40%: pasta 20 s, sobe ~36% em 60 s, só pasta de novo após 90 s; dano durante o pasto o interrompe.
8. Carno selvagem a 20% mata um Trike: vida 100% no mesmo quadro, carcaça perde 2 de carne, pose de 5 s; segundo devorar do mesmo corpo não cura.
9. Carno selvagem ferido perto de corpo antigo: não vai comer.
10. Nychus domado em STAY a 50% perto de carcaça de Trike: cura 100%, carcaça cai de 8 para 6 de carne, comida +25 por unidade.
11. Carcaça com 0 de carne: sem cura; com 1 de carne e devida 2: cura 50%.
12. Nychus em FOLLOW perto de carcaça: não devora.
13. 300 dinos feridos: tick de 1 s sem pico acima de 1 ms no quadro (medir).
14. Dois computadores: vida subindo igual nos dois; salvar e carregar mantém a vida e a carne.

## 8. Blocos de implementação (pequenos, em ordem)

1. `Health.heal(amount)` + testes 6 (sem tocar em dino).
2. Tick base em `dino.gd` (host, 1 s defasado): taxa por espécie, trava `_since_hit`, comida, dormindo. Testes 1 a 5.
3. Pastar do herbívoro selvagem (estado curto, animação existente de Idle/comer). Teste 7.
4. Devorar do selvagem ao matar (`_has_killed_target`) com `devoured_by` e `Carcass.take_for_devour`. Testes 8, 9, 11.
5. Devorar do domado carnívoro (IDLE/WANDER/STAY) + comida. Testes 10, 12.
6. Textos e nameplate (tooltip do corpo: "devorada"); teste 13 e 14 em rede.

## 9. Conta x jogar

**Calculado:** taxas, tempos de 10% a 100% (900, 600, ~205 s), custo do tick, carne devida por espécie, comparação com dano.
**Só jogando:** se 15 min de base em herbívoro domado cansa (alternativa 0,15%/s = 10 min); se o Carno curar 100% ao matar está forte demais (opção: 60%); se 20 s de pasto parado dá brecha para o jogador flanquear; se a trava de 10 s é longa/curta para o jogador que usa Parasauro para fugir.

## 10. Perguntas ao autor (3)

1. O carnívoro **domado** devora carcaça sozinho (em IDLE/STAY, custo 2 un de carne)? **Recomendo sim**; a regra diz "carnívoros", sem restringir a selvagem, e a carne tem custo real.
2. O herbívoro selvagem **pasta sem gastar** nada do mundo (só animação e tempo)? **Recomendo sim**; consumir grama/arbusto some com recurso e conflita com a regra de renascimento.
3. Herbívoro domado fica só com a base (15 min) ou também ganha bônus ao comer da comedoura? **Recomendo só a base**: a regra diz que quem acelera comendo é o **selvagem**, e domado já ganha estabilidade com a comida cheia.
