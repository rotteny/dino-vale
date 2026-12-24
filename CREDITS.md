# Créditos e licenças

Todo asset de terceiros entra aqui no momento em que é importado: nome, autor, origem, licença e onde é usado.

## Engine

**Godot Engine** — https://godotengine.org  
Licença MIT. Este jogo usa a Godot Engine, disponível sob a licença MIT.  
Copyright (c) 2014-present Godot Engine contributors.  
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.  
O texto completo da licença e os avisos das bibliotecas embutidas devem aparecer na tela de créditos do jogo.  
Referência: https://docs.godotengine.org/en/stable/tutorials/legal/complying_with_licenses.html

## Modelos 3D

| Asset | Autor | Origem | Licença | Uso no jogo | Status |
| --- | --- | --- | --- | --- | --- |
| Ankylosaurus (derivado do Stegosaurus do pacote "Animated LowPoly Dinosaurs") | Quaternius (original); adaptação do Dino Vale | https://quaternius.itch.io/animated-lowpoly-dinosaurs | CC0 (original) | `assets/models/dinos/ankylosaurus.scn`, gerado de `stegosaurus.fbx` por `tools/dinos/build_ankylosaurus.gd` (mesmo esqueleto e animações; forma, cores e peças novas). O original não é alterado | Gerado em 2026-12-22 |
| Citipati (derivado do Velociraptor do pacote "Animated LowPoly Dinosaurs") | Quaternius (original); adaptação do Dino Vale | https://quaternius.itch.io/animated-lowpoly-dinosaurs | CC0 (original) | `assets/models/dinos/citipati.scn`, gerado de `velociraptor.fbx` por `tools/dinos/build_citipati.gd` (mesmo esqueleto e animações; pescoço, cabeça, cauda, bico, crista, penas e cores novos). O original não é alterado | Gerado em 2026-12-22 |
| Therizinosaurus (derivado do Velociraptor do pacote "Animated LowPoly Dinosaurs") | Quaternius (original); adaptação do Dino Vale | https://quaternius.itch.io/animated-lowpoly-dinosaurs | CC0 (original) | `assets/models/dinos/therizino.scn`, gerado de `velociraptor.fbx` por `tools/dinos/build_therizino.gd` (mesmo esqueleto; pescoço, cabeça, braços, barriga, cauda, garras, penas e cores novos; golpe ajustado para uma varrida dos braços e animação nova de aviso). O original não é alterado | Gerado em 2026-12-24 |
| Dodô (original do Dino Vale, gerado por código) | Dino Vale | `tools/dinos/build_dodo.gd` (nenhum arquivo de terceiros) | Parte do jogo (`LICENSE.md`) | `assets/models/dinos/dodo.scn`: malha, esqueleto, pele e animações; ícones `egg_dodo`, `egg_dodo_fertile` e `assets/ui/icons/species/dodo.png` por `tools/icons/build_icons.gd` | Gerado em 2026-12-23 |
| Doedicurus (original do Dino Vale, gerado por código) | Dino Vale | `tools/dinos/build_doedicurus.gd` (nenhum arquivo de terceiros) | Parte do jogo (`LICENSE.md`) | `assets/models/dinos/doedicurus.scn`: malha, esqueleto, pele e animações; ícone `egg_doedicurus` por `tools/icons/build_icons.gd`; voz procedural em `scripts/dino_voices.gd` | Gerado em 2026-12-24 |
| Animated LowPoly Dinosaurs | Quaternius | https://quaternius.itch.io/animated-lowpoly-dinosaurs | CC0 | Dinos provisórios do protótipo: `triceratops.fbx` (Triceratops), `stegosaurus.fbx` (Stegosaurus), `parasaurolophus.fbx` (Parasaurolophus) e `velociraptor.fbx` (Deinonychus e também o Compsognathus provisório, em escala menor), em `assets/models/dinos/`. Também `apatosaurus.fbx` e `trex.fbx` (o Apatosaurus representa o Brontosaurus); até 2026-12-22 eram também modelos de escala na clareira. Desde 2026-12-22 os dois são espécies selvagens do jogo (`tyrannosaurus`, escala 0,4086; `brontosaurus`, escala 0,4524, com a animação de morte que o pacote traz como `Armature|Stegosaurus_Death`), sem alterar os arquivos originais. Desde 2026-12-21, o `trex.fbx` também é o modelo provisório do Carnotauro (`carnotaurus`): escala 0,249 (0,61 da do Rex), cor ferrugem aplicada em código e dois chifres de cone presos ao osso da cabeça, sem alterar o arquivo original | Importado em 2026-12-20; `stegosaurus.fbx` e `parasaurolophus.fbx` baixados em 2026-12-21 de https://quaternius.itch.io/animated-lowpoly-dinosaurs 
| Universal Base Characters (versão Standard, gratuita) | Quaternius | https://quaternius.itch.io/universal-base-characters | CC0 1.0 | Cabeça e cabelo do boneco do jogador, em `assets/models/characters/survivor_male.glb` e `survivor_female.glb` | Baixado e importado em 2026-12-21 |
| Modular Character Outfits - Fantasy (versão Standard, gratuita; variante Legacy) | Quaternius | https://quaternius.itch.io/modular-character-outfits-fantasy | CC0 1.0 | Roupa Peasant do boneco do jogador, nos mesmos dois arquivos `survivor_male.glb` e `survivor_female.glb` | Baixado e importado em 2026-12-21 |
| Universal Animation Library (versão Standard, gratuita) | Quaternius | https://quaternius.itch.io/universal-animation-library | CC0 1.0 | 43 animações do boneco (usadas: parado, andar, correr, correr forte, pulo, aterrissagem, golpe de espada, socos, dano, sentado, mira de pistola), em `assets/models/characters/universal_animation_library.glb` | Baixado e importado em 2026-12-21 |
| Stylized Nature MegaKit (versão Standard, gratuita) | Quaternius | https://quaternius.itch.io/stylized-nature-megakit (licença no `License_Standard.txt` do pacote: CC0 1.0) | CC0 1.0 | Pinheiros `Pine_5`, `Pine_4`, `Pine_2`, rochas `Rock_Medium_1`, `_2`, `_3` e arbusto `Bush_Common`, em `assets/models/world/natureza/*.res` (malhas regeneradas por `tools/natureza/build_natureza.gd`: tronco e copa separados, escala embutida e LOD automático) e texturas `Bark_NormalTree`, `Leaf_Pine_C`, `Rocks_Diffuse` e `Leaves_TwistedTree` reduzidas para 512 a 1024 px (mapa normal descartado), em `assets/models/world/natureza/textures/`. A rocha de `ore_vein.tscn` usa as mesmas malhas e textura. Desde o bloco 72 também os pedregulhos do mapa e a textura `Rocks_Diffuse` no chão de encosta | Baixado e importado em 2026-12-21 |
| ambientCG: Grass 001, Ground 048, Gravel 023 (mapa de cor, 1K-JPG) | ambientCG (Lennart Demes) | https://ambientcg.com/a/Grass001, https://ambientcg.com/a/Ground048, https://ambientcg.com/a/Gravel023 | CC0 1.0 (https://docs.ambientcg.com/license) | Chão do mundo de teste: `assets/textures/ground/ground_grass.jpg`, `ground_dirt.jpg`, `ground_gravel.jpg`, reduzidos para 512 px com contraste menor e cor média puxada para a paleta (`tools/natureza/build_solo.gd`), misturados por `assets/shaders/ground_blend.gdshader` | Baixado e importado em 2026-12-21 |

**Modificações nos pacotes de personagem (2026-12-21):** o corpo por baixo da roupa foi removido; as malhas (roupa, cabeça e cabelo) foram juntas num esqueleto só de 65 ossos (um arquivo por sexo); cabelo e sobrancelha foram tingidos; as texturas foram reduzidas. A Universal Animation Library não foi modificada; o manequim que vem nela não entra no jogo, só as animações. Os três pacotes são CC0 1.0 (domínio público): o crédito não é obrigatório, mas fica registrado.

Modelos gerados no **Meshy** (plano gratuito) são licenciados em CC BY 4.0 e exigem crédito: "Modelos criados com Meshy – CC BY 4.0". Registrar cada um nesta tabela.

## Áudio

| Asset | Autor | Origem | Licença | Uso no jogo | Status |
| --- | --- | --- | --- | --- | --- |
| "Welcome to the Ancient" (`assets/audio/music/welcome_to_the_ancient.mp3`, instrumental) | Rotteny, gerada na Suno | https://suno.com/song/8ffcb104-8cb4-4514-95b6-43a26695228d (criada em 2026-12-21) | Plano **gratuito** da Suno: a faixa pertence à Suno e só pode ter uso não monetizado. **Gerar de novo com plano pago antes de abrir doações** | Música de fundo do menu principal e da introdução | Importada em 2026-12-20 |
| "forest exploration" (`assets/audio/music/forest_exploration.ogg`) | Tsorthan Grove | https://opengameart.org/content/forest-exploration (arquivo `forest_exploration.ogg`) | CC0 1.0 | Música de fundo do mundo (`WorldMusic`) | Baixada em 2026-12-22, sem alteração |
| "Forest Whisper Theme" (`assets/audio/music/forest_whisper.ogg`) | Cleyton Kauffman, https://soundcloud.com/cleytonkauffman | https://opengameart.org/content/forest-whisper-theme (`forest_whisper_theme.zip`, `Forest Whisper.ogg`) | CC0 1.0 | Música de fundo do mundo (`WorldMusic`) | Baixada em 2026-12-22, só renomeada |
| "Beautiful Forest [Orchestra]" (`assets/audio/music/beautiful_forest.ogg`) | nene, https://opengameart.org/users/nene | https://opengameart.org/content/beautiful-forest-orchestra (`beautiful_forest_16bit_44.1khz_1.ogg`) | CC0 1.0 | Música de fundo do mundo (`WorldMusic`) | Baixada em 2026-12-22, só renomeada |
| Sons de golpe e impacto (carne, madeira, palha, pedra) | Projeto Dino Vale (arte própria gerada por código, feita com o Claude) | `scripts/hit_sounds.gd` e `scripts/structure_sounds.gd` (síntese em tempo de execução, sem arquivo de terceiros) | Própria do projeto (`LICENSE.md`) | Golpes e construção desabando | Criados em 2026-12-22 |

Músicas geradas na **Suno**: anotar o plano usado em cada faixa. Faixas do plano gratuito são da Suno e só podem ter uso não monetizado; antes de abrir doações, gerar as faixas finais com plano pago.

## Texturas, fontes e interface

| Asset | Autor | Origem | Licença | Uso no jogo | Status |
| --- | --- | --- | --- | --- | --- |
| Arte-chave "Dino Vale" (`assets/ui/menu/key_art.png`, 1672x941) | Rotteny, gerada no ChatGPT (OpenAI) | Criada pelo autor no ChatGPT, modelo 6.2 Sol | Termos da OpenAI: o conteúdo gerado pertence ao usuário, uso comercial permitido | Fundo do menu principal e referência de estilo das telas de menu e introdução | Importada em 2026-12-20 |
| Cinzel (`assets/ui/fonts/Cinzel.ttf`, variável) | The Cinzel Project Authors (Natanael Gama) | Google Fonts, https://github.com/google/fonts/tree/main/ofl/cinzel | SIL Open Font License 1.1 (texto em `assets/ui/fonts/Cinzel-OFL.txt`) | Fonte de títulos do menu e das telas | Importada em 2026-12-20 |
| Source Sans 3 (`assets/ui/fonts/SourceSans3.ttf`, variável) | Adobe (Paul D. Hunt) | Google Fonts, https://github.com/google/fonts/tree/main/ofl/sourcesans3 | SIL Open Font License 1.1, nome reservado "Source" (texto em `assets/ui/fonts/SourceSans3-OFL.txt`) | Fonte de texto da interface | Importada em 2026-12-20 |
| HUD Couro (`assets/ui/hud/shade.png`, `shade2.png`, `chat_couro.png` e os 18 ícones brancos de `assets/ui/hud/icons/`; a moldura couro da barra rápida foi refeita em código a partir do `belt.png` dele, que não foi importado) | Rotteny (feito pelo autor para o Dino Vale) | Criado pelo autor em 2026-12-21 | Uso no jogo, autorizado pelo autor | Fundo do bloco central, do cartão do dino e do painel de chat/eventos, e ícones de estado do HUD (coloridos por `modulate`) | Importados em 2026-12-21 |
| Ícones dos itens (`assets/ui/icons/items/*.png`, 74, 64x64) | Projeto Dino Vale (arte própria gerada por código, feita com o Claude) | `tools/icons/build_icons.gd` | Própria do projeto, sem material de terceiros | Mochila, barra rápida, receitas e detalhe do item | Criados em 2026-12-22 |
