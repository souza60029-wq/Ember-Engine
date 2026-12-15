# Adendo — ajuste de centro por quadro (`offset`)

Opcional; ausente = como antes. `ember_format: 2`.

```json
"frames": [ { "i": 3, "ticks": 4, "offset": { "x": -6, "y": 0 }, "camadas": { ... } } ]
```
- `offset.x/y` em px do desenho. **Convenção da Forge:** `x` positivo = direita da tela como o sprite foi desenhado, `y` positivo = para baixo. A engine converte (se a arte olha para a esquerda, inverte o x).
- Move o **sprite, as boxes e a magia do quadro juntos**, como uma camada. A imagem não é alterada.
- Na engine: `quadro_forge()["dx"]` (na convenção "frente positiva") e `["dy"]` (já soma o nivelamento dos pés). `Luta._desenhar_personagem` aplica `dx * frente`.
- Uso: o quadro de um soco com o braço esticado tinha o corpo em outro lugar da folha; o ajuste põe o corpo no mesmo ponto dos outros quadros.
