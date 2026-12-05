# Publicação no CurseForge

O workflow `.github/workflows/publish-curseforge.yml` publica quando o GitHub recebe uma tag anotada com nome
estrito `vX.Y.Z`. Pushes de branches e tags com sufixos não publicam. A execução manual existe somente para
recuperar uma publicação de uma tag anotada existente após falha operacional do próprio pipeline.

## Configuração única no GitHub

Em **Settings > Environments**, crie o environment `curseforge`. Para exigir uma confirmação humana adicional
antes de iniciar o job de publicação, configure **Required reviewers** nesse environment.

Configure os seguintes valores no repositório:

- **Secret** `CURSEFORGE_API_TOKEN`: em **Settings > Environments > curseforge > Environment secrets** (ou em
  **Settings > Secrets and variables > Actions > Secrets**). Use o token de API da conta autorizada a publicar
  no projeto. Nunca grave o token no repositório, em `.pkgmeta`, no TOC ou na mensagem da tag.
- **Variable** `CURSEFORGE_PROJECT_ID`: em **Settings > Secrets and variables > Actions > Variables**. Informe o
  ID numérico do projeto existente do Forever Quest Destinations no CurseForge. O ID do projeto não é secreto.

O `GITHUB_TOKEN` não é usado para publicar no CurseForge e o workflow possui somente permissão de leitura do
conteúdo do repositório.

## Publicar uma versão

1. Atualize `## Version` em `ForeverQuestDestinations.toc` para `X.Y.Z`.
2. Adicione ao topo de `CHANGELOG.md` uma seção datada no formato `## X.Y.Z - AAAA-MM-DD`, com ao menos um item.
3. Faça commit e push dessas alterações. Aguarde os checks normais do commit.
4. Crie uma **tag anotada** escolhendo exatamente um tipo do CurseForge:

   ```text
   git tag -a vX.Y.Z -m "CurseForge-Release-Type: release"
   git push origin vX.Y.Z
   ```

   Troque `release` por `beta` ou `alpha` quando necessário. O nome da tag continua sempre `vX.Y.Z`.
5. Acompanhe **Actions > Publish to CurseForge**. Se o environment exigir reviewer, confira a tag e o tipo antes
   de autorizar o início do job. O log registra cada barreira concluída antes da etapa de upload.

Não reutilize nem mova uma tag publicada. Se alguma validação falhar, corrija o commit, incremente a versão e
crie uma nova tag. Tags leves são rejeitadas porque não carregam a seleção explícita do tipo de release.

Se a tag estiver correta e a falha for exclusivamente operacional no workflow, use **Run workflow** e informe
a mesma tag em `release_tag`. A execução restaura o objeto anotado diretamente do remoto e repete todas as
barreiras; ela não altera a tag nem permite escolher outro tipo de release. O addon e seu changelog continuam
vindo da tag imutável, enquanto somente os scripts de publicação são recuperados da branch padrão.

## Barreiras antes do upload

O job para imediatamente se qualquer etapa falhar:

- formato da tag, tipo de release, versão do TOC e seção correspondente do changelog;
- `Interface` da família Forever (`16xxx`) e dependência obrigatória `Questie`;
- existência e ordem exata de todos os arquivos carregados pelo TOC;
- sintaxe de todos os arquivos Lua, todas as fixtures de `Tests/` e isolamento estático do Questie;
- empacotamento pelo BigWigs Packager e inspeção final do ZIP;
- resolução da versão Forever na API e presença do secret/ID do projeto.

O ZIP contém uma única pasta `ForeverQuestDestinations/`. São excluídos testes, workflows, metadados Git,
`.pkgmeta`, `PROJECT_CONTEXT.md` e este guia de publicação. `README.md`, `CHANGELOG.md`, `LICENSE` e
`THIRD_PARTY_NOTICES.md` permanecem como documentação pública.

## Por que o upload é separado do BigWigs Packager

O BigWigs Packager é usado para construir o ZIP, aplicar `.pkgmeta` e reconhecer `Interface: 16xxx` como WoW
Forever. Ele não possui opção para sobrescrever o tipo de arquivo: tags contendo `alpha`/`beta` definem esses
tipos e demais tags viram Release. Como este projeto exige tags estritas `vX.Y.Z`, o workflow executa o packager
com upload desativado (`-d`) e envia o mesmo ZIP pela API do CurseForge, usando o tipo declarado na tag anotada.

