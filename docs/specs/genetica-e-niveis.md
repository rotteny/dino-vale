# Genética e níveis do dino

Proposta (bloco 204), atualizada com as respostas do autor de 2026-12-24 (bloco 208). Nada implementado. Seção 6: o que foi decidido e o que falta confirmar.

## 0. Regra do autor (2026-12-24)

> Um dinossauro domado tem os status iniciais; esses são os que vão ser passados aos descendentes, não os status do momento da cruza. Ao nascer de um ovo, o dino mutado adquire novos status iniciais. Um dinossauro pode mutar até 2 status de uma vez. Quando um dinossauro é domado ele tem os pontos distribuídos, mas para o XP ele conta como nível 1, pode dobrar de nível. Um dinossauro lvl 30 domado com 100 vai para 45, pode chegar até o lvl 90 no máximo. Porém o teto são 150 lvl por meio de mutação.

## Como está hoje (código)

| Tema | Hoje |
|---|---|
| Genes (`scripts/dino_genes.gd`) | `points[5]`, `values[5]` (ganho sorteado de 40 a 100 por nível, em centésimos), `potential[5]` (viés oculto, só host e save), `xp`, `trained`, `mutations`, `mutated_attr`. Nível = 1 + soma de `points` |
| Níveis | Selvagem 1 a 30; teto geral 90 (`MAX_LEVEL`) |
| Doma | Eficiência começa em 1,0 e cai (comida comum -0,03, golpe -0,15, acordar -0,3). Ao domar: `round(nível x 0,5 x eficiência)` níveis com pontos sorteados (`Taming.get_tamed_level`) |
| Treino | XP por uso; `300 + 60n`; até 20 níveis; teto 40 XP/min; alvo precisa ter pelo menos metade do nível do dino |
| Herança (`DinoGenes.breed`) | Por atributo, 70% o melhor par (`points`, `values`), 30% o outro. Usa os pontos **atuais**: a mãe na postura, o pai no acasalamento. Ou seja, doma e treino passam ao filhote |
| Mutação | 5% por atributo, no máximo 1 por ovo, +2 pontos cheios; linhagem até 10 |
| Ovo selvagem | Nível da mãe, sorteado de novo, sem mutação |

O que contraria a regra: a herança usa os pontos atuais (treino incluído), a mutação pega 1 atributo só, o teto é único (90) e o treino para em 20 níveis.

## 1. Status iniciais

**Definição:** a foto de `points` e `values` no momento em que o dino "começa": ao ser domado (já com os níveis da doma) ou ao nascer de um ovo. Campos novos: `base_points[5]` e `base_values[5]`.

| Momento | `base_*` |
|---|---|
| Sorteio selvagem (`roll`) | igual a `points` / `values` (provisório até a doma) |
| Fim da doma (`Dino._on_tamed`) | copiado **depois** de sortear os níveis da doma |
| Ovo (cria ou ninho selvagem) | igual aos pontos do filhote já calculados |
| Treino / XP | **nunca muda** |

- `L0` (nível inicial) = 1 + soma de `base_points`. Não é guardado, é calculado.
- Níveis de XP = nível atual - `L0`. Substitui `trained` como fonte (o campo pode continuar, sempre coerente).
- `potential` não muda: é o mesmo desde o nascimento.

**Guardar:** no save (`DinoGenes.to_dict` / `from_dict` e `Dino.get_save_data`), saneado como `points`/`values`, e com a regra `base_points[i] <= points[i]`. `Breeding` passa a copiar do pai `base_points`, `base_values`, `potential` e `mutations`.

**Rede:** só o host calcula. O dono recebe `base_*` no mesmo RPC do XP (`DinoTraining._receive_progress` / `request_progress`), sem mexer em `.tscn`. Ovo e spawn levam os campos dentro dos genes (não são segredo).

**Garantia:** `breed` lê **somente** `base_*`, `potential` e `mutations`. Teste: treinar os dois pais até o teto e cruzar com a mesma semente gera o mesmo filhote que sem treino.

## 2. Herança e mutação

### Herança
Para cada um dos 5 atributos, o filhote recebe o par (`base_points[i]`, `base_values[i]`) de **um** dos pais: 70% do melhor (maior `base_values`; empate, mais pontos; depois a mãe), 30% do outro. É a regra atual, trocando atual por inicial. O potencial vem do mesmo pai, com desvio de -5 a +5. Sexo 50/50.

### Mutação
| Item | Proposta | Faixa segura |
|---|---|---|
| Chance por atributo | 5% | 3% a 8% |
| Atributos por ovo | até 2, diferentes | fixo pela regra |
| Soma | +2 pontos cheios (`values` +200) | +1 a +3 |
| Negativa | não | - |
| Contador | +1 por atributo mutado; filho = maior dos pais + novos; máximo 20 | - |
| Teto de nível | cada unidade do contador soma +3 (seção 4) | ligado ao máximo: `90 + bônus x máximo = 150` |

Conta por ovo: nenhuma mutação 77,4%; 1 atributo 20,4%; 2 atributos 2,3% (as raras 3 ou mais caem em 2). Média de 0,25 mutação por ovo.

Ordem: sortear sexo e herança; sortear a mutação dos 5 atributos (ficam os 2 primeiros que acertarem); atualizar o contador; cortar o excesso acima de `90 + 3 x mutações` (tira do maior atributo); potencial. Com o contador em 20, não muta mais.

O filhote nasce com esses pontos como **seus** status iniciais, inclusive os mutados.

`mutated_attr` (um inteiro) vira máscara de 5 bits `mutated_mask` para marcar os dois; a cor da placa usa o primeiro.

## 3. Nível na doma, teto e XP

### "Domado com 100"
É a eficiência da doma em 100% (decidido). A doma não muda:

`L0 = nível_selvagem + round(nível_selvagem x 0,5 x eficiência)`

### "Para o XP conta como nível 1"
A curva de XP recomeça na doma (ou no nascimento). O nível mostrado continua o da doma: quem foi domado com 45 aparece como 45 e paga pelo 46 o preço do primeiro nível de XP.

### Teto por dino (decidido: dobro, com mínimo de 39)

`teto = min(max(2 x L0, 39), 90 + 3 x mutações, 150)`

O nível atual nunca baixa: se já estiver acima do teto, só para de ganhar XP. Arredondamento: o mesmo `round` da doma.

| Selvagem | Eficiência | L0 | Teto | Níveis de XP | XP total |
|---|---|---|---|---|---|
| 1 | 100% | 2 | 39 | 37 | 16 280 |
| 5 | 100% | 8 | 39 | 31 | 11 780 |
| 13 | 100% | 20 | 40 | 20 | 5 400 |
| 19 | 0% | 19 | 39 | 20 | 5 400 |
| 20 | 100% | 30 | 60 | 30 | 11 100 |
| 30 | 0% | 30 | 60 | 30 | 11 100 |
| 30 | 60% | 39 | 78 | 39 | 17 940 |
| 30 | 100% | 45 | 90 | 45 | 23 400 |

O mínimo de 39 vale para todo `L0` até 19. Efeito a observar: um nível 1 e um nível 19 terminam no mesmo 39; o de 19 chega lá com um terço do XP e passa aos filhotes pontos iniciais bem melhores, então domar alto continua valendo.

O treino deixa de parar em 20 níveis: vai até o teto.

### Filhote
Enquanto cresce (filhote e jovem) não ganha XP (decidido). Ao virar adulto passa a ganhar, a partir do zero, com teto calculado pelo nível de nascimento pela mesma fórmula, inclusive o mínimo de 39 (leitura nossa, ver pergunta 1 da seção 6). O filhote de ninho selvagem não tem o bônus da doma (decidido): mãe 30 dá teto 60.

### Curva de XP
`xp_próximo(n) = 80 + 20 x n`, com `n` = níveis de XP já ganhos. O primeiro nível custa 80 para qualquer dino e cada um custa mais que o anterior. A curva atual (`300 + 60n`) pediria 72 900 XP para 45 níveis.

Faixa segura: base 60 a 150, passo 15 a 30. Abaixo disso o teto chega em uma tarde; acima, vira enfeite.

### XP por atividades (decidido: várias atividades, umas rendem mais)

**Hoje** (`TrainingRules` e `DinoTraining`): coleta 1 por golpe que coletou; golpe em selvagem 1 (até 100 por alvo) e abate 15, só se o alvo tiver metade do nível do dino; alerta do vigia 60 (300 s por animal); alimentar filhote 10 (60 s por filhote); teto de 40 XP por minuto. Posto, exploração, carga e choco não rendem nada.

**Proposta.** "Cota" é quanto a atividade rende cheio por hora, por dino; acima dela rende 20%.

| Atividade | Quando conta | XP | Ritmo fazendo só isso | Cota por hora | Proteção contra farm |
|---|---|---|---|---|---|
| Coletar no golpe | golpe que pôs item na carga, montado ou não | 1 por golpe (crédito de `strike_power_scale`, como hoje) | ~27/min | 1 200 | gasta a reserva do recurso; carga cheia = 0 |
| Lutar: dano | dano em selvagem acordado | `fração da Vida máxima tirada x (10 + 4 x nível do alvo)` | 14 a 130 por alvo | 1 200 (com o abate) | cada alvo paga no máximo 100% da Vida (regenerar não rende de novo) |
| Lutar: abate | o golpe do dino matou | +25% do valor do alvo | alvo nível 1: 17; 15: 87; 30: 162 (dano + abate) | junto do dano | sem nível mínimo; domado, dormindo ou nocauteado = 0; a menos de 20 m de construção = 0, salvo se o alvo estiver atacando |
| Trabalhar em posto | cada produto guardado (hoje só o dodô no ninhal, 1 a cada 30 s) | 8 | 16/min | 480 | posto cheio = 0; é passivo, por isso a cota baixa |
| Explorar: zona | montado, primeira vez daquele dino em cada zona do mapa | 100 | único (7 zonas, 700) | fora da cota | uma vez por dino, salvo no save |
| Explorar: terreno | montado, entrou num quadrado de 24 m que não pisou nos últimos 20 min | 2 | ~20/min | 600 | dar voltas não rende; o mapa de 400 x 400 m tem cerca de 280 quadrados |
| Carregar carga | entrou num quadrado novo (mesma regra) com 40% ou mais da Carga, montado ou seguindo | 1 | ~10/min | 400 | parado não rende; soma com explorar |
| Chocar (Citipati) | por minuto de incubação feito por ele, por ovo; bônus se fez mais da metade | 5 por ovo-minuto; +30 ao chocar | até ~15/min com 3 ovos | 900 | ovo custa acasalamento (descanso de 20 min); a incubação não volta atrás |
| Vigiar (Parasauro) | aviso dado com o modo vigilante | 60 | depende do mapa | 400 | 300 s por animal; só com a ordem ligada |
| Cuidar de filhote (Parasauro) | filhote alimentado | 10 | 10 por filhote por minuto | 600 | gasta comida; 60 s por filhote |

**Teto geral:** continua 40 XP por minuto em média, mas como reserva: enche 40 por minuto e guarda até 400. A janela atual de 60 s cortaria um abate de nível 30 (162). Máximo de 2 400 por hora somando tudo.

Valem as travas de hoje: só domado, adulto, acordado, vivo e com o dono conectado. Frações de XP acumulam no host. O XP passivo que o **jogador** ganha dos dinos não muda.

### Conta do ritmo
Script em Python, biblioteca padrão; minutos de cada atividade numa hora, já com cotas e teto geral.

| Perfil (minutos na hora) | XP/h | 45 níveis (45 ao 90) | 37 níveis (2 ao 39) |
|---|---|---|---|
| Bom: coleta 30, luta 20 (alvo 20), montado 30 carregado | 2 400 (teto) | 9,8 h | 6,8 h |
| **Médio: coleta 22, luta 14 (alvo 15), montado 18, carregado 12** | **1 686** | **13,9 h** | **9,7 h** |
| Casual: coleta 15, luta 6 (alvo 8), montado 10 | 762 | 30,7 h | 21,4 h |
| Só coleta | 1 284 | 18,2 h | 12,7 h |
| Só combate (alvo 15) | 1 590 | 14,7 h | 10,2 h |
| Só passeio com carga | 1 160 | 20,2 h | 14,0 h |

Premissas (medir jogando): 27 golpes úteis por minuto; 1 alvo a cada 2 min de luta no perfil médio; 10 quadrados novos por minuto montado.

O uso misto fica na meta de ~14 h. Nenhuma atividade sozinha chega ao ritmo do misto, então não há um jeito único que domine. Passivas sozinhas são lentas de propósito (20 níveis: ninhal 11 h, vigia 14 h, cuidado 9 h, choco contínuo 6 h).

Faixas seguras: cotas de coleta e combate 900 a 1 500 (acima de 1 700 uma atividade só chega ao ritmo do misto); passivas 300 a 900 (acima disso, deixar o jogo ligado vira a melhor escolha); teto geral 40 a 60 por minuto.

## 4. Teto de 150

- Selvagem: máximo 30, sem mudança. Domado: L0 até 45, teto de 39 a 90.
- Sem mutação, nenhum dino passa de 90, nem com o melhor cruzamento (o `L0` do filhote também é cortado em 90).
- Cada mutação faz duas coisas: +2 níveis no `L0` do filhote (herdáveis) e +3 no teto da linhagem. Com 20, o teto é 150.
- Chegar a 150 exige também `L0 >= 75`, o que pede juntar os melhores atributos de várias linhagens.

**Simulação** (Python, 300 sementes, mediana): 6 fundadores domados de nível 45; cruza sempre os 2 melhores; guarda 8; escolha perfeita de pais, então é o caso bom.

| Ovos | Mutações | L0 | Teto | Níveis de XP |
|---|---|---|---|---|
| 10 | 2 | 55 | 96 | 41 |
| 30 | 7 | 64 | 111 | 46 |
| 80 | 19 a 20 | 86 | 148 | 62 |
| 200 | 20 | 88 | 150 | 62 |

Sem mutação, o L0 para em cerca de 51 (teto 90). Herança 50/50 chega a L0 80 com 80 ovos, contra 86 no 70/30.

Tempo: a fêmea descansa 20 min e um filhote leva cerca de 37 min para virar adulto (2 gestação + 5 ovo + 30 crescimento). 80 ovos são cerca de 27 h com 1 fêmea ou 7 h com 4. Nada limita o número de fêmeas, então servidor grande chega antes.

**Força no 150** (Rex, médias): Vida 1 435 (nível 90) para 2 065; Força 105 para 149. Cerca de +42%. A trava de 90% da Vida do jogador por golpe continua valendo.

Código: `MAX_LEVEL` passa a 150 (saneamento, rede, aviso de nível, Carga); entra `get_level_cap()` por dino, usado na doma, no treino, na criação e no ninho. Valores de chance, soma, bônus de teto e curva ficam em constantes juntas, para virarem configuração de servidor depois.

## 5. Migração do save

A versão do save continua 1; a falta do campo é o sinal.

| Caso | Regra |
|---|---|
| Dino selvagem | `base_* = points / values` |
| Dino domado | `base` = pontos atuais menos `trained` níveis, tirados do maior atributo (como `trim_to_max_level`). O save não diz onde o treino caiu; o `L0` fica exato, a divisão é aproximada |
| Nível atual | nunca baixa. Se passar do teto da seção 3, fica como está e só para de ganhar XP |
| `xp` | cortado para menos do que o próximo nível pede na curva nova |
| Ovo (mundo, inventário, sacolinha) | `base = pontos` (nunca treinou) |
| Gravidez | pai salvo sem `base`: usa `father_points` / `father_values` |
| `mutations` | mantido (vale +3 de teto cada) |
| `mutated_attr` | vira o bit correspondente em `mutated_mask` |

## 6. Decisões e perguntas

Respostas do autor (2026-12-24):

| # | Decisão |
|---|---|
| 1 | "100" é 100% de eficiência da doma |
| 2 | A curva de XP recomeça na doma; o nível mostrado continua o da doma |
| 3 | Teto é o dobro do nível na doma, e mesmo um dino nível 1 chega ao menos ao 39 |
| 4 | Filhote não ganha XP |
| 5 | Filhote de ninho selvagem fica sem o bônus da doma |
| 6 | Herança 70/30 |
| 7 | Mutação só positiva |
| 8 | +3 no teto por mutação, até 20: aprovado para testar jogando |
| 9 | ~14 h do 45 ao 90: aprovado para testar jogando |
| 10 | XP de dino por lutar, coletar, explorar e outras atividades, umas rendendo mais que outras |

Falta confirmar:

1. **"Filhote não ganha XP" é só enquanto cresce?** Entendemos que sim: adulto, ele ganha até o teto do nível de nascimento, com o mínimo de 39. Se for "quem nasce de ovo nunca ganha XP", a criação deixa de subir por uso. Recomendo: só enquanto cresce.
2. **Explorar só montado?** Recomendo: sim (seguindo, o dino ainda ganha por carregar carga), para dezenas de seguidores não subirem de graça.

## 7. Blocos de implementação

**A. Status iniciais e herança**
- [ ] `base_*` gravados no sorteio, na doma e no ovo; treino não os altera.
- [ ] `breed` usa só `base_*`: pais treinados e não treinados, mesma semente, mesmo filhote.
- [ ] Save antigo carrega pela seção 5 sem baixar nível; salvar e carregar mantém `base_*`; dado inválido é saneado.

**B. Teto por dino, curva e XP de atividades** (depende de A; em duas entregas)

B1, teto e curva:
- [ ] Os oito casos da tabela de teto da seção 3 (L0 e teto).
- [ ] Primeiro nível de XP custa 80 para qualquer L0; o XP para no teto; nível acima do teto não baixa.
- [ ] Filhote e jovem ganham 0; o mesmo dino adulto ganha, a partir de `n = 0`.
- [ ] Os 20 níveis deixam de ser limite, inclusive no aviso de nível (`player.gd` recusa hoje `count > MAX_TRAINED`) e no painel.

B2, atividades:
- [ ] Cada linha da tabela de atividades dá o XP descrito e 0 no caso de proteção.
- [ ] Nível 30 contra selvagem 1 ganha XP (sem nível mínimo); tirar, deixar regenerar e tirar de novo do mesmo alvo não passa de 100% do valor mais o abate.
- [ ] Acima da cota a atividade rende 20%, sem afetar as outras; a reserva geral nunca passa de 400 nem de 40 por minuto em média.
- [ ] 60 min parado montado, ou andando em círculo de 10 m, rende menos de 10 XP de exploração e carga.
- [ ] Zona paga uma vez por dino, mesmo depois de salvar e carregar.
- [ ] Números num Resource (`data/progressao/`), para o servidor ajustar.

**C. Mutação dupla e teto 150** (depende de B1)
- [ ] Em 100 000 ovos: 1 mutação entre 20% e 21%, 2 entre 2,0% e 2,6%, nunca 3; nunca negativa.
- [ ] Contador nunca passa de 20; o XP nunca passa de `min(max(2 x L0, 39), 90 + 3 x mutações, 150)`.
- [ ] Sem mutação, pais máximos geram filhote com nível até 90.
- [ ] Herança 70/30 mantida (entre 68% e 72% em 10 000 ovos).
- [ ] Nível 150 passa por save e rede.

**D. Painel** (depende de B)
- [ ] O dono vê "Nível X / teto Y", a barra de XP do próximo nível, os pontos iniciais (o que os filhotes herdam) separados dos de XP e os atributos mutados.
- [ ] No teto, o painel diz que chegou; filhote diz que ganha XP quando crescer.
- [ ] Cliente e host veem os mesmos valores.
- [ ] Teste manual do autor no editor e em duas instâncias.

## Só o jogo responde

Se 14 h de uso é divertido ou é espera; se as premissas de ritmo (golpes, alvos, quadrados por minuto) batem com o jogo; se alguma atividade vira obrigação ou é ignorada; se a mutação aparece com frequência que anima; se o Rex de 150 fica forte demais contra chefes e jogadores; se domar nível baixo ficou inútil demais.
