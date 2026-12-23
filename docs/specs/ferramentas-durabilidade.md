# Spec: ferramentas, durabilidade, flechas e arco montado (SHIRO, 2026-12-23)

Cobre as pendências de "Progressão por estações" em `docs/regras-para-depois.md`. **Nada implementado: aguarda aprovação do autor.**

## 0. Resumo

| Pendência | Proposta |
|---|---|
| Durabilidade | **Não entra.** Plano B pronto na seção 2, se o autor quiser |
| Ferramentas melhores | **Já existem** (reforçada e ferro). Nenhum tier acima: quebraria os 5x |
| Flecha reforçada | **Cortar:** a flecha de ferro já é ela |
| Arco montado | **Entra**, trocando o golpe do dino pela flecha |

## 1. Ferramentas melhores: o que o jogo já tem

Valores de `data/itens/*.tres` (golpes para 1 unidade).

| Tier | Onde / nível | Vigor por golpe | Madeira e sílex (machado) | Pedra (picareta) | Minério (picareta) | Couro (machado) |
|---|---|---|---|---|---|---|
| Comum (pedra) | bancada rústica (picareta na mão) | 8 | 10 | 10 | 20 | 3 |
| Reforçada | carpinteiro, 8 | 6 | 7 | 7 | 14 | 3 |
| Ferro | mesa de ferreiro, 15 | 5 | 5 | 5 | 10 | 3 |

Dano em dino: machado 14 / 14 / 22; picareta 12 nos três. Recarga: machado 0,8 s; picareta 0,7 s.

Rendimento por minuto, **calculado** (Vigor 100, regenera 20/s após 1 s parado; o golpe contínuo não dá regeneração):

| Tier | Madeira real / sem pausa | Pedra real / sem pausa | Minério real / sem pausa | Contra a comum |
|---|---|---|---|---|
| Comum | 4,7 / 7,5 | 5,1 / 8,6 | 2,5 / 4,3 | 1x |
| Reforçada | 7,4 / 10,7 | 8,1 / 12,2 | 4,0 / 6,1 | +57% |
| Ferro | 10,9 / 15 | 12,0 / 17 | 6,0 / 8,6 | +133% |

**Teto.** A regra dos 5x (bloco 110) compara o dino com o ferro sem pausa. Folga de hoje, montado:

| Recurso | Razão dino / ferro | Quanto o ferro ainda pode melhorar |
|---|---|---|
| Sílex (Anky) | 5,7 | 14% |
| Madeira (Stego) | 6,1 | 22% |
| Minério (Anky) | 6,8 | 36% |

O menor passo possível (5 golpes para 4) já vale +25% e derruba o sílex para 4,6x. **Não criar tier acima do ferro nem reduzir o Vigor** sem subir o `k` dos dinos junto.

## 2. Durabilidade

### 2.1 Por que não

| Conta (plano B da 2.2) | Resultado |
|---|---|
| Machado de ferro, 1500 golpes | 27 min de golpe contínuo, 300 madeiras |
| Reparo desse ciclo | 1 lingote (2 minérios): o Anky traz isso em 3 s |
| Mesmo volume de madeira no Stego montado | ~3 min |

- **Não há decisão:** o reparo é barato, então a resposta é sempre "reparar". É tarefa, não escolha.
- **Não empurra para o dino:** ele já rende 5,7x ou mais. Quem tem dino quase não usa ferramenta, e o desgaste cobra só de quem ainda não tem.
- **Não resolve o ferro acumulado** (`oficinas.md`, sumidouros): 1 lingote a cada meia hora de uso é irrelevante. O sumidouro certo vem com munição rústica e construção de metal.
- **Custa caro:** o inventário é `{item: quantidade}`. Desgaste exige estado por unidade (como os ovos) em save, rede, bolsa do dino, sacolinha e chão. Guardar o desgaste só por jogador deixaria largar e pegar consertar de graça.

### 2.2 Plano B (só se o autor quiser)

| Item | Comum | Reforçada / madeira | Ferro |
|---|---|---|---|
| Machado e picareta (golpes que rendem ou ferem) | 400 (~9 min) | 800 (~15 min) | 1500 (~27 min) |
| Arco (tiros) | 300 | - | - |
| Escudo (dano absorvido) | - | 400 | - |
| Peitoral / grevas / botas (dano absorvido) | - | - | 600 / 450 / 300 |

Faixa segura: de 0,5x a 2x. Abaixo de 0,5x vira interrupção; acima de 2x ninguém percebe. Golpe no ar não gasta.

| Ponto | Regra |
|---|---|
| Onde repara | Na estação que fabrica o item (picareta comum: na mão), botão "Reparar" no painel Criar |
| Custo | 25% do material principal x fração perdida, para cima, mínimo 1. Ferro: 1 lingote (ferramentas e botas), 2 (peitoral e grevas). Mesma ideia do reparo de construção |
| Ao zerar | **Nunca some.** Ferramenta: golpes por unidade x2 e Vigor 8. Arco: recarga 2 s. Armadura e escudo: redução 0 |
| Roupa de fibra e palha | Sem desgaste |
| Tela | Nada com mais de 50%. Abaixo, traço fino sob o ícone da barra (amarelo; vermelho a partir de 10%). Ao zerar, uma linha no registro. Percentual no detalhe do item |

## 3. Flechas

| Flecha | Dano | Carno (250) | Trike (260) | Stego (320) | Rex (500) | Custo por flecha |
|---|---|---|---|---|---|---|
| Comum | 18 | 14 | 15 | 18 | 28 | 1/4 galho + 1/4 pedra |
| "Reforçada" hipotética | 22 | 12 | 12 | 15 | 23 | - |
| Ferro (existe) | 26 | 10 | 10 | 13 | 20 | 1/8 lingote + 1/4 madeira |

- **Cortar a reforçada:** "mais dano, recuperável" já é a flecha de ferro (+44%, a errada vira item no chão). Um meio-termo de 22 tira só 2 a 5 flechas por abate.
- **Não recuperar flecha que acertou:** a comum quase não custa nada, e a de ferro é o único gasto recorrente de ferro.

## 4. Arco montado

**Experiência:** atirar da sela, escolhendo entre a força do dino e o alcance do arco.

| Regra | Valor |
|---|---|
| Arco na mão, montado | Botão de ataque atira; o **dino não golpeia** (nem coleta). Para golpear, trocar o item da barra |
| Movimento | Só parado ou andando. Correndo, não atira (aviso discreto) |
| Recarga montado | 1,5 s (a pé: 1,0 s). Faixa 1,3 a 2,0 s |
| Vigor, dano, munição | Os do jogador, iguais a pé. Flecha de sono também vale |
| Mira | Botão direito, como a pé. O escudo continua suspenso (arco usa as duas mãos) |
| A flecha e a montaria | A flecha **não colide com o próprio dino** (hoje acertar um domado consome a flecha) |

| Dano por segundo contínuo, calculado | Flecha comum | Flecha de ferro |
|---|---|---|
| Arco a pé (1,0 s, com pausas de Vigor) | 13 | 19 |
| Arco montado (1,5 s, Vigor nunca acaba) | 12 | 17 |
| Golpe de dino nível 1 (`decisoes.md`, bloco 67) | Carno ~12, Nychus ~13 | |

Se o arco **somasse** ao golpe, o montado passaria do dobro do dano, sem escolha nenhuma. Por isso é um ou outro. Com o dino de nível alto, o golpe ganha; o arco fica para alcance, abate seguro e doma.

**Risco a jogar:** andar no Parasauro (5 m/s) e atirar num Anky (corre 4 m/s) sem nunca ser alcançado. A pé já dá para fazer isso correndo, mas gastando Vigor. Se ficar fácil demais, subir a recarga para 2,0 s.

## 5. Blocos

| Bloco | Entrega | Critérios de aceite |
|---|---|---|
| **144** | Teste que protege os 5x | 1. Calcula ferro sem pausa a partir dos `.tres`. 2. Falha se madeira, sílex ou minério de um dino montado ficar abaixo de 5x. 3. Passa com os dados atuais |
| **145** | Arco montado: regra e host | 1. Montado com arco, o ataque gasta 1 flecha e o dino não golpeia. 2. Correndo, não atira nem gasta. 3. Recarga de 1,5 s conferida no host. 4. A flecha atravessa a própria montaria. 5. Trocar para outro item devolve o golpe do dino |
| **146** | Arco montado: mira, animação e co-op | 1. Mira no botão direito sem atravessar o modelo do dino. 2. O outro jogador vê o arco e a flecha saindo da sela. 3. Desmontar ou morrer solta a mira |
| **147** | Números da ferramenta no detalhe do item | 1. Mostra golpes por unidade, Vigor e dano, lidos do `.tres`. 2. Nada novo na tela de jogo. 3. Traduzido |

Só com o plano B aprovado:

| Bloco | Entrega | Critérios de aceite |
|---|---|---|
| **148** | Desgaste por unidade | 1. Persiste em save, rede, bolsa, sacolinha e chão. 2. Largar e pegar não conserta. 3. Save antigo carrega tudo novo |
| **149** | Gasto, item gasto e tela | 1. Números da 2.2 em Resources. 2. Item zerado não some. 3. Traço só abaixo de 50% |
| **150** | Reparo | 1. Custo conforme a tabela, tudo ou nada. 2. O host recusa sem estação ou material |

## 6. Calculado x precisa jogar

- **Calculado:** rendimento por tier, teto dos 5x, flechas por abate, dano por segundo do arco. Não conta erro de mira, deslocamento nem a defesa do alvo.
- **Precisa jogar:** se atirar da sela é gostoso, se 1,5 s parece lento, se o Parasauro vira torre móvel, se a falta de durabilidade faz o ferro "não ter para onde ir".

## 7. Perguntas para o autor

| # | Pergunta | Recomendação |
|---|---|---|
| 1 | Ter durabilidade? | **Não.** Se sim, o plano B (gasta mas nunca some) |
| 2 | Fechar "ferramentas melhores" sem tier acima do ferro? | **Sim**, a regra dos 5x não deixa folga |
| 3 | Cortar a flecha reforçada e a recuperação em dino atingido? | **Sim** |
| 4 | Arco montado trocando o golpe do dino, sem atirar correndo? | **Sim**, blocos 145 e 146 |
