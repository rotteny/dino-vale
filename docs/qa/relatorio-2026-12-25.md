# Relatório de QA: Dante, veterano do ARK (25/12/2026)

Persona: `docs/qa/persona-veterano-ark.md`. Versão testada: junção 239 (branch `qa/veterano-ark-1`).
Ambiente: Godot 4.8 pela API do bot (`tools/bot`), save isolado em `.qa/`. A maior parte em headless com `--time-scale 4`. Um trecho curto rodou com janela a 1,5x, a pedido do autor, e rendeu 6 prints locais em `.qa/prints/` (fora do git).
Tamanho: cerca de 150 chamadas, mais ou menos 1 hora de jogo. Sessão encerrada (relatório final, não parcial).

## Diário do Dante

> Entrei sem nome: o campo ficou vazio e virei "Jogador". Logo de cara, a missão no canto já me disse o que fazer: "Faça uma picareta na mochila (Tab)". Coisa que o ARK nunca fez por mim. Peguei madeira e pedra do chão, fibra dos arbustos e fiz a picareta. A mochila é bonita e clara: mostra o que tenho e o que falta (em vermelho) e o peso de cada pilha. Gostei muito.
>
> Depois veio "coma uma vermelhona". Os arbustos dão Vermelhona, Lilosa e Amarola. Como veterano, achei que a Lilosa seria o narcótico, mas as três têm o mesmo efeito. Em seguida a missão pediu um piso de palha. Palha sai de [E] na grama alta, e precisei apertar bastante.
>
> Aí veio o primeiro susto: a sede despenca, e eu não achei água em lugar nenhum. Corri uns 200 m para dois lados e só achei laranjeiras. Laranja mata a sede, mas ninguém me contou isso. Montei o primeiro piso no meio das laranjeiras, que é o que eu faria no ARK (base perto da água, aqui perto da "água"). Mas ali não tinha madeira solta nem grama, e a picareta não corta árvore. Fiquei preso sem poder fazer a bancada.
>
> Voltei para o começo e passei perto de um ninho de Deinonychus. Morri em 2 segundos, sem aviso nenhum. A tela de morte é boa: deixei uma sacola e pude renascer num lugar aleatório, que me jogou de volta no campo inicial.
>
> Segunda tentativa, agora como veterano de verdade. Base no campo inicial (motivos abaixo): 2 pisos, bancada, pilão e saco de dormir. Fiz o machado. Ele foi parar dentro da bancada, e eu levei um tempo para descobrir. Tentei domar dodô dando fruta: apertar E não faz nada, só segurando. E como os dodôs andam colados, domei o de nível 1 sem querer, em vez do de nível 6. Matei outro dodô, deixei a carne apodrecer, moí narcótico no pilão e fiz flechas de sono. O arco já usa a flecha sozinho, o que é ótimo. Errei as 3 flechas num dodô, e o jogo não me mostra torpor nenhum. Terminei com o dodô domado me seguindo, mas com fome (10%), porque ele não come o que coloquei na bolsa dele.

## Progresso atingido

| Etapa | Situação |
|---|---|
| Menu → mundo novo → primeiras missões | ✅ picareta, comer, piso, bancada, machado, saco de dormir |
| Abrigo/base | ✅ 2 pisos de palha, bancada rústica, pilão, saco de dormir (sem paredes nem teto) |
| Morte e renascimento | ✅ morte para 3 Deinonychus num ninho; renasci em lugar aleatório |
| Primeira doma | ✅ dodô nv 1, domado com Vermelhona (doma passiva) |
| Flecha do sono | ✅ fabricada (carne podre + planta venenosa → narcótico → flecha); ❌ não acertei nenhum disparo |
| Tela do dino, bolsa, ordens | ✅ aberta, berry posta na bolsa; ordens Seguir/Ficar/Comportamento vistas |
| Montaria | ❌ não chegou (dodô não é montável; não domei outro) |
| Comedouro (próxima missão) | ❌ faltou palha; o dodô ficou com fome |

**Por que escolhi esta base.** Fica no campo inicial, perto de (-20, 10). É plana e tem de tudo a menos de 40 m: madeira solta, rochas, grama alta e arbustos. Os vizinhos são Trikes e dodôs (passivos), e o morro a oeste serve de muralha natural. O ninho de Deinonychus fica a uns 100 m a leste, então dá para evitar. O ponto fraco é que não tem água: a sede vem das frutas. No ARK eu iria para a beira de um rio, mas aqui não achei nenhum.

## Achados

Gravidade: **bloqueia**, **atrapalha** ou **detalhe**.

| # | Tipo | Gravidade | Onde e como reproduzir | Esperado (e comparação com o ARK) |
|---|---|---|---|---|
| 1 | confuso / balanceamento | atrapalha (quase bloqueia) | Começar e seguir as missões. A sede cai cerca de 1,5x mais rápido que a fome e chega a 8–14 em poucos minutos de jogo. Não achei água num raio de ~200 m em duas direções e nada diz como beber. Só frutas recuperam (Vermelhona +8, Laranja ~+14). | Logo no começo, uma missão ou dica: "Sem água? Frutas matam a sede (laranja mata mais)". Ou então uma fonte de água perto do início. No ARK a primeira lição é achar água; aqui ninguém diz que não tem. |
| 2 | bug / interface | atrapalha | Ninho de Deinonychus perto de (90, -20): passei a ~12 m do ninho e morri de 100 para 0 de vida em ~2 s, sem rugido, aviso nem mudança de música. | Um aviso antes do ataque (rosnado, postura, ícone de perigo perto do ninho) e um dano que dê tempo de fugir. No ARK, raptor também mata rápido, mas dá para ouvir. |
| 3 | confuso / texto | atrapalha | Picareta equipada, golpe numa árvore: nada acontece (sem madeira, sem mensagem). Até ter o machado, madeira só sai do chão. | Uma mensagem como "A picareta não tira madeira; faça um machado (bancada rústica)". No ARK a picareta tira madeira, então o veterano tenta isso primeiro. |
| 4 | balanceamento | bloqueia (em certas regiões) | Montar o primeiro piso no bosque de laranjeiras (~155, 130). Num raio de 150 m não há madeira solta nem grama alta. Sem machado não se corta árvore, e o machado pede bancada (8 madeiras). Fiquei sem saída sem voltar ao início. | Ter um jeito básico de tirar madeira da árvore (à mão ou com a picareta, rendendo pouco), ou madeira solta em todas as regiões. |
| 5 | confuso / interface | atrapalha | Bancada rústica → Criar Machado. O aviso diz "Criado: Machado x1", mas o machado vai para o baú da bancada ("Na bancada 1/16"), não para a mochila. | O item feito ir para a mochila (com a bancada só como reserva se a mochila estiver cheia), ou um aviso "Machado ficou na bancada". |
| 6 | sugestão (pedido do autor) | atrapalha | Com 2 Pisos de palha na mochila: Instalar → clicar. O modo de instalação fecha depois do primeiro, e é preciso abrir o Tab de novo para o segundo. | Seguir instalando a próxima cópia até acabar ou até apertar Esc. |
| 7 | texto / interface | detalhe | Avisos que ficam velhos: "Piso de palha criado(a): clique em Instalar" continua na tela depois de instalado; "Só pode ser instalado sobre uma fundação (piso)" continua depois que a bancada foi instalada; "+1 Picareta" fica por minutos. | O aviso some quando a ação acontece, e o erro some quando a instalação dá certo. |
| 8 | texto | detalhe | "Piso de palha criado(a)", "1 Lilosa apodreceram", "mata 8 de fome", "repõe 6 de fome; Repõe 8 de sede" (maiúscula no meio da frase). | Concordância por item ("Piso de palha criado", "1 Lilosa apodreceu"), um verbo só ("repõe 8 de fome") e minúscula depois do ponto e vírgula. |
| 9 | texto | detalhe | Instalação: o piso diz "Clique: instalar"; a bancada diz "Clique: colocar". Cancelar só aparece como "Direito: cancelar". | Um verbo só, e Esc listado como cancelar. |
| 10 | confuso / texto | atrapalha | Dodô selvagem, prompt "[E] Alimentar Dodô (Vermelhona)": apertar E não faz nada e não aparece mensagem. Só funciona segurando E (~1,5 s). | O prompt dizer "Segure [E]" ou mostrar uma barra de progresso. |
| 11 | interface | atrapalha | Dodôs andam juntos e o prompt não mostra o nível: alimentei o de nv 1 achando que era o de nv 6. Quando há um ovo no chão, o [E] pega o ovo em vez de alimentar. | O prompt mostrar "Dodô ♀ nv 6" e dar prioridade a alimentar quando tenho comida. No ARK a mira mostra o nível de quem está na frente. |
| 12 | bug provável / confuso | atrapalha | Dodô domado com 1 Vermelhona na bolsa: a comida dele caiu de 42% para 10% e ele não comeu da bolsa. A dica do comedouro só aparece missões depois. Morte é permanente. | Comer da própria bolsa quando está com fome, ou a tela do dino dizer "Come só do comedouro" e avisar quando a comida estiver baixa. No ARK o dino come do inventário. |
| 13 | texto | detalhe | Tela do dodô: "Aptidão: -" com ★★★★☆ Ótimo; "Vínculo: Arisco (0/100)"; "Treino 0/38 0/80 XP"; dodô já vem como "Defensor". Nada explica o que é aptidão nem qual é a função do dodô. | Uma linha "Função: …" e uma dica ao passar o mouse em Aptidão, Vínculo e Treino. |
| 14 | confuso | detalhe | As frutas apodrecem e viram "Comida estragada", mas o narcótico pede "Carne podre", que é outro item. Achei que a comida estragada servia. | Deixar claro no detalhe de "Comida estragada" para que ela serve (ou para que não serve). |
| 15 | texto | detalhe | Semente de batata, semente de milho e ovo de dodô dizem só "Material de criação". | Dizer o uso: "Plante na horta", "Choque na chocadeira / cozinhe". |
| 16 | texto | detalhe | Detalhe do Arco: "Escolha a munição apertando o número da flecha". As flechas não estão na barra rápida, e o HUD já mostra "Munição: Flecha de sono x8" sozinho. | Explicar o comportamento real: "Usa a primeira flecha da mochila; troque com …". |
| 17 | interface | detalhe | Pilão: os botões de cada receita são "Narcótico x2" e um "x1" desabilitado, sem dizer o que o "x1" faz. | Rótulos "Moer 1" e "Moer tudo" (ou um texto ao passar o mouse). |
| 18 | interface | detalhe | A lista "Criar" muda de ordem conforme a missão (o item com "»" vai para o topo). Cliquei no primeiro "Criar" achando que era a picareta e fiz um Arco. | Manter a ordem fixa e só destacar o item da missão. |
| 19 | interface | detalhe | Item equipado (picareta) pula para o último espaço da mochila com um selo "E". | Ficar onde estava ou na faixa de equipamento. |
| 20 | interface | detalhe | Os "Pontos livres" se acumulam (cheguei a 3) e só aparecem dentro do Tab. | Um sinal discreto no HUD quando houver ponto para gastar (respeitando a tela limpa). |
| 21 | balanceamento | detalhe | Grama alta: rendeu cerca de 1 palha a cada 2 toques de E. O primeiro piso + bancada pedem 14 palhas, e são muitos toques. (Pode ser em parte o ritmo da API.) | Toque = 1 palha, ou segurar E para colher a moita inteira. |
| 22 | bug provável | detalhe | Com o dodô seguindo colado, não consegui andar até a bancada; precisei dar um passo de lado. | Dino pequeno seguidor abrir caminho ou não bloquear o dono. |
| 23 | sugestão | detalhe | A lista de receitas mostra tudo desde o início (selas de Carno, Nychus, etc.). Ótimo para planejar (melhor que os engramas do ARK), mas a lista é longa. | Um filtro "Posso fazer agora". |
| 24 | interface | detalhe | Comer de uma pilha que acaba: o foco pula para o próximo item, e o botão "Comer" passa a comer outra coisa. Parece que comi uma Lilosa sem querer. | Depois que a pilha acaba, nada fica selecionado. |

### O que achei melhor que no ARK
- A cadeia de missões no canto (picareta → comer → piso → bancada → machado → saco → comedouro) ensina na hora certa, e mostra o que falta na própria missão.
- As receitas mostram "tenho/preciso" e destacam em vermelho o que falta.
- O arco escolhe a munição sozinho.
- A tela de morte é clara: sacola no local, renascer no saco de dormir ou num lugar aleatório.
- O detalhe da ferramenta diz quanto ela rende de cada recurso.

## Top 5 prioridades

1. **Sede sem água e sem dica (#1)**: o jogador novo quase morre de sede sem saber que fruta é a "água".
2. **Madeira antes do machado (#3, #4)**: a picareta não corta árvore e não avisa; numa região sem madeira solta, o jogador fica preso.
3. **Ninho de Deinonychus mata sem aviso (#2)**: a morte em 2 s sem sinal é frustrante logo na primeira hora.
4. **Doma por comida pouco clara (#10, #11)**: "Segure [E]", nível no prompt e prioridade alimentar > pegar ovo.
5. **Dino domado passando fome (#12)** e **item feito que some na bancada (#5)**: os dois levam a perda (dino morre de vez) ou a confusão.

## Contagem por tipo

Achados com dois tipos foram contados pelo primeiro.

| Tipo | Qtd | Achados |
|---|---|---|
| bug (incluindo os prováveis) | 3 | #2, #12, #22 |
| confuso | 5 | #1, #3, #5, #10, #14 |
| texto | 6 | #7, #8, #9, #13, #15, #16 |
| interface | 6 | #11, #17, #18, #19, #20, #24 |
| balanceamento | 2 | #4, #21 |
| sugestão | 2 | #6, #23 |
| **Total** | **24** | |

## Limites da API do bot (não são achados do jogo)

- **Sem texto:** não dá para digitar no campo "Seu nome" (o personagem ficou "Jogador").
- **Sem arrastar:** só funcionou porque as telas têm os botões "Pôr tudo", "Tirar tudo" e "Pegar tudo".
- **`click_ui` por texto pega o primeiro botão com aquele texto**, mesmo desabilitado. Com dezenas de "Criar", foi preciso usar o caminho do nó, que muda a cada abertura (`@Button@1906`…).
- **Os espaços da mochila não têm o nome do item** (só "4 | 2kg"): foi preciso clicar espaço por espaço para ler o detalhe.
- **`state` não mostra torpor nem progresso de doma** (só na tela), nem o que está na mira. Não deu para saber se as flechas de sono erraram por mira ou por alcance. Também não há altura do alvo para ajustar o pitch.
- **Água (se existir) não aparece em `nearby`**. Não dá para afirmar que não existe água no mapa, só que não achei.
- **`look` é relativo** e não há "ir até x, z". A navegação foi por alvo de `nearby`, sem desviar de obstáculos (árvore e dino bloqueiam).
- **`wait` e `move` contam tempo real**: com `--time-scale 4` a fome e a sede correm 4x durante as esperas. Isso pesou no achado #1, então os números de sede devem ser lidos em tempo de jogo.
- **`screenshot` só com janela**: os prints em `.qa/prints/` são do trecho com janela.
- **Toque rápido de E** (`tap`, 3 frames) às vezes não conta. Parte do achado #21 pode ser isso.
