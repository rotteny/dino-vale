# Carnotauro (Carnotaurus): spec (SHIRO, 2026-12-21)

## 0. Papéis (autor, fixos)

| Dino | Papel | Regra |
|---|---|---|
| Carnotauro | carnívoro **montável** que coleta **couro e carne**; melhor nos dois | intermediário entre Nychus e Rex; guarda da base é função secundária (leitura nossa) |
| Nychus | **escolta**: defende em lugar pequeno e no começo do jogo | não disputa a coleta, mas continua tirando algo ao golpear carcaça; desde 2026-12-23 é montável, o primeiro degrau (ver docs/decisoes.md) |
| Rex | predador de topo (doma só depois da fase 3) | sem mudança |

Regras que valem: pedra só Rex e mamute (Carnotauro `structure_tier` 1: palha e madeira); morte permanente; velocidade fixa por espécie; sela própria (10/20/30%); atributos com base e ritmo próprios.

## 1. Ficha (dados em `data/especies/carnotauro.tres`)

### 1.1 Tamanho

Rex mede 12,3 m (`body_length` 7,5, `body_radius` 1,3). Carnotauro real ~7,5 m: escala **0,61** do Rex (7,5 / 12,3).

| Campo | Nychus | Carnotauro | Rex |
|---|---|---|---|
| Comprimento total (m) | ~3,5 | **7,5** | 12,3 |
| Altura do dorso (m) | ~1,2 | **2,4** (3,9 x 0,61) | 3,9 |
| `body_length` / `body_radius` | 2,0 / 0,45 | **4,5 / 0,8** (7,5 x 0,61; 1,3 x 0,61) | 7,5 / 1,3 |
| Montável | não (< 3,0) | **sim** (4,5 >= 3,0) | sim |

### 1.2 Atributos (fórmula do código: base x (1 + por_nível x (nível-1) + por_ponto x pontos); nível 10 com 2 pontos, nível 30 com 6, média sorteada)

| Atributo | Base | Por nível | Por ponto | Nychus n1 / n10 / n30 | **Carno n1 / n10 / n30** | Rex n1 / n10 / n30 |
|---|---|---|---|---|---|---|
| Vida | **260** | 0,02 | 0,05 | 80 / 102 / 150 | **260 / 333 / 489** | 500 / 640 / 940 |
| Força | **28** | 0,01 | **0,08** (predador) | 12 / 15,0 / 21,2 | **28 / 35,0 / 49,6** | 40 / 50 / 70,8 |
| Vigor | **200** | - | 0,10 | 120 / 144 / 192 | **200 / 240 / 320** | 300 / 360 / 480 |
| Torpor | **110** | 0,07 | - | 50 / 82 / 152 | **110 / 179 / 333** | 240 / 391 / 727 |

Contas: Vida n10 = 260 x (1 + 0,18 + 0,10) = 332,8; n30 = 260 x (1 + 0,58 + 0,30) = 488,8. Força n10 = 28 x (1 + 0,09 + 0,16) = 35,0; n30 = 28 x (1 + 0,29 + 0,48) = 49,56. Torpor: x1,63 (n10) e x3,03 (n30).

- **Intermediário:** Vida e Força base ficam entre Nychus e Rex em tudo (80 < 260 < 500; 12 < 28 < 40). Ordem de Força base: Parasaur 10 < Nychus 12 < Stego 20 < Trike 25 < **Carno 28** < Rex 40 (Bronto 12 fica fora, é tanque).
- **Dano que não mata jogador de 100 de Vida num golpe:** extremo (nível 30, 10 pontos em Força) = 28 x (1 + 0,29 + 0,80) = **58,5** < 100. Mordidas para matar 100: nível 1 = 4 (112), nível 10 = 3 (105), nível 30 = 3 (2 dão 99,2, sobra 0,8). Rex: 3 e 2. Carno nunca mata em 1, nem em 2 com folga.
- Flechas de sono (25 de torpor): n1 **5** (125 >= 110), n10 8, n30 14. Foge com 70% (77 no n1 = 4 flechas). Flechas de dano (18) para matar: n1 15, n30 28.

### 1.3 Combate e movimento

| Campo | Nychus | **Carnotauro** | Rex | Conta |
|---|---|---|---|---|
| `attack_range` (m) | 2,0 | **3,2** | 5,0 | proporcional ao corpo (Stego 3,5) |
| `attack_hit_time` (s) | 0,3 | **0,4** | 0,6 | dá tempo de recuar |
| `attack_cooldown` (s) | 0,8 | **1,7** | 2,2 | ver DPS |
| Dano por golpe | 12 | **28** | 40 | = Força |
| DPS n1 | 15,0 | **16,5** (28/1,7) | 18,2 | Nychus < Carno < Rex |
| `sight_range` / `forget` (m) | 14 / ? | **22 / 33** | 30 / 45 | |
| Andar / correr selvagem (m/s) | 1,8 / 6,5 | **1,9 / 6,3** | 2,0 / 6,0 | entre Nychus e Rex |
| Montado: andar / correr | - | **3,8 / 6,3** | 3,5 / 6,0 | jogador 4,0 / 7,0; Trike 4,5 / 6,0 |
| Vigor montado n1 | - | 200/15 = **13,3 s**, alcance **84 m** | 20 s, 120 m | |
| Arco do golpe | 120 graus | 120 graus | 120 graus | `strike_arc` 0,5 |

- Contra o jogador a pé: 6,3 contra média ~6,25 (corrida e pausa) = empate; a fuga funciona porque ele **desiste** (item 2.3). Parasaur montado (8,5) escapa com folga.
- `structure_tier` 1; `alert_level` 2 (alarme do Parasaur, como Nychus e Rex).

### 1.4 Carcaça do próprio Carnotauro morto (padrão: Vida/25 de carne, Vida/35 de couro)

| | Carne | Couro | Quitina | Peso (carne 0,5 + couro 0,8) |
|---|---|---|---|---|
| Nychus | 2 | 2 | 0 | 2,6 kg |
| Trike | 8 | 6 | 0 | 8,8 kg |
| **Carnotauro** | **10** | **7** | 0 | 10,6 kg |
| Rex | 14 | (a definir) | 0 | |

## 2. Selvagem

### 2.1 Comportamento

| Item | Valor |
|---|---|
| Tipo | **caçador solitário territorial** (emboscada curta): patrulha, caça o que vê, sem bando |
| Caça (`prey_min_health` 50, `prey_max_health` 450) | jogador, Parasaur, Stego, Trike e domados deles |
| Não caça | Comp (< 50); **carnívoros** (Nychus, outros Carnotauros, Rex): novo campo `hunts_carnivores` (padrão false; Rex true) |
| Quem o enfrenta | **Rex** caça Carnotauro (Vida 260 a 490 está em 70 a 700; zonas separadas, só se um sair da coleira); herbívoros de bando (Trike, Stego) revidam; bando de 3 Trikes vence um Carno só (Força 25 x 3 a cada 1,5 s ~ 50/s contra 16,5/s dele; **a jogar**) |
| Reage | revida quem o fere; foge com torpor >= 70% (regra existente) |
| Interesse / descanso / coleira | persegue 12 a 20 s e desiste; `hunt_rest` 90 s após matar; `leash_radius` 45, `wander_radius` 30 (larga o alvo só se ele estiver a mais de 8 m) |
| Quantidade | **2 por zona, cada um solitário** (sexos opostos para ovos; nasce no sexo em falta) |
| Fuga | correr 7,0 contra 6,3 em linha reta; árvores e rochas (contorna); isca (herbívoro perto); Parasaur montado 8,5; sair da zona; 4 flechas de sono (foge, em vez de revidar) |

### 2.2 Zona, nível e reposição (mapa de 400 m, `para-rex-bronto` seção 9)

| Zona | Centro, raio | Dist. ao centro | Nível | `wild_target` | `respawn_seconds` |
|---|---|---|---|---|---|
| **Z4 Mata do Carnotauro** (nova) | (-20, -160), 45 | 161 | **8 a 25** | 2 | **1500** |

- Folgas: começa a 161 - 45 = **116 m** do centro; base no limite da Z0 (60 m) fica a 56 m (>= 50, regra existente). Distância à Z3 do Rex (125,-125): **149 m** > 45 + 65 = 110, sem sobreposição.
- Ordem de reposição (porte maior demora mais): Nychus 600 < Parasaur 900 < Trike 1200 < **Carno 1500** < Rex 1800 < Bronto 2400.
- Nível 8 a 25: entre Nychus (1 a 10) e Rex (15 a 30). Nível 1 não existe selvagem (80 Vida do Nychus basta para o começo).
- Ameaça no começo: está a 116 m ou mais, e a coleira de 45 m o mantém lá. Rugido (YATORA) a 90 m, placa só a 5 m, alarme do Parasaur.

## 3. Doma (ferramentas que já existem bastam)

Sistema atual de `taming.gd`: flechas de sono enchem torpor; dormindo cai 1/s; acordado cai 3/s depois de 5 s; ração = `ration_carnivore` ou carne; cada comida avança 1/`taming_food_amount`; golpe dormindo tira 0,15 de eficiência.

| Item | Valor | Conta |
|---|---|---|
| Comida | carne crua (ou `ration_carnivore`), `diet` carnívoro | |
| `taming_food_amount` | **6** (Nychus 4, Trike 5, Stego 6) | nível 30: 6 x (1 + 0,035 x 29) ~ 12 |
| Digestão | 5 s por comida (padrão) | |
| Nível 1 | 5 flechas -> dorme 110 s; 6 comidas x 5 s = 30 s; sobra 80 s | eficiência 1 - 6 x 0,03 = 82% |
| Nível 10 | 8 flechas; 179 s de sono; 8 comidas = 40 s | |
| Nível 30 | 14 flechas; 333 s; 12 comidas = 60 s | |
| Tempo real | ~1,5 min do nível 1 após dormir; mais a caça e o arco | **a jogar** |
| Risco | acordado: 28 por mordida (jogador 4 mordidas); atirar de 15 m ou mais; a 4ª flecha o faz fugir | |
| Ferramentas | arco, `arrow_sleep`, carne, ração: **nenhuma nova** | |

Domado: sem `tameable` especial (true).

## 4. Coleta de carcaça (a regra: cada um com seu papel)

Base (`coleta-no-golpe` 3.1 e 6.2): unid./golpe = Força x k; k = 0,10; golpes úteis/min = 60/recarga x 0,75; carne e couro saem do tipo com mais sobra; carga cheia: não coleta.

### 4.1 Proposta: MAIS da mesma carcaça, não só mais rápido

Conta de tempo (carcaça de Trike: 14 unidades de reserva):

| Quem | Força | Unid./golpe | Golpes/min | Unid. da reserva/min | Tempo p/ esvaziar |
|---|---|---|---|---|---|
| Jogador, [E] | - | - | - | instantâneo (carne; couro só com machado) | 0 s |
| Nychus | 12 | 1,2 | 56 | 67 | 12,4 s |
| **Carnotauro** | 28 | 2,8 | 26,5 | 74 | 11,3 s |
| Rex | 40 | 4,0 | 20,5 | 82 | 10,3 s |

**Velocidade não separa ninguém** (10 a 12 s, e o jogador faz tudo na hora). Logo, "melhor" só pode ser **rendimento por unidade da reserva** e **carga**. Novo campo `yield_mult` na `GatherRule` (por item; padrão 1,0).

| Quem | `yield_mult` carne / couro | Carga base | Carcaça de Trike -> itens | Carcaças até encher (carga base) |
|---|---|---|---|---|
| Jogador | 1,0 / 1,0 | mochila | 8 carne + 6 couro (14), peso 8,8 kg | - |
| Comp | 1,0 / 1,0 | 3 kg | 14 | 0,3 |
| **Nychus** (escolta) | **1,0 / 1,0** | **10 kg** | 8 + 6 (14), 8,8 kg | **1,1** |
| **Carnotauro** | **1,25 / 1,25** | **40 kg** | **10 carne + 7,5 couro (17,5), 11,0 kg** | **3,6** |
| Rex | 1,0 / 1,0 | 25 kg (a confirmar na spec do Rex) | 14 | 2,8 |

Contas: 8 x 1,25 = 10; 6 x 1,25 = 7,5 (a meia unidade fica guardada para a próxima); 10 x 0,5 + 7,5 x 0,8 = 11,0 kg; 40 / 11,0 = 3,6 carcaças; Nychus 10 / 8,8 = 1,14. Com 6 pontos em Carga (+30%): Carno 52 kg = 4,7 carcaças.

- **Carnotauro: +25% de carne E de couro** (decisão do autor, 2026-12-21), melhor nos dois, com carga 4x a do Nychus. Itens por minuto contra o Nychus: 74 x 1,25 = 92,5 contra 67 (1,38x); por carcaça 17,5 contra 14 (1,25x). Contra o Rex (que fica em 1,0 e 25 kg): vence em rendimento e carga; o Rex vence em abater e em velocidade bruta de coleta (10,3 s contra 11,3 s: irrelevante).
- **Nychus não muda** (sem edição na spec de coleta): continua tirando 1,0, a carga de 10 kg o faz parar depois de 1 carcaça. Ele serve de escolta, não de açougueiro.
- **O que cada um faz melhor:** jogador (instantâneo, único que tira sela e carga do morto, quitina com machado); Nychus (defesa em espaço pequeno, 2 flechas, domável logo); Carno (coleta volumosa e montaria); Rex (ameaça e abate).
- **Faixa segura de `yield_mult`:** 1,25 a 1,75. Abaixo de 1,25 não se sente. Acima de 2,0 a reposição de presas (Trike 1200 s) deixa de ser o limite e a criação em fazenda vira loop de carne e couro. Cada carcaça sempre gasta a mesma reserva; o bônus é do Carno, não cria reserva.
- Fracionário: resto guardado como na regra 3.1 (5 do `coleta-no-golpe`); 1,25 x 3 = 3,75 sem perder.
- **Recomendo mais rendimento** (não só velocidade). A conta de tempo prova que só rapidez não distingue.

### 4.2 Montado

O golpe vem do jogador montado; vale a regra existente (até 3 alvos, potência dividida, arco 120 graus). Carga pelo painel [B] e HUD "Carga 34,5 / 40 kg".

## 5. Sela do Carnotauro

| Item | Valor |
|---|---|
| Item | `saddle_carnotaurus`, nível 1 "Sela rústica", bancada rústica |
| Receita | **10 madeira, 10 fibra, 6 pedra, 4 couro** (30 unidades) |
| Se o couro (bloco da carcaça) não existir ainda | trocar os 4 couros por **4 palha** (100% material de hoje) |
| Peso | 7 kg (Trike 6, Rex 8); redução 10% |
| Por quê | Trike usa palha, Rex pedra, Carno couro: receita própria (regra do autor). 4 couros = 1 carcaça de Trike (6) ou meia do Carno |
| Níveis 2 e 3 | ficam fora: faltam `tanned_hide`, `rope` e `iron_ingot` (como o Rex) |
| Assento | `seat_offset` ~ (0, 2,2, -0,2) (Rex 3,6 x 0,61); conferir no modelo |
| Montado | andar 3,8; correr 6,3; Vigor 200: 13,3 s |

## 6. Guarda da base (função secundária) e o espaço apertado

### 6.1 Guarda: o mínimo na ordem "ficar"

1. Só adulto domado, vivo, acordado, **não montado**, em "ficar". Novo campo `guard_radius` = **14 m** (padrão 0 = sem guarda).
2. Ataca **selvagem hostil**: carnívoro selvagem, ou qualquer selvagem que tenha ferido o dono ou um dino do dono. Ignora herbívoro que só pasta (evita brigar sem motivo).
3. Persegue até **20 m** do ponto de posto e volta (`STAY` mantém a posição). Se a Vida cai abaixo de **30%**, recua ao posto e não persegue.
4. Não é posto novo: sem `WorkStation`, sem kit, sem cena, sem fila. É um estado do `Dino`. Não coleta por ordem (só no acidente da luta, regra do autor).
5. Raio de 14 m < visão 22 m: ele só reage ao que entra no pátio.

### 6.2 Por que o Nychus é melhor em espaço apertado (a conta)

| Medida | Nychus | Carnotauro | Rex |
|---|---|---|---|
| Largura do corpo (2 x `body_radius`) | **0,9 m** | **1,6 m** | 2,6 m |
| Cabe numa porta de **1,2 m**? | **sim, folga 0,3 m** | **não, faltam 0,4 m** (precisa ~1,7 m) | não |
| Comprimento da cápsula (para virar) | 2,0 m | 4,5 m | 7,5 m |
| Área aproximada (comprimento x largura) | 1,8 m² | 7,2 m² (4x) | 19,5 m² |
| Golpe (alcance) | 2,0 m | 3,2 m | 5,0 m |
| DPS n1 | 15,0 | 16,5 | 18,2 |

- Dentro de uma casa de palha com porta de 1,2 m, só o Nychus entra e vira; o Carnotauro **fica no pátio e no portão**: a função de guarda dele é o **perímetro**, o Nychus é a escolta **interna** e do início. DPS parecido (15,0 contra 16,5) mostra que o Nychus não perde em luta pequena; ele ganha em acesso, custo de doma (50 de torpor, 2 flechas, 4 comidas) e em ser o primeiro carnívoro.
- Teste de dados: física precisa respeitar `body_radius`; se o corpo for maior que a abertura, o dino não passa (já é a regra de colisão de estrutura). Portão: largura a confirmar com o autor; se for >= 1,8 m, o Carno passa por ele.

## 7. Modelo provisório (não há Carnotauro no pacote CC0 da Quaternius)

| Item | Provisório (SORA) | Troca depois (`YATORA`) |
|---|---|---|
| Malha | `trex.fbx`, `model_scale` = escala do Rex x 0,61 (alvo 7,5 m, `ScaleModel` `target_length_m` 7,5) | cabeça curta e larga, tronco mais esguio e patas longas, braços vestigiais ainda menores |
| Chifres | dois cones (`MeshInstance3D`) sobre os olhos, preso por `BoneAttachment3D` ao osso da cabeça; ~0,25 m x 0,08 m de raio na escala final | chifres modelados na malha |
| Cor | material `albedo` ferrugem (0,55, 0,30, 0,20) com a textura do trex multiplicada | textura própria com listras |
| Animação | prefixo do trex (`animation_prefix` do trex); sem clips novos | clips de caça e de mordida mais rápidos (1,7 s de recarga) |
| Ovo | `egg_color` (0,72, 0,42, 0,28) | |
| Som | rugido do Rex com tom +4 semitons | rugido próprio |
| CREDITS | não muda (trex.fbx já listado, CC0 Quaternius); registrar a modificação | atualizar se vier arte nova |

## 8. Textos (`data/traducoes/texts.csv`)

| Chave | pt-BR | en |
|---|---|---|
| SPECIES_CARNOTAURUS | Carnotauro | Carnotaurus |
| NICK_CARNOTAURUS | Carno | Carno |
| ITEM_SADDLE_CARNOTAURUS | Sela de Carnotauro | Carnotaurus saddle |
| DESC_SADDLE_CARNOTAURUS | Sela rústica de couro e madeira. Reduz 10% do dano. | Rustic leather and wood saddle. Reduces damage by 10%. |
| ZONE_CARNOTAURUS | Mata do Carnotauro | Carnotaurus Thicket |
| NOTICE_GUARD_RETREAT | {dino} recuou: pouca vida. | {dino} fell back: low health. |
| NOTICE_TOO_WIDE | {dino} é largo demais para passar aqui. | {dino} is too wide to fit here. |
| STAT_GUARD | Guarda: {m} m | Guard: {m} m |

## 9. Critérios de teste (numerados)

1. `carnotauro.tres` carrega; `body_length` 4,5 >= 3,0; `is_rideable` true e `saddle` definido (teste de dados).
2. Ordem de Vida base: Nychus 80 < Carno 260 < Rex 500. Força base: Trike 25 < Carno 28 < Rex 40. DPS n1: Nychus 15,0 < Carno 16,5 < Rex 18,2.
3. Valores n1 / n10 (2 pt) / n30 (6 pt): Vida 260 / 333 / 489; Força 28 / 35,0 / 49,6; Vigor 200 / 240 / 320; Torpor 110 / 179 / 333 (tolerância 1).
4. Dano no extremo (n30, 10 pt de Força) = 58,5 e nunca >= 100; jogador de 100 de Vida sobrevive a 1 golpe em qualquer nível.
5. Velocidade selvagem 6,3; montado 3,8 andando e 6,3 correndo; Vigor montado esgota em 13,3 s.
6. Selvagem nasce só na Z4, nível 8 a 25, a >= 50 m de fundação e >= 40 m de jogador; 2 vivos; reposição 1500 s.
7. Selvagem não caça Nychus, Comp, Rex nem outro Carno; caça jogador, Parasaur, Stego, Trike.
8. Rex selvagem caça um Carno que entra na zona dele; Nychus selvagem o ignora.
9. 5 flechas de sono no nível 1 o fazem dormir; 4 flechas o fazem fugir.
10. Doma: 6 comidas no nível 1; eficiência final 82%; acordar no meio reinicia.
11. Carcaça de Trike golpeada por Carno devolve **10 carne e 7 couro (mais meia unidade de couro guardada)**; por Nychus, 8 e 6; por Rex, 8 e 6; a reserva da carcaça gasta 14 em todos os casos.
12. Carga do Carno 40 kg: após 3 carcaças de Trike, a 4ª golpeada não gasta reserva e avisa "Carga cheia".
13. `yield_mult` 1,25 com resto fracionário: golpes que rendem 4 carnes viram 5, sem perder o resto.
14. Carnotauro de outro jogador coleta para a própria carga; selvagem e filhote não coletam.
15. Sela de Carno: receita 10/10/6/4; com a sela, o dano recebido x0,90; níveis 2 e 3 não aparecem.
16. Em "ficar" com `guard_radius` 14: ataca o carnívoro selvagem que entra a 14 m; ignora Trike selvagem pastando; volta ao posto a 20 m; recua com Vida < 30%.
17. Porta de 1,2 m: Nychus passa; Carnotauro não passa (bloqueado, aviso `NOTICE_TOO_WIDE`).
18. Save e rede: espécie, nível, carga, sela e `guard` persistem; carga replicada ao cavaleiro.

## 10. Blocos de implementação (ordem e dependências)

| # | Bloco | Depende de |
|---|---|---|
| C1 | `carnotauro.tres` + modelo provisório (escala 0,61, chifres, cor) + textos; sem selvagem | nada novo (carga e golpe existentes) |
| C2 | Campos `yield_mult` (na `GatherRule`), `hunts_carnivores`, `guard_radius`; teste de dados | C1; carcaça com couro de `coleta-no-golpe` (6.1) |
| C3 | Zona Z4, reposição e comportamento selvagem | C1; mapa de 400 m com zonas e reposição por zona (`para-rex-bronto` 9 e 10) |
| C4 | Doma (valores do item 3) e carga de 40 kg | C3; `DinoBag` geral (`coleta-no-golpe` 4) |
| C5 | Sela nível 1 e montaria | `sela.md` (bloco 24 feito) |
| C6 | Coleta de carcaça com `yield_mult` | `coleta-no-golpe` 6.2 |
| C7 | Guarda da base em "ficar" | C4; ordem "ficar" existente |
| C8 | Arte final (`YATORA`) | qualquer momento depois do C1 |

**O Carnotauro pode vir antes da doma do Rex?** **Sim.** Ele só usa o que já existe (doma, sela, carga, coleta no golpe) e a Z4; o Rex depende da fase 3 por decisão do autor. **Recomendo** Carno antes: é a primeira montaria carnívora, dá uso ao couro e à carcaça, e o jogador de meio de jogo ganha um passo entre Nychus e Rex. Não precisa esperar a fase 3 (ovos, rações, criação).

## 11. Calculado e a jogar

- **Calculado:** tamanho, atributos, dano, DPS, flechas, doma, tempos de coleta, carga, larguras e folgas de zona.
- **A jogar:** se 1,25x de rendimento é sentido; se 40 kg enche cedo ou tarde; fome do Carno (carne que ele gasta contra a que traz; valor de `food` não calculado aqui); se 6,3 de velocidade assusta ou frustra; Carno contra bando de 3 Trikes; se o raio de guarda de 14 m é bom; se o portão deixa o Carno passar.

## 12. Perguntas ao autor (no máximo 3)

1. **Respondida pelo autor (2026-12-21):** o Carno tira **25%** mais carne e couro da mesma carcaça.
2. **A porta tem 1,2 m e o portão?** Recomendo portão de 2,0 m ou mais, para o Carno guardar a entrada e o Nychus ficar dentro.
3. **Aceita a Z4 (2 Carnos solitários, nível 8 a 25, 116 m do centro)?** Recomendo sim; alternativa: 1 só e reposição de 1800 s se achar muitos caçadores no mapa.
