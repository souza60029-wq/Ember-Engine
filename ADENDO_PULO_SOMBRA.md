# Adendo 0.10.0 — pulos de sombra com sprites próprios, mapa do pulo

Nada compilado nem rodado (sem Swift/Godot aqui).

## Engine (Personagem.gd)
- Cada um dos 4 pulos tem o seu conjunto de sprites (parado, _frente, _tras): `pulando*` (normal), `pulando_alto*`, `pulando_sombra_baixo*`, `pulando_sombra_alto*`.
- Conjunto sem quadros usa o do pulo normal (cadeia em `move_resolvido`).
- Os quadros do ar continuam esticados no tempo no ar de cada pulo (ticks da Forge).
- Os sprites fixados em pontos da curva (pins) deixaram de ser usados pela Forge; a curva só dá o formato da altura.

## Forge
- Aba Tempo dos movimentos de pulo: card "Mapa do pulo" (só leitura): parábola/curva do pulo daquele conjunto com cada sprite no ponto onde entra (número·tick).
- Novos movimentos em Básicos: um conjunto de sprites para cada um dos 4 pulos.
- Menos blocos na tela: só ficam os fixos (duração, fase, frame data; comando, movelist). O resto vem pelo "+ Adicionar" de cada aba (Tempo: condição de próximo sprite, som, fases, repetição, fim, marcar fases, deslocamento, trava, zoom; Input: propriedade, quick, encadeado, grupo).
