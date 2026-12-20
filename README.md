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

Fase 1 (protótipo cinza) concluída: dá para coletar, domar um dino, sair montado nele e jogar em grupo. A fase 2 (co-op cedo) está em validação, faltando o teste entre computadores diferentes. A próxima é a fase 3, o loop de base: postos de trabalho, ovos, rações e criação.

## Mundo salvo

Quem hospeda salva o mundo a cada 5 minutos, ao sair da partida e ao fechar a janela. O arquivo fica em `%APPDATA%\Godot\app_userdata\Dino Vale\saves\mundo.json` e pode ser aberto num editor de texto. No menu, "Começar um mundo novo" guarda o mundo atual como `mundo.anterior.json`. No servidor dedicado, a opção é `--new-world`.

## Licença

Software proprietário gratuito, todos os direitos reservados. Veja [LICENSE.md](LICENSE.md). Componentes de terceiros: [CREDITS.md](CREDITS.md).

## Jogar em grupo

No menu, um jogador escolhe **Hospedar partida** e os outros digitam o endereço dele e escolhem **Entrar na partida**. A porta é a 24545 (UDP); fora da mesma rede, quem hospeda precisa liberá-la no roteador. O Windows pode pedir permissão no firewall na primeira vez.

Servidor dedicado, sem janela e sem jogador:

```
Godot_v4.8-stable_win64_console.exe --headless --path C:\Projetos\dino-vale -- --server --port=24545 --max-connections=64
```

Outras opções depois de `--`: `--host` (hospeda jogando), `--join=ENDEREÇO`, `--name=NOME` e `--bind=IP`.

Para testar no mesmo PC pelo editor: **Depurar > Personalizar instâncias de execução**, ative várias instâncias e rode com F5. Numa janela escolha Hospedar e, nas outras, Entrar com o endereço 127.0.0.1.
