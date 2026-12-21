# Guia de UI — Dino Vale

Base: `assets/ui/menu/key_art.png` (1672x941). Para o `SORA`. Tudo em `StyleBoxFlat` e código, sem textura nova por enquanto. Valores de tamanho são para viewport de 1920x1080; escale por `content_scale_factor` (inteiro quando der).

## 1. Paleta (tirada da arte-chave)

| Nome | Hex | Papel |
|---|---|---|
| Pedra clara | `#C9AE8A` | Borda de painel, texto de título, face do botão em hover |
| Pedra sombra | `#4A4540` | Fundo de botão normal, slot, borda interna |
| Musgo | `#7F9A3A` | Borda de botão (detalhe), barra de vigor, foco |
| Mata escura | `#14211A` | Fundo de painel (com alfa), fundo de barra, vinheta |
| Céu | `#5C6F8C` | Aba ativa, tooltip (borda), informação |
| Pôr do sol | `#E8825A` | Brilho, botão pressionado (borda), aviso |
| Madeira | `#7A5233` | Moldura de barra e de slot selecionado, divisores |
| Texto claro | `#EFE6D2` | Corpo de texto |
| Destaque dourado | `#F2C75C` | Hover, item selecionado, título de seção |
| Perigo | `#C8483C` | Barra de vida baixa, botão Sair/Apagar, erro |

Estados do botão: normal = fundo `#4A4540`, borda `#C9AE8A`; hover = fundo `#5E564D`, borda `#F2C75C`; pressionado = fundo `#2F2B28`, borda `#E8825A`; desabilitado = fundo `#2A2826` a 70%, texto `#EFE6D2` a 40%.
HUD continua translúcido: painel de jogo = `#14211A` com alfa 0.40 (como hoje `0.07,0.08,0.09,0.4`, só mudando o tom para o verde). Painéis de tela cheia (menu, pausa, inventário aberto) usam alfa 0.85. Texto sobre fundo translúcido sempre com contorno preto de 3 px.

## 2. Tipografia (o download fica com o autor)

- **Título: Cinzel** (peso Bold/Black). Capitais romanas "gravadas", lembram inscrição em pedra e combinam com o logo lascado. OFL 1.1. https://fonts.google.com/specimen/Cinzel . Cobre acentos latinos, inclusive pt-BR.
- **Texto: Source Sans 3** (Regular e SemiBold). Legível em tamanho pequeno, acentos completos. OFL 1.1. https://fonts.google.com/specimen/Source+Sans+3
- Guardar em `assets/ui/fonts/` e registrar em `CREDITS.md` (autor, fonte, licença OFL, uso). Cada fonte vem com o arquivo `OFL.txt`; copie junto.
- Tamanhos (a 1080p): título de tela 64 (Cinzel Black), título de painel 32 (Cinzel Bold), botão 28 (Cinzel Bold, caixa alta, espaçamento +2), corpo 20 (Source Sans 3), pequeno 15 (mínimo legível; HUD, tooltip, dica).
- No `Theme`, `default_font` = Source Sans 3; Cinzel entra por `theme_type_variation` (`TitleLabel`, `MenuButton`).

## 3. Componentes

**Botão: placa de pedra facetada com borda de musgo.** Justificativa: o logo e toda a arte são pedra lascada; a madeira amarrada já aparece na base e deve ficar para o HUD de construção, assim os dois materiais não competem. Pedra também lê melhor sobre mata escura.
- `StyleBoxFlat`: `corner_detail = 1`, `corner_radius_*` = 0 (cantos retos) e chanfro falso: use `skew` (Godot 4.x `StyleBoxFlat.skew = Vector2(0.12, 0)`) para a placa ficar levemente inclinada, como lasca. Sem `skew` disponível no build, mantenha reto e use borda assimétrica.
- Borda: 2 px em volta, 4 px embaixo (lateral de pedra), `border_color` da paleta. `StyleBoxFlat` tem uma cor de borda só, então o musgo vira uma faixa `ColorRect` de 4 px (`#7F9A3A`) no topo da placa, ou polígonos no `_draw` nos cantos. Versão simples: borda de musgo só no foco.
- `shadow_color` `#00000099`, `shadow_size` 6, `shadow_offset` (0, 3).
- Margens internas 28 x 12; altura mínima 56 px; largura 320 no menu.
- Hover/pressionado: troca de cor (acima) e `translate` de 2 px para baixo ao pressionar (afunda a pedra). Tween de 0.08 s.

**Painel:** `StyleBoxFlat`, fundo mata escura (alfa conforme uso), borda 3 px pedra clara, cantos 2 px (quase retos), `shadow_size` 10, margens 20/16. Painel interno: fundo `#000000` a 25%, borda 1 px `#4A4540`.
**Aba:** botão achatado; inativa = pedra sombra, sem borda inferior; ativa = fundo do painel, borda superior 3 px dourada, texto dourado. Cantos superiores 3 px, inferiores 0.
**Barras:** fundo `#14211A` borda 2 px madeira, cantos 2; vida = `#6FA83C` que passa a `#C8483C` abaixo de 30%; vigor = musgo `#7F9A3A` com fim mais claro; fome/sede = cores próprias já existentes. Altura 14 px no HUD; texto do valor opcional a 15 px. Sem gradiente.
**Slot:** 64x64, fundo `#000000` 35%, borda 2 px `#4A4540`; hover = borda dourada; selecionado = borda 3 px dourada + `shadow_size` 4 dourada a 50%; raridade/qualidade, se houver, na borda. Número de quantidade no canto inferior direito, 15 px com contorno.
**Tooltip:** fundo `#14211A` alfa 0.95, borda 2 px céu `#5C6F8C`, cantos 3, margens 10/8, título em dourado 20 px, corpo 15 px.

**Onde 9-patch compensa depois:** botão e painel principal (facetas, rachaduras e musgo reais nos cantos), moldura de slot e barra de madeira amarrada com corda. Fazer a partir de um recorte do logo para casar a textura. Antes disso, um `ShaderMaterial` simples de ruído sobre o `StyleBoxFlat` já dá grão.

## 4. Menu principal (16:9)

Imagem `TextureRect` cobrindo tudo (`expand_mode = IGNORE_SIZE`, `stretch_mode = KEEP_ASPECT_COVERED`), sem filtro de suavização exagerada (`texture_filter` linear, é arte pintada, não pixel art).
- **Zonas da arte a preservar:** título (x 400-1290, y 10-300, ou seja 24-77% da largura, 1-32% da altura); sobreviventes + Triceratops (x 1090-1672, y 430-941, direita-baixo); vale e base (centro). Zona livre: **coluna esquerda sobre a mata escura**.
- **Botões:** coluna única à esquerda, x = 6% a 26% da largura (cerca de 115 a 500 px a 1080p), começando em y = 40% da altura e indo até 85%. Ordem: Jogar, Hospedar, Entrar, Opções, Sair (Sair em perigo, afastado 24 px). Espaço 16 px entre botões, largura 340. Eles cobrem só folhagem e rocha à esquerda; o Brachiosaurus (x ~26%) e o dino de carga (x 26-45%, y 68-82%) ficam livres.
- **Vinheta:** `ColorRect` com shader (`canvas_item`) radial: transparente no centro, `#0A120E` a 55% nas bordas; mais um gradiente horizontal da esquerda (alfa 0.55 em x=0 até 0 em x=32%) atrás dos botões. Rodapé: versão do jogo em 15 px, canto inferior esquerdo, cor texto a 60%.
- **Animação (sem recortar camadas):** (1) zoom lento 1.00 → 1.04 em 30 s, ida e volta, `Tween` com `TRANS_SINE` em `scale`, pivô no centro da tela mais 5% para a direita. (2) parallax: offset da textura = `-(mouse - centro)/centro * 12 px` com `lerp` suave (fator 4*delta); gire só a imagem, a UI fica parada. Para não aparecer borda, o zoom base mínimo é 1.03 e a imagem é maior que a tela por 2%. (3) brilho do sol: `ColorRect` aditivo (`BLEND_MODE_ADD`) com gradiente radial laranja `#E8825A` no ponto (96%, 17%) da imagem, alfa pulsando 0.10 a 0.25 em 4 s. Siga a posição da imagem com o zoom (filho do mesmo nó).
- **Adaptação:** 21:9 (mais largo que a arte): `KEEP_ASPECT_COVERED` corta em cima e embaixo; alinhe com ponto de foco em y = 35% para manter o título e cortar o primeiro plano de grama e pedras. Botões continuam à esquerda a 6%. 4:3 (mais alto): corta nas laterais; foco em x = 62% para manter título inteiro e os personagens (corta a mata esquerda e o dino de carga); botões passam a ficar embaixo-centro (horizontais, ou coluna centralizada abaixo de 55% da altura) com vinheta inferior, porque a mata esquerda sumiu. Para aspecto abaixo de 1.5, o título pode precisar de 90% da largura: confira que x 400-1290 da arte cabe.
- **Recortar em camadas compensa depois?** Sim, mas só depois de a arte estar fechada: separar céu, vale, personagens e mata do primeiro plano permite parallax real (mata se move 3x mais que o céu), fumaça animada na base e pterossauros voando. Custo: retrabalho de arte; por ora o ganho não paga.

## 5. Introdução (3 telas, pulável)

Geral: `ESC`, clique ou espaço pula tudo (dica "Pular" 15 px no canto inferior direito, aparece após 1 s). Tela de fundo preta; cada tela é um recorte da arte-chave (`AtlasTexture` ou `region` com zoom do `Camera`/`scale`), com `Tween` de 8 s de zoom/pan lento (1.00 → 1.08). Texto em Source Sans 3 SemiBold 30 px (3 linhas, largura máxima 900), cor `#EFE6D2` com contorno 3 px, sobre faixa `#0A120E` a 60% na base (altura 22%, margem inferior 6%), alinhado ao centro. Transição: fusão para preto (0.6 s), próxima entra em 0.6 s. Cada frase aparece em fade (0.5 s) a cada 1.6 s.

| Tela | Duração | Recorte (px da arte) | Movimento | Texto |
|---|---|---|---|---|
| 1 | 7 s | pterossauros e pôr do sol, x 1100-1672, y 0-330 | zoom 1.00→1.08 puxando para o sol | "Existe um continente que o mundo esqueceu." / "Ali, os gigantes de outros tempos ainda caminham." / "Você acaba de chegar." |
| 2 | 8 s | vale com rio, Brachiosaurus e dino de carga, x 300-1300, y 280-800 | pan da esquerda para a direita | "Aqui os dinossauros fazem tudo." / "Carregam, colhem, guardam a base e enfrentam os chefes." / "Cuide deles, porque cada perda é para sempre." |
| 3 | 7 s | sobreviventes e Triceratops, x 1050-1672, y 400-941 | zoom lento, termina com a arte inteira e o logo em 1.5 s | "Uma fogueira, um machado e um bom companheiro." / "Ninguém sobrevive sozinho neste vale." / "Chame seus amigos e construam a base juntos." |

Termina na arte inteira do menu (a última tela volta ao enquadramento completo e vira o menu, sem corte). O texto respeita o GDD: sem tek, armas modernas nem criaturas fictícias; só base de madeira e vapor (não citado).

## 6. Carregamento e pausa

- **Carregamento:** fundo = a arte-chave com zoom 1.04 desfocado (`blur` leve ou escurecida a 60% com a vinheta do menu). Centro-baixo: barra de progresso 560x14 (estilo de barra), com rótulo "Carregando o vale..." em Cinzel 28. Abaixo, dica rotativa (troca a cada 6 s) em 20 px, cor clara a 80%, p. ex. "Dino faminto perde vida: leve comida." (confira com o GDD). Mínimo de 1 s na tela para não piscar. Pterossauro pequeno cruzando a barra é opcional.
- **Pausa:** `ColorRect` `#0A120E` a 65% sobre o jogo congelado (jogo visível atrás, o autor quer ver o mundo), painel central 460 px, borda pedra, título "Pausa" (Cinzel 32). Botões na mesma pedra: Continuar, Opções, Sair para o menu (perigo). Em multiplayer o jogo NÃO pausa para os outros; mostre "O mundo continua rodando" em 15 px sob o título e não use `get_tree().paused`.
- Os dois reusam o mesmo `Theme` e as mesmas variações de botão do menu.

## 7. Mudanças em `assets/ui/rpg_theme.tres`

- `default_font` = Source Sans 3; `default_font_size` 16 → 20; criar variações `TitleLabel` e `MenuButton` com Cinzel.
- Painel: `bg_color` `(0.07,0.08,0.09,0.4)` → `#14211A` alfa 0.40 (HUD) e variação `PanelSolid` alfa 0.85; borda dourada `(0.62,0.5,0.28)` → pedra clara `#C9AE8A`; cantos 8 → 2; `shadow_size` 10.
- InnerPanel: fundo `#000000` a 25%, borda `#4A4540`, cantos 5 → 2.
- Botão: normal `(0.2,0.21,0.24)` → `#4A4540`, borda `#C9AE8A` 2 px, base 4 px, cantos 4 → 0 (ou `skew`); hover borda `#F2C75C`; pressionado borda `#E8825A`; desabilitado como na seção 1; margens 12/6 → 28/12.
- Cores de texto: botão `#EFE6D2`, hover/pressionado `#F2C75C`, desabilitado a 40%; `Label` com contorno preto 3 px (`outline_size`).
- Foco: anel musgo `#7F9A3A` 2 px (hoje dourado); mantém visível para teclado/controle.
- Slot: fundo `#000000` 35%, hover borda dourada, selecionado 3 px + sombra dourada; cantos 2.
- Barras: fundo `#14211A`, borda madeira `#7A5233`, cantos 3 → 2; preenchimento de vida `#6FA83C`, perigo `#C8483C`.
- Separador: `(0.4,0.36,0.28)` → madeira `#7A5233`.
- Adicionar: `TabContainer`/`TabBar` (aba), `TooltipPanel` (+ `TooltipLabel`), `PanelSolid`, `DangerButton`.
- Editar pelo editor da Godot (regra 4 do projeto); `skew` só se a 4.8 expuser no inspetor.
