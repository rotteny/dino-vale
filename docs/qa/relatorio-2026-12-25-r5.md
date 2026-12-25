# Relatório de QA, rodada 5: Dante, veterano do ARK (25/12/2026)

Persona: `docs/qa/persona-veterano-ark.md`. Memória: rodadas 1 (`relatorio-2026-12-25.md`), 2 (`-r2.md`), 3 (`-r3.md`) e 4 (`-r4.md`).
Versão testada: junção 257 (branch `qa/veterano-ark-5`), mundo novo.
Ambiente: Godot 4.8 em headless, `--time-scale 2`, API do bot (`tools/bot`, porta 8797), save isolado em `.qa/` (fora do git). Sem janela e sem prints.
Tamanho: cerca de 195 chamadas, perto de 2 horas de jogo (cerca de 1 hora real). Uma morte, sem querer, para um Carnotauro.
Decisões do autor respeitadas e não contestadas: sem "Pôr o que falta" / "Pegar o que fiz"; carne apodrece como está e fruta estragada some; fome e sede em 80 na primeira entrada e o ritmo da sede; toda bancada usa só o próprio inventário.

## Diário do Dante

> Começo conhecido: picareta em 2 minutos e a missão da vermelhona. Saí coletando e fui longe demais: a uns 115 m do início, um Carnotauro me matou no nível 5. "Você não tem saco de dormir nem cama", então escolhi "Lugar aleatório" e caí a 170 m da sacolinha, perto de dodôs e Parassauros, com fome e sede em 100. Deixei a sacola com o Carno e recomecei ali.
>
> A mochila agora tem abas (Construções, Ferramentas, Itens) e o filtro "Posso fazer agora". O filtro salvou a rodada: foi ele que me mostrou o Pilão, que não aparecia na lista. A bancada abre a 2,4 m, avisa "Machado ficou na bancada", e a ordem das receitas não pula mais.
>
> Dodô de novo fácil: 2 golpes de porrete, desmaio em 4 s, três vermelhonas e "Dodô foi domado" (nv 10 vira 14). Colhi 5 arbustos com ele colado em mim e o [E] não abriu a tela dele nenhuma vez. Mas, encostado num baú, olhando para o dodô, o [E] abriu o baú que estava atrás de mim.
>
> O Parassauro finalmente cai: nv 1, 4 flechas de sono, 3 acertos, desmaiado em 26 s. Aí veio a decepção: ele só aceita Lilosa, e o comedouro tinha comido as minhas. Cheguei com 2 Lilosas (uma apodreceu no caminho), ele comeu as duas, "Vai acordar!", e acordou. Na volta, gastei umas 30 flechas num Parassauro nv 3 que parece um fantasma: depois do primeiro acerto, nenhuma flecha pegou nele, parado a 10 m. O nv 4 ao lado levou 2 de 2 com o mesmo tiro.
>
> Achei um ninho selvagem com um "Ovo fértil de Parasauro". Pus ao lado de uma fogueira acesa e, uns 10 min de jogo depois, o ovo tinha sumido, sem nenhum aviso. Havia Citipatis andando por perto.
>
> Base no fim: 3 pisos, bancada, saco de dormir, comedouro, poço, baú, pilão, fogueira e roupa de fibra (18%). O poço resolve a sede, que nas outras rodadas era o meu terror.

## Progresso atingido

| Etapa | Situação |
|---|---|
| Mundo novo → picareta → fruta | ✅ |
| Morte e renascimento | ⚠️ morte por Carnotauro a ~115 m do início, nível 5; renasci em "Lugar aleatório" com 100/100/100 |
| Piso ×3, bancada, machado, porrete, arco | ✅ |
| Saco de dormir, comedouro, poço, baú, fogueira | ✅ (poço e baú só sobre piso) |
| Camisa, calça e botas de fibra (18% de proteção) | ✅ |
| Doma do dodô com porrete | ✅ **1ª tentativa**, dodô ♂ nv 10 → 14 (2 golpes, 3 vermelhonas, ~11 s) |
| Pilão, narcótico, flechas de sono | ✅ 5 ciclos, 40 flechas de sono |
| Sela de combate de Parasauro | ✅ fabricada na bancada |
| Desmaio de Parassauro com flecha de sono | ✅ **nv 1: 3 acertos, 4 tiros, 26 s** |
| Doma do Parassauro | ❌ faltou Lilosa (pede 4, tinha 2) e ele acordou (N2). Depois, sem acertos com o bot (N1 e limites) |
| Montar e explorar montado | ❌ bloqueado pela doma |
| Ovo fértil (ninho selvagem) → chocar | ⚠️ peguei e instalei ao lado da fogueira; ❌ o ovo sumiu sem aviso (N5) |
| Palha do Trike (~5x a do jogador) | não testado: não domei Trike |

## Rodadas anteriores → agora

| # | Achado | Agora | Observação |
|---|---|---|---|
| r4 N1 | **Parassauro não desmaiava com flecha de sono** | **resolvido** | Nv 1: acertos aos 5 s, 17 s e 26 s, desmaio no 3º (4 tiros). Com 12 s e 9 s entre acertos, o torpor segurou. A barra de torpor não aparece para o bot (é placa 3D), então não pude avaliar a barra. |
| r4 N2 | [E] ao lado abria a tela do dodô | **resolvido** | 15 [E] colhendo 5 arbustos, com o dodô a 2–4 m em várias direções (inclusive bem na frente, atrás do arbusto): 0 telas abertas. Novo caso com o baú: N3. |
| r4 N5 | Domado chega a 0% sem aviso | **inconclusivo** | Dodô em "Ficar" a ~37 m do comedouro chegou a "Comida: 0% · Com fome e sem comida na bolsa" (vida 26/29). Não li o aviso no centro da tela porque o bot só vê a tela quando pergunta, e o registro mostra só as 80 linhas mais antigas. O HUD agora mostra um painel do dino perto ("DODÔ NV. 14 · 26 · 71 · 0"). |
| r4 N4 | Pilão puxava da mochila | **resolvido** | "Entrada 0/40 · Usa só o que está na entrada", e os três "Moer 1" ficam desligados com o material só na mochila. |
| r4 N9 / r1 #18 | Receita da missão subia para o topo | **resolvido** | "» Machado" ficou em 6º, depois de "Panela", no mesmo lugar de sempre. |
| r4 N7 | [E] da bancada só a ~1 m | **resolvido** | "[E] Usar bancada rústica" já aparece a 2,37 m. |
| r4 N14 | Texto da fome não atualizava com a tela aberta | **resolvido** | Pus Vermelhonas na bolsa com a tela aberta e "Com fome e sem comida na bolsa" sumiu na hora; fechei e o prompt já dizia "Comida: 72%". |
| r4 N11 | "Vai acordar!" só 4 s antes | **melhorou** | No Parassauro, "Vai acordar!" apareceu ~6 s antes. O desmaio inteiro durou ~30 s reais, curto para buscar fruta (N2). |
| r4 N13 | Missão conta a mochila em receita de bancada | **continua** | "Ponha o material na bancada (E) e faça um machado. Madeira 3/3 · Pedra 2/2 · Fibra 2/2" e "faça as flechas na bancada. Madeira 1/1 · Narcótico 1/1", contando a mochila. |
| r4 N10 | "Comer" rápido come só 1 | **continua** | 3 cliques em 0,45 s comeram 1 Amarola, sem aviso. Com 0,7 s entre cliques, come todas. |
| r4 N6 | Comedouro × cocho | **continua** | Título "Comedouro", texto "No cocho ela estraga 2x mais devagar" e "No cocho 0/8". |
| r3 N3 | Eficiência cai sem explicar | **continua** | Dodô 100% → 97% → 94% → 91%; Parassauro 97% → 94%. Nenhum texto diz por quê. |
| r3 N7 | "use um poço" sem poço | **mudou** | Agora existe o Poço rústico (bancada). Bebi nele e a sede foi de 40 a 100. Mas o prompt diz "[E] Encher o cantil (poço)" sem eu ter cantil (N4). |
| r1 #12 | Domado com fome | **mudou** | O dodô nasceu domado com "Comida: 50%" (na rodada 4, 95%). Comeu do comedouro: 98% pouco depois. |
| r2 N1 | "Lugar aleatório" no início | **testado** | Renasci a 170 m da morte, num lugar calmo, com dodôs e Parassauros. Bom. |
| r4 N8 | Galinheiro sem ovo nem explicação | não testado | Não fiz galinheiro. |
| r4 N3 / N12 | Carne podre, renascer cheio | decisão do autor | Não contesto. A fruta estragada some com o aviso "Apodreceu: 1 Lilosa". |

**Conta (17 linhas):** **7 resolvidos**, **1 melhorou**, **4 continuam**, **2 mudaram**, **1 testado sem problema**, **1 inconclusivo** e **1 não testado** (mais 1 linha de decisão do autor).

## Achados novos

| # | Tipo | Gravidade | Onde e como reproduzir | Esperado (e comparação com o ARK) |
|---|---|---|---|---|
| N1 | bug provável | **atrapalha** | Parassauro nv 3 selvagem (o mesmo a rodada toda). No começo, 1 flecha de sono acertou (116,1 → 107,1). Depois, cerca de 30 flechas (de sono e comuns), com o personagem parado, mira no centro (desvio < 1°), a 8–19 m, inclinação de −6° a +5°, com e sem a mira de 1ª pessoa: nenhuma tirou vida. Logo depois, o Parassauro nv 4 ao lado levou 2 de 2 flechas comuns com o mesmo script (119,1 → 102,9 → 87,1). A vida do nv 3 ficou parada em 116,1 (o máximo). | Todo dino selvagem levar flecha. Se for de propósito (porte menor, flecha passando por cima), a placa ou a mira mostrar que o tiro não pegou. Vale conferir se a área de acerto dele se soltou do corpo depois do primeiro acerto. |
| N2 | balanceamento / confuso | **bloqueia** (montaria) | Parassauro desmaiado: "[E] Alimentar Parasauro ♀ nv 1 (Lilosa)". Ele só aceita Lilosa e pede 4 ("Lilosa 3/4" na missão). Eu tinha 9, mas o dodô comeu as do comedouro e uma apodreceu no caminho. Cheguei com 2: comeu as duas, aí "domar pede Lilosa", "Vai acordar!" e acordou ~24 s depois. O painel da doma mostra "Narcótico ×0", e eu não descobri como usar narcótico para segurar o desmaio. | Um destes: aceitar outra fruta com menos eficiência; o desmaio não acabar enquanto a doma está em andamento e ainda há torpor; ou a missão avisar, antes de derrubar, "junte 4 Lilosas". Se "Narcótico ×0" serve para dar narcótico ao desmaiado, dizer como ("[E] Dar narcótico"). No ARK, o narcótico na barra segura o torpor, e várias comidas servem (umas melhores que outras). |
| N3 | bug provável | atrapalha | Baú instalado num piso. Fique a 1,4 m dele, de costas (baú a −156°), e mire o dodô domado a 2 m bem na frente (0°): o prompt é "[E] Baú (3/16)" e o [E] abre o baú. Afastando 2 m do baú, o mesmo olhar dá "[E] Dodô ♂ nv 14: abrir". | O [E] seguir a mira também contra baús, poço e piso (a regra do bloco 255 já vale para o domado). Um baú atrás de mim não deveria ganhar de um alvo na mira. |
| N4 | texto | detalhe | Poço rústico, sem cantil na mochila: o prompt é "[E] Encher o cantil (poço)", mas o [E] bebe direto (sede 40 → 100). | "[E] Beber (poço)" sem cantil; "Encher o cantil" só com um cantil na mochila. |
| N5 | bug provável / confuso | **atrapalha** (criação) | Ninho selvagem: "[E] Pegar Ovo fértil de Parasauro do ninho". Detalhe: "Choca dentro da faixa marcada. No inventário não choca." Instalei o ovo com "Colocar…" a ~2–3 m de uma fogueira acesa, na base. Uns 10 min de jogo depois, o ovo não estava mais lá, e nenhum aviso apareceu na tela do bot. Havia 3 Citipatis andando a 30–60 m. | Um aviso quando o ovo some ("O ovo esfriou", "O ovo quebrou", "Um Citipati roubou o ovo"). E o detalhe dizer qual é a faixa (fogo perto? quantos metros?) e por quanto tempo o ovo aguenta fora dela. No ARK, o ovo mostra a temperatura e a vida ao mirar nele. |
| N6 | interface | atrapalha | Com 61,6 / 60 kg o personagem não anda, e os comandos de andar não dão nenhum retorno. No HUD não há nenhum texto de sobrecarga (o peso só aparece no inventário). Fiquei ~3 min tentando sair do lugar até abrir o inventário. | Um aviso curto no HUD: "Carga cheia: você não anda" (e outro a 80%, "sem correr nem pular"). Pode já haver um ícone que o bot não vê; se houver, um texto curto junto ajuda. No ARK, o peso fica vermelho e aparece um ícone de sobrecarga. |
| N7 | interface / texto | detalhe | O kit do Poço e o do Baú dizem só "Kit de construção. Clique em Instalar para colocar no mundo." Ao instalar no chão: "Só pode ser instalado sobre uma fundação (piso)". A receita da bancada rústica já diz "Instalar sobre um piso". | A mesma linha "Instalar sobre um piso" no detalhe e na receita de todo kit que exige piso. |
| N8 | confuso | detalhe | Grama alta: o [E] colhe palha a 1,6–1,8 m, mas o soco só tira palha bem encostado (~1,2 m); a 1,6 m, 12 socos não deram nada. A picareta numa árvore não dá madeira (10 golpes, 0); não li o aviso que o jogo pode ter mostrado. | O soco alcançar a mesma distância do [E] na grama. Na árvore com picareta, o aviso "Use o machado para tirar madeira" (se já existe, que fique visível por alguns segundos). |
| N9 | balanceamento | detalhe | Saindo do início e coletando para o norte, um Carnotauro a ~115 m do ponto inicial me matou no nível 5, sem roupa nem arma. | Ok haver perigo perto, mas um sinal antes: som, rugido ou a dica "Carnívoros caçam longe da planície". No ARK, as praias do começo são calmas e o perigo cresce para o interior. |
| N10 | texto | detalhe | Frutas: "Estraga 1 a cada 10 min (a próxima em 10 min)". Pela regra nova, a fruta estragada some. | "Some 1 a cada 10 min" na fruta, para combinar com o aviso "Apodreceu: 1 Lilosa". |

### Comparação com o ARK nesta rodada
- **Melhor que no ARK:** o filtro "Posso fazer agora" e as abas da mochila; o aviso "Machado ficou na bancada"; o poço logo cedo; a doma do dodô continua rápida e didática; o Parassauro cai com poucos acertos e o torpor não some entre um tiro e outro.
- **Igual ao ARK:** bancada e pilão com inventário próprio; o personagem para quando passa do peso.
- **Falta, perto do ARK:** um jeito de segurar o desmaio enquanto alimento (o narcótico do ARK), aceitar mais de uma comida na doma, e ver a temperatura e a vida do ovo ao mirar nele.

## Top 5 prioridades

1. **N2, a doma do Parassauro depende de 4 Lilosas e de um desmaio de ~30 s:** derrubei, mas não domei. Travou de novo a sela, o montar e a missão "Dome um Parasauro".
2. **N1, um Parassauro que não leva flecha:** ~30 flechas paradas, a 8–19 m, sem acerto, enquanto o vizinho levou 2 de 2.
3. **N5, o ovo fértil some sem aviso:** a primeira tentativa de criação acabou sem eu saber por quê.
4. **N3, o baú atrás ganha o [E]** do dodô que está na mira.
5. **N6, sobrecarga sem aviso no HUD**, junto com o r4 N13 (a missão conta a mochila em receita de bancada).

## O que melhorou

- O Parassauro desmaia: 3 acertos no nv 1, e o torpor segura entre os tiros.
- O [E] perto do dodô segue a mira: 0 telas abertas por engano em 15 colheitas.
- O pilão usa só a entrada, a bancada abre a 2,4 m e a ordem das receitas ficou fixa.
- A mochila tem abas e "Posso fazer agora".
- O poço tira o medo da sede. O texto da fome do domado atualiza com a tela aberta.
- O renascer em "Lugar aleatório" caiu num lugar seguro.

## Limites da API do bot (não são achados do jogo)

- **Teto de 80 rótulos no `ui`:** a lista de receitas corta cedo. O Pilão só apareceu com o filtro "Posso fazer agora". Na bancada, usei o índice dos botões "Criar" e, sem querer, fabriquei Poço, Canteiro, Composteira e Baú (cerca de 30 madeiras). O registro de eventos mostra só as 80 linhas mais antigas, então não li os avisos de fome do domado nem um possível aviso do ovo.
- **Teto de 200 itens no `state`:** com tanta grama e árvore, um dino a 80 m ou mais some da lista. Precisei andar na direção dele para achá-lo.
- **Placas 3D invisíveis:** a barra de torpor do selvagem, as barrinhas de calor do ovo e qualquer ícone do HUD não aparecem no `ui`. Não avaliei a barra de torpor nem a faixa do ovo.
- **Mira:** em headless não vejo a mira. Contra alvo fugindo, o script quase não acerta (1 de 8 várias vezes). Parado, contra o nv 4, acertou 2 de 2. O N1 foi medido com o personagem parado e o alvo parado.
- **Não atira correndo:** o arco não dispara com o personagem correndo. Meus scripts corriam até o alvo e atiravam em seguida, e parte dos "tiros" não saiu (as flechas não diminuíam). Corrigi esperando 0,7 s parado antes de cada tiro.
- **Andar em linha reta:** o personagem prende em rocha, bancada e poço, e o script ficava minutos parado até eu acrescentar um passo de lado.
- **Tempo:** `wait` e `move` contam tempo real. Os tempos de jogo citados são estimativas (≈2× o real).
