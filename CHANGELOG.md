# Changelog

## Unreleased

- Adiciona pipeline de publicação no CurseForge para tags anotadas `vX.Y.Z`, com seleção explícita de Alpha, Beta ou Release.
- Valida versão, changelog, compatibilidade Forever, dependência do Questie, sintaxe Lua, fixtures, ordem do TOC e conteúdo do ZIP antes do upload.
- Usa o BigWigs Packager para gerar a distribuição e mantém o token da API exclusivamente em GitHub Actions Secrets.
- Preserva o objeto de tag anotada após o checkout e permite repetir com segurança uma publicação interrompida sem mover a tag.
- Envia o JSON de publicação como o campo multipart `metadata` esperado pela API do CurseForge.

## 0.5.9 - 2026-12-03

- Adiciona a opção persistente **Somente continente atual**, combinável com os três filtros de status.
- Resolve o continente do jogador e dos destinos pela hierarquia `parentMapID` da API de mapas, sem usar `instanceID`.
- Filtra grupos pela região real do objetivo ou entrega; missões multirregionais mantêm somente os destinos do continente atual.
- Exclui destinos desconhecidos do filtro geográfico e trata **Compras e suprimentos** pela região do vendedor selecionado.
- Recalcula grupos visíveis, contagem, XP e pontos de ordenação usando exclusivamente o modelo já armazenado em cache.
- Atualiza a visualização em mudanças de zona, subzona, interior, masmorra ou continente.
- Adiciona testes das seis combinações de filtros, troca de continente, hierarquia de masmorras e ausência de fallback geográfico.
- Corrige a navegação de missão para sempre reaplicar o foco nativo do Questie, evitando que um segundo clique seja necessário ou que cliques rápidos alternem trabalhos assíncronos de visibilidade.
- Mantém a limpeza do foco ao abrir somente uma região; título, ícone da missão e objetivos passam a ser seleções idempotentes.
- Identifica missões de masmorra exclusivamente por `QuestieDB.IsDungeonQuest` e preserva a classificação no snapshot próprio.
- Exibe o sufixo localizado do Questie no nível da missão (`M` em ptBR) e alerta no tooltip que objetivos internos podem não possuir marcações no mapa.
- Corrige o deslocamento do cabeçalho ao redimensionar: título e controles passam a pertencer à superfície visível e permanecem ancorados à margem superior esquerda.
- Preserva geometricamente a borda esquerda ao alterar a largura de frames salvos com âncoras à direita ou ao centro, mantendo posição e dimensões após `/reload`.

## 0.5.8 - 2026-12-02

- Adiciona **Filtrar missões** à engrenagem, com estados exclusivos Todas, Concluídas e Pendentes.
- Gera a visualização filtrada diretamente do modelo resolvido em cache, sem consultar o Questie nem recriar missões.
- Oculta regiões vazias e recalcula quantidade visível, XP regional e dados usados pela ordenação.
- Persiste o filtro em `ForeverQuestDestinationsDB` e o reaplica automaticamente a cada atualização normal dos dados.
- Preserva ordenação, expansão das regiões e todas as regras existentes de agrupamento.

## 0.5.7 - 2026-11-29

- Separa a escolha regional do FQD da renderização: o FQD abre o mapa do agrupamento e o Questie desenha seus marcadores nativos.
- Centraliza `FocusQuest`, `UnFocus` e `MapIconVisibility.ToggleQuestNotes` no `QuestieAdapter`, sem estado de foco paralelo.
- Clique repetido na missão desfaz o foco nativo; objetivos mantêm a missão focalizada e navegação somente por região limpa o foco.
- Desativa temporariamente as chamadas ao renderer próprio, preservando integralmente seu código para avaliação posterior.
- Não utiliza `ShowQuestOnMap`, providers, pools, frames ou metadados do Questie.

## 0.5.6 - 2026-11-29

- Corrige overlays renderizados atrás da textura do mapa no cliente Forever.
- Usa níveis próprios `2013–2014`, acima do conteúdo do mapa e abaixo das rotas (`2015`) e pins (`2016+`) do Questie.
- Mantém frames sem mouse, sem providers e sem metadados do Questie.
- Inclui o nível efetivo do primeiro frame em `/fqd navstatus`.

## 0.5.5 - 2026-11-29

- Corrige a interrupção do renderer ao esgotar o pool de segmentos de contorno em objetivos densos.
- Impede que um frame `nil` seja enviado ao posicionamento quando o limite é alcançado.
- Amplia de forma limitada o pool de contorno para representar múltiplas concentrações sem crescimento irrestrito.
- Adiciona teste de estresse que excede deliberadamente o pool e confirma término seguro em 640 frames.

## 0.5.4 - 2026-11-29

- Confirma nos dados reais que não existe tratamento específico para Centauro ou Marisco.
- Remove a conversão mapa→mundo→mesmo mapa: coordenadas da região aberta agora são projetadas diretamente.
- Mantém a conversão mundial somente quando o destino precisa ser projetado em outro mapa.
- Adiciona `/fqd navstatus` com contagens por etapa de seleção, projeção e renderização, sem dados compartilhados.

## 0.5.3 - 2026-11-29

- Passa a consumir uma cópia mínima de `QuestieDB:GetItem().Sources`, a mesma composição usada pelo Questie.
- Preserva a identidade de vendedores fornecida pela origem em vez de inferi-la novamente pelos flags do NPC.
- Mantém o caminho cru apenas como fallback para versões sem `Item.Sources`, sem compartilhar ou alterar tabelas do Questie.
- Amplia `/fqd inspect` com modo da fonte e contagens de monstros, objetos, vendedores e coordenadas.

## 0.5.2 - 2026-11-29

- Corrige a regressão que substituía completamente fontes funcionais por um `spawnList` parcial.
- Combina os spawns compostos do Questie com as fontes normalizadas do FQD; a deduplicação permanece no overlay.
- Adiciona cobertura de quatro concentrações independentes e de fazenda alongada conectada.
- Mantém círculos de entrega, ausência de label e isolamento integral do Questie.

## 0.5.1 - 2026-11-29

- Preserva em snapshots próprios os spawns já resolvidos pelo Questie para objetivos de item.
- Corrige objetivos como Orelha de Centauro que perdiam fontes corrigidas antes de chegar ao renderer.
- Troca complete-link por conectividade local, reduzindo fragmentação de áreas de farm alongadas.
- Expande suavemente o contorno além do hull bruto e faz amostragem distribuída de até 600 pontos.
- Desenha entregas e localizações únicas com círculo próprio segmentado, sem depender de textura nativa.
- Remove o label de missão/objetivo do topo do mapa.
- Mantém overlays totalmente isolados de frames, providers, pools e metadados do Questie.

## 0.5.0 - 2026-11-29

- Corrige a seleção de vendedores que antes comparava somente candidatos no mesmo mapa e podia conservar o primeiro registro distante.
- Compara vendedores por distância mundial quando pertencem à mesma instância/continente.
- Armazena candidatos e coordenadas em cache, mas reavalia o mais próximo ao navegar, ao mudar de região e após deslocamento significativo.
- Inclui o vendedor selecionado na proximidade do grupo **Compras e suprimentos**.
- Adiciona diagnóstico opcional de item, candidatos, coordenadas, distâncias, exclusões e seleção pelo debug existente.
- Substitui quadrados/anéis genéricos por halos, pontos e áreas irregulares azuis translúcidas, separando concentrações distantes.
- Mantém geometria, frames, texturas, cache e pool integralmente no FQD, sem providers ou metadados externos.
- Exibe discretamente missão e objetivo selecionados no mapa e preserva o fallback de navegação.
- Adiciona XP potencial por região, cache por questID, estados conhecido/pendente/desconhecido e fallback estimado do Questie.
- Adiciona ordenação por XP, tooltip exato e opção persistente para ocultar a XP regional.
- Aumenta fontes e espaçamentos configuráveis e troca o indicador de entrega por `?` amarelo com texto verde.
- Registra como validada no jogo a correção `iconData is nil` introduzida no 0.4.2.

## 0.4.2 - 2026-11-29

- Corrige a interferência confirmada nos tooltips de marcadores e linhas de percurso do Questie.
- Remove os anéis do FQD do provider compartilhado do HBDPins, onde eram enumerados como se fossem ícones do Questie sem possuir `icon.data`.
- Passa a renderizar destaques em frames próprios, não interativos e diretamente filhos do canvas do mapa.
- Mantém pool, seleção, pulsação, observação e limpeza dos destaques inteiramente sob responsabilidade do FQD.
- Introduz `QuestieAdapter` em `Database.lua`, que encapsula módulos internos indispensáveis e devolve snapshots normalizados pertencentes ao FQD.
- Remove referências retidas a quests, objetivos, coordenadas e tabelas compartilhadas do Questie.
- Proíbe o acesso das demais camadas a frames, providers, pools, callbacks e metadados do Questie.
- Adiciona testes dinâmicos e estáticos para o contrato de isolamento.
- Marca a build como candidata até validar no cliente o hover das rotas e dos IDs 2995, 7821, 5821 e 6161.

## 0.4.1 - 2026-11-29

- Adiciona anéis dourados pulsantes sobre os destinos selecionados, posicionados pelo HBDPins do Questie.
- Destaca um ponto representativo de cada objetivo pendente da missão na região clicada.
- Destaca somente o destino efetivamente escolhido ao clicar em um objetivo específico.
- Limpa o destaque anterior em nova seleção, fechamento do mapa ou mudança manual de região.
- Centraliza o fallback de navegação em `Navigation:ResolveDestination`.
- Faz objetivos concluídos ou sem coordenadas direcionarem para outro objetivo pendente utilizável.
- Prioriza objetivos da região clicada, depois outras regiões e, quando todos terminam, o local de entrega.
- Informa discretamente quando um objetivo alternativo é utilizado.
- Mantém frames e animações de destaque em pool, ativos somente enquanto visíveis.

## 0.4.0 - 2026-11-29

- Adiciona navegação contextual de regiões, missões e objetivos usando APIs do Questie.
- Abre missões no diário pelo fluxo compatível com o Forever implementado pelo próprio Questie.
- Adiciona ícones de mapa discretos e exibidos no hover para regiões e missões.
- Abre o mapa da região em que a missão foi clicada e destaca seus marcadores elegíveis do Questie.
- Localiza objetivos usando somente coordenadas pendentes já armazenadas no cache do FQD.
- Adiciona Ctrl + clique em objetivos para criar waypoints pelo TomTom opcional.
- Prioriza o ponto mundial mais próximo dentro do agrupamento quando a distância é comparável.
- Mantém objetivos concluídos fora da navegação e evita destacar fontes de drop para mercadorias comerciais.

## 0.3.3 - 2026-11-29

- Separa a âncora fixa do cabeçalho da superfície redimensionável do conteúdo.
- Faz expansão, recolhimento e redimensionamento crescerem exclusivamente para baixo, sem mover o cabeçalho.
- Substitui a seta nativa pouco legível por um chevron original de geometria simétrica e área clicável ampliada.
- Usa uma engrenagem nativa mais reconhecível, com fallback compatível e realce amarelo no hover.
- Mantém dimensões, alinhamento e espaçamento dos ícones idênticos entre os estados.

## 0.3.2 - 2026-11-29

- Reorganiza o cabeçalho com controles compactos de conteúdo e configurações junto ao título.
- Remove os antigos ícones de navegação à esquerda e de ordenação na extremidade direita.
- Adiciona recolhimento geral persistente que oculta apenas o conteúdo sem consultar o Questie.
- Adiciona menu de configurações com lock/unlock, expansão de regiões, ordenação e ocultação completa.
- Localiza tooltips e opções do menu em ptBR e enUS.

## 0.3.1 - 2026-11-29

- Define a identidade oficial Forever Quest Destinations, nome curto Forever Destinations e sigla FQD.
- Atualiza o cabeçalho para `Forever Destinations: atual/capacidade`.
- Adiciona ícone de navegação nativo amarelo e ícone de ordenação nativo reutilizáveis.
- Adiciona menu compacto com ordenação por quantidade crescente/decrescente e proximidade crescente/decrescente.
- Calcula proximidade mundial aproximada com o HBD do Questie a partir de pontos já armazenados no modelo.
- Mantém regiões sem distância comparável no fim das ordenações por proximidade.

## 0.3.0 - 2026-11-29

- Redesenha o rastreador com aparência compacta inspirada no Questie e fontes configuradas pelo Questie.
- Torna fundo e borda transparentes quando bloqueado e visíveis quando desbloqueado.
- Colore missões pela dificuldade, objetivos concluídos em verde e entregas com indicador próprio.
- Exibe a capacidade real do diário no cabeçalho.
- Adiciona crescimento automático, altura máxima, rolagem e redimensionamento persistente.
- Separa atualização de dados de expandir/recolher; cliques agora usam somente o modelo em memória.
- Substitui a lista genérica por pools reutilizáveis de região, missão e objetivo.
- Adiciona profiling opcional por etapa e comandos de aparência/layout.
- Adiciona `/fqd expand` e `/fqd collapse` para testes e controle rápido.

## 0.2.1 - 2026-11-29

- Adiciona inicialização com nova tentativa enquanto o Questie termina de carregar.
- Adiciona estado e erros diretamente no painel.
- Adiciona `/fqd status` e `/fqd debug on|off|dump|clear` com histórico persistente.
- Deixa de ocultar falhas de `TrackerData.Refresh` durante o diagnóstico.

## 0.2.0 - 2026-11-29

- Ignora objetivos concluídos antes de resolver regiões.
- Detecta mercadorias comuns por vendedores e flags de NPC, inclusive vendedores registrados como `npcDrops` no QuestieDB Forever.
- Adiciona o grupo **Compras e suprimentos** e o texto **Comprar suprimentos**.
- Evita multiplicar uma missão pelas regiões de vendedores comuns.
- Move missões sem objetivos pendentes para a região de entrega.
- Adiciona vendedor local aproximado, diagnóstico e fixtures do caso Caldo reconfortante de tartaruga.
