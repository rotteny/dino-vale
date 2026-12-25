# Relatório de QA, rodada 4: Dante, veterano do ARK (25/12/2026)

Persona: `docs/qa/persona-veterano-ark.md`. Memória: rodadas 1 (`relatorio-2026-12-25.md`), 2 (`-r2.md`) e 3 (`-r3.md`).
Versão testada: junção 254 (branch `qa/veterano-ark-4`), mundo novo.
Ambiente: Godot 4.8 em headless, `--time-scale 2`, API do bot (`tools/bot`), save isolado em `.qa/` (fora do git). Sem janela e sem prints.
Tamanho: cerca de 145 chamadas, perto de 70 minutos de jogo. Uma morte, de propósito, para testar o renascer.

## Diário do Dante

> Começo limpo de novo: picareta em 3 minutos, e o detalhe dela agora diz "Clique em Equipar para pôr na barra rápida". A planície tem montinhos de árvore, pedra e grama perto uns dos outros, e juntei tudo para a base sem andar muito. Na grama, cada soco tirou 1 palha, e o [E] também.
>
> A bancada mudou. Agora eu abro com [E], ponho o material nela ("Pôr 1", "Pôr metade", "Pôr tudo", "Quantidade…"), e o que ela faz fica lá dentro ("A bancada usa só o que está nela e guarda o que fabrica"). No ARK é igual, e eu achei natural. O que me pegou foi a madeira: gastei no comedouro a que era da sela, e tive de voltar com mais. A sela do Parassauro apareceu e saiu na hora.
>
> O dodô agora é fácil. Dois golpes de porrete, desmaio em 4 segundos, três vermelhonas, e "Dodô foi domado". Num segundo dodô, deixei ele dormir para medir: ficou desmaiado uns 30 s reais, e o "Vai acordar!" apareceu 4 s antes. Nenhum dodô quase morreu.
>
> O sofrimento mudou de lugar: foi para o Parassauro. Fiz 48 flechas de sono em três idas ao pilão e acertei uns 20 tiros em três Parassauros diferentes. Nenhum desmaiou. Eles fogem, recuperam a vida enquanto correm, e eu não tenho nenhuma pista de quanto falta: não há barra de torpor no selvagem. A sela ficou na mochila até eu morrer.
>
> Outros sustos: o dodô domado ainda abriu a tela dele quando eu colhia um arbusto ao lado, e fiquei parado com a tela aberta até a sede zerar. As carnes podres que esperavam o pilão sumiram da mochila. E o dodô em "Ficar" chegou a 0% de comida com o comedouro vazio, sem nenhum aviso.

## Progresso atingido

| Etapa | Situação |
|---|---|
| Mundo novo → picareta → fruta | ✅ sem mortes |
| Piso ×2, bancada, machado, porrete, arco | ✅ |
| Camisa de fibra (8% de proteção) | ✅ (calça e botas: faltou fibra) |
| Saco de dormir, comedouro com fruta | ✅ |
| Doma do dodô com porrete | ✅ **1ª tentativa**, dodô ♀ nv 5 → 7 (2 golpes, 3 vermelhonas, ~12 s) |
| Pilão, narcótico, flechas de sono | ✅ 6 narcóticos → 48 flechas (3 ciclos) |
| Sela de combate de Parasauro | ✅ fabricada na bancada |
| Galinheiro | ✅ instalado; ❌ 0 ovos em cerca de 15 min de jogo |
| Flecha de sono num dino montável | ❌ **3 Parassauros, 48 flechas, nenhum desmaio** (N1) |
| Montar e sair montado | ❌ bloqueado pelo N1 |
| Morte e renascimento | ✅ morte de propósito pelos Comps; renasci no saco com vida, fome e sede em 100 |

## Rodadas anteriores → agora

| # | Achado | Agora | Observação |
|---|---|---|---|
| r3 N1 / r2 N3 | **Doma do dodô era loteria** | **resolvido** | 2 dodôs, 2 desmaios com 2 golpes cada (em 4 s e em 8 s). O 1º foi domado em ~12 s, na 1ª tentativa. Nenhum ficou perto de morrer. |
| r3 N1 | Desmaio curto, sem aviso | **resolvido** (ressalva) | Sem alimentar, o dodô ficou desmaiado cerca de 30 s reais (cerca de 1 min de jogo). "Vai acordar!" aparece, mas só ~4 s antes de acordar (N11). |
| r3 N2 | Dodô rouba o [E] | **melhorou** | De frente para o comedouro, com o dodô ao lado, o prompt é do comedouro: o [E] segue a mira. Mas colhendo arbusto com o dodô colado, o [E] abriu a tela dele 2 vezes (N2). |
| r1 #22 | Dodô seguidor prende o jogador | **resolvido** | Não me prendeu nenhuma vez. Ele fica para trás (chegou a 29 m em FOLLOW). |
| r3 N3 | Eficiência cai sem explicação | **continua** | 100% → 97% → 94% a cada vermelhona ("nv 5 vira 8" → "vira 7"), sem dizer por quê. |
| r3 N4 | 10 min × 6 min da carne | **resolvido** | Missão e detalhe: "estraga 1 a cada 6 min (a primeira pode ser antes)". |
| r3 N5 | Ritmo da sede | **continua** | Comi cerca de 25 frutas em 70 min de jogo, e a sede caiu para 24–36 cinco vezes. Uma vez chegou a 0, mas foi com a tela do dodô aberta (N2). |
| r3 N6 | Toque de palha perdido | **melhorou** | Um golpe na grama dá 1 palha, e o [E] com 1,3 s de intervalo também. Não repeti os toques rápidos. |
| r3 N7 | "use um poço" sem poço | não testado | Não li o aviso de sede nesta rodada. O couro cita um "Cantil" (não fiz). |
| r3 N8 | Missão do comedouro passava sem fruta | **mudou** | A missão pulou o comedouro e o arco, porque eu já tinha os dois. |
| r3 N9 | Esterco na frente do ovo | não testado | Não vi ovo. O "[E] Pegar Esterco x1" apareceu perto do dodô domado. |
| r3 N10 | "Equipe pela barra rápida" | **resolvido** | "Clique em Equipar para pôr na barra rápida." |
| r2 N10 | Prompt da carcaça | **resolvido** | "[E] Pegar da carcaça (3 Carne crua, 2 Couro) · Golpe: picareta tira mais carne, machado mais couro". |
| r2 N2 | Vida não regenera | **resolvido** | De 72 para 97 em cerca de 10 min de jogo, coletando. Não testei a carne assada (não fiz fogueira). |
| r2 N7 | Renascer barato | **mudou** (decisão do autor) | Agora renasce com fome e sede em 100. Ver N12. |
| r2 N1 | "Lugar aleatório" no início | não testado | Escolhi o saco de dormir. |
| r1 #12 | Domado com fome | **melhorou / continua** | Nasce com "Comida: 95%". Comer da bolsa funciona (0% → 47%). Mas em "Ficar" a 28 m do comedouro, chegou a 0% sem aviso (N5). |
| r1 #15 | "Material de criação" | **resolvido** | Couro: "Usado para fazer: Sela de combate de Carno, …, Cantil e mais 8". Sementes: "Plante num canteiro". |
| r1 #18 | Ordem das receitas | **regrediu** (na bancada) | Ver N9: o item com "»" sobe para o topo na bancada. |
| r3 limite | Receita da sela escondida | **resolvido** | A sela aparece na mochila ("Fabrique na bancada rústica") e na bancada. |

**Conta (20 linhas):** **9 resolvidos**, **3 melhoraram** (um deles também continua em parte), **2 continuam**, **2 mudaram**, **1 regrediu** e **3 não testados**.

## A bancada nova: cansa?

Pouco. Um ciclo típico foi: [E] na bancada → pôr 2 ou 3 materiais (selecionar e "Pôr tudo", 2 ações cada) → Criar → selecionar o produto e "Tirar tudo". Para a sela foram umas 9 ações; para o galinheiro, umas 8. É o mesmo que no ARK. Com teclado e mouse, arrastando, deve ser ainda menos.

O que cansa não são os cliques, são três coisas:
1. **A conta não fecha:** a missão e a mochila mostram "Fibra 0/6" ou "Madeira 1/1 · Narcótico 1/1" contando só a mochila, enquanto o material está na bancada (N13). Também gastei no comedouro a madeira que era da sela.
2. **O produto fica na bancada:** sem o aviso "Criado: X (está na bancada)", é fácil sair sem ele.
3. **O pilão não segue a regra:** ele moeu direto da minha mochila (N4).

Sugestão, sem copiar o ARK: um botão por receita, **"Pôr o que falta"**, que move da mochila só o que aquela receita precisa. Junto dele, **"Pegar o que fiz"** ao lado de "Criado". Isso mantém a regra (a bancada usa só o que está nela) e corta a conta de cabeça.

## Achados novos

| # | Tipo | Gravidade | Onde e como reproduzir | Esperado (e comparação com o ARK) |
|---|---|---|---|---|
| N1 | balanceamento / interface | **bloqueia** (montaria) | Arco com flecha de sono em Parassauros selvagens, de 9 a 17 m. Parasauro nv 6: 8 flechas, 4 acertos. Nv 2: 16 flechas, 7 acertos. Nv 4: 24 flechas, 9 acertos (vida 118 → 58). Nenhum desmaiou. Depois de cada acerto ele foge (FLEE) mais rápido que eu correndo e recupera ~2 de vida por segundo (103,5 → 105,6 em ~1 s). Nada na tela mostra torpor no selvagem, então não sei se falta 1 flecha ou 30. | Ao mirar num selvagem atingido, mostrar uma barra de torpor discreta (a tela limpa pede pouco). E uma das duas: o torpor da flecha cair devagar, ou o dino atingido correr menos. A missão poderia dizer quantas flechas um Parassauro pede ("uns N tiros"). No ARK, a barra de torpor aparece ao mirar, e isso guia tudo. |
| N2 | bug provável | **atrapalha** | Dodô domado em "Seguir", colado em mim. Colha arbustos com [E]: duas vezes, o [E] abriu a tela do dodô, e o personagem ficou parado com a tela aberta. Os próximos [E] não fecharam a tela (o [E] fecha?). Numa delas, a sede foi a 0. | O [E] escolher o arbusto que está na mira, como já faz com o comedouro. A tela não deveria abrir por um [E] dado de lado. |
| N3 | confuso / balanceamento | **atrapalha** | Carne crua na mochila apodrece uma de cada vez (6 carnes → 1 carne podre a cada ~6 min de jogo). A carne podre também "estraga 1 a cada 6 min" e **some**. Perdi 3 carnes podres esperando o pilão. 24 flechas pediram ~18 min de jogo de espera. | O detalhe da carne podre dizer "some em X min" ou "vira nada". Ou a pilha toda apodrecer junto, ou um jeito de apodrecer mais rápido (a "Comida estragada" também diz que estraga, o que confunde). |
| N4 | confuso | atrapalha | Abra o Pilão com Carne podre e Planta venenosa na mochila: "Entrada 0/40", e mesmo assim "Moer 1" funciona e tira da mochila. A bancada exige pôr o material nela. | A mesma regra para todas as estações. Ou o pilão também usar só a "Entrada", ou o texto dizer que ele puxa da mochila. |
| N5 | bug provável / interface | **atrapalha** (risco de morte permanente) | Comedouro com 7 Vermelhonas, dodô domado em "Ficar" a 28 m dele. Cerca de 25 min de jogo depois: comedouro 0/8, e o dodô com "Comida: 0% · Com fome e sem comida na bolsa". Nenhum aviso no HUD. Não vi se o dodô comeu ou se as frutas estragaram. | Aviso discreto: "Dodô com fome". O texto do comedouro dizer até que distância os dinos vêm comer e se o "Ficar" impede. No ARK o cocho tem alcance claro e o dino avisa quando passa fome. |
| N6 | texto | detalhe | Tela do comedouro: o título é "Comedouro", e o texto diz "No cocho ela estraga 2x mais devagar" e "No cocho 0/8". | Um nome só. |
| N7 | interface | detalhe | O prompt "[E] Usar bancada rústica" só aparece a ~1 m. A 2,2 m, de frente, com qualquer inclinação da câmera, não aparece nada. O comedouro e o pilão respondem a 1,2–1,4 m. | O alcance do [E] na bancada igual ao das outras peças (~2 m). |
| N8 | texto / confuso | atrapalha | Galinheiro instalado: "[E] Galinheiro: abrir (Ovo de dodô 0/30)". A tela só tem "Ovo de dodô 0/30" e "Pegar tudo". Fiquei uns 15 min de jogo com a dodô ♀ perto e não houve nenhum ovo. | Uma linha de como funciona: o que o dodô precisa (perto? alimentado? casal?) e de quanto em quanto tempo põe. |
| N9 | interface | detalhe | Na bancada, durante a missão do machado, "» Machado" fica no topo. Depois ele vai para depois de "Panela". Isso quebra a navegação por posição. | Ordem fixa, como na mochila (r1 #18). O "»" só destaca. |
| N10 | interface | detalhe | Na mochila, "Comer" clicado 3 vezes em menos de 1 s só come 1 fruta, sem aviso. Com 0,6 s de intervalo, come todas. | Comer toda vez, ou mostrar que está mastigando (como o dodô mostra "está mastigando..."). |
| N11 | balanceamento | detalhe | Dodô desmaiado sem alimentar: o "Vai acordar!" aparece cerca de 4 s reais antes de ele acordar, com um desmaio de ~30 s. | Aviso mais cedo (uns 10 s), dando tempo de buscar a fruta na mochila. |
| N12 | balanceamento (decisão do autor) | detalhe | Morri com fome 57 e sede 32 e renasci no saco com 100/100/100. | Ok pela decisão do autor. Só registro o risco do r2 N7: com sede baixa e sem fruta, morrer é a saída mais barata. A sacolinha no local da morte ajuda a equilibrar ("Seus pertences ficaram no local da morte"). |
| N13 | texto | detalhe | A missão "Flechas de sono (4 de 4): faça as flechas na bancada" mostra "Madeira 1/1 · Narcótico 1/1" contando a mochila. "Saco de dormir: Fibra 0/6" contava só a mochila, com fibra na bancada. | "Ponha na bancada: Narcótico 1/1", contando o que está na bancada quando a receita é de bancada. |
| N14 | interface | detalhe | Com a tela do dodô aberta, pus Amarolas na bolsa. "Com fome e sem comida na bolsa" continuou na tela; a comida só subiu (0% → 47%) depois que fechei. | Atualizar o texto com a tela aberta. |

### Comparação com o ARK nesta rodada
- **Melhor que no ARK:** a doma do dodô ficou rápida e didática, com missão, prompt com nível, "está mastigando..." e "Vai acordar!". O prompt da carcaça explica a ferramenta, e o detalhe dos itens diz para que servem ("Usado para fazer: …"). A planície em montinhos faz o começo ser rápido.
- **Igual ao ARK:** a bancada com inventário próprio.
- **Falta, perto do ARK:** a barra de torpor ao mirar num selvagem. Sem ela, a flecha de sono vira tentativa e erro, e é o passo que trava a primeira montaria.

## Top 5 prioridades

1. **N1, Parassauro não desmaia com flecha de sono, e não há sinal de torpor:** 48 flechas e ~20 acertos sem nenhum desmaio. Travou a sela, o montar e a missão "Dome um Parasauro".
2. **N2, o [E] ao lado ainda abre a tela do dodô** e deixa o jogador parado, com a sede caindo.
3. **N5, o domado chega a 0% de comida sem aviso** perto de um comedouro que esvaziou. Com morte permanente, isso é perigoso.
4. **N3, a carne podre some e apodrece uma por vez:** a cadeia do narcótico fica lenta e perde material sem avisar.
5. **N4 e N13, regras de estação desencontradas:** o pilão puxa da mochila, e a bancada não. As missões contam a mochila para receitas de bancada.

## O que melhorou

- A doma do dodô deixou de ser loteria: 2 de 2 desmaios com 2 golpes, sem quase-mortes. O desmaio ficou mais longo e tem aviso.
- O [E] agora segue a mira na maior parte dos casos, e o dodô não prende mais o jogador.
- A vida regenera sozinha, e o renascer devolve fome e sede.
- Textos: Equipar, carne (6 min nos dois lugares), carcaça, couro e sementes.
- A bancada com inventário próprio é clara: "A bancada usa só o que está nela e guarda o que fabrica", com "Pôr 1 / metade / tudo / Quantidade…" e "Tirar 1 / tudo".
- Golpe na grama dá palha, e a planície em montes acelera o começo.

## Limites da API do bot (não são achados do jogo)

- **Teto de 80 rótulos no `ui`:** a lista da bancada mostra só ~6 nomes de receita. Para a sela, usei a posição do botão "Criar" (índice 8). Isso funcionou porque a ordem estava estável naquele momento (ver N9). A tela do dodô também cortou "Função" e o resto dos textos. O registro de eventos mostra só as 80 primeiras linhas (as mais antigas), então não li os avisos de sede recentes.
- **Botões sem foco:** a aba EVENTOS do chat, "Seguir", "Ficar" e os "+" dos atributos não respondem ao `click_ui`. Usei `whistle_stop_all` e `whistle_follow_all`. Os 9 pontos livres ficaram sem gastar.
- **`look` relativo, também no pitch:** a inclinação acumula. Montei um `pitchTo` absoluto a partir do `state`.
- **Mira do arco:** em headless não vejo a mira, então parte dos tiros pode ter errado por causa do script (dino fugindo, 9–17 m). Mesmo assim, 20 acertos confirmados pela queda de vida, sem desmaio.
- **`state` não mostra torpor** de selvagem nem a barra de doma. Só o `ai` (`FLEE`, `UNCONSCIOUS`).
- **Scripts longos que seguem apertando [E]** depois que uma tela abre explicam parte do tempo parado no N2. Mesmo assim, o jogo abriu a tela do dino com um [E] dado de lado.
- **Tempo:** `wait` e `move` contam tempo real. Os tempos de jogo citados são estimativas (≈2× o real).
