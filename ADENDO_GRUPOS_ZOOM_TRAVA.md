# Adendo — grupos, categorias, barra, zoom, trava (só o que é novo, .ember `ember_format: 2`)

## Categorias (`categoria`, na ordem do mais fraco ao mais forte)
`normal` · `comando` · `especial` · `super` · `max` · `final`. Arquivos antigos (`padrao`, `super_move`, `especial`, `super_especial`) são convertidos por `Formato.categoria(c, novo)`; arquivo novo = tem `custo_barra_pct` no move.

## Por golpe (em `moves[nome]`)
- `custo_barra_pct` (0–100, % da barra; 100 = cheia) → a engine guarda em `g["custo"]` (= pct / 0.2) e usa o mecanismo que já existia (`Barra.custo_do_golpe`). Padrão da Forge por categoria: 0/0/0/20/60/100.
- `gasta_so_ao_acertar` (bool) → `g["custo_so_acerto"]`: precisa ter a barra para começar, mas `Personagem._custo_pend` só é cobrado em `Luta._aplicar_acerto` com resultado `acerto` (`cobrar_custo_pendente`). Errar/bloqueado não gasta.
- `vida_max_pct` (1–100) → `g["vida_max"]`: `Personagem._vida_ok` dentro de `_condicoes_ok` (FINAL só sai com vida ≤ valor).
- `grupo` (nome) e `cadeia_do_grupo` (bool). Raiz: `grupos {nome: {categoria, membros}}`.
- `zoom` `{modo: in|out, intensidade_pct, de, ate (-1 = último), mantem, curva: [[t,v],...]}` → `g["zoom"]` (índices já mapeados). `Personagem.zoom_tick()` dá `{modo,u,curva,intens,mantem}` por tick; `Luta._atualizar_zoom_fx()` soma `_zoom_fx` ao zoom visível (`_zoom_visivel()`, teto 2.0). As paredes da luta usam só o zoom da câmera. Zoom in segue a curva (`mantem` = fica no pico até um zoom out); zoom out remove `curva*intens` do zoom ativo e fica assim ao fim.
- `trava_mov` `{modo: ticks|quadros|recovery, ticks, de, ate, quebra: [golpes]}` (vale em QUALQUER move, inclusive pulando_*, roll, backdash). `Personagem._trava_vale()`: enquanto vale, `_escolher_golpe_arquivo` ignora golpes (inclusive encadeados) e `_estado_livre` não inicia pulo/esquiva/backdash, exceto golpes Quick (`rapido`) e os da lista `quebra`. Modo `ticks` conta desde o início do move (continua mesmo se ele terminar, enquanto o personagem está parado); `quadros`/`recovery` só valem enquanto o move toca. Levar golpe encerra a trava.

## Movelist (`root.movelist`)
Um grupo vira UM item: `{id: nome do grupo, nome, categoria, grupo: true, comando_texto (setas + "LK ou HK ou LP ou HP"), comando (do primeiro), botoes [..], quick [..], variantes [{id,nome,comando,comando_texto}], cadeia [...] , custo_barra_pct}`. Golpe sem grupo: igual a antes (+ `quick`). `EmberForge._movelist` lê tudo isso em `forge.movelist`. NÃO existe ainda tela de movelist na engine: os dados estão prontos para ela (charge = `comando.charge`: segurar → soltar + botão).

## Forge
Aba Input: cartão "Movelist" (nome, categoria, barra, vida do FINAL), "Grupo de golpes", blocos "Zoom da câmera" (editor de curva) e "Trava de movimento". Lista de golpes: o grupo aparece como um item e abre um segundo menu com cada variação e o comando dela. Editor de comando: corrigido o bug que devolvia o tempo do charge para 800 ms ao mexer em outro campo.
