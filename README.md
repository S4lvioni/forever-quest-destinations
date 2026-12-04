# Forever Quest Destinations

**Forever Quest Destinations (FQD)** é um addon para o World of Warcraft Forever que organiza as
missões aceitas pelas regiões reais dos objetivos ainda pendentes.

O addon mantém o contexto regional: objetivos concluídos não influenciam o agrupamento, missões
prontas para entrega aparecem na região do NPC ou objeto de entrega e itens comerciais comuns podem
ser separados em **Compras e suprimentos**.

## Recursos

- Agrupamento por destino real dos objetivos pendentes.
- Filtros para todas as missões, prontas para entrega ou ainda pendentes.
- Filtro opcional para manter somente os destinos do continente atual.
- Indicador localizado de missão de masmorra (`M` em ptBR), baseado na classificação do Questie.
- Ordenação por quantidade, proximidade aproximada e XP potencial da região.
- Tracker compacto com regiões expansíveis, rolagem, escala, transparência e posição persistentes.
- Navegação regional com os marcadores nativos do Questie.
- Waypoints opcionais pelo TomTom com `Ctrl + clique` em um objetivo.
- Diagnóstico e profiling opcionais pelos comandos `/fqd debug` e `/fqd profile`.

## Compatibilidade

- WoW Forever, interface `16001`.
- Questie `12.16.0` ou versão compatível — dependência obrigatória.
- TomTom — dependência opcional.

O FQD utiliza APIs do jogo e módulos do Questie em tempo de execução. O Questie não é incluído neste
repositório e seus arquivos, recursos, nome e licença permanecem sob responsabilidade de seus autores.

## Instalação

1. Baixe o repositório ou clone-o diretamente como `ForeverQuestDestinations`:
   `git clone https://github.com/S4lvioni/forever-quest-destinations.git ForeverQuestDestinations`.
2. Copie a pasta `ForeverQuestDestinations` para `_forever_/Interface/AddOns/`.
3. Confirme que `ForeverQuestDestinations.toc` está diretamente dentro dessa pasta.
4. Reinicie o cliente ou use `/reload`.

## Comandos

- `/fqd show|hide|toggle|refresh`
- `/fqd lock|unlock`
- `/fqd expand|collapse`
- `/fqd width N`, `/fqd height N`, `/fqd scale N`, `/fqd opacity N`
- `/fqd inspect ID`, `/fqd status`, `/fqd navstatus`
- `/fqd debug on|off|dump|clear`
- `/fqd profile on|off|reset`

As funções principais também estão disponíveis no menu da engrenagem do tracker.

## Desenvolvimento e testes

O código do FQD é independente e trata dados obtidos do Questie como somente leitura. A integração
fica centralizada no `QuestieAdapter` de `Database.lua`; o addon não modifica arquivos, providers,
pools, scripts ou metadados pertencentes ao Questie.

As fixtures automatizadas ficam em `Tests/`. Os cenários que dependem do cliente estão documentados
em `Tests/MANUAL.md`.

## Licença

O código original do Forever Quest Destinations é distribuído sob a [Licença MIT](LICENSE).
Dependências externas, incluindo o Questie e o TomTom, não fazem parte desta licença nem deste pacote.
Consulte também [Dependências e componentes externos](THIRD_PARTY_NOTICES.md).
