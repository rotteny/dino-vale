# Therizino: o colhedor de arbustos

Spec da `SHIRO`, bloco 191. Espécie nova: *Therizinosaurus*, nome na tela **"Therizino"** em português e inglês (decisão de 2026-12-21). Números **provisórios**: a conta mostra coerência, não diversão.

**Originalidade:** o animal é real (Cretáceo da Mongólia, cerca de 10 m, herbívoro, bípede, pescoço longo, barriga grande e garras de cerca de 50 cm de osso nas mãos). Nada é copiado de outros jogos: regras, números, visual, textos e sons são do Dino Vale.

## 1. O que sentir

Um gigante de garras enormes que não procura briga, mas acaba com quem começa. Domado, é o primeiro que **trabalha enquanto você faz outra coisa**, ao custo de comer em dobro.

**Função principal única (recomendada): colhedor de fibra.** É o único que colhe arbustos sozinho. Não corta madeira (Stego), não tira palha (Trike), não vigia (Parasauro), não choca (Citipati).

### 1.1 Divergência a decidir

| Anotação | Onde | Diz |
|---|---|---|
| A | `docs/regras-para-depois.md`, `docs/recursos.md` 90 | "palha e fibra em escala", dos arbustos e árvores |
| B | `docs/recursos.md` 11 e 23 a 34, decisão de 2026-12-21 | coletor sozinho de fibra, ervas, frutas, seiva e grão |

**Recomendo B, reduzido:** sozinho, colhe arbustos (fibra, e a fruta que vem junto). Palha fica só com o Trike, senão ele perde a função. Erva, seiva e grão entram quando tiverem fonte no mundo (seiva e grão não existem hoje; erva não nasce em arbusto).

## 2. Ficha

| Campo | Valor |
|---|---|
| `id` / `name_key` | `therizinosaurus` / `SPECIES_THERIZINOSAURUS` |
| Altura x comprimento / raio | 4,0 x 6,0 m / 1,0 m (porte real reduzido, como os outros grandes; passa no portão médio de 3,6 x 4,2 m) |
| Massa (`body_mass`) | 4000 kg |
| Vida: base / por nível / por ponto | 230 / 0,022 / 0,052 |
| Força: base / por nível / por ponto | 30 / 0,012 / 0,065 |
| Vigor: base / por ponto | 170 / 0,09 |
| Torpor | 120 |
| Andar / correr / montado | 1,3 / 5,5 / 3,5 m/s |
| Regeneração / bônus pastando | 0,0012 / 0,006 |
| Estrelas | Vida 3, Vigor 3, Força 4, Carga 3, Aptidão 5 |
| Golpe (garras) | alcance 3,8; `attack_hit_time` 0,4; recarga 0,35; velocidade 1,2; `strike_power_scale` 0,6; arco 0,2 (varrida larga) |
| Corpo | 9 carnes, 6 couros; reposição 1200 s |

Posição na escada (`ORDER` do `species_check`): Vida entre Parasauro (110) e Anky (240); Força entre Trike (25) e Carno (40); Vigor entre Stego (160) e Parasauro (180); torpor entre Carno (110) e Anky (130). Por golpe: 30 x 0,6 = 18, contra 15 do Trike e 27 do Carno. Fortão, mas um Carno do mesmo nível deve vencer (**precisa jogar**).

## 3. Selvagem

- `danger = 3`. Zona **`z5_floresta`** (teto 3, 20 arbustos): 1 a 2 bandos de 1 a 2, níveis 8 a 25, `reserves_ground = false` (não mexe em pedregulho de save antigo). Não vai para a clareira nem para as campinas (teto 2).
- Herbívoro, não caça nem ataca por chegar perto. **Revida quando atacado** (`flees_when_attacked = false`), com o chamado de bando atual. `forget_distance` 18 m, `calm_seconds` 8, `wander_radius` 20, `alert_level` 1, `sight_range` 0.

## 4. Doma, sela e carga

- **Doma:** nocaute com flecha de sono (25 de torpor: 5 flechas no nível 1, 13 no nível 25) e comida herbívora (lista do Trike). `taming_food` amarela, `taming_food_amount` 8 (nível 25: cerca de 15).
- **Montável** (regra: todo dino grande), com sela própria, redução 10/20/30%, 7 kg:

| Nível | Receita | Estação |
|---|---|---|
| 1 | 6 tábuas, 12 fibras, 6 palhas, 4 couros | bancada rústica |
| 2 | sela 1, 3 couros curtidos, 10 fibras, 4 tábuas | bancada de carpinteiro, nível 10 |
| 3 | sela 2, 8 lingotes, 2 couros curtidos | mesa de ferreiro, nível 18 |

- **Carrega bolsa:** sim, 250 kg, +5% por ponto de Carga. `bag_items`: fibra, 3 frutas silvestres, laranja. Entre Parasauro (300) e os pequenos: o Stego e o Trike seguem os carregadores.
- **Sobrevivência:** coça sem usar o pé (`scratches_with_foot = false`); não fere pedra (`structure_tier` 1, `breaks_stone` falso); com 4 m, alcança o teto.

## 5. Coleta

### 5.1 No golpe (como os outros)

`gather_rules`: `fiber_bush` e `fruit_bush` (rendimento 5x, um golpe esvazia o arbusto, até 3 alvos). Montado rende o mesmo por arbusto que o Parasauro, que continua a montaria rápida.

### 5.2 Sozinho (a função)

- Na ordem **"ficar"**, adulto, acordado, com comida: vai aos arbustos a até 20 m dele e do posto (`Forager`, com as regras atuais de travamento, parede e reserva de alvo).
- Fica 6 s no arbusto e leva **tudo**: fibra x2 e fruta x1. **Precisa levar os dois:** a fibra de um arbusto só volta quando ele fica vazio; colher só fibra esgotaria os arbustos para sempre.
- Para quando a carga tem 150 fibras, ou 50 frutas, ou está sem espaço. Teto provisório, para nada acumular sem limite.
- Colhendo (estado `FORAGE`), a fome anda **em dobro**.
- Aptidão: +2% de ritmo por ponto, teto +20%.

**Conta:** arbusto = 3 fibras e 3 frutas, volta em 120 s. Na floresta há cerca de 3 arbustos num raio de 20 m; num posto bom, 4. Teto = 4 x 6 fibras / 2 min = **12 fibras por minuto** (720 por hora); andar e colher leva cerca de 14 s por arbusto, então quem limita é o arbusto. O teto de 150 enche em cerca de 13 min. Comida: de 40 para 20 min por barra cheia.

| Comparação | Fibra | Tempo do jogador |
|---|---|---|
| À mão | 3 por arbusto | todo |
| Parasauro ou Therizino montado | 15 por arbusto | todo, rápido |
| Therizino sozinho | 6 por arbusto, até ~12/min | só recolher |

Não domina: montado rende 2,5x mais por arbusto; o automático ganha tempo livre e paga em comida. Dois Therizinos no mesmo raio dividem os mesmos arbustos. Base com fundação em cima do arbusto impede que ele volte.

**Faixas seguras:** fibra x1 a x3 (acima de 3 o montado perde sentido); colheita de 4 a 10 s; raio de 15 a 25 m; teto de 100 a 300 fibras.

## 6. Criação e ovo

- Casal, gestação e recargas padrão. Ovo selvagem pelo sistema de ninho atual (`wild_nest` ligado, mãe irritada).
- Item `egg_therizinosaurus` "Ovo fértil de Therizino" ("Fertile Therizino egg"), **5,5 kg** (entre Stego 5 e Trike 6). Cor (0,78; 0,72; 0,56). `egg_guard_radius` 40.
- Calor: **80 a 170** (ver `docs/specs/calor-do-ovo.md`). Se o bloco vier antes do calor somado: 2 a 5 m.

## 7. Vozes

Procedurais em `scripts/dino_voices.gd` (`_therizinosaurus()`), graves e anasaladas, diferentes do Rex e do Stego:

| Som | Desenho |
|---|---|
| IDLE | 2 ou 3 variações: mugido grave com vibrato lento, 90 a 160 Hz, 0,6 a 1,0 s |
| AGGRO | sopro (ruído alto) seguido de bramido subindo de 130 a 260 Hz |
| HURT | grito curto descendo de 320 a 150 Hz |

Formantes perto de 300 e 900 Hz, `rough_rate` 20, volume das espécies grandes. `hit_sounds.gd`: `[CLAW, LARGE]`. Sem `roar_range`.

## 8. Modelo

| Opção | Prós | Contras |
|---|---|---|
| **Derivado do `velociraptor.fbx` por `tools/dinos/build_therizino.gd`** (recomendado) | mesmo caminho do Citipati: bípede, ossos de braço (`FrontUpLeg`, `FrontLowLeg`, `FrontFoot`), pescoço, cauda e animações prontas; CC0 já creditado | o golpe do raptor é mordida: ajustar as chaves dos braços para uma varrida |
| Derivado do `apatosaurus.fbx` | pescoço e corpo grandes | é quadrúpede: postura errada |
| Todo por código, como o dodô | liberdade total | muito mais trabalho e animação pior num bicho grande |

O pacote da Quaternius não traz Therizinosaurus. Forma: cabeça pequena com bico, pescoço longo erguido, barriga larga, cauda curta, penas no dorso e nos braços, **3 garras longas e curvas em cada mão**. Manter `Idle`, `Walk`, `Run`, `Attack`, `Death`. Registrar em `CREDITS.md`.

## 9. Integração

- `data/especies/therizinosaurus.tres`; `assets/models/dinos/therizino.scn` e `tools/dinos/build_therizino.gd`.
- Itens: `egg_therizinosaurus` e `saddle_therizinosaurus` (1, 2, 3); receitas das 3 selas; `data/selas/therizinosaurus.tres` e `dorsos/` (entrada em `tools/selas/build_saddle_backs.gd`).
- `scripts/catalog.gd`: itens, receitas e `SPECIES`, **sempre no fim** das listas (a posição viaja pela rede).
- `data/mapa/mapa.tres`: `ZoneSpawn` na `z5_floresta`.
- `data/traducoes/texts.csv`: espécie, ovo, selas e receitas (mais o que a doma e o log pedirem).
- `scripts/dino_voices.gd`, `scripts/hit_sounds.gd`.
- `tools/icons/build_icons.gd`: ovo e 3 selas.
- `Forager`, `dino.gd` e `dino_species.gd`: trocar `gathers_fruit` por `gathers_plants` (fibra e fruta, com os fatores e tetos em campos exportados) e a fome em dobro no `FORAGE`.
- `tests/species_check.gd`: `ALL_SPECIES`, `ORDER` (4 atributos) e `ALERT_LEVELS`. Rodar `spawn_check.gd` e `gather_ratio_check.gd`.
- `CREDITS.md`, `docs/decisoes.md`.

Depois do calor somado não há outro campo de calor a criar: só a faixa na ficha.

## 10. Critérios de aceite

1. `species_check`, `spawn_check` e `gather_ratio_check` passam.
2. Mundo novo e save antigo ganham 1 a 2 bandos na floresta; nenhum fora dela.
3. Selvagem não ataca quem só se aproxima; golpeado, revida.
4. Doma com 5 flechas e 8 comidas no nível 1; monta só com sela.
5. Domado em "ficar" com um arbusto cheio a 10 m: a carga ganha 6 fibras e 3 frutas em até 20 s, e o arbusto volta inteiro depois de 120 s.
6. Em "seguir", montado, filhote, dormindo ou com fome zerada, não colhe.
7. Com 150 fibras na carga, para. Colhendo, gasta comida em dobro.
8. Golpe montado num arbusto cheio dá 15 fibras e 15 frutas.
9. Ovo de casal domado choca na faixa; cliente vê modelo, carga e colheita iguais ao host.

Entrega sugerida: **a** modelo e ficha selvagem; **b** doma, selas, ovo; **c** colheita sozinha.

## 11. Só jogando

- O porte com garras se lê de longe e assusta na medida?
- Recolher a cada 13 min é bom ritmo ou obrigação?
- Com o Therizino, alguém ainda usa o Parasauro para fibra?
- A floresta, cheia de Comps, deixa o nocaute divertido ou caótico?

## 12. Perguntas ao autor

1. **Função:** colhedor sozinho de arbustos (recomendado) ou "palha e fibra em escala" no golpe? A segunda tira a função do Trike.
2. Colher também a **horta** sozinho (anotado em `docs/specs/horta.md`)? Recomendo bloco posterior.
3. Zona na **floresta** com nível 8 a 25: cedo o bastante para a fibra pesar na progressão?
