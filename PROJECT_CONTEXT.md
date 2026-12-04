# PROJECT_CONTEXT

## Objetivo

Forever Quest Destinations (FQD) agrupa missões aceitas pelas regiões reais dos objetivos pendentes.
Objetivos concluídos não influenciam destinos; missões concluídas usam o local de entrega; mercadorias
comuns podem usar o grupo **Compras e suprimentos**.

Identidade preservada: nome oficial **Forever Quest Destinations**, nome curto **Forever Destinations**
e sigla **FQD**. Namespace, comandos e `ForeverQuestDestinationsDB` permanecem compatíveis.

## Arquitetura

- `Core.lua`: namespace, localização e SavedVariables.
- `Database.lua`: `QuestieAdapter`, fronteira única que consulta módulos do Questie e devolve snapshots próprios normalizados.
- `ObjectiveResolver.lua`: estado, fontes de itens e classificação comercial.
- `ZoneResolver.lua`: spawns, áreas-pai e vendedor aproximado.
- `Grouping.lua`: resolve, agrupa e ordena o modelo independente da UI.
- `QuestProvider.lua`: mantém `groups` e `quests` em memória.
- `ObjectiveAreaService.lua`: normaliza, agrupa e calcula geometria própria cacheada para áreas de objetivos.
- `ObjectiveAreaOverlay.lua`: renderer próprio preservado, mas temporariamente inativo durante a avaliação dos marcadores nativos.
- `MapHighlight.lua`: ciclo de vida do renderer próprio preservado; a navegação não o invoca na versão 0.5.7.
- `Navigation.lua`: navegação sob demanda por Questie/WoW e integração opcional com TomTom.
- `Tracker.lua`: pools, renderização, scroll, layout e aparência.
- `Events.lua`: inicialização, debounce, eventos e comandos.
- `Debug.lua` e `Profiler.lua`: diagnóstico persistente e medição opcional.

Fluxo de dados: evento -> `QuestProvider:Refresh()` -> resolução/agrupamento -> `Tracker:SetModel()`.
Expandir/recolher regiões e recolher o conteúdo geral alteram apenas estados visuais persistentes e
chamam `Tracker:RenderCached()`.

## Funcionalidades

- Agrupamento por destinos pendentes, entrega e compras/suprimentos.
- Regiões expansíveis persistentes; expandir/recolher tudo.
- Fundo transparente bloqueado; fundo, borda e sizer desbloqueados.
- Fontes/outline derivados das configurações do tracker do Questie.
- Cores de dificuldade, objetivo concluído verde e entrega marcada com `?` amarelo e mensagem verde.
- Cabeçalho com quantidade atual e capacidade real do diário.
- Cabeçalho com controles compactos de conteúdo e configurações ancorados após o título.
- Cabeçalho usa um container de altura fixa pertencente à superfície visível; título e controles permanecem
  ancorados à margem superior esquerda enquanto o conteúdo cresce para baixo.
- Recolhimento geral mantém cabeçalho visível e preserva o estado individual das regiões.
- Menu com lock/unlock, expansão das regiões, ordenação e ocultação completa do tracker.
- Filtro persistente no menu para todas, concluídas ou pendentes; regiões vazias são ocultadas e totais visíveis são recalculados.
- Filtro geográfico independente para exibir somente destinos do continente atual, combinável com qualquer filtro de status.
- Missões de masmorra exibem o sufixo localizado do Questie no nível e um aviso sobre limitações de marcação interna.
- Ordenação por quantidade, proximidade mundial e XP regional, crescentes ou decrescentes.
- XP potencial abreviada por região, tooltip exato, estados desconhecidos/estimados e opção persistente.
- Fonte de missões/objetivos configurável de +0 a +4 pixels e espaçamentos compactos recalculados.
- Altura medida, crescimento automático, limite e rolagem.
- Posição, largura, altura máxima, escala, opacidade e estados de recolhimento persistentes.
- Pools separados para regiões, missões e objetivos.
- Região e missão oferecem ícones de mapa no hover; missão abre no diário ao clicar no nome.
- Objetivo abre seu mapa ao clicar e cria waypoint no TomTom com Ctrl + clique.
- Objetivos concluídos ou sem coordenadas usam o próximo destino pendente válido da missão.
- O Questie renderiza seus marcadores nativos; o renderer próprio permanece desativado sem ter seu código removido.
- Navegação de missão respeita a região do agrupamento clicado, inclusive quando aparece em vários grupos.
- Debug e profiling por etapa.

## Dependências

- WoW Forever interface `16001`.
- Questie `12.16.0`, obrigatório.
- QuestieDB `1.1.7`, consumido pelo Questie.
- TomTom opcional; usado apenas para waypoint explícito por Ctrl + clique.

## APIs efetivamente utilizadas

Questie, somente dentro de `Database.lua`: `QuestieLoader:ImportModule`, `TrackerData.Refresh`, `TrackerData.GetQuests`,
`QuestieDB.GetItem/GetNPC/GetObject`, `QuestieDB.QueryItemSingle`, `QuestieDB.IsDungeonQuest`, `QuestieDB.npcFlags.VENDOR`,
`ZoneDB:GetParentZoneId`, `ZoneDB:GetUiMapIdByAreaId`, `QuestieCompat.OpenWorldMap`,
`TrackerUtils:ShowQuestLog`, `TrackerUtils:FocusQuest`, `TrackerUtils:UnFocus`,
`MapIconVisibility.ToggleQuestNotes` e `TrackerUtils:SetTomTomTarget`.
`QuestieLib:GetQuestTypeSuffix` fornece o mesmo sufixo localizado usado pelo tracker do Questie.
`QuestXP:GetQuestLogRewardXP` é fallback estimado somente quando sua linha-base existe.
O módulo `HBD` fornece posição do jogador e conversões entre mapa e coordenadas mundiais por wrappers
do adapter. O FQD não usa HBDPins, providers, pools, frames, callbacks ou metadados de mapa do Questie.

Cliente: `C_QuestLog.GetMaxNumQuestsCanAccept`, `C_QuestLog.HaveQuestData`,
`C_QuestLog.RequestLoadQuestByID`, `GetQuestLogRewardXP`, `C_Map.GetAreaInfo`,
`C_Map.GetBestMapForUnit`, `C_Map.GetMapInfo`, `C_Map.GetPlayerMapPosition`, `GetQuestDifficultyColor`,
`debugprofilestop` (fallback `GetTimePreciseSec`), `ScrollFrameTemplate`, `C_Timer.After` e eventos.
TomTom: `TomTom:AddWaypoint` é acessado indiretamente por `TrackerUtils:SetTomTomTarget`.

## Decisões técnicas

- Expansão é somente visual; o modelo processado permanece em memória.
- O filtro cria grupos de apresentação rasos a partir do modelo em cache; as mesmas missões resolvidas são reutilizadas,
  sem nova consulta ao Questie. Contagem, XP e pontos de ordenação pertencem somente à visão filtrada.
- O filtro geográfico sobe de mapas de zona, masmorra ou microárea até `Enum.UIMapType.Continent` pela cadeia
  `parentMapID`. `instanceID` nunca é interpretado como continente; hierarquias incompletas permanecem desconhecidas.
- Regiões numéricas são comparadas pelo destino já agrupado. **Compras e suprimentos** usa a região do vendedor
  selecionado; **Localização desconhecida** nunca recebe o continente do jogador por fallback.
- Alterações de altura afetam somente a superfície de conteúdo; título e controles não são reposicionados.
- Ao redimensionar pelo canto inferior direito, âncoras salvas à direita/centro recebem a compensação horizontal
  derivada da variação de largura, preservando a borda esquerda e evitando saltos do frame raiz.
- O chevron é formado por duas linhas reutilizáveis com geometria simétrica nos dois estados.
- A ordenação por proximidade reutiliza pontos armazenados no modelo e não consulta QuestieDB.
- Pontos em outra instância/continente não recebem distância comparável e ficam no fim.
- Frame pooling segue a estratégia observada no Questie sem copiar seu código.
- Altura é a soma das alturas reais das linhas, sem depender de coordenadas de tela.
- Mercadoria exige vendedores em pelo menos duas regiões e reconhece vendedores registrados em
  `npcDrops` por meio da flag `VENDOR`.
- Distância de vendedor é comparação geométrica aproximada, não tempo real de deslocamento nem rota.
- Candidatos a vendedor e suas coordenadas são cacheados; a escolha usa distância mundial somente quando
  jogador e vendedor pertencem à mesma instância. Candidatos incomparáveis nunca vencem um candidato comparável.
- A escolha é refeita sob demanda na navegação, em atualizações de região e após deslocamento mundial de 500
  unidades, sem nova consulta às entidades já cacheadas.
- Navegação não cria marcadores: o FQD preserva sua resolução de destino e abre explicitamente o mapa regional;
  foco e visibilidade são delegados ao Questie sem chamar `ShowQuestOnMap` ou sua resolução global.
- O foco selecionado é exclusivamente `Questie.db.char.TrackerFocus`; o FQD não mantém cópia nem estado paralelo.
- Título, ícone da missão e objetivos sempre selecionam o foco de forma idempotente; somente a navegação exclusiva
  de região limpa o foco. Isso evita alternar coroutines opostas de visibilidade em cliques consecutivos.
- A classificação de masmorra e seu sufixo são consultados uma vez por missão durante o snapshot do refresh e
  copiados para o modelo resolvido; filtros e renderização não consultam novamente o Questie.
- O renderer próprio continua carregado e testável, porém `Navigation` não o chama durante esta avaliação.
- Dados recebidos do Questie são tratados como somente leitura. O adapter copia apenas os campos necessários
  de quests, objetivos, finishers, fontes e coordenadas; nenhuma referência bruta é mantida no modelo do FQD.
- `QuestieLoader`, `TrackerData`, `QuestieDB`, `ZoneDB`, `HBD`, `QuestieCompat` e `TrackerUtils` são contratos
  internos indispensáveis nesta versão do Questie e ficam isolados em `Database.lua`, com `pcall` e fallback
  seguro. Mudanças nesses contratos podem degradar recursos, mas não autorizam mutação da dependência.
- `Navigation:ResolveDestination` concentra a prioridade: objetivo clicado, pendentes do grupo,
  pendentes de outras regiões e entrega quando não há objetivo pendente.
- Pontos próximos formam áreas somente com geometria suficiente; conectividade local une distribuições
  contínuas sem aproximar acampamentos separados por lacunas reais. Dados insuficientes permanecem como pontos/halos.
- Para itens, o adapter preserva uma cópia do `spawnList` já composto/corrigido pelo Questie e o FQD prefere
  combina esses pontos com as fontes normalizadas; isso tolera snapshots parciais durante carregamento.
- Nova seleção substitui os anéis anteriores; um watcher próprio limpa o pool ao fechar o mapa ou mudar
  manualmente de região e reposiciona os frames quando canvas, zoom ou dimensões mudam.
- O watcher e a pulsação permanecem ativos somente enquanto existe destaque visível.
- Pontos de objetivos são filtrados pela região do agrupamento e escolhidos do cache; a distância mundial
  decide quando comparável, com fallback para o primeiro ponto válido do mesmo grupo.
- Objetivos concluídos usam o fallback centralizado para outro objetivo pendente ou para a entrega.
- Mercadorias usam o vendedor aproximado armazenado e não piscam marcadores de drop do Questie.
- Ícones de mapa pertencem aos rows em pool, são criados uma vez e apenas mostrados no hover.
- XP é consultada uma vez por questID durante refresh, nunca durante render/collapse/hover. Zero carregado é
  distinto de desconhecido; fallback Questie é marcado como estimativa e acompanha nível/auras relevantes.

## Causa do atraso corrigida

O clique anterior chamava `FQD:RequestRefresh()`: havia debounce de 250 ms seguido de leitura do
diário, consultas ao QuestieDB, resolução, agrupamento, ordenação e reconstrução visual. Agora o
clique muda apenas o estado persistente e relayouta frames existentes.

## Profiling

`/fqd profile on` habilita medição; `/fqd profile` mostra a última amostra de consulta ao Questie,
resolução, agrupamento, ordenação, frames, layout, render/refresh total e expandir/recolher.
Não há números declarados sem medição no cliente real.

## Testes

Executados fora do jogo: parser de todos os Lua, fixtures integradas de itens comerciais, objetivo
`1/1` ainda incompleto, objetivo concluído ignorado para região, missão mista, entrega e delegação
de mapa/diário/waypoint para as APIs do Questie, prioridade do fallback, proximidade mundial e ciclo
de vida do overlay em seleção consecutiva, fechamento do mapa e mudança manual de região. Há testes
do snapshot normalizado e verificações que impedem o overlay de registrar providers/pools do Questie ou
consumidores de contornarem o adapter. Há cobertura adicional para clusters/áreas, fallback de pontos,
cache de geometria, XP nativa/estimada/zero/desconhecida, agregação, ordenação e apresentação do tracker.

Objetivos de item usam primeiro um snapshot próprio de `QuestieDB:GetItem().Sources`, preservando a composição e a
identidade de vendedores do Questie; consultas cruas permanecem apenas como fallback compatível.
Na navegação dentro da própria região, o overlay usa diretamente as coordenadas normalizadas do mapa; a conversão
mundial fica restrita à projeção entre mapas. `/fqd navstatus` registra as contagens de cada etapa para diagnóstico.
Pools de contorno são limitados e o renderer deve encerrar o desenho do contorno com segurança quando o limite for
atingido; nunca deve tentar posicionar o retorno `nil` de uma aquisição esgotada.
No cliente Forever, os overlays próprios usam níveis `2013–2014`: acima da textura do canvas e abaixo das rotas e
pins do Questie. Esses níveis pertencem somente aos frames do FQD e não alteram componentes externos.

Dependem do jogo: aparência das áreas e contornos em missões densas como **Suvenir de centauro**,
seleção e limpeza de destaques,
fechamento/reabertura/troca/zoom/tamanho do mapa, gamepad, combate, 40 missões, scroll, wrapping,
resize, lock/unlock, XP comparada ao diário, bônus/nível máximo, atualizações de objetivo e profiling.

## Limitações e bugs conhecidos

- Eventos relevantes ainda atualizam o snapshot completo com debounce; otimização por quest ID é futura.
- Textos de missão/objetivo quebram linha; regiões ficam em uma linha com tooltip.
- Percursos de NPC não possuem indicação normalizada confiável; sem essa evidência usam pontos/área em vez de inventar trajetória.
- O overlay limita e distribui amostras quando há mais de 600 pontos; detalhes muito densos podem ser simplificados.
- Combate e modo de controle por gamepad seguem as restrições de segurança do Questie/Forever.
- Grupos sintéticos como **Compras e suprimentos** e **Localização desconhecida** não inventam mapas.
- TomTom e configuração gráfica completa ainda não possuem painel próprio.
- A correção de isolamento 0.4.2 foi confirmada no cliente pelo usuário.
- O QuestieDB Forever distribuído corrige o item 3713 por facção, mas sua lista local não contém Wulan em texto
  pesquisável. O FQD não adiciona vendedores presumidos; `/fqd debug on`, refresh/navegação e `/fqd debug dump`
  mostram exatamente os candidatos fornecidos pela dependência.

## Pesquisa P1/P2 — 2026-11-29

- As áreas azuis observadas são `QuestBlobPinTemplate` do cliente. `ShortestPathForever` apenas chama
  `WorldMapFrame:SetHighlightedQuestID`; não calcula a geometria.
- As strings de heatmap pertencem a `QuestieSpawnHeatmap`, mecanismo separado baseado em grade de densidade,
  blur gaussiano e texturas por célula. Ele usa providers e inspeciona pins externos, incompatível com o
  isolamento permanente do FQD, além de não declarar licença reutilizável.
- A implementação de áreas é original, usa pontos normalizados, cache, frames não interativos e pool exclusivo;
  não usa estado global de quest blob, providers, pools ou metadados de outros addons.
- XP de missão está disponível no Forever por `GetQuestLogRewardXP(questID)` sem selecionar o diário. Dados
  frios exigem `C_QuestLog.HaveQuestData`, `RequestLoadQuestByID` e `QUEST_DATA_LOAD_RESULT`.
- O contrato implementado diferencia `known`, `pending` e `unknown`; zero só é válido após carga confirmada.
  `QuestXP` do Questie pode servir como fallback estimado somente quando sua entrada de banco existir.
- XP será cacheada por questID e agregada uma vez por missão em cada região durante o agrupamento. Renderização,
  expandir/recolher e hover não consultarão nem recalcularão recompensas.

## Melhorias planejadas

- Atualização incremental quando o evento fornece quest ID.
- Painel para opacidade, dimensões, fontes e integrações.
- Opções configuráveis para comportamento de navegação e waypoints.
- Investigar possível duplicidade geográfica de **A Hoste do Mal**, exibida em Sertões e Mil Agulhas.

## Comandos

`/fqd show|hide|toggle|refresh`, `/fqd lock|unlock`, `/fqd expand|collapse`,
`/fqd width N`, `/fqd height N`, `/fqd scale N`, `/fqd opacity N`,
`/fqd inspect ID`, `/fqd status`, `/fqd debug on|off|dump|clear` e
`/fqd profile on|off|reset` (`/fqd profile` imprime o relatório).

## Instalação e atualização

Copie `ForeverQuestDestinations` para `_forever_/Interface/AddOns/`, substitua a versão anterior e
use `/reload`. O `.toc` deve estar diretamente na pasta do addon, sem nível duplicado.
