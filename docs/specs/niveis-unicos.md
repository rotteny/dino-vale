# Níveis únicos e experiência dos dinos (SHIRO, 2026-12-21)

Spec de design. Nenhum código ou dado foi alterado. Valores provisórios; "calculado" = conta ou simulação (Python, 20 000 dinos por célula, semente fixa); "jogar" = só o teste dirá. Itens marcados **(P)** são proposta nossa, sem resposta do autor.

## 1. Regras do autor (fixas) e o que muda no código

1. Dino domado continua subindo de nível; os níveis caem ao acaso entre Vida, Vigor, Força, Carga e Aptidão; o jogador não escolhe.
2. Cada nível dá **40% a 100%** do ganho cheio de hoje (o cheio é o teto). Vale para **todos** os atributos (confirmado 2026-12-21). Objetivo: cada dino é um item único.
3. Selvagem nível 1 a 30; teto geral 90; doma dá até +50%; velocidade nunca muda; morte permanente; dezenas de dinos por jogador.
4. Bônus de casal, de vínculo e todos os bônus do dino valem no **combate e na coleta** (seção 8).

Hoje (`dino_genes.gd`, `dino.gd::_apply_genes`): nível = 1 + soma de `points`. Vida = base x (1 + por_nível x (nível-1) + por_ponto x pontos_vida); Força igual; Vigor, Carga e Aptidão = base x (1 + por_ponto x pontos). Sorteio de atributo por nível: `randi() % 5`.

## 2. Modelo de dado (enxuto, sem histórico por nível)

Um sorteio de fator `f` (inteiro 40 a 100, em centésimos) **por nível**. O mesmo `f` vale para o ponto sorteado **e** para o ganho automático de Vida e Força daquele nível. Assim "ganho automático" não precisa de campo próprio: é a soma de todos os `f`.

| Campo (`DinoGenes`) | Tipo | Significado | Save e rede |
|---|---|---|---|
| `points` | PackedInt32Array[5] | contagem (já existe). **Nível = 1 + soma** | igual a hoje |
| `values` (novo) | PackedInt32Array[5] | soma dos `f` dos níveis que caíram no atributo (centésimos). Teto: `100 x points[i]`; piso: `40 x points[i]` | save `"values"`; rede junto de `points` |
| `potential` (novo, bloco 3) | PackedInt32Array[5], 0 a 100, vazio = uniforme | viés do sorteio daquele atributo, fixo no dino | só host e save; **não replica** |
| `xp`, `trained` (novos, bloco 5, P) | int, int | experiência e níveis de treino ganhos | save; rede só ao dono |

Fórmulas novas (substituem `levels` e `points` em `_apply_genes`, no Vigor, Carga, Aptidão, alerta e coleta):

| Atributo | Valor |
|---|---|
| Vida | `base x (1 + health_per_level x S + health_per_point x V_vida)` |
| Força | `base x (1 + strength_per_level x S + strength_per_point x V_força)` |
| Vigor, Carga, Aptidão | `base x (1 + por_ponto x V_atributo)` (Aptidão: +2% por ponto na coleta, teto +20%; alerta do Parasauro +3% por ponto) |

`S = soma(values)/100` e `V_x = values[x]/100`. Com `f` sempre 100 (dino de save antigo), `S = nível-1` e `V = points`: as contas de hoje saem idênticas (critério 2). Torpor e comida de doma continuam pelo **nível** (contagem): doma não fica mais fácil nem mais difícil.

Vantagens: 5 inteiros a mais por dino (cerca de 60 bytes no save; 50 dinos = 3 KB); sem float, logo sem divergência de arredondamento entre host, cliente e save; sanitizar é `clamp(values[i], 40*points[i], 100*points[i])`.

## 3. Onde o sorteio vale

| Origem do nível | Sorteia `f`? | Motivo |
|---|---|---|
| Selvagem que nasce com nível 1 a 30 (`DinoGenes.roll`) | **Sim (recomendo)** | Dino selvagem e domado seguem a mesma regra; se o selvagem viesse "cheio", a doma (+50%) baixaria a qualidade média do que já era dele, e o nível alto selvagem seria sempre melhor que o resto. Com sorteio, um selvagem nível 30 é uma aposta: pode sair excelente, e é isso que dá graça à caça por um bom exemplar. A placa continua mostrando só nome, sexo e nível (regra do autor); a qualidade só aparece no painel depois de domado |
| Níveis da doma (`_on_tamed`) | Sim | mesma função `add_random_points` |
| Níveis de treino (P) | Sim | idem |
| Mutação (+2 pontos) | **Não: `f` = 100** | recompensa rara e visível (placa já marca o mutante); nunca passa do teto |
| Herança | Não sorteia: copia `(points, values)` do pai escolhido por atributo | seção 6 |

Ordem dos sorteios (fixa, para teste com semente): `roll`: sexo; 5 potenciais (só se bloco 3); depois, por nível, **atributo e depois fator**. `add_random_points(amount, rng = null)` ganha `rng` opcional.

## 4. Distribuição e efeito sobre as tabelas

**Escolha:** `f` uniforme inteiro em 40..100. Média 70 (0,70 do cheio), desvio 17,3 (0,173). Uniforme porque é a leitura literal da regra do autor ("entre 20 e 50") e é fácil de explicar; uma curva em sino concentraria em 70 e enfraqueceria o "único".

Efeito: a parte que vem de nível e pontos cai 30%; a base (nível 1) não muda. Conta: `queda = 0,30 x (ganho cheio) / (valor cheio)`. Valores por espécie lidos dos `.tres` (Rex e a Força do Nychus: `para-rex-bronto.md` e `.tres`); pontos médios = (nível-1)/5 por atributo; média simulada.

| Espécie | Nível | Vida hoje | Vida nova | Queda | Força hoje | Força nova | Queda |
|---|---|---|---|---|---|---|---|
| Trike | 10 | 267 | 247 | -7,5% | 29,5 | 28,2 | -4,5% |
| | 30 | 415 | 351 | -15,4% | 39,5 | 35,1 | -11,1% |
| | 45 | 526 | 428 | -18,6% | 47,0 | 40,4 | -14,0% |
| | 90 | 859 | 661 | -23,0% | 69,5 | 56,2 | -19,1% |
| Stego | 10 | 208 | 194 | -7,0% | 24,0 | 22,8 | -5,0% |
| | 30 | 315 | 269 | -14,9% | 32,8 | 28,9 | -11,7% |
| | 45 | 396 | 325 | -17,9% | 39,3 | 33,6 | -14,6% |
| | 90 | 637 | 494 | -22,4% | 59,1 | 47,4 | -19,8% |
| Nychus | 10 | 102 | 95 | -6,3% | 14,8 | 14,0 | -5,8% |
| | 30 | 150 | 129 | -14,0% | 21,1 | 18,3 | -13,1% |
| | 45 | 186 | 154 | -17,1% | 25,7 | 21,6 | -16,0% |
| | 90 | 294 | 229 | -21,9% | 39,8 | 31,4 | -21,1% |
| Rex | 10 | 635 | 595 | -6,4% | 49,4 | 46,6 | -5,6% |
| | 30 | 935 | 804 | -14,0% | 70,1 | 61,2 | -12,8% |
| | 45 | 1161 | 961 | -17,2% | 85,7 | 72,0 | -16,0% |
| | 90 | 1836 | 1434 | -21,9% | 132,7 | 104,8 | -21,0% |

### Recalibrar?

| Ponto | Conta | Veredicto |
|---|---|---|
| Golpes para derrubar (jogador, flecha de dano 18) | Trike 30: 415/18 = 23,1 -> 351/18 = 19,5; Rex 30: 52 -> 45 flechas | 15% mais fácil contra ferramenta fixa. **Aceito**; é o preço de o cheio ser teto |
| Dino contra dino | Nychus 30 vs Trike 30: 415/21,1 = 19,7 -> 351/18,3 = 19,2 mordidas; vs Stego: 14,9 -> 14,7 | Vida e Força caem juntas: **equilíbrio entre dinos não muda** |
| Coleta contra a mão (alvo 3 a 5 vezes; `coleta-no-golpe` 3.3) | Stego madeira, **pontos médios** (6 no nível 30): hoje 3,0x (n1), 3,7 (n10), **5,5 (n30)**, 6,9 (n45); novo 3,0, 3,5, **4,7**, 5,7, 8,5 (n90). Trike palha: hoje 3,2, 3,9, 5,7, 7,0; novo 3,2, 3,7, **4,9**, 5,8, 8,6 | O sorteio **corrige** o estouro que a tabela antiga já tinha no nível 30 (aquela tabela usou 3 pontos, não a média de 6). Nível 45 e 90 passam de 5: investimento do jogador, mantido. **`k` não muda** |
| Rex continua perigoso | Mordida nível 30: média 61, faixa p10-p90 54 a 70; mínimo possível (todo `f` = 40) 52. Jogador de 100 de Vida: 2 mordidas em todos os casos; nível 1 (Força 40) continua 3 | Perigoso, sem matar em um acerto. Vida do Rex 30: 804 contra 935 |
| Teto | Nenhum valor acima de hoje; mutação dá o cheio | Respeitado |

Se o jogo mostrar dinos fracos demais: botão seguro é a **base** (nível 1) subir até +10%, nunca o ganho por nível/ponto (que é o teto do autor). Fora da faixa +10%, o Rex nível 1 deixa de ser 3 mordidas.

## 5. Quão diferentes ficam dois dinos iguais

Dois dinos iguais já diferem hoje só pela contagem de pontos (binomial). O sorteio sozinho **reduz** a diferença relativa, porque encolhe a influência da contagem em 30%. Por soma de muitos sorteios (lei dos grandes números) o desvio relativo de `f` encolhe com o nível. Colunas: desvio padrão (DP) absoluto e coeficiente de variação (CV = DP/média).

| Caso | Nível 10 | Nível 30 | Nível 45 | Nível 90 |
|---|---|---|---|---|
| **Trike Vida**, hoje | DP 14 (5,4%) | DP 26 (6,2%) | DP 32 (6,1%) | DP 45 (5,3%) |
| Trike Vida, só sorteio (A) | DP 11 (4,5%) | DP 20 (5,7%) | DP 25 (5,7%) | DP 35 (5,3%) |
| **Trike Vida, com potencial (B)** | DP 12 (5,1%) | DP 28 (7,9%), p10-p90 318-389 | DP 38 (9,0%), 382-481 | DP 70 (10,5%) |
| Trike Força, A / B | 4,0% / 4,3% | 5,6% / 7,1% | 6,1% / 8,5% | 6,2% / 10,6% |
| Stego Vida, A / B | 4,2% / 4,7% | 5,4% / 7,4% | 5,5% / 8,6% | 5,2% / 10,2% |
| Nychus Força, A / B | 6,1% / 6,6% | 8,3% / 10,1% | 8,6% / 11,5% | 8,5% / 13,5% |
| Rex Vida, A / B | 3,9% / 4,3% | 5,2% / 7,1% | 5,4% / 8,2% | 5,1% / 9,9% |
| Rex Força, A / B (DP absoluto B: 3,0 / 6,2 / 8,3 / 14,2) | 6,1% / 6,5% | 8,3% / 10,2% | 8,6% / 11,5% | 8,5% / 13,6% |

Melhor contra pior em um grupo (B, média de 300 grupos): 10 Trikes de nível 30: Vida 1,27x, Força 1,24x; 30 Trikes nível 45: 1,42x e 1,39x; 30 Rex nível 45: Vida 1,39x, Força **1,56x**; nível 90: até 1,69x.

**Diagnóstico (calculado):** no nível 10 a diferença é de 4 a 6% (cerca de 10 de Vida num Trike): **imperceptível em jogo**, só visível nos números. Do nível 30 em diante, com o sorteio puro (A), a faixa p10-p90 é de uns 7%; sentido no golpe, quase nada. O que o jogador percebe de fato são os números lado a lado no painel (seção 7) e a comparação melhor-pior de um grupo grande (1,3x a 1,5x).

**Solução simples (bloco 3, recomendo):** **potencial** por atributo, 0 a 100, sorteado uniforme quando o dino nasce selvagem e fixo para sempre. Ele desloca o fator do atributo:

`f = clamp(40 + round(0,6 x potencial) + randi(-9..+9), 40, 100)`

Potencial 0 dá fatores perto de 40 a 49; 100, perto de 91 a 100; a média do conjunto continua 70. Fica **dentro da faixa do autor** e continua sorteio (o jogador não escolhe nada). Efeito: CV sobe cerca de 40% no nível 30 (5,7% -> 7,9%) e dobra no 90, e passa a existir "esse Trike tem Vida ótima e Força ruim". Custo: 5 inteiros host-only. Sem o potencial o jogo funciona (bloco 1); recomendo medir jogando antes de adicionar.

## 6. Herança, mutação e teto 90

| Regra | Hoje | Novo |
|---|---|---|
| Qual pai é "melhor" no atributo | maior `points[i]` | **maior `values[i]`** (qualidade somada). Empate: o de mais `points`; ainda empate: a mãe |
| Chance | 70% do melhor, 30% do pior (por atributo) | **igual, 70%** |
| O que o filho recebe | `points[i]` | **o par `(points[i], values[i])` do pai escolhido** (e `potential[i]` + `randi(-5..5)` de deriva, preso a 0..100, se houver potencial). Ganho automático derivado de `soma(values)`: consistente com o nível |
| Ordem dos sorteios | sexo; 5 de herança; 5 de mutação | **igual**; deriva do potencial (5 sorteios) vem depois da mutação, para não mudar semente dos testes de hoje |
| Mutação (5% por atributo, no máximo 1 por ovo) | +2 pontos | +2 pontos e `values += 100 x pontos realmente somados` (cheio, sem sorteio) |
| Teto 90 | `trim_to_max_level` tira ponto do maior atributo | também tira do `values`: `values[i] -= values[i] / points[i]` (divisão inteira, tira a média do atributo). Cortes na herança e na mutação como hoje |

Garantias: nenhum `values[i]` passa de `100 x points[i]`; nível do filho continua `1 + soma(points)` <= 90; o filho nunca passa do melhor pai em um atributo, então a qualidade só sobe por escolha de pais e por mutação. Seleção de bons pais passa a ter valor real (a "genética" do ARK).

## 7. Experiência e treino (P)

Aprovado pelo autor em 2026-12-21: até 20 níveis de treino, cerca de 10 h por dino.

> Substituído em parte no bloco 209 (2026-12-24): o limite de 20 níveis, a curva `300 + 60n` e o nível mínimo do alvo deram lugar ao teto por dino e à curva `80 + 20n` de `genetica-e-niveis.md`, seção 3.

**Princípio:** só quem usa a função da espécie evolui; XP nasce de ação que **gasta recurso real** (a reserva do recurso, o abate), então a economia (recursos que se esgotam e renascem) já limita o ganho. Sem XP por andar, ficar parado, nem por bater em boneco.

| Função | Evento que dá XP | XP | Limite contra repetição vazia |
|---|---|---|---|
| Coletor (Stego, Trike, Carnotauro, Nychus em carcaça) | golpe que **gastou reserva** (carga com espaço, recurso válido) | 1 | só conta se entrou item; carga cheia ou recurso esgotado = 0 |
| Combate (Nychus, Rex, qualquer atacante) | golpe em selvagem **hostil, desperto, vivo** | 1 | alvo precisa ter nível >= metade do nível do dino (sem farmar Comp); no máximo **100 XP por alvo** |
| Abate | selvagem morto pelo dino | 15 | mesma regra de nível do alvo |
| Alerta (Parasauro) | selvagem relevante que entra no raio e dispara o aviso | 60 | cooldown de 300 s por animal |
| Cuidar de filhote (Parasauro) | filhote alimentado | 10 | 1 por filhote a cada 60 s |
| **Geral** | | | **teto de 40 XP por minuto por dino** (balde); evita máquina de XP |

Só host calcula. Só dino **domado, adulto, acordado**, com dono conectado (a ação vem do jogador). Filhote e jovem: **não ganham XP** (não trabalham). Dormindo ou nocauteado: 0. **Morto: perde o XP e o treino com o corpo** (morte permanente, sem compensação).

**Curva:** `xp_para_o_próximo(n) = 300 + 60 x n`, onde `n` = níveis de treino já ganhos (0 a 19).

| Treino | XP do nível | XP acumulado | Tempo coletando (25 a 30 golpes/min = 25 a 30 XP/min) |
|---|---|---|---|
| 1o nível | 300 | 300 | 10 a 12 min (primeiro prêmio rápido) |
| 5o | 540 | 2 100 | 70 a 84 min |
| 10o | 840 | 5 700 | 3,2 a 3,8 h |
| 20o (último) | 1 440 | 17 400 | **9,7 a 11,6 h** |

Com dezenas de dinos o jogador só treina quem usa, o que dá um motivo para ter um coletor de cada tipo e rodar entre eles. Baixo risco de grind porque o ganho por nível (a seguir) é pequeno: Trike, nível de treino médio = +5,2 de Vida; 20 níveis = +104 (30% de um Trike nível 30).

**Teto:** 20 níveis de treino por dino (`trained` <= 20) **e** nível total <= 90; vale o que chegar primeiro. Chegou ao teto: XP para; painel mostra "Treino completo". O nível de treino sorteia atributo e `f` como qualquer outro.

**Ao subir:** Vida e Vigor máximos sobem; o **valor atual soma só o ganho** (não enche a barra), para que subir de nível em plena luta não seja cura. `_apply_genes` precisa de um modo que preserva a barra (hoje chama `reset`, que enche). Aviso ao dono: "{dino} subiu para o nível N!" (agrupa subidas em até 10 s em uma linha), mais a linha do painel destacada por 10 s. Nada na placa.

## 8. Ordem da conta e bônus (regra nova do autor)

**Ordem:** 1) valor da espécie (base); 2) níveis sorteados (seção 2) dão o valor do atributo; 3) bônus; 4) específico da ação.

| Passo | Dano causado | Coleta |
|---|---|---|
| 1-2 | `Força` pela fórmula da seção 2 | idem |
| 3 | `x (1 + min(0,30; soma dos bônus de causar))` | idem (agora **inclui casal e vínculo**; troca a linha "Força sem bônus de casal" de `coleta-no-golpe` 3.1 item 2) |
| 4 | x defesa do alvo / sela do alvo | `x k x (1 + Aptidão)`; depois `yield_mult` da espécie (Carnotauro 1,25) |

**Soma ou produto?** Bônus de **causar** (dano e coleta) **somam** entre si, com **teto +30%**; bônus de **receber** (sela, casal, vínculo) **multiplicam**, com piso 0,55. Motivo: somar mantém previsível e tem teto exato; multiplicar reduções nunca chega a zero e já é o comportamento de hoje (sela 0,70 x casal 0,90 = 0,63). Aptidão e `yield_mult` ficam fora do teto (são atributo e espécie, não bônus).

**Valores (P)** de vínculo (ainda não existe); casal e sela são os de hoje:

| Fonte | Causar e coletar | Receber |
|---|---|---|
| Casal (existe) | +10% | x 0,90 |
| Vínculo Arisco | 0% | x 1,00 |
| Vínculo Leal | +3% | x 0,98 |
| Vínculo Companheiro | +6% | x 0,96 |
| Vínculo Inseparável | +10% | x 0,94 |
| Sela (existe) | não | x 0,70 no máximo |

**Pior caso acumulado (calculado):**

| Caso | Conta | Resultado |
|---|---|---|
| Causar: casal + Inseparável | +10% +10% = 1,20 somado (produto daria 1,21) | dentro do teto 1,30 |
| Causar com 4 bônus de +10% (futuros) | somado 1,40 -> **cortado em 1,30**; produto daria 1,46 | teto atua |
| Receber: sela + casal + Inseparável | 0,70 x 0,90 x 0,94 | **0,592** (-41%), acima do piso 0,55 |
| Coleta, Stego nível 90, **teto absoluto** (todo `f` = 100, pontos médios, Aptidão +20%) | Força 59,2; 59,2 x 1,30 x 0,03 x 1,20 = 2,77 un./golpe; x 25 golpes/min = 69/min | 13,9x a mão (hoje, sem bônus, 10,7x). Árvore (36 pts / 3 por madeira = 12 madeiras) some em ~10 s; carga 160 cheia em 2,3 min. Quantidade total **não** estoura: a reserva do recurso limita |
| Coleta, Stego nível 90 **típico** (sorteio) | 47,5 x 1,20 x 0,03 x 1,19 x 25 = 51/min | 10,2x a mão |
| Coleta, Trike nível 30 típico com casal | 4,88x x 1,10 | 5,4x: acima de 5, **aceito** (a faixa 3 a 5 vale sem bônus; 6 com bônus) |
| Golpe de Rex nível 30 **selvagem** (só casal, +10%) | Força 61 x 1,10 = 67 (média); extremo (todo `f` = 100 e 13 pontos em Força) = 102,5 | P(>= 100) = 0,003% (simulado em 60 000); P(>= 90) = 0,34% |
| Golpe de Rex **domado** nível 90 com teto | 105 (média) x 1,30 = 136; teto absoluto 133 x 1,30 = 173 | mata jogador de 100 em um golpe |

**Recomendação (teto):** `BONUS_CAUSE_CAP = 0,30` e `RECEIVE_FLOOR = 0,55`, mais **uma trava só**: o golpe de dino contra **jogador** nunca tira mais de **90% da Vida máxima dele de uma vez** (`min(dano, 0,9 x vida_max)`). Com ela, nenhum golpe mata jogador de 100 de Vida estando cheio, seja qual for o dino, o nível e os bônus; o dano contra dinos e a coleta não são tocados. Faixa segura: teto 0,25 a 0,40 (acima de 0,40 o Stego 90 passa de 14x a mão); trava 0,8 a 1,0 (0,8 o Rex vira "em dois golpes" mesmo com 150 de Vida).

## 9. Como o jogador percebe que o dino é único

Onde: **painel do dino domado, aberto pelo dono**, nunca na placa do selvagem (placa continua nome, sexo, nível). Uma linha por atributo.

| Coluna | Conteúdo |
|---|---|
| Atributo | Vida, Vigor, Força, Carga, Aptidão (Carga mostra "-" até existir efeito, como em `atributos-por-especie`) |
| Valor | o já calculado (Vida 351, Força 35,1; Vigor em valor; Aptidão em %) |
| Pontos | `points[i]` (quantos níveis caíram) |
| Qualidade | cinco rótulos e estrelas, só com nível >= 10 (antes, "-": poucos níveis não dizem nada) |

**Avaliação por atributo:** `z = (V_i - 0,14 x (nível-1)) / (0,37 x raiz(nível-1))`, onde `V_i = values[i]/100`. A média 0,14 por nível é 0,20 (chance do atributo) x 0,70 (média de `f`); o 0,37 é o desvio medido (0,31 no nível 10, 0,34 no 30, 0,37 no 45, 0,44 no 90).

| z | Rótulo | Estrelas | Fatia esperada (simulada) |
|---|---|---|---|
| < -1,0 | Fraco | 1 | 15% |
| -1,0 a -0,4 | Regular | 2 | 24% |
| -0,4 a 0,4 | Bom | 3 | 30% |
| 0,4 a 1,0 | Ótimo | 4 | 15% |
| > 1,0 | Excepcional | 5 | 16% |

A avaliação junta sorte nos pontos e nos sorteios; é a medida do atributo **para aquele nível**. Painel também mostra o treino (P): "Treino 7/20" e a barra de XP.

## 10. Save, rede e textos

**Save** (chaves novas, tolerantes a ausência):

| Chave | Leitura |
|---|---|
| `values` | ausente, de tamanho errado ou fora de faixa -> `100 x points[i]` onde ausente; senão `clamp(40 x p, 100 x p)`. **Dino antigo conserva exatamente os atributos de hoje** (critério 2) |
| `potential` | ausente -> vazio (sorteio uniforme nos níveis futuros) |
| `xp`, `trained` | ausente -> 0; `trained` entre 0 e 20 |

**Rede:** host autoridade. `genes_values` (PackedInt32Array) replica junto de `genes_points` (mesma rotina de partes). `xp` e `trained` só ao dono, quando mudam, no máximo 1 vez por segundo. Cliente nunca sorteia. Potencial não vai à rede. Dados de fora passam por sanitize como `points` hoje.

**Textos** (`data/traducoes/texts.csv`, chaves a criar):

| Chave | pt-BR | en |
|---|---|---|
| `UI_QUALITY_1` a `_5` | Fraco, Regular, Bom, Ótimo, Excepcional | Weak, Fair, Good, Great, Exceptional |
| `UI_DINO_POINTS` | Pontos | Points |
| `UI_DINO_TRAINING` (P) | Treino {done}/{max} | Training {done}/{max} |
| `UI_DINO_TRAINING_DONE` (P) | Treino completo | Training complete |
| `NOTICE_DINO_LEVEL_UP` (P) | {dino} subiu para o nível {level}! | {dino} reached level {level}! |
| `NOTICE_DINO_LEVELS_UP` (P) | {dino} subiu {count} níveis! | {dino} gained {count} levels! |

## 11. Critérios de teste (numerados; `RandomNumberGenerator`, semente 12345 salvo outra indicada)

| # | Critério |
|---|---|
| 1 | 10 000 níveis sorteados: todo `f` entre 40 e 100; média entre 69 e 71; todo `values[i]` entre `40 x points[i]` e `100 x points[i]` |
| 2 | Save antigo (sem `values`): Vida, Força, Vigor, Carga, Aptidão e nível idênticos aos de hoje, com tolerância 0, para um dino de nível 30 com pontos (6,6,6,6,5) |
| 3 | Mesma semente duas vezes: `roll(30)` devolve genes iguais (sexo, `points`, `values`) |
| 4 | `soma(points) + 1` = nível sempre; `add_random_points` não passa de 90; com 5 níveis de folga e 20 pedidos, soma 5 |
| 5 | Dino nível 30 com todos `f` = 100 tem o valor da tabela de hoje; com todos `f` = 40, o piso: Trike Vida = 200 x (1 + 0,025 x 11,6 + 0,06 x 2,32) = 285 (calculado com 5,8 pontos em Vida) |
| 6 | Herança: com mãe `(points 3, values 120)` e pai `(5, 300)` no mesmo atributo, o filho tem `(5, 300)` em cerca de 70% de 10 000 ovos (entre 68% e 72%); nunca outra combinação |
| 7 | Herança pelo valor, não pela contagem: mãe `(6, 300)` e pai `(5, 450)`: "melhor" é o pai |
| 8 | Mutação: `values[i]` sobe exatamente 100 por ponto somado; perto do teto (89 de nível) soma só 1 ponto e 100 |
| 9 | Teto: pais de nível 80 e 85 geram filho <= 90 com `values[i] <= 100 x points[i]` em todo atributo, em 1 000 ovos |
| 10 | Chance de mutação (5%) e limite de 10 mutações da linhagem inalterados (1 000 ovos, semente fixa) |
| 11 | Sanitize: `values` com negativo, com acima de 100 x pontos, com texto e com tamanho 3 voltam ao intervalo válido sem erro |
| 12 | Rede: após doma, cliente recebe `points` e `values` iguais ao host; valor de Vida igual nos dois |
| 13 | Dano e doma por nível: torpor e comida de doma do mesmo nível não mudam em relação a hoje |
| 14 | Coleta (após `coleta-no-golpe`): Stego nível 30 com 6 pontos médios e `f` = 70 dá entre 4,5x e 5,0x a mão |
| 15 | Bônus: casal +10% e vínculo Inseparável +10% somam 1,20; com 5 bônus de +10% o total é 1,30 |
| 16 | Receber: sela 0,70 x casal 0,90 x Inseparável 0,94 = 0,592; nunca abaixo de 0,55 |
| 17 | Trava: golpe de qualquer dino contra jogador de 100 de Vida cheio causa no máximo 90 (Rex domado nível 90 com bônus incluído) |
| 18 | Qualidade: 20 000 dinos nível 30, atributo Vida: 1 estrela entre 13% e 17%, 3 estrelas entre 28% e 32% (potencial ligado); abaixo do nível 10 devolve "-" |
| 19 | Potencial 0 e 100: médias de `f` em 10 000 níveis ficam entre 44 e 46 e entre 94 e 96 respectivamente; sempre entre 40 e 100 |
| 20 | XP (P): 40 XP/min é o máximo de ganho mesmo com 100 golpes/min; filhote, dormindo e morto: 0; 100 XP por alvo e depois 0; 20 níveis e nada mais; `trained` e nível 90 respeitados |
| 21 | Ao subir de nível com Vida em 50%: Vida atual sobe só o ganho, não enche |

## 12. Blocos de implementação (pequenos, em ordem)

| Bloco | Conteúdo | Depende de |
|---|---|---|
| 1 | **Ganho sorteado, sem experiência:** `values`, `add_random_points` com `f`, fórmulas novas em `_apply_genes` (Vida, Força, Vigor), herança/mutação/trim por `values`, sanitize, save, rede (`genes_values`). Sem painel novo. Critérios 1 a 13 | nada |
| 2 | Painel: valor, pontos e qualidade (rótulo e estrelas); textos | 1 |
| 3 | Potencial por atributo (se o bloco 1 jogado ainda parecer "tudo igual"); critério 19 | 1 |
| 4 | Ordem da conta e bônus: casal e vínculo na coleta, teto 1,30, piso 0,55, trava de 90%. Vínculo só quando existir; casal vale já. Critérios 14 a 17 | 1 e `coleta-no-golpe` |
| 5 | Experiência e treino (P): XP, curva, teto 20, aviso, balde; critérios 20 e 21 | 1, 2 |

## 13. Calculado e a jogar

| Calculado | A jogar |
|---|---|
| Médias, quedas e DP das tabelas; efeito do teto; coleta contra a mão; pior caso dos bônus; curva de XP em horas | Se 15 a 20% a menos de Vida/Força no nível 30 deixa o início mais fácil demais (a flecha de 18 passa a derrubar o Trike em 19,5, não 23) |
| Herança sem passar do melhor pai; teto 90; 70% e 5% | Se a diferença entre dois dinos do mesmo nível é sentida sem olhar o painel (só o teste dirá; a conta diz 7% no sorteio puro, 10% com potencial) |
| Jogador de 100 de Vida nunca morre de um golpe cheio (trava 90%) | Se a trava de 90% soa injusta contra Rex domado de outro jogador |
| | Se 10 h para 20 níveis de treino é demora ou prêmio; se 1 XP por golpe entre coletores e o alerta do Parasauro (60 por aviso) estão equilibrados |
| | Se o rótulo "Fraco" em Vida desanima (não há descarte de dino: morte permanente e função única) |

## 14. Perguntas ao autor (respondidas)

**O autor respondeu sim às três em 2026-12-21.** Os blocos 3, 4 e 5 estão liberados.

1. **Potencial por atributo (seção 5):** aceitar que cada dino nasce com um "potencial" escondido em cada atributo que enviesa os sorteios (sempre dentro de 40 a 100)? **Recomendo sim**, mas só depois de jogar o bloco 1; sem ele a diferença típica entre dois dinos iguais é de uns 7%.
2. **Teto dos bônus e trava (seção 8):** bônus de causar somam com teto de +30%, bônus de receber multiplicam com piso 0,55, e nenhum golpe de dino tira mais de 90% da Vida máxima de um jogador? **Recomendo sim**: cobre o pior caso (Stego 90 a 13,9x a mão; Rex domado 90 com 173 de golpe).
3. **Treino por uso (seção 7, P):** o dino ganha até 20 níveis usando a função (coletar, lutar, alertar), cerca de 10 h por dino, sem XP de filhote e perdido na morte? **Recomendo sim**, com o balde de 40 XP/min; se achar longo, trocar para 15 níveis (cerca de 7 h) é a alteração mais simples.

## 15. Estado da implementação (2026-12-21)

Blocos 1 a 5 implementados. O que mudou em relação ao texto acima (detalhes em `docs/decisoes.md`):

- **Potencial (seção 5):** a fórmula virou `f = 40 + round(0,51 x potencial) + sorteio 0..9`, porque a literal não cumpre o critério 19 (médias 44 a 46 e 94 a 96). Potencial vazio de save antigo sorteia uniforme de 40 a 100.
- **Qualidade (seção 9):** o desvio é `sqrt(0,082 x g + 0,000867 x g^2)`, com g = nível - 1, medido de novo com o potencial.
- **Treino (seção 7):** as linhas de carcaça (Nychus) e do Carnotauro ficaram de fora até essas fontes existirem. O alerta de 60 XP rende no máximo o que o balde de 40 XP por minuto ainda deixa.
- **Vínculo (seção 8):** só o casal está ligado; o vínculo entra em `Dino.get_cause_bonuses()` quando existir.
