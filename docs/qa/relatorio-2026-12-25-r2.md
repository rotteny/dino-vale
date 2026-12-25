# Relatório de QA, rodada 2: Dante, veterano do ARK (25/12/2026)

Persona: `docs/qa/persona-veterano-ark.md`. Memória da rodada 1: `docs/qa/relatorio-2026-12-25.md`.
Versão testada: junção 246 (branch `qa/veterano-ark-2`), mundo novo.
Ambiente: Godot 4.8 em headless, `--time-scale 4`, API do bot (`tools/bot`), save isolado em `.qa/` (fora do git). Sem janela, sem prints.
Tamanho: cerca de 150 chamadas, algo entre 45 e 60 minutos de jogo. Sessão encerrada (relatório final). Cinco mortes: quatro para o bando de Comps, uma de sede.

## Diário do Dante

> Voltei sabendo o que me esperava: pegar madeira, pedra e fibra, fazer a picareta. Só que fui buscar fibra longe e esbarrei em três Comps, que me mataram em segundos. Não tinha arma, e soco não faz nada: nem dano, nem número, nem som. Renasci em "Lugar aleatório", e o lugar aleatório é sempre o campo inicial. Os Comps vieram atrás e passaram a rondar o início. Morri mais três vezes ali, até uma delas com a mochila aberta. Só escapei correndo uns 100 m para o norte com 20 de vida.
>
> No norte tinha madeira solta e arbustos, mas nenhuma pedra num raio de 250 m. Sem pedra não sai picareta, e sem picareta a rocha não dá pedra. Voltei escondido ao início, peguei minha sacolinha, fiz a picareta no meio dos Comps e fugi de novo. A vida ficou em 29 a partida toda: não sobe sozinha, e nada diz como curar.
>
> Depois foi tranquilo, e aí deu para ver o que melhorou. Bater com a picareta na árvore agora avisa: "A picareta não tira madeira: faça um machado". O piso agora se instala em sequência, com um botão só, até aparecer "Acabaram as cópias: instalação encerrada". O machado feito na bancada veio para a mochila. A "Comida estragada" agora diz que não serve para o narcótico, e o arco explica a munição. No HUD aparece "+5 [Tab]" quando há pontos para gastar.
>
> A sede continua o meu pesadelo. Caiu para 19, depois para 11 e depois para 0, e nenhuma dica apareceu. A fruta, no detalhe, diz "repõe 8 de fome de um dino", nada sobre mim nem sobre sede. Vi uma receita de Cantil (couro e fibra), mas nenhum sinal de água.
>
> Agora o dodô. Cheguei perto com fruta na mão, como na rodada 1, e não apareceu prompt nenhum. O jogo não diz como domar. Achei o Porrete no fim da lista de Ferramentas, depois das selas e das roupas: madeira e fibra, feito à mão. O detalhe diz "Torpor: 8 por golpe em dinos pequenos". Bati num dodô nv 12. Ele foge a cada golpe, se recupera enquanto corre, e eu não vejo o torpor em lugar nenhum. Depois de uns 6 golpes que acertaram, o dodô morreu sem desmaiar. Tentei um dodô nv 2 e levei ele a 4,8 de vida, mas a sede zerou e morri de sede no meio da caçada.

## Progresso atingido

| Etapa | Situação |
|---|---|
| Mundo novo → picareta | ✅ depois de 4 mortes para os Comps |
| Piso, bancada, machado | ✅ 2 pisos de palha e bancada rústica em (-51, 67); machado foi para a mochila |
| Arco, porrete | ✅ os dois fabricados à mão |
| Paredes, teto, porta, comedouro | ❌ não cheguei (faltou palha e tempo, por causa das mortes) |
| Doma do dodô com porrete | ❌ um dodô morreu pelo porrete antes de desmaiar; o segundo ficou com 4,8 de vida quando morri de sede |
| Doma de dino maior com flecha de sono, montaria, criação | ❌ não cheguei |
| Morte e renascimento | ✅ 5 mortes (4 para Comps, 1 de sede); "Lugar aleatório" sempre volta ao campo inicial |

O resultado ficou abaixo da rodada 1. Quase metade das chamadas foi para fugir dos Comps e sobreviver com 29 de vida, e esse é o principal achado desta rodada.

## Rodada 1 → agora

| # | Achado da rodada 1 | Agora | Observação |
|---|---|---|---|
| 1 | Sede sem água e sem dica | **continua** | Nenhuma dica com sede em 19, 11 e 0. Morri de sede (perdi 29 de vida em cerca de 1 min de jogo com a sede zerada). O detalhe da fruta fala só de "fome de um dino". O aviso que aparece depois de comer ("repõe 6 de fome e 8 de sede") é o único sinal. |
| 2 | Ninho de Deinonychus sem aviso | não testado | Não cheguei perto do ninho. Mas os Comps repetem o problema (achado novo N1). |
| 3 | Picareta na árvore sem mensagem | **resolvido** | "A picareta não tira madeira: faça um machado". Podia completar com "(na bancada rústica)". |
| 4 | Sem madeira fora da clareira | **melhorou** | Achei madeira solta e arbustos a 120 m do início. Faltou **pedra**, que agora vira o gargalo (N5). |
| 5 | Item feito ia para a bancada | **resolvido** | "+1 Machado" na mochila; "Na bancada 0/16". |
| 6 | Instalar em sequência, 1 botão | **resolvido** | Um botão "Instalar", que segue para a próxima cópia e fecha com "Acabaram as cópias: instalação encerrada". |
| 7 | Avisos velhos na tela | **melhorou** | O erro "Só pode ser instalado sobre uma fundação" sumiu depois de instalar. "Criado: Bancada rústica. Clique em Instalar" está bom. Não conferi se o "+1 Picareta" ainda fica muito tempo. |
| 8 | Concordância e verbos | **melhorou** | "repõe 6 de fome e 8 de sede"; "Criado: Piso de palha x2". Não conferi o "apodreceram". |
| 9 | "instalar" × "colocar", Esc | **resolvido** | "Clique: instalar · Q/E: girar · Roda: altura 0.5 m · Direito ou Esc: cancelar". Novo conflito com o E (N8). |
| 10 | "Segure [E]" para alimentar | **não se aplica** | O dodô selvagem não mostra mais prompt nenhum. Agora falta ensinar o porrete (N3). |
| 11 | Nível no prompt, prioridade sobre o ovo | não testado | Não houve prompt de alimentar. Pelo `state`, os dodôs continuam andando colados (nv 2, 12 e 12 juntos). |
| 12 | Domado com fome, bolsa | não testado | Não domei nada. |
| 13 | Aptidão, vínculo, função | não testado | Não domei nada. |
| 14 | Comida estragada × carne podre | **resolvido** | "Não é Carne podre: não serve para o narcótico." |
| 15 | "Material de criação" | **melhorou** | Sementes: "Plante num canteiro (aperte [E] nele)". Não conferi o ovo. |
| 16 | Texto do arco | **resolvido** | Explica a escolha pela barra rápida e o padrão (comum antes da de sono). |
| 17 | Botões do pilão | não testado | Não fiz pilão. |
| 18 | Ordem das receitas mudava | **resolvido** | A ordem é fixa; o "»" só destaca. |
| 19 | Equipado pulava de espaço | **melhorou** | Na grade, o item ficou no lugar, e a faixa mostra "Mão direita: Picareta". (Na lista do `state`, ainda aparece no fim.) |
| 20 | Pontos livres escondidos | **resolvido** | O HUD mostra "+5 [Tab]". |
| 21 | Palha: 1 a cada 2 toques | **continua** | 8 seguradas → 4 palhas; 4 toques → 2. |
| 22 | Dodô seguidor bloqueando | não testado | |
| 23 | Filtro "Posso fazer agora" | **resolvido** | A caixa existe na mochila. |
| 24 | Foco depois de a pilha acabar | **resolvido** | Volta para "Selecione um item da mochila". |

**Conta (24):** **10 resolvidos** (#3, #5, #6, #9, #14, #16, #18, #20, #23, #24), **5 melhoraram** (#4, #7, #8, #15, #19), **2 continuam** (#1, #21), **1 deixou de se aplicar** (#10) e **6 não testados** (#2, #11, #12, #13, #17, #22).

## Achados novos

| # | Tipo | Gravidade | Onde e como reproduzir | Esperado (e comparação com o ARK) |
|---|---|---|---|---|
| N1 | balanceamento / bug provável | **bloqueia** (ciclo de morte) | Mundo novo, colete perto de (70, -20). Um bando de 3 Comps (nv 2, 5 e 5) persegue e tira de 90 a 100 de vida em segundos. Eles **seguem o jogador até o campo inicial** e ficam rondando por ali. O soco não dá dano nem resposta. "Lugar aleatório" renasce sempre perto de (0, 15), em cima deles. Morri 4 vezes seguidas; só saí correndo uns 100 m. | O bando desistir de perseguir longe do território dele e não acampar no início. O "lugar aleatório" variar de verdade, ou evitar perigo perto. O soco dar algum dano ou empurrão. No ARK o Compy irrita, mas a gente bate nele com o punho. |
| N2 | confuso / balanceamento | atrapalha | Vida em 29/100 por quase toda a partida (cerca de 40 min de jogo, com fome entre 30 e 58). Não regenerou, e nenhum texto diz como curar. | Regenerar devagar com fome e sede acima de um limite, ou dizer o que cura (comida, cama). |
| N3 | confuso / balanceamento | **bloqueia** (doma do dodô) | Porrete (dano 5, "Torpor: 8 por golpe em dinos pequenos") num dodô nv 12 (29 de vida). O dodô foge a cada golpe e se recupera enquanto corre. Depois de cerca de 6 golpes certos, **morreu sem desmaiar** (29 → 0). Não há barra de torpor nem sinal de "quase desmaiado". O jogo não ensina: não há missão, o dodô não mostra prompt, e a receita fica no fim da lista de Ferramentas, depois das selas e das roupas. | O porrete desmaiar o dodô bem antes de matar (mais torpor por golpe, menos dano, ou o torpor não cair durante a fuga). Uma barra de torpor ou um sinal visual no alvo. Uma missão ou dica ao olhar um dodô: "Desmaie com o porrete para domar". No ARK, o torpor aparece na mira. |
| N4 | texto / confuso | **bloqueia** (morte) | A sede chega a 0 sem nenhum aviso, e depois a vida cai rápido. Morri de sede no meio da caçada. A sede caiu perto de 1,5 por minuto de jogo andando, cerca do dobro da fome. O detalhe da fruta diz "Alimento: repõe 8 de fome de um dino" e não fala do jogador. Existe a receita de Cantil, mas nada diz onde há água. | Um aviso de sede baixa (em 25, por exemplo) dizendo o que mata a sede. O detalhe da fruta mostrar o efeito no jogador ("você: +6 fome, +8 sede"). |
| N5 | balanceamento | atrapalha | Depois de fugir para o norte, perto de (-20, 120): madeira e arbustos, mas **só 1 pedra solta num raio de 250 m**. A picareta pede 2 pedras, e a rocha só dá pedra com picareta. Tive de voltar ao início, onde estavam os Comps. | Pedras soltas espalhadas como os galhos, ou a rocha dar 1 pedra ao soco. |
| N6 | bug provável | detalhe | Dodô nv 2 com 4,8/25,3 de vida. No instante em que morri, ele apareceu com 25,3/25,3. | A vida do dino selvagem não voltar ao máximo de repente (ou ser regeneração rápida demais). |
| N7 | balanceamento | detalhe | Morrer volta fome e sede para cerca de 60. Com sede 0 e sem fruta, morrer sai mais barato que procurar comida. | Renascer com valores baixos, ou manter os de antes. |
| N8 | interface | detalhe | Instalando o piso perto de um arbusto, a tela mostra "Q/E: girar" e, ao mesmo tempo, "[E] Colher arbusto". | Durante a instalação, esconder o prompt de [E], ou girar com outra tecla. |
| N9 | texto | detalhe | Tentar instalar o piso com a prévia em cima de mim dá "Tem alguém no lugar". | "Você está no lugar: afaste-se um pouco". |
| N10 | confuso | detalhe | O prompt da carcaça diz "(3 Carne crua, 2 Couro)". Uma segurada de E deu só "+3 Carne crua". Não confirmei se o couro sai com outro E ou se precisa de ferramenta. | Se o couro pede machado, dizer isso no prompt. |
| N11 | sugestão | detalhe | Depois de "Faça um saco de dormir", nenhuma missão leva ao porrete ou à primeira doma. | Uma missão "Faça um porrete e desmaie um dodô", já que essa virou a primeira doma. |

### Comparação com o ARK nesta rodada
- **Melhor que no ARK:** a instalação em sequência com aviso de fim, a mensagem que explica a ferramenta errada, a ordem fixa das receitas com destaque, o filtro "Posso fazer agora" e o "+N [Tab]" discreto.
- **Falta, perto do ARK:** ver o torpor no alvo, aviso de sede e fome baixas, regeneração de vida e o soco como última defesa. A ideia não é copiar o ARK; são sinais básicos do gênero.

## Top 5 prioridades

1. **N1, Comps em ciclo de morte no campo inicial:** o bando persegue até o início, o soco não reage, e o "lugar aleatório" sempre devolve o jogador ali. Foram 4 mortes nos primeiros minutos.
2. **N3, o porrete mata o dodô antes de desmaiar, e ninguém ensina:** a doma nova do dodô fica impossível na prática (o risco que o autor já tinha apontado se confirmou: nv 12, 29 de vida, morreu sem desmaiar). Sem barra de torpor, o jogador nem sabe se está perto.
3. **N4 / #1, sede sem aviso nenhum:** continua da rodada 1 e agora matou. O texto da fruta fala só de dino.
4. **N2, vida que não regenera:** passei a partida com 29 de vida, e isso agrava o N1.
5. **N5, falta pedra longe do início:** quem foge dos Comps não consegue fazer a primeira picareta.

## O que melhorou

- Dos 24 achados da rodada 1, 10 foram resolvidos e 5 melhoraram, entre eles 5 dos 6 que eram de interface: instalação com um botão, item feito na mochila, ordem fixa, filtro, aviso de pontos e foco depois de a pilha acabar.
- Os textos ficaram mais claros: picareta × árvore, comida estragada × carne podre, sementes, arco, "Criado: … Clique em Instalar", "Acabaram as cópias".
- O detalhe do porrete diz o efeito real (dano 5, torpor 8 só em dinos pequenos), e isso ajuda a planejar.

## Limites da API do bot (não são achados do jogo)

- **`ui` devolve no máximo 80 rótulos:** a lista de receitas sai cortada (parou em "Machado reforçado"). Só achei o Porrete porque a lista mudou depois de eu ter mais materiais. Não dá para afirmar se ele fica no fim da lista para quem joga, só que veio depois das selas e das roupas.
- **Os botões "+" dos atributos não respondem ao `click_ui`** (por texto ou caminho): os pontos não foram gastos. Pode ser o foco + `ui_accept`, e talvez não aconteça com o mouse.
- **`state` não mostra torpor**, nem a posição das construções (o `nearby` lista `thatch_floor` e `bench_storage`, mas não dá para achar a bancada sem varrer com `look`).
- **`look` é relativo também no pitch**, que se acumula entre comandos. Foi preciso zerar com valores grandes.
- **`move` com `--time-scale 4` anda cerca de 14 m por segundo real.** Meu primeiro navegador errava os alvos e me levou para perto dos Comps na primeira morte. Parte do N1 começou por esse erro meu, mas a perseguição até o início e as mortes seguintes são do jogo.
- **`wait`/`move` contam tempo real:** fome e sede correm 4x durante as esperas. Os números de sede deste relatório foram convertidos para tempo de jogo de forma aproximada.
- **Mira em alvo que foge:** acertar o dodô em fuga dependeu de aproximar, girar e bater em sequência. Uma parte dos golpes errou por tempo da API, o que pode ter deixado o torpor cair entre golpes. Mesmo assim, os golpes que acertaram levaram o dodô de 29 a 0 sem desmaio.
- **Sem texto, sem arrastar e sem screenshot** em headless (como na rodada 1).
