# Validação manual no WoW Forever

## Versão 0.5.9 — filtros de status e continente

1. Na engrenagem, confirme que **Somente continente atual** inicia desmarcado em uma instalação limpa.
2. No mesmo continente, valide: Todas com opção desligada/ligada, Concluídas desligada/ligada e Pendentes desligada/ligada.
3. Confirme que regiões vazias desaparecem e que contagem do cabeçalho e XP regional acompanham as missões visíveis.
4. Use uma missão com destinos em continentes diferentes e confirme que somente os grupos do continente atual permanecem.
5. Troque de continente e confirme a atualização automática sem alterar expansão, ordenação ou filtro de status.
6. Entre em uma masmorra ou instância e confirme que o continente é derivado da hierarquia do mapa, não do instanceID.
7. Confirme que **Localização desconhecida** não aparece quando o filtro geográfico estiver ativo.
8. Recarregue a interface e confirme a persistência do checkbox.
9. Clique repetidamente no título, no ícone de mapa e em objetivos da mesma missão; o foco deve permanecer selecionado e aparecer no primeiro clique.
10. Clique somente no ícone de uma região e confirme que o foco da missão é removido.
11. Compare uma missão comum e uma de masmorra: somente a de masmorra deve exibir `M` junto ao nível em ptBR.
12. Passe o mouse na missão de masmorra e confirme o aviso sobre possíveis objetivos internos sem marcação no mapa.
13. Alterne Todas, Concluídas, Pendentes e Somente continente atual; o indicador deve permanecer nas missões visíveis.
14. Desbloqueie e redimensione largura e altura pelo canto inferior direito; a margem esquerda do cabeçalho deve permanecer fixa.
15. Repita aumentando e diminuindo, recolha/expanda o conteúdo, bloqueie novamente e use `/reload`; posição e dimensões devem persistir.

## Versão 0.5.1 — correções dirigidas

1. Em **Me tira daqui!** pronta para entrega, clique no título e confirme um círculo no NPC de entrega.
2. Confirme que nenhum label de missão/objetivo aparece no topo do mapa.
3. Em **Suvenir de centauro**, clique em Orelha de Centauro e compare as áreas separadas com os spawns do Questie.
4. Em **Boa isca**, confirme áreas maiores, suaves e menos fragmentadas, sem unir acampamentos distantes.
5. Repita hover em marcadores e rotas do Questie; nenhum erro `iconData is nil` deve ocorrer.

## Versão 0.5.0 — áreas, XP e tracker

1. Em **Suvenir de centauro**, clique na missão e confirme áreas azuis separadas para concentrações distantes.
2. Clique em um objetivo individual; confirme apenas sua área/pontos e o rótulo com missão/objetivo.
3. Teste objetivo com um ponto, compra e entrega; confirme halo em vez de quadrado genérico.
4. Faça seleções consecutivas, feche o mapa, troque região e altere zoom/tamanho; nenhum overlay deve ficar órfão.
5. Passe o mouse em marcadores/rotas Questie e confirme que tooltips continuam intactos.
6. Compare XP regional e tooltip exato com o diário; teste XP desconhecida, nível máximo e bônus ativos.
7. Na engrenagem, alterne XP, ordene por XP crescente/decrescente e teste fonte de +0 a +4.
8. Confirme wrapping, scroll, lock/unlock e espaçamento com muitas missões/objetivos.
9. Em missão pronta como **Ossos do ofício**, confirme `?` amarelo e “Missão concluída!” verde.

## Isolamento do Questie — candidato 0.4.2

1. Ative Questie e FQD, use `/reload` e abra o mapa.
2. Passe o mouse pelas linhas de percurso de Rolho Gizelton ligadas a **Procura-se guarda-costas**.
3. Repita com elementos associados aos IDs 2995, 7821, 5821 e 6161; confirme ausência de `iconData is nil`.
4. Passe o mouse sobre marcadores comuns e confirme tooltip, cor e comportamento originais do Questie.
5. Pelo FQD, abra uma região, uma missão e um objetivo; confirme mapa correto e destaque dourado.
6. Selecione missões consecutivas; confirme que o destaque anterior desaparece e somente o novo permanece.
7. Feche e reabra o mapa, depois mude manualmente de região; confirme que destaques antigos são limpos.
8. Teste zoom, mapa em tamanhos diferentes, modo gamepad e combate.
9. Confirme que diário, TomTom opcional, tracker, lock/unlock e expansão continuam funcionais.

Somente após estes passos a regressão deve ser considerada definitivamente resolvida.

## Vendedores — workspace da próxima versão

1. Ative `/fqd debug on` e aceite **Caldo reconfortante de tartaruga** com os temperos pendentes.
2. Use `/fqd refresh`, clique no objetivo comercial e execute `/fqd debug dump`.
3. Confirme item 3713, todos os NPCs candidatos, mapa/coordenadas, distância ou motivo de exclusão e selecionado.
4. Compare o vendedor indicado com Wulan na Aldeia Pescassombra; confirme primeiro se Wulan consta nos candidatos.
5. Mude de região, percorra distância relevante e repita; a escolha deve ser recalculada sem reler entidades.
6. Confirme que candidatos em outro continente não são comparados como se a distância fosse válida.
7. Desative o diagnóstico com `/fqd debug off`.

1. Instale o addon e confirme que Questie 12.16.0 está ativo.
2. Aceite **Caldo reconfortante de tartaruga**.
3. Com Carne de Tartaruga ainda pendente, execute `/fqd inspect 555` (Aliança) ou o ID correspondente da variante da facção. Confirme que as regiões das tartarugas aparecem.
4. Com Carne de Tartaruga `10/10` e Temperos Reconfortantes `0/1`, execute novamente o comando. Confirme `commercial`, `vendorRegions >= 2`, e `group=Compras e suprimentos`.
5. Confirme que nenhuma região de tartarugas nem cada região dos vendedores contém a missão.
6. Compre os temperos. A missão deve sair de **Compras e suprimentos** e aparecer somente na região do NPC de entrega.

## Interface e desempenho 0.3.0

1. Use `/fqd unlock`; confirme fundo, borda e alça de resize. Mova e redimensione.
2. Use `/fqd lock`; confirme que fundo/borda desaparecem e regiões continuam clicáveis.
3. Use `/fqd expand` com muitas missões; confirme crescimento até o limite e scroll depois dele.
4. Use `/fqd collapse`; confirme redução imediata da altura.
5. Execute `/fqd profile on`, expanda/recolha uma região repetidamente e use `/fqd profile`.
6. Confirme que o clique produz `expand/collapse render` e `expand/collapse total`, sem nova amostra
   de `Questie query`, `objective resolution`, `grouping` ou `sorting`.
7. Teste `/fqd width 330`, `/fqd height 520`, `/fqd scale 1` e `/fqd opacity 0.55`, seguido de `/reload`.
8. Aceite, progrida, conclua e abandone uma missão; confirme que o modelo se atualiza e não duplica linhas.

