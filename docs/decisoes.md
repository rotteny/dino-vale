# Registro de decisões técnicas

Cada decisão importante entra aqui com data e motivo, para não ser rediscutida sem necessidade.

| Data | Decisão | Motivo |
| --- | --- | --- |
| 2026-12-20 | Godot 4.8 com GDScript (sem .NET) | Engine leve, gratuita, multiplayer embutido; GDScript tem a maior quantidade de material de estudo |
| 2026-12-20 | Renderizador Mobile | Mais leve em PCs simples; o estilo low-poly não precisa dos recursos do Avançado+. Rever na era do vapor por causa do limite de luzes por objeto |
| 2026-12-20 | 3D low-poly, terceira pessoa | Montaria e escala dos dinos pedem 3D; low-poly mantém o jogo leve |
| 2026-12-20 | Projeto em C:\Projetos\dino-vale, fora do WSL e do OneDrive | Desempenho do editor e Git sem problemas de permissão ou sincronização |
| 2026-12-20 | Código em inglês, documentação em português | Consistência com a API da Godot |
| 2026-12-20 | Versionamento com Git, branch principal `main`, finais de linha LF (`.gitattributes`) e `.godot/` ignorado | Histórico das mudanças desde o início; LF evita diffs falsos entre Windows e Linux; `.godot/` é cache regenerado pela engine |
