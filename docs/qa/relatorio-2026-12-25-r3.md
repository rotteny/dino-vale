# Relatório de QA, rodada 3: Dante, veterano do ARK (25/12/2026)

Persona: `docs/qa/persona-veterano-ark.md`. Memória: `relatorio-2026-12-25.md` (rodada 1) e `relatorio-2026-12-25-r2.md` (rodada 2).
Versão testada: junção 249 (branch `qa/veterano-ark-3`), mundo novo.
Ambiente: Godot 4.8 em headless, `--time-scale 2`, API do bot (`tools/bot`), save isolado em `.qa/` (fora do git). Sem janela, sem prints.
Tamanho: cerca de 155 chamadas, perto de 60 minutos de jogo. Nenhuma morte. Sessão encerrada (relatório final).

## Diário do Dante

> Desta vez o começo foi limpo. Madeira, pedra e fibra no chão, picareta, e a missão seguinte já avisa: "Não há rio: fruta mata a sede (laranja mais)". Finalmente! A fruta, no detalhe, agora diz "Você come: repõe 6 de fome e 8 de sede". Os Comps ficaram no canto deles, uns 50 m a leste, a partida inteira. Não chegaram perto de mim nenhuma vez.
>
> Montei a base a uns 20 m do início, longe dos Comps: 2 pisos, bancada, 2 paredes, porta, 2 tetos e o saco de dormir ("Você vai renascer aqui."). É a primeira base com teto nas três rodadas. As mensagens de instalação ajudam muito: "Você está no lugar: afaste-se um pouco", "Precisa de piso ao lado", "Falta apoio: o teto precisa de parede ou coluna a no máximo 1 célula". No ARK eu ia na tentativa e erro com o fantasma verde e vermelho; aqui o jogo explica.
>
> Depois do saco, a missão: "Desmaie um dodô com o porrete. Depois dê vermelhonas a ele. Nível alto pede mais." O porrete apareceu logo depois da picareta. O primeiro dodô (nv 8, vida cheia) caiu em 3 golpes certos, com 13 de 27,5 de vida. Apareceu o painel "Doma · Torpor · Eficiência: 100% (nv 8 vira 12) · Narcótico ×0" e o prompt "[E] Alimentar Dodô ♀ nv 8 (Vermelhona)". Dei uma fruta, ele mastigou… e acordou 3 segundos depois. Perdi a doma.
>
> Aí começou o sofrimento. Depois do primeiro golpe, o dodô foge a 3–6 m de mim, e correndo eu não alcanço. O torpor cai enquanto ele corre. Persegui um dodô por quase 10 minutos e fiquei com sede 10. Dois dodôs ficaram com 8,8 e 3,9 de vida sem desmaiar; mais um golpe e eles morreriam. Só na quarta tentativa deu certo: 3 golpes seguidos, desmaio, 3 vermelhonas, e "Dodô ♂ nv 7" me seguindo. A tela dele é ótima: "Função: pôr ovos no galinheiro", estrelas por atributo, "Vínculo: Arisco (0/100)".
>
> O dodô domado virou o meu novo problema. Ele anda colado em mim e rouba o [E] de tudo: da grama (abriu a tela dele sem eu querer e me deixou parado), do comedouro que eu acabei de instalar e de frente para mim. No fim, fiquei preso entre ele, uma árvore e o comedouro.
>
> A missão seguinte é ótima: "Flechas de sono (1 de 4): faça um arco", depois o pilão, e depois "moa Carne podre e Planta venenosa. Carne crua na mochila apodrece em uns 10 min". Matei um dodô com o machado. O próprio machado tirou 3 carnes e 2 couros, e a carcaça sumiu. A carne apodreceu, o pilão moeu ("Pilão: moendo Narcótico (16 s)") e a bancada fez 8 flechas de sono. Só que fui atrás de um Parassauro, fiquei travado a 50 m, e 3 flechas não acertaram. A sela do Parassauro não consegui fabricar (ver limites da API). A sessão acabou sem montaria.

## Progresso atingido

| Etapa | Situação |
|---|---|
| Mundo novo → picareta → vermelhona | ✅ sem mortes, sem Comps |
| Piso, bancada, machado, porrete | ✅ |
| Paredes, porta, teto, saco de dormir | ✅ **primeira vez**: 2 pisos, 2 paredes, 1 porta, 2 tetos, saco de dormir em (-22, 10) |
| Comedouro | ✅ instalado; ❌ não consegui encher (o dodô rouba o prompt, N2) |
| Doma do dodô com porrete | ✅ dodô nv 5 → 7 com 3 vermelhonas, na **4ª tentativa** (2 dodôs quase mortos, 1 acordou depois da 1ª fruta) |
| Arco, pilão, narcótico, flechas de sono | ✅ 2 narcóticos → 8 flechas de sono |
| Flecha de sono num dino maior | ❌ fiquei travado a 50 m do Parassauro; 3 tiros sem acerto |
| Sela, montar | ❌ a receita da sela não apareceu para o bot (limite da API) |
| Ovos e criação | ❌ o ovo de dodô selvagem diz "Não choca"; não fiz galinheiro |
| Morte e renascimento | não houve morte |

É a rodada que mais avançou: base completa, primeira doma pelo método novo e toda a cadeia do narcótico. O tempo perdido foi na perseguição do dodô.

## Rodadas anteriores → agora

| # | Achado | Agora | Observação |
|---|---|---|---|
| r2 N1 | Comps em ciclo de morte no início | **melhorou** | O bando (4 Comps) ficou a cerca de 50 m a leste do início a partida inteira e não veio ao campo inicial. Não provoquei os Comps, então a perseguição longa não foi testada. |
| r2 N1 | "Lugar aleatório" sempre no início | não testado | Não morri. |
| r2 N1 | Soco sem dano no Comp | não testado | Evitei os Comps de propósito. |
| r1 #1 / r2 N4 | Sede sem aviso | **resolvido (30)** | Missão: "Não há rio: fruta mata a sede (laranja mais)". Com sede 30: "Com sede: coma frutas (laranja mata mais) ou use um poço". Os avisos em 10 e 0 não foram lidos: as frutas me salvaram antes, ou o script não estava olhando (limite). |
| r2 N4 | Fruta fala só de dino | **resolvido** | "Você come: repõe 6 de fome e 8 de sede" / "Alimento: repõe 8 de fome de um dino". |
| — | Avisos no registro | **existe** | O chat tem um registro com hora e abas TODOS/CHAT/EVENTOS ("13:31 Apodreceu: 1 Amarola"). Pela API só li os 80 primeiros itens, então não confirmei se o aviso de sede entra nele. |
| r2 N2 | Vida não regenera / nada diz como curar | não testado | Fiquei com 100 de vida a partida toda. |
| r2 N8 | Prompt [E] durante a instalação | **resolvido** | Instalando o piso ao lado do arbusto, o HUD só mostra a dica de instalação. O "[E] Colher arbusto" volta quando a instalação acaba. |
| r2 N9 | "Tem alguém no lugar" | **resolvido** | "Você está no lugar: afaste-se um pouco". |
| r2 N10 | Prompt da carcaça | **melhorou** | O detalhe do machado explica: "2 Couro e 1 do resto por golpe (carcaça)". Golpeando com o machado, ganhei 3 carnes e 2 couros, e a carcaça sumiu. Não vi o prompt da carcaça. |
| r2 N3 | Porrete matava dodô de vida cheia | **resolvido** (com ressalva) | O dodô nv 8 de vida cheia desmaiou em 3 golpes certos com 13/27,5 de vida, e os nv 6 e nv 5 também. Ressalva: só se os 3 golpes vierem em sequência. Se ele fugir, o torpor cai e ele morre antes (N1). |
| r2 N3 | Sem barra de torpor | **melhorou** | No desmaio aparece "Doma · Torpor · Eficiência · Narcótico ×0". Antes do desmaio não li nenhum rótulo de torpor (se houver uma barra só gráfica, a API não vê). |
| r2 N3 | Dica "Desmaie com o porrete" | **resolvido** | Pela missão: "Desmaie um dodô com o porrete. Depois dê vermelhonas a ele. Nível alto pede mais." |
| r2 N11 | Missão porrete → vermelhonas | **resolvido** | Vem depois do saco de dormir e é seguida por comedouro → flechas de sono (4 passos). Uma trilha muito boa. |
| r2 N3 | Porrete no fim da lista | **resolvido** | Logo depois da picareta, em Ferramentas. |
| r2 N5 | Pedras soltas longe do início | **melhorou** (parcial) | 8 pedras soltas num raio de 40 m em (-31, -20). Não procurei pedras longe do início nesta rodada. |
| r1 #21 | Palha: 1 a cada 2 toques | **mudou** | Cada [E] dá 1 palha, mas existe uma espera: 4 toques rápidos dão 1 palha, e 3 toques com 1,2 s de intervalo dão 3. O toque perdido não dá nenhum sinal (N6). |
| r1 #22 | Dodô seguidor bloqueando | **continua e piorou** | Agora ele também rouba o [E] (N2). |
| r1 #17 | Botões do pilão | **resolvido** | "Moer 1", "Pegar tudo", a receita com os ingredientes e o tempo ("moendo Narcótico (16 s)"). |
| r1 #12/#13 | Domado com fome, aptidão, vínculo | **melhorou** | A tela mostra função, estrelas, "Vínculo: Arisco (0/100)" e "Treino 0/32". O domado nasce com "Comida: 50%" e caiu para 32% em uns 10 min de jogo. Dar 1 Lilosa pela bolsa subiu para 39% na hora. |
| r1 #15 | "Material de criação" | **continua** | O couro ainda diz só "Material de criação.". |

**Conta (21 linhas):** **9 resolvidos**, **5 melhoraram**, **1 mudou** (palha), **2 continuam** (#15 e #22, que piorou), **1 só confirmado** (o registro existe) e **3 não testados** (lugar aleatório, soco no Comp, vida e cura).

## Achados novos

| # | Tipo | Gravidade | Onde e como reproduzir | Esperado (e comparação com o ARK) |
|---|---|---|---|---|
| N1 | balanceamento | **bloqueia** (a doma vira loteria) | Bata com o porrete num dodô selvagem. Depois do 1º golpe ele foge e fica a 3–6 m do jogador, mesmo correndo. Em 2 das 4 tentativas, só 1 a 2 golpes acertaram em 4 min de perseguição, e o dodô voltou à vida cheia correndo. Quando os golpes têm uns 20 s entre si, o torpor zera: um dodô nv 8 chegou a 8,8/27,3 e outro nv 6 a 3,9/27,9 de vida sem desmaiar. O próximo golpe (5 de dano) mataria. Além disso, o desmaio é curto: o dodô nv 6 ficou desmaiado uns 22 s de jogo e acordou sem ninguém alimentar. O nv 8 acordou 3 s depois da 1ª fruta. Não há aviso de "vai acordar". | O dodô fugir mais devagar que o jogador correndo (é um dodô), ou o torpor demorar a cair nos primeiros segundos. O desmaio durar o bastante para chegar perto e dar as frutas, com um aviso antes de acordar. No ARK, o dodô quase não foge e o torpor cai devagar. O risco que o autor já apontou se confirma: quem erra golpes mata o dodô. |
| N2 | interface / bug provável | **atrapalha** (quase bloqueia o comedouro) | Com o dodô domado seguindo, olhe para o comedouro a 1,5 m, de frente (o dodô está a 1 m, 50° ao lado): o prompt é "[E] Dodô ♂ nv 7: abrir". Colhendo grama, o [E] abriu a tela do dodô, e o movimento ficou travado até eu fechar a tela. Com "Ficar" (assobio), ele parou colado em mim. No fim fiquei preso entre dodô, árvore e comedouro. | O [E] escolher o que está no centro da mira, e não o dino mais perto. O seguidor manter 2–3 m de distância e não fechar o caminho. No ARK o seguidor também atrapalha, mas o prompt segue a mira. |
| N3 | confuso / texto | atrapalha | Ao alimentar o dodô desmaiado, a "Eficiência" cai a cada fruta: 100% → 97% → 94%, e "nv 5 vira 8" passa para "nv 5 vira 7". Nada diz por que comer reduz a eficiência. | Explicar a causa em uma linha: o tempo, o dano ou a fruta errada. No ARK quem derruba a eficiência é o dano no dino; aqui parece ser outra regra, e o jogador precisa saber qual. |
| N4 | texto | detalhe | A missão diz "Carne crua na mochila apodrece em uns 10 min". O detalhe da carne diz "Estraga 1 a cada 6 min (a próxima em 3 min)", e a primeira apodreceu em cerca de 3 min. | Usar o mesmo número nos dois textos ("a primeira em poucos minutos"). |
| N5 | balanceamento | atrapalha | A sede caiu de 37 para 16 em cerca de 8 min de jogo, perseguindo um dodô. Isso é cerca de 2,6 por minuto, e cada fruta dá +8. Comi 15 frutas na partida e cheguei duas vezes a sede 10–12. | A sede cair mais devagar no começo, ou as frutas darem mais sede. O aviso agora existe, mas o ritmo ainda manda na partida. |
| N6 | interface | detalhe | Na grama alta, os toques de [E] que vêm rápido demais não dão nada e não mostram sinal nenhum (4 toques → 1 palha). | Um pequeno som ou animação de "colhendo", ou guardar o toque para quando a espera acabar. |
| N7 | texto | detalhe | O aviso de sede diz "ou use um poço", mas não vi receita de Poço nas listas a que cheguei. | Se o poço já existe, dizer onde se faz; se não existe, tirar do aviso. (A API corta as listas, ver limites.) |
| N8 | confuso | detalhe | A missão do comedouro ("Instale um comedouro com frutas: seu dino come dali (E)") passou para a do arco sem eu pôr fruta no comedouro. Eu só tinha instalado o comedouro e posto 1 Lilosa na bolsa do dodô. | A missão concluir quando houver fruta no comedouro, ou o texto dizer só "instale". |
| N9 | interface | detalhe | Em cima do ovo de dodô havia esterco, e o [E] pegava o esterco primeiro ("[E] Pegar Esterco x1"). | Prioridade para o ovo, ou os dois itens com prompts separados. O texto do ovo selvagem ("Não choca") está claro. |
| N10 | confuso | detalhe | O detalhe do porrete e do machado diz "Equipe pela barra rápida", mas a ferramenta feita não vai para a barra sozinha: é preciso clicar em "Equipar" na mochila (aí ela entra na barra). | "Clique em Equipar para pôr na barra rápida", ou pôr a primeira ferramenta direto na barra. |

### Comparação com o ARK nesta rodada
- **Melhor que no ARK:** a trilha de missões que ensina a doma e o narcótico passo a passo ("Flechas de sono (3 de 4)…"), as mensagens de instalação que dizem por que não dá, o pilão com o tempo restante, a tela do dino com a função escrita e o aviso de sede com a solução.
- **Falta, perto do ARK:** o desmaio ser estável o bastante para domar com calma e o prompt seguir a mira. Hoje o veterano aprende rápido o que fazer, mas a execução da doma ainda depende de sorte.

## Top 5 prioridades

1. **N1, dodô que foge, torpor que zera e desmaio curto:** a doma pelo porrete deu certo em 1 de 4 tentativas; 2 dodôs quase morreram. É o primeiro dino do jogo, e ali ele deveria ser fácil.
2. **N2, o dodô domado rouba o [E] e prende o jogador:** impediu encher o comedouro e travou o movimento sem aviso.
3. **N5, ritmo da sede:** o aviso resolveu a surpresa, mas a sede ainda dita a partida (15 frutas em 1 hora).
4. **N3, eficiência que cai sem explicação** durante a alimentação.
5. **N4 e N7, textos que se contradizem ou apontam para o que não existe** (10 min × 6 min; "use um poço").

## O que melhorou

- Dos achados das rodadas anteriores, 9 foram resolvidos e 5 melhoraram. O porrete agora desmaia o dodô antes de matar, desde que os golpes venham seguidos. A missão ensina a doma, e a receita está no lugar certo.
- A sede deixou de ser silenciosa (missão, detalhe da fruta e aviso em 30).
- Os Comps ficaram no território deles, e o início ficou seguro: zero mortes, contra 5 na rodada 2.
- A construção ficou clara e permitiu a primeira base com teto, porta e saco de dormir.
- A cadeia completa arco → pilão → carne podre → narcótico → flecha de sono é guiada pela missão, sem precisar adivinhar nada.

## Limites da API do bot (não são achados do jogo)

- **`ui` devolve no máximo 80 rótulos:** a lista de receitas da bancada parou em "Sela de combate de Trike", e não achei a do Parassauro. O registro do chat mostra só os 80 primeiros (os mais antigos), então não li os avisos recentes. O filtro "Posso fazer agora" ajudou na mochila; na bancada não achei filtro.
- **Botões com `focusable: false` não respondem ao `click_ui`:** "Ficar" e "Seguir" na tela do dino (e os "+" dos atributos, como na rodada 2). Usei a ação de assobio `whistle_stop_all`.
- **Perseguição com latência:** cada ciclo (estado → girar → andar → golpe) leva de 0,5 a 1 s real. Isso piora a perseguição do dodô em fuga (N1). Com movimento contínuo (`press`), os 3 golpes saíram em 5 s. A distância de 3–6 m na fuga e o desmaio curto foram medidos pelo `state`, mas é possível que um jogador de teclado alcance o dodô mais vezes.
- **Mira do arco:** em headless não dá para ver a mira nem se a flecha passou perto. Os 3 tiros foram a cerca de 50 m (fiquei travado e não consegui chegar mais perto), então o teste da flecha de sono num dino grande ficou sem conclusão.
- **`state` não mostra torpor nem progresso da doma** (só o `ai` = `UNCONSCIOUS`). O painel da doma aparece como rótulos ("Doma", "Torpor", "Eficiência"), mas sem número.
- **`look` em graus relativos, sem rumo absoluto:** montei a navegação por coordenadas a partir do `yaw` do `state`, e o sinal do giro é o inverso do que a primeira calibragem sugeria.
- Sem texto 3D, sem arrastar e sem screenshot em headless.
