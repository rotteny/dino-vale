# Dino Vale

Jogo de sobrevivência cooperativo, sem limite fixo de jogadores (quem limita é o hardware que hospeda) e hospedado por um jogador ou por um servidor dedicado, num continente perdido, onde os dinossauros fazem tudo: coletam, transportam, protegem, produzem e derrotam os chefes.

- **Engine:** Godot 4.8 (GDScript), renderizador Mobile
- **Estilo:** 3D low-poly naturalista, terceira pessoa
- **Projeto:** hobby, sem prazo, distribuição gratuita no futuro
- **GDD:** https://claude.ai/artifact/V7ehRqt2WYfHMAEKar39Qy

## Estrutura

```
assets/      modelos, texturas, áudio e UI (toda origem anotada em CREDITS.md)
scenes/      cenas .tscn: player/, dinos/, mundo/, ui/
scripts/     código que não pertence a uma cena só (autoloads, utilitários)
data/        dados de jogo em Resources (.tres): especies/, receitas/
docs/        convenções, decisões técnicas e anotações de estudo
CREDITS.md   licença e autor de cada asset de terceiros
LICENSE.md   termo de uso do jogo (freeware, todos os direitos reservados)
CLAUDE.md    contexto do projeto para o Claude
```

## Fase atual

Fase 1 — protótipo cinza. Bloco 1: fundamentos da Godot 4.

## Licença

Software proprietário gratuito, todos os direitos reservados. Veja [LICENSE.md](LICENSE.md). Componentes de terceiros: [CREDITS.md](CREDITS.md).
