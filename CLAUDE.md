# Contexto do projeto — Dino Vale

Leia este arquivo antes de qualquer tarefa neste repositório.

## O que é

Jogo de sobrevivência cooperativo, sem limite fixo de jogadores (quem limita é o hardware que hospeda) e hospedado por um jogador ou por um servidor dedicado, com dinossauros, num continente perdido. Os dinos fazem tudo: coletam, transportam, protegem, produzem e derrotam chefes. Inspirado no ARK (doma, genética, fazenda, receitas) e no Don't Starve, mas leve e focado.

- **Autor:** Rotteny, desenvolvedor solo. Projeto de hobby, sem prazo.
- **GDD (fonte da verdade do design):** https://claude.ai/artifact/V7ehRqt2WYfHMAEKar39Qy
- **Idioma das respostas:** português.

## Stack

- Godot 4.8, GDScript tipado (sem .NET), renderizador Mobile.
- 3D low-poly naturalista, terceira pessoa.
- Projeto em `C:\Projetos\dino-vale` (Windows). O editor da Godot roda no Windows; não há como abrir o editor a partir do Claude, então peça ao autor para testar no editor quando precisar validar uma cena.

## Estrutura

```
assets/      modelos, texturas, áudio e UI
scenes/      .tscn por área: player/, dinos/, mundo/, ui/
scripts/     código compartilhado (autoloads, utilitários)
data/        Resources (.tres): especies/, receitas/
docs/        convencoes-gdscript.md, decisoes.md, anotações
CREDITS.md   licença e origem de cada asset de terceiros
LICENSE.md   termo de uso do jogo (freeware, todos os direitos reservados)
```

## Regras de trabalho

1. **Siga `docs/convencoes-gdscript.md`:** código em inglês, documentação em português, tipagem sempre, uma cena + um script com o mesmo nome, dados em Resources.
2. **Toda decisão técnica relevante entra em `docs/decisoes.md`** com data e motivo.
3. **Todo asset de terceiros entra em `CREDITS.md`** no momento da importação (autor, origem, licença, uso). Só aceite assets que permitam uso comercial (CC0, CC BY com crédito, ou gerados em plano que permita).
4. **Não edite `project.godot` nem arquivos `.tscn`/`.tres` complexos à mão** se der para fazer pelo editor; quando editar, explique o que mudou para o autor conferir no editor.
5. **Nunca versionar** `.godot/` (cache da engine).
6. **Multiplayer desde o início:** estado importante (vida, inventário, vínculo, atributos) centralizado, pensado para sincronizar em rede.
7. **Prefira explicar e ensinar:** o autor está aprendendo Godot. Mostre o porquê das escolhas, sem esconder a lógica atrás de automação.
8. **Não use os agentes da "Gorila Squad"** neste projeto.

## Regras de design que nunca podem ser quebradas

Antes de propor mecânica, espécie, item, máquina ou chefe, confira o GDD (ou a skill `guardiao-gdd-dino-vale`, se estiver instalada). Resumo:

- Só animais pré-históricos que existiram; nada de criaturas fictícias ou versões monstruosas. Penas são livres, pela estética. Exceção (decisão do autor, 2026-12-23): valem animais extintos que existiram de verdade, mesmo recentes (ex.: dodô).
- Todo dino tem uma função principal única. Os dinos fazem tudo; máquinas nunca substituem um animal.
- Tecnologia vai até um steampunk leve (vapor, geradores, lampiões, refrigerador, chocadeira, forja), fixo na base. Armas de fogo só rústicas (rifle, pistola, revólver e canhão), de fim de jogo. Nada de tek, armas modernas, eletrônicos, robôs ou veículos (carros, motos, trens, barcos a motor, planadores).
- Morte de dino é permanente e sem compensação; só o loot do corpo pode ser recuperado.
- Atributos do jogador que sobem de nível: Vida, Vigor, Carga. Fome/sede existem, mas não sobem de nível; fôlego e velocidade são fixos (bônus só por conforto ou receitas, um efeito de cada tipo por vez).
- Atributos dos dinos: Vida, Vigor, Força, Carga, Aptidão. Velocidade fixa por espécie. Dinos comem; sem comida perdem vida até morrer.
- Decoração sempre tem função (conforto).

## Fase atual

**Fase 1 — protótipo cinza: concluída** (2026-12-20). Meta: domar o primeiro dino e sair montado nele. Todos os blocos estão feitos:

1. Fundamentos da Godot 4
2. Personagem e mundo de teste
3. Coleta e inventário
4. Primeiro dino (CC0 da Quaternius)
5. Doma
6. Montaria
7. Co-op: jogador hospedando ou servidor dedicado, sem limite fixo de jogadores

Depois da fase 1 entraram também: placa só com sexo, nome e nível; ferimentos na pele; corpo de dino sólido; herbívoros que desistem da briga e bando de Triceratops; tamanhos variados; arbustos com fibra e frutas.

**Fase 2 — co-op cedo: em validação.** O co-op já funciona entre duas ou mais instâncias no mesmo PC. Falta testar entre computadores diferentes, em rede de verdade.

**Próxima: Fase 3 — loop de base** (postos de trabalho, ovos, rações e criação), conforme o GDD. Os blocos dela ainda não foram planejados. Regras já anotadas para ela estão em `docs/regras-para-depois.md`.
