# Adendo — início da magia, início do dano e hitbox do projétil (Forge → engine)

Só o que é novo em relação ao ADENDO_MAGIA_CAMADA.md.

## Formato (`.ember`, por golpe com `magia: true`)
- `magia_inicio_quadro`: índice do quadro DO GOLPE em que a camada da magia começa a tocar.
- `magia_dano_quadro`: índice do quadro do golpe a partir do qual a hitbox do projétil causa dano (a Forge grava o primeiro active se o usuário não escolher).
- `magia_camada[i].boxes`: `{"proj_hitbox": [{x,y,w,h}], "proj_hurtbox": [...]}` em px do sprite (mesmo sistema das boxes do personagem: relativo aos pés, x+ = frente, mesmo ponto de origem do projétil).
- Boxes `proj_*` NÃO vêm mais dos quadros do personagem (arquivos antigos: a engine continua usando-as se a camada não tiver boxes).

## Regras da engine
1. Tick de início = primeira vez que o quadro `magia_inicio_quadro` aparece na linha do tempo do golpe; tick de dano idem para `magia_dano_quadro` (`Personagem.magia_ticks`).
2. Camada presa ao corpo: tempo da camada = `tempo - 1 - tick_inicio`; antes do início nada é desenhado.
3. Projétil: tempo da camada = `t0 + idade - 1 - tick_inicio`, tocando em repetição.
4. `proj_hitbox` só existe a partir do tick `magia_dano`; `proj_hurtbox` não é limitada.
5. Boxes seguem o quadro atual da camada.

## Tamanho global
`Combate.ESCALA_SPRITES` (engine/nucleo/Combate.gd) = um número que multiplica todo px de sprite importado. Não altera física.

Arquivos: formato/EmberForge.gd, nucleo/Personagem.gd, nucleo/Combate.gd, luta/Luta.gd, testes/teste_nucleo.gd.
