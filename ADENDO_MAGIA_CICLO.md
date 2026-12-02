# Adendo — magia com ciclo de vida (Forge → engine)

Só o que é novo. Substitui, para golpes com `magia_ciclo: true`, o uso de "solta" e de `magia_dano_quadro`.

## Formato
No golpe: `magia_ciclo: true`, `magia_ativa_ticks` (duração da fase ativa se ninguém tocar), além de `magia_inicio_quadro`.
Cada item de `magia_camada` tem `fase`: `surgir` | `ativa` | `some` | `acerto` (+ `ticks`, `x`, `y`, `boxes`).

## Regras da engine
1. No tick em que o quadro `magia_inicio_quadro` aparece, a magia NASCE na âncora e vira uma entidade própria que fica no lugar (não segue o corpo; a tag `solta` é ignorada).
2. `surgir`: toca uma vez, SEM dano.
3. `ativa`: toca em loop por `magia_ativa_ticks`; só aqui a `proj_hitbox` causa dano.
4. Ninguém tocou: toca `some` e a magia desaparece (qualquer movimento vem dos próprios quadros: `x`, `y`).
5. Tocou (acerto não "nada"): causa o dano uma vez, toca `acerto` e acaba (sem quadros de acerto, acaba na hora).
6. `proj_hurtbox` vale em todas as fases (pode ser destruída por golpe/magia inimiga).
7. Arquivos sem `magia_ciclo` seguem o comportamento antigo.

Arquivos: formato/EmberForge.gd (`_magia_camada` → `ciclo`), nucleo/Personagem.gd (`_magia_nasceu`, evento `magia_ciclo`), luta/Luta.gd (`_criar_magia_ciclo`, `_ciclo_info`, `_passo_magia_ciclo`), testes/teste_nucleo.gd.

## Blocos adicionados (mesmos da Forge, adaptados à magia)
No golpe (`magia_ciclo: true`):
- `magia_fases_seq`: `{surgir, ativa, some, acerto}` = lista de índices de `magia_camada` na ordem real de cada fase, com as **repetições já desenroladas** (cada índice toca os `ticks` do seu quadro). A fase `ativa` repete em loop por `magia_ativa_ticks`. Sem a chave, usa a ordem do arquivo.
- `magia_movimento`: `{modo: "fica"|"viaja", vx, vy, alcance}`. Só a fase Ativa anda; `alcance` > 0 corta a Ativa e vai para `some`.
- `magia_acertos`: `{quantos, intervalo_ticks}`. Cada acerto causa o dano; entre acertos a hitbox fica desligada pelo intervalo; ao gastar os acertos toca `acerto`.
- `magia_some_se`: lista com `parede`, `chao`, `dono_apanha`: qualquer uma corta a Ativa e toca `some`.
- `magia_segue_dono`: true = a origem da magia acompanha o personagem.
- `magia_repeticoes`: só para a Forge reabrir o arquivo (a engine usa `magia_fases_seq`).
Em cada item de `magia_camada`: `sons` (mesmo formato dos quadros normais; `quando`: `inicio` ao aparecer o quadro, `acertar` ao acertar).
Não é mais usado em golpe com ciclo: tag `solta`, `magia_dano_quadro`.
