# Spec: Fogueira, comida e fome do jogador (bloco A) e pilão e narcótico (bloco B) (SHIRO, 2026-12-21)

> **Atualização 2026-12-21:** o autor confirmou pólvora = fósforo + carvão. A fonte do sílex passa a ser a de `docs/specs/coleta-no-golpe.md`.

Estado: proposta, nada implementado. Dois blocos independentes; o B depende do estrago do A (carne podre). Valores marcados (P) são provisórios e ajustáveis no editor. Base lida no código: fogueira `Campfire` (inicial 120 s, teto 300 s, palha 20 s, madeira 60 s, [E] gasta o combustível mais barato), `CookingPot` (lote único, 20 s), `Feeder` (estoque `{id: qtd}`, capacidade 60), `Inventory` (`Dictionary[ItemData,int]`, o host envia o dicionário inteiro a cada mudança), `Taming` (torpor máx. da espécie x (1 + 0,07 x níveis), queda 1/s dormindo, 3/s acordado após 5 s, `hit_penalty` 0,15 por golpe dormindo), dino domado com fome (`food_value` 8 fruta, 25 carne), jogador sem fome nem regeneração de vida (não encontrei nenhuma), SaveGame `VERSION = 1` rejeita versão diferente (só campos aditivos com `.get`).

## Regras do autor respeitadas
Palha acende e não gera nada; madeira queimando gera carvão vegetal; carne em fogueira ACESA vira assada (pouca fome); carne estraga e vira podre; podre + planta venenosa = narcótico; só carne, ovos e rações estragam; bancada só sobre fundação; fome não sobe de nível; um efeito de cada tipo por vez.

---

# BLOCO A. Fogueira, comida, fome e estrago

## A1. Fogueira com painel
**Fluxo.** [E] na fogueira abre o painel dela ao lado da mochila (mesma janela do inventário; o prompt passa a "Fogueira acesa 2:15, 3 assando"). Três áreas:
1. **Combustível:** palha e madeira. Clicar no item da mochila (ou duplo clique) move 1; Shift move o que couber. Soma segundos no mesmo reservatório de hoje (palha 20 s, madeira 60 s, teto 300 s). Não cabendo, avisa "Fogueira cheia". Qualquer combustível acende uma fogueira apagada (não precisa de fósforo; ver decisão D4).
2. **Comida (entrada):** só carne crua (`meat`), até 6 unidades.
3. **Saída:** carne assada e carvão vegetal; botão "Pegar tudo" (pega o que couber na carga e deixa o resto).
Fogueira recém-construída continua nascendo acesa com 120 s (comportamento atual).

**Tempos e rendimento (P).**
| Item | Regra | Conta |
|---|---|---|
| Assar | 15 s por unidade, em fila, só com fogo aceso | lote de 6 = 90 s = 1,5 madeira ou 4,5 palha |
| Carne crua -> assada | 1 para 1 | sem perda |
| Carvão vegetal (`charcoal`, 0,3 kg) | 1 a cada 3 madeiras postas na fogueira; palha nunca | 3 madeiras = 180 s de fogo por 1 carvão (o forno futuro faz 2 para 1: a fogueira é a opção ruim e começa o tier) |
| Capacidade da saída | 12 unidades somadas | saída cheia: pausa o assado e o carvão, o fogo segue |

Carvão sai quando a madeira é posta, não ao queimar (equivalente para o jogador e evita contar fração de madeira no reservatório; a madeira posta não volta, então não há abuso).

**Ao apagar:** o reservatório chega a 0, o fogo some, o assado pausa sem perder progresso nem comida; saída e carvão ficam. Reacender = pôr combustível. Não há limite de vida nem queima da fogueira. Carne crua deixada dentro continua estragando (ver A3). Quebrar a fogueira derruba todo o conteúdo no chão (como o comedouro, `get_drop_contents`).

**Rede.** O host é dono do estado (`seconds_left`, `queue`, `output`, `charcoal_acc`, `cook_progress`), dicionários trocados por novos a cada mudança (padrão do comedouro) para o `StateSync` perceber. O cliente pede "mover item X, quantidade N, sentido" por RPC; o host valida distância (até 4 m), tipo permitido (combustível ou carne crua), capacidade e gasta do inventário. O painel é só local.

## A2. Fome do jogador
Nó novo `Hunger` no jogador, simulado no host por jogador e replicado ao dono (o Vigor é do cliente; a fome é do host porque causa dano). Exports: `max_hunger` 100, `full_to_empty_seconds` 3600, `starve_damage_per_second` 0,1, `health_floor_fraction` 0,2, `start_value` 80, `respawn_value` 60 (P).

- **Ritmo:** 100 pontos em 60 min de jogo = 1,67 por minuto (0,0278/s). Não cai dentro do menu de pausa do host solo.
- **A 0 (Faminto):** perde 0,1 de vida por segundo, mas **nunca abaixo de 20% da vida máxima**: a fome não mata. Do cheio: 60 min até zerar + 13 min até o piso (de 100 a 20 PV: 80/0,1 = 800 s); no total 73 min sem comer para ficar frágil. Sem Vigor ou velocidade penalizados, porque o CLAUDE.md fixa fôlego e velocidade.
- **Aviso:** "Com fome" aos 25 e "Faminto" em 0 (aviso central existente, uma vez por cruzamento).
- **HUD:** barra fina de fome ao lado de vida e vigor (nó novo no `player_hud.gd`, cor ocre, pisca abaixo de 20), com o valor no detalhe do item "Repõe 25 de fome".
- **Sem comida de nível:** não é atributo; nada sobe de nível.

**Quanto cada alimento repõe** (campo novo `player_food` no `ItemData`, separado do `food_value` do dino, que não muda):
| Alimento | Repõe | Dura (1 ponto = 36 s) | Por kg |
|---|---|---|---|
| Fruta (vermelha, lilás, amarela) | 6 | 3,6 min | 60 pts/kg (0,1 kg) |
| Carne crua | 5 | 3 min | 10 pts/kg |
| **Carne assada** (`meat_cooked`, 0,5 kg) | 25 | 15 min | 50 pts/kg |
| Carne podre, planta venenosa, narcótico | 0, não se come | recusa com aviso | |
| Ração, ovo | 0 (fica fora; só dino) | | |

Conta de sustento: 100 pontos por hora = 4 carnes assadas (60 s de fogo, 0,17 madeira) ou 17 frutas. Uma carne assada pesa o mesmo por ponto que uma fruta, então a escolha é caça e fogueira contra coleta de arbusto e concorrência com a ração dos herbívoros. Comer com fome >= 95 recusa ("Sem fome"). Comida que passa de 100 perde o excesso.

**Como comer:** usar o item na barra 1 a 9 (no `Hotbar.use_slot`, ramo novo para `player_food > 0`) ou botão "Comer" no detalhe da mochila (mesmo lugar do "Equipar"). Recarga de 1 s. Cliente pede, host valida (item no inventário, fome < 95, recarga), gasta 1 e soma.

## A3. Estrago
**Regra (duas gerações, sem idade por unidade).** Cada item perecível tem um relógio global de época (`spoil_epoch_seconds`). Cada contêiner guarda, por item, quantas unidades estão **velhas** (um inteiro, subconjunto da pilha). Na virada de época do item, no host: as velhas viram o item podre (`spoils_into`) e todas as frescas viram velhas. Resultado: cada unidade dura entre 1 e 2 épocas, sem float por unidade e sem poder "rejuvenescer" a velha misturando com fresca. Ao gastar, sai a velha primeiro.
| Item | Época | Vida real |
|---|---|---|
| `meat` crua | 6 min | 6 a 12 min |
| `meat_cooked` | 12 min | 12 a 24 min |
| `meat_rotten` | não estraga | |
Frutas, palha, ervas, rações e ovos: não estragam neste bloco (ovo já tem regra própria de incubação; ração e `ration` ficam como gancho `spoil_epoch_seconds = 0`). Constante de servidor `spoil_speed_mult` (1,0; 0 desliga o estrago).

**Onde vale:**
- **Inventário e comedouro e fogueira (entrada e saída):** os baldes acima. No comedouro a podre fica no estoque (não é da dieta, ninguém come) e é **recolhida para a mochila quando o jogador usa [E]** no comedouro (antes de reabastecer, uma linha no aviso), porque é a matéria-prima do narcótico. Dino não come podre.
- **Corpo (carcaça):** a carne que ainda não foi pega usa a idade do corpo: abaixo de 1 época entra fresca, de 1 a 2 entra velha, acima de 2 entra podre.
- **Chão (`Pickup`):** o pickup perecível ganha `age` (float); mesma conta da carcaça. A carne que não foi colhida na primeira época pode entrar fresca por até uma época a mais do que o ideal (pior caso 3 épocas); aceito pela simplicidade.
- **Aviso:** quando apodrece algo no inventário, o registro de atividades diz "2 Carne crua apodreceram". No detalhe: "Frescas 2, velhas 1 (apodrecem em até 6 min)".
- **Tempo:** o relógio só anda com o jogo aberto (sem apodrecer offline); o inventário de quem está desconectado não apodrece. Generoso de propósito.

**Saves antigos:** campo novo ausente vira 0 velhas; toda carne crua antiga carrega como fresca, sem punição surpresa. Pickups e corpos antigos: `age = 0`. Fogueira antiga (só `seconds_left`): usa `.get` com padrão. Nenhuma migração e `VERSION` continua 1 (campos aditivos). Relógio por item é salvo como segundos restantes.

**Rede:** a virada acontece só no host, por sinal `epoch_turned(item_id)` ouvido por todos os inventários, comedouros e fogueiras. O inventário já reenvia o dicionário inteiro; o dicionário de velhas segue junto no `_announce_change`.

**Doma:** a doma usa `meat` crua. Carne velha ainda serve (é `meat`); podre não é `taming_food`, e a assada também não (`taming_food` é item exato), então cozinhar tira a carne da doma. O custo é pequeno (Deinonychus gasta 4, Compsognathus 2, e a doma dura segundos) e evita desperdiçar a assada, mas é decisão D3. Em compensação o estrago de 6 a 12 min obriga a não estocar carne de doma: o fluxo é caçar, domar, o resto vai à fogueira.

## A4. Textos (pt-BR / en), `texts.csv`
`ITEM_MEAT_COOKED` Carne assada / Cooked meat; `ITEM_MEAT_ROTTEN` Carne podre / Rotten meat; `ITEM_CHARCOAL` Carvão vegetal / Charcoal; `HUD_HUNGER` Fome / Hunger; `NOTICE_HUNGRY` Com fome / Hungry; `NOTICE_STARVING` Faminto, coma algo / Starving, eat something; `NOTICE_NOT_HUNGRY` Sem fome / Not hungry; `NOTICE_NOT_EDIBLE` Não dá para comer isto / Can't eat this; `INV_EFFECT_PLAYER_FOOD` Repõe {value} de fome / Restores {value} hunger; `BTN_EAT` Comer / Eat; `PROMPT_CAMPFIRE_OPEN` Fogueira {status}, {n} assando / Campfire {status}, {n} cooking; `CAMPFIRE_FUEL`, `CAMPFIRE_FOOD`, `CAMPFIRE_OUTPUT` (Combustível, Comida, Pronto); `CAMPFIRE_FULL` Fogueira cheia / Campfire full; `CAMPFIRE_NEEDS_FIRE` Acenda para assar / Light it to cook; `BTN_TAKE_ALL` Pegar tudo / Take all; `INV_AGING` Frescas {fresh}, velhas {old} (apodrecem em até {min} min); `LOG_ROTTED` {n} {item} apodreceram / {n} {item} rotted. Item `meat` mantém "Carne crua".

## A5. Casos de borda
Carne com fogueira apagada: entra e espera. Combustível sem espaço: recusa, não gasta. Saída cheia: pausa assado e carvão. Mochila cheia ao pegar: pega o que couber. Dois jogadores no painel: o host serializa (primeiro que chegar). Jogador longe do fogo durante o RPC: recusa. Fogueira quebrada: tudo cai no chão (velhas viram pickup com `age = 1 época`). Morte do jogador com fome: renasce com 60. Peso: carne podre pesa 0,5 como a crua; descartar é de graça. Ovos férteis: `is_lit()` não muda.

## A6. Critérios de teste (A)
1. Fogueira com 0 s, 1 palha: acende por 20 s; sem combustível, 1 carne entra e não assa (aviso "Acenda para assar").
2. 6 carnes + fogueira acesa: a 15 s sai a 1ª assada; a 90 s a saída tem 6 assadas e a entrada 0.
3. Apagar com 3 carnes na fila: o assado para sem perder o progresso; reacender continua do ponto.
4. 3 madeiras postas: 1 carvão na saída; 2 palhas: nenhum carvão; 6 madeiras: 2.
5. Saída com 12 itens: assado e carvão pausam, o fogo segue queimando.
6. Teto: 290 s + 1 madeira recusa "Fogueira cheia" sem gastar.
7. Fome: 100 cai a 0 em 3600 s +-1 s; em 0 a vida cai 0,1/s e para em 20; nunca mata.
8. Comer assada +25, fruta +6, crua +5, podre/venenosa recusa sem gastar; fome 96 recusa "Sem fome"; recarga de 1 s.
9. Cliente remoto: fome, comida e fogueira batem com o host; RPC com item que o jogador não tem é recusado.
10. Estrago: com época de 360 s, uma carne posta em t = 0 apodrece entre 360 e 720 s, nunca antes; mistura de velha e fresca não rejuvenesce a velha; gasto sai pela velha.
11. Comedouro: carne que apodrece fica como `meat_rotten`, o dino não come e [E] a recolhe para a mochila.
12. Carcaça com 7 min: carne entra velha; com 13 min entra podre.
13. Save antigo (carne crua no inventário, fogueira só com `seconds_left`) carrega sem erro, tudo fresco.
14. Doma de Compsognathus com `meat` velha funciona; com assada não aceita; com podre não aceita.
15. Salvar e carregar no meio do assado preserva fila, progresso, saída e velhas.

---

# BLOCO B. Pilão e narcótico

## B1. Pilão
Construção `Mortar` (kit `kit_pestle`, id `pestle`, 4 kg), receita **na mão** (sem estação): 6 pedra + 2 madeira (a fogueira custa 3 madeira, 3 pedra, 6 palha). É estação rústica **de chão**, não "bancada": instala em qualquer terreno (recomendação D1); a bancada química, essa sim, só sobre fundação.

**Passivo, como a panela** (esperar sem fazer nada é defeito): o jogador entrega os ingredientes pelo [E], o pilão mói sozinho e guarda o lote até pegar. Diferença para a panela: carrega **até 5 lotes** da mesma receita por vez (tempo soma, lote a lote); a panela faz 1.

**Receitas de mistura** (dados em `data/receitas/mistura/`, `RecipeData` ganha `process_seconds`; um só arquivo serve pilão e bancada; a estação multiplica o tempo: pilão x1, bancada química x0,5 pela regra de recursos.md "estação melhor = metade"):
| Receita | Ingredientes | Rende | Pilão | Bancada química | Estado |
|---|---|---|---|---|---|
| `narcotic` | 1 carne podre + 1 planta venenosa | 2 | 20 s | 10 s | agora |
| `match` (fósforo) | 1 pedra + 1 sílex | 2 | 12 s | 6 s | agora |
| `gunpowder` (pólvora) | 1 carvão vegetal + 1 fósforo | 2 | 20 s | 10 s | **só dado futuro**, `enabled = false`; leitura nossa, sem confirmação do autor |
| `mortar` (pasta de cimento) | 1 quitina (`shell`) + 1 pedra | 1 | 30 s | 15 s | **só dado futuro**, `enabled = false` |
5 lotes de narcótico = 100 s no pilão e 10 narcóticos. Bancada química (futuro, só sobre fundação) herda todas as receitas.

**Sílex (`flint`, 0,1 kg):** sai da rocha como raro: **15% de chance por pedra obtida** (a cada 10 golpes certos sai 1 pedra, logo 1 sílex a cada ~67 golpes; faixa 5 a 20% do recursos.md). O sílex substitui a "pedra lascada" e o fósforo substitui `spark` em docs/recursos.md (linhas 13, 26, 52, 102). Fósforo (`match`, 0,05 kg): hoje só ingrediente da pólvora; não acende fogueira (D4).

## B2. Narcótico
- **Item** `narcotic` (0,1 kg), id novo; a planta venenosa continua com id `herb` (receitas e saves intactos), só muda o texto "Erva sonífera" para "Planta venenosa" (D2: a ração herbívora usa `herb`).
- **Flecha de sono nova:** 1 madeira + 1 narcótico -> 4 flechas (bancada rústica, igual antes; torpor 25 por flecha, igual).
  - Antes, por 4 flechas: 1 madeira + 1 planta = 2 unidades.
  - Depois: 1 madeira + 1 narcótico = 1 madeira + 0,5 carne podre + 0,5 planta = 2 unidades, **com meia planta a menos e meia carne a mais**, mais 10 s de pilão (20 s por 2 narcóticos), mais a espera do estrago (6 a 12 min). Doma de Triceratops nível 30 (torpor 303 = 13 flechas = 3,25 narcóticos): 4 narcóticos = 2 lotes = 40 s de pilão, 2 plantas e 2 carnes podres. Não é nerf de custo bruto; é uma cadeia nova com espera, que o autor quer, e que dá uso à carne perdida.
- **Torpor direto:** `narcotic_torpor = 40` por unidade aplicada (flecha: 25 cada, 100 por narcótico quando vira 4 flechas). Direto rende 2,5 vezes menos, mas não precisa de arco nem madeira nem bancada, e **não conta como golpe**: não aplica `hit_penalty` 0,15 da doma. Duração: 40 de torpor = 40 s a mais de sono (queda 1/s dormindo). Teto = torpor máximo da espécie (Compsognathus 20, Deinonychus 50, padrão 100).
- **Como aplicar:** só em dino **selvagem dormindo** (`is_asleep`), perto (até 3 m), ação nova `apply_narcotic` (tecla a definir pelo `SORA`, e linha no `TamingPanel`: "[tecla] Narcótico x3", só quando o torpor está abaixo de 60%). Cliente pede; host valida distância, estado, item, recarga de 1 s; chama `taming.add_torpor(40)` (já replicado). Acordado: recusa (não vale para esquivar e atirar de perto).
- **Dino próprio (domado):** sem efeito. O `Taming.add_torpor` já retorna se `is_tamed()`, e domado não tem torpor hoje; sedar domado (transporte, cura) seria mecânica nova (D5). Vale também para o jogador: narcótico não se come.

## B3. Textos
`ITEM_HERB` Planta venenosa / Poisonous plant (muda texto, id fica); `ITEM_NARCOTIC` Narcótico / Narcotic; `ITEM_FLINT` Sílex / Flint; `ITEM_MATCH` Fósforo / Match; `ITEM_MEAT_ROTTEN` já no A; `ITEM_KIT_PESTLE` e `RECIPE_PESTLE` Pilão / Mortar and pestle; `PROMPT_MORTAR_GRIND` Moer {item} (até {n} lotes) / Grind {item}; `PROMPT_MORTAR_BUSY` Moendo {item}, {seconds} s; `PROMPT_MORTAR_TAKE` Pegar {item} x{count}; `PROMPT_MORTAR_MISSING` Falta para moer: ...; `RECIPE_ARROW_SLEEP` ingredientes atualizados; `PROMPT_APPLY_NARCOTIC` Aplicar narcótico ({n}) / Apply narcotic; `NOTICE_NOT_ASLEEP` Só em dino dormindo / Only on a sleeping dino; `NOTICE_NARCOTIC_TOO_FAR` Chegue mais perto / Get closer.

## B4. Rede, save e saves antigos
Pilão: estado `cooking`, `time_left`, `batch`, `batch_amount`, `lots` salvos como a panela, com clamp no load (save é dado não confiável). Receita desconhecida é descartada. Host valida todas as ações; estoque do pilão vai ao chão se quebrado. Save antigo: `herb` e `arrow_sleep` seguem existindo; as flechas antigas continuam valendo; a receita nova só vale para novas.

## B5. Casos de borda
Pilão cheio (lote pronto não coletado): não aceita novo. Mochila cheia ao pegar: o resto fica. Podre sem planta ou o contrário: mostra a falta. Aplicar narcótico quando o torpor já está no teto: recusa sem gastar. Dino acorda enquanto o RPC viaja: o host recusa. Dino morre: nada. Quitina e pólvora nem existem como item até o autor liberar.

## B6. Critérios de teste (B)
1. 1 podre + 1 planta no pilão: 20 s depois pegar 2 narcóticos; faltando um ingrediente, não começa e lista o que falta.
2. 5 lotes: 100 s, 10 narcóticos, gasta 5 e 5; com ingredientes para só 3, aceita 3.
3. Mesma receita na bancada química (futuro) leva a metade do tempo.
4. Flecha de sono: 1 madeira + 1 narcótico dão 4 flechas (bancada rústica); 1 madeira + 1 planta antiga já não dá.
5. Rocha: em 1000 pedras sai 15% +-3% de sílex; 1 pedra + 1 sílex no pilão dão 2 fósforos em 12 s.
6. Narcótico em dino dormindo a 2 m: torpor +40 (limitado ao teto), `hit_penalty` não aplicado; acordado, longe (4 m), domado ou sem item: recusa, nada gasto.
7. Cliente remoto repete 1 a 6 igual ao host; o RPC sem item é recusado.
8. Save e load com o pilão moendo: preserva tempo, lote, quantidade.
9. Planta venenosa no HUD aparece com o novo nome e não se come (recusa).
10. Receitas `gunpowder` e `mortar` existem como `.tres` com `enabled = false` e não aparecem no pilão.

---

## Conflitos com regras existentes
- **docs/recursos.md:** linha 75 e a pergunta 1 (linha 119) dizem que fruta e mel estragam; o autor depois restringiu a carne, ovos e rações, então vale o autor. Linha 114 cortava pólvora; revogado pela liberação de armas de fogo rústicas (commit bc827b1). `spark` e "pedra lascada" viram `match` e `flint`. `charcoal` do forno (2 madeira para 1) continua; a fogueira faz 3 para 1. `mortar` já era "argamassa" fundida (cimento e pasta): o item de pasta de cimento usa esse id, e o pilão usa `pestle` para não colidir.
- **Ração herbívora** (decisões 2026-12-20: 2 ovos, 2 `herb`, 2 fibras) passa a levar planta venenosa: ver D2.
- **CLAUDE.md:** fome não sobe de nível (respeitado); fôlego e velocidade fixos (a fome só tira vida, com piso); regeneração por saciedade (D6) seria "um efeito por vez" junto de receitas futuras de regeneração.
- **Decisão "dardos/erva sonífera"** (2026-12-20) e a receita da flecha mudam; registrar em `docs/decisoes.md` ao implementar.
- **Carne de dino domado** (`taming_food` exato) não aceita assada; não quebra nada hoje.

## O que só o autor pode decidir (com recomendação)
- **D1.** Pilão é "bancada" (só sobre fundação) ou estação de chão? **Recomendo chão**: é a opção de mão, antes de existir fundação; a bancada química, esta sim, só sobre fundação.
- **D2.** Ração herbívora com a planta venenosa. **Recomendo** trocar as 2 plantas por 2 frutas vermelhas (mesma contagem) no mesmo bloco da mudança de nome; senão a ração dos herbívoros fica envenenada. Alternativa: manter `herb` como "Erva" e criar a planta venenosa como item novo (mais conteúdo, mais coleta).
- **D3.** Carne assada serve na doma? **Recomendo não** (separa o uso, mantém `taming_food` simples).
- **D4.** Fósforo acende a fogueira? **Recomendo não** neste bloco (palha acende, conforme o autor); fósforo fica só para a pólvora; um acender mais rápido pode vir depois.
- **D5.** Sedar dino domado (transporte ou cirurgia): **recomendo deixar de fora**; é mecânica nova.
- **D6.** Saciado regenera vida? Hoje o jogador não regenera. **Recomendo sim**: fome >= 50 e 10 s sem dano dão +0,2 PV/s (12 por minuto), o que dá recompensa a comer e não só punição ao esquecer; não mexe no combate (um golpe de Deinonychus é 12).
- **D7.** Piso da fome em 20% e ritmo de 60 min. **Recomendo** os valores acima por ser "jogo leve"; sem piso seria um nó punitivo.
- **D8.** Pólvora = carvão vegetal + fósforo (leitura nossa, sem confirmação): peça confirmação antes de implementar a arma.

## O que só jogando responde
Se 6 a 12 min de vida da carne crua é confortável ou frustrante (ajuste: época 6 para 8 a 10); se 15 s por carne é lento no começo; se 60 min de fome incomoda na exploração longa; se 15% de sílex entrega fósforo suficiente sem ser enfadonho; se o padrão de quebrar o fluxo com painel da fogueira pesa mais que o [E] antigo; se aplicar narcótico a 3 m com Deinonychus por perto é arriscado demais; e quanto de planta e carne o jogo realmente dá por hora (não medi o rendimento dos arbustos).

## Fechamento (2026-12-21, vale sobre o texto acima)

- Aceitas as recomendações D1 a D7, a ajustar depois que o autor jogar.
- **D8 em aberto:** pólvora = carvão vegetal + fósforo ainda precisa da confirmação do autor. Não bloqueia este bloco, porque a pólvora fica desligada.
