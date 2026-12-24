# Genética e níveis do dino

Proposta (bloco 204). Nada implementado. Depende das respostas da seção 6.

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

## 3. Nível na doma e XP

### "Domado com 100"
É a eficiência da doma em 100%. O código já faz a conta do exemplo:

`L0 = nível_selvagem + round(nível_selvagem x 0,5 x eficiência)`

| Selvagem | Eficiência | L0 | Máximo (2 x L0) | Alternativa (3 x selvagem) |
|---|---|---|---|---|
| 30 | 100% | 45 | 90 | 90 |
| 30 | 80% | 42 | 84 | 90 |
| 30 | 60% | 39 | 78 | 90 |
| 30 | 0% | 30 | 60 | 90 |
| 20 | 100% | 30 | 60 | 60 |
| 1 | 100% | 2 | 4 | 3 |

Não muda nada na doma.

### "Para o XP conta como nível 1"
O dino nasce ou é domado com `L0` e a curva de XP começa do zero: o primeiro nível de XP custa o mesmo para um L0 de 5 ou de 45. Os níveis por XP contam a partir da doma.

### "Pode dobrar"
`teto = min(2 x L0, 90 + 3 x mutações, 150)`

No exemplo, `2 x 45` e `3 x 30` dão 90. Eles divergem quando a eficiência é menor que 100%: selvagem 30 com 60% dá L0 39; `2 x L0` = **78** e `3 x 30` = **90**. Recomendo `2 x L0`: é o "dobrar de nível" da frase e faz a doma bem feita valer até o fim. Com `3 x selvagem`, a doma ruim seria toda compensada pelo XP.

O treino deixa de parar em 20 níveis: vai até o teto.

### Curva de XP
A curva atual foi feita para 20 níveis; para 45, daria 72 900 XP (45 h). Proposta: `xp_próximo(n) = 80 + 20 x n`, com `n` = níveis de XP já ganhos (cada nível mais caro que o anterior).

| Níveis de XP | XP acumulado | Horas a 27 XP/min | A 40 XP/min (teto) | Hoje, a 27 |
|---|---|---|---|---|
| 10 | 1 700 | 1,0 | 0,7 | 3,5 |
| 20 | 5 400 | 3,3 | 2,2 | 10,7 |
| 45 (30 a 100%) | 23 400 | 14,4 | 9,8 | não existe |
| 67 (linhagem de 150) | 49 580 | 30,6 | 20,7 | não existe |

Faixa segura: base 60 a 150, passo 15 a 30. Abaixo disso o teto chega em uma tarde; acima, o teto vira enfeite.

**Ajuste obrigatório:** o alvo do XP de combate precisa ter metade do nível do dino, e o selvagem para em 30. Um dino acima do 60 nunca ganharia XP batendo. Regra nova: `nível_alvo >= min(0,5 x nível_dino, 15)`.

**Consequência:** dino domado de nível baixo quase não treina (L0 2, teto 4). É o que a regra pede e dá motivo para domar nível alto.

## 4. Teto de 150

- Selvagem: máximo 30, sem mudança. Domado: L0 até 45, teto até 90.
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
| Nível atual | nunca baixa. Se passar de `2 x L0`, fica como está e só para de ganhar XP |
| `xp` | cortado para menos do que o próximo nível pede na curva nova |
| Ovo (mundo, inventário, sacolinha) | `base = pontos` (nunca treinou) |
| Gravidez | pai salvo sem `base`: usa `father_points` / `father_values` |
| `mutations` | mantido (vale +3 de teto cada) |
| `mutated_attr` | vira o bit correspondente em `mutated_mask` |

## 6. Perguntas ao autor

1. **O que é o "100"?** Recomendo: eficiência da doma em 100% (dá +50%, como hoje).
2. **O que é "conta como nível 1"?** Recomendo: a curva de XP começa do zero a partir da doma; o nível mostrado continua 45.
3. **O dobro vale sobre o nível na doma (2 x 45) ou sobre o original (3 x 30)?** Recomendo: sobre o nível na doma. (`2 x 30` daria 60 e contraria o exemplo.)
4. **Filhote também "pode dobrar" sobre o nível de nascimento?** Recomendo: sim, mesma fórmula.
5. **Ovo de ninho selvagem não ganha o +50%** (mãe 30: teto 60, contra 90 domando). Aceita? Recomendo: sim, o ovo é o atalho sem doma.
6. **Herança 70/30 ou 50/50?** Recomendo: 70/30.
7. **Mutação só positiva?** Recomendo: sim. O custo já está nos ovos sem mutação.
8. **Cada mutação vale +3 no teto, até 20?** Recomendo: sim.
9. **Cerca de 14 h de uso para levar um dino de 45 a 90 está bom?** Recomendo: sim, e ajustar jogando.

## 7. Blocos de implementação

**A. Status iniciais e herança**
- [ ] `base_*` gravados no sorteio, na doma e no ovo; treino não os altera.
- [ ] `breed` usa só `base_*`: pais treinados e não treinados, mesma semente, mesmo filhote.
- [ ] Save antigo carrega pela seção 5 sem baixar nível; salvar e carregar mantém `base_*`; dado inválido é saneado.

**B. Teto por dino e XP** (depende de A)
- [ ] Domado 30 a 100%: L0 45, teto 90; a 60%: 39 e 78.
- [ ] Curva `80 + 20n`; primeiro nível custa 80 XP para qualquer L0; treino para no teto.
- [ ] Dino nível 80 ganha XP contra selvagem 15 e não contra 14.

**C. Mutação dupla e teto 150** (depende de B)
- [ ] Em 100 000 ovos: 1 mutação entre 20% e 21%, 2 entre 2,0% e 2,6%, nunca 3.
- [ ] Contador nunca passa de 20; nível nunca passa de `min(2 x L0, 90 + 3 x mutações, 150)`.
- [ ] Sem mutação, pais máximos geram filhote com nível até 90.
- [ ] Nível 150 passa por save e rede.

**D. Painel** (depende de B)
- [ ] O dono vê "Nível X / teto Y", os pontos iniciais (o que os filhotes herdam) separados dos de XP e os atributos mutados.
- [ ] Teste manual do autor no editor e em duas instâncias.

## Só o jogo responde

Se 14 h de uso é divertido ou é espera; se a mutação aparece com frequência que anima; se o Rex de 150 fica forte demais contra chefes e jogadores; se domar nível baixo ficou inútil demais.
