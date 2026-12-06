# Checkpoint — YipitData | 2026-12-06

## Como retomar
Modo Teacher (Analytics & Data Engineering). Ler este checkpoint, o checklist e o PDF original; verificar arquivos/branch/commit realmente disponíveis. Não refazer trabalho validado nem iniciar solução completa sem avançarmos a etapa. O objetivo é aprender fazendo, com Python e SQL/DuckDB e evidências reproduzíveis. Prazo 07/12/2026 às 18h BRT. Entrega em inglês; estudo e documentação interna inicialmente em português.

## Estado atual
Business understanding concluído. Modelo conceitual v0 registrado abaixo. Estrutura do projeto e notebook inicial preparados localmente. Nenhum profiling, correção de dados, Silver, Gold, métrica ou recomendação executada. Estrutura genérica publicada em `julio-n-gouveia/data-revops-GTM-engineer-case` (branch main, commit `33d7f178b5df5f4e70e7936ad2736f6102d7f98b`). O repositório está público. Julio autorizou expressamente a publicação dos arquivos originais e documentação neste repositório; referência anterior `julio-n-gouveia/revops-analytics-engineer-case`. Não alterar o case anterior.

## Linha de raciocínio de Julio
- Opportunity ID pode aparecer em várias linhas de categorias. Observar combinação ID + categoria; validar a chave composta e o significado do valor antes da modelagem. Distinguir grão da oportunidade, categoria e conta.
- Investigar ICP de parceiros usando histórico: quais perfis avançam mais e mais rapidamente, quais produzem parcerias valiosas. Porte, perfil e outros atributos podem exigir enriquecimento; velocidade exige datas de transição adequadas. Não confundir fit com acessibilidade/targeting. Não afirmar causalidade nem inventar atributos. Avaliar vieses de seleção, amostra pequena e períodos.
- Usar a base para embasar priorização quando possível, depois mapear decisores e caminhos: account prioritization → research/enrichment → relationship mapping → path selection → introduction request → follow-up/tracking → discovery meeting → reporting. Automatizar preparação e acompanhamento, mas somente o relationship owner envia a própria introdução. Coordenação assíncrona, sem reuniões de alinhamento; discovery é resultado, não reunião operacional.
- Usar SQL e Python/Jupyter; separar abas em CSV, consultar e modelar com DuckDB. Manter Bronze/Silver/Gold, sem Databricks/Snowflake. O XLSX original permanece intacto. Planilha final deve calcular resultados por fórmulas; SQL/Python servem para investigação e validação independente, não para substituir fórmulas por números estáticos.

## Modelo conceitual v0 (hipóteses, não schema final)
| Fonte | Grão candidato | Chave candidata | Testes |
|---|---|---|---|
| Opportunity Data | Associação oportunidade-categoria | Opportunity ID + Data Category | ID determina Account; validar unicidade do par, valores repetidos/alocados, estágio, owner, datas, tipos |
| Call Data | Uma chamada por linha (enunciado) | ID de chamada se disponível, caso contrário chave técnica de origem | Duplicidade, conta, cobertura, janelas 6/12 meses |
| Channel Activity | Canal-trimestre | Canal + trimestre | Unicidade, volumes não negativos, compatibilidade temporal |
| Tracker/Summary Templates | Layouts de entrega | N/A | Não tratar como fatos |

Gold candidato: `dim_account`, `dim_data_category`, `dim_channel`, `dim_team`, `dim_owner` (papéis), `dim_date`; `fact_opportunity` (uma oportunidade se valor nesse grão), `bridge_opportunity_category` (par ID/categoria), `fact_call`, `fact_channel_activity` (canal/trimestre). Se valor for por categoria, avaliar fato adicional nesse grão. A ponte permite filtrar mas pode duplicar medidas; categoria pode ser não aditiva; só alocar valor com regra justificada. Calls por conta não são chamadas por oportunidade: pré-agregar no grão correto e não somar repetidamente em joins. Tracker precisa preservar status por conta sem apagar situações simultâneas. Relacionamentos e chaves só serão confirmados depois de profiling e qualidade.

## Roadmap aprovado pelo usuário
1. Business understanding e modelo conceitual v0.
2. Bronze: preservar original, desmembrar abas, registrar hashes, dimensões, cabeçalhos e limitações dos CSVs.
3. EDA/profiling: qualidade, grão, semântica, distribuição, cobertura.
4. Silver: correções justificadas, flags, linhagem e quality gate por KPI.
5. Modelagem dimensional detalhada: escolher processo, declarar grão, dimensões, fatos, chaves e relacionamentos; SQL em DuckDB, testes de cardinalidade e reconciliação.
6. Gold: camada reutilizável e marts necessários; manter métricas nos grãos apropriados.
7. Business Analytics: fórmulas/indicadores por canal, time, categoria; recomendações com evidência/limites. Não calcular ROI sem custo nem velocidade sem datas adequadas.
8. GTM Engineering: desenho da cadência, automações, exceções, governança e rollout email.
9. Entrega: workbook com fórmulas, recomendação, email, apêndice de IA e revisão.

## Próxima atividade
Abrir `notebooks/EDA.ipynb`, executar apenas as células de ingestão e validar os resultados. Em seguida, discutir o significado de cada linha e a chave candidata antes de tratar duplicidades. As cinco abas são preservadas como CSVs; somente três são fontes analíticas. Os dois templates são referências. Não iniciar limpeza nem inventar métricas antes de examinar a fonte.

## Log de IA e decisões
IA recuperou o enunciado, explicou o case, ajudou a planejar e estruturar os arquivos. Validação inicial: leitura do PDF e verificação das cinco abas no XML do XLSX; nenhuma métrica calculada. Nome do repositório, organização de pastas e modelo v0 são propostas técnicas. Visibilidade privada foi recomendada por precaução; posteriormente Julio autorizou a publicação pública. Isso não implica autorização da empresa para redistribuição. Registrar cada nova etapa, código executado, resultados, alterações e limitações; manter o checkpoint atualizado no GitHub e Drive quando possível.

## Atualização de checkpoint — 2026-12-06
- Julio delegou a decisão de atualizar este arquivo durante o trabalho: atualizar nos marcos relevantes, novas evidências, decisões, hipóteses refutadas, mudanças de roadmap, impedimentos e commits verificados, preservando o histórico. Não aguardar solicitação a cada etapa.
- Repositório confirmado: https://github.com/julio-n-gouveia/data-revops-GTM-engineer-case. Visibilidade pública verificada. Estrutura genérica, notebook de ingestão, dependências, roadmap genérico e pastas de dados/modelos publicados em main. Commit remoto verificado: `33d7f178b5df5f4e70e7936ad2736f6102d7f98b`. LICENSE existente preservada.
- O notebook remoto foi generalizado para identificar um único XLSX autorizado na pasta data/source. Não foi executado. O .gitignore protege arquivos originais, dados derivados e documentos privados.
- Atualização: publicação dos originais e documentação específica neste commit; confirmação remota será registrada no checkpoint do Drive. Próxima etapa: ingestão Bronze. Nenhuma métrica calculada.

## Publicação validada — 2026-12-06
- Julio autorizou a publicação mesmo com a visibilidade pública. PDF e XLSX publicados no commit `7fef6f60b84fc436ba096e646940871ba2921c5c`; árvore remota conferida, blobs e tamanhos idênticos aos originais. Cópias privadas de transferência preservadas no Drive pessoal, pasta YipitData Case.
- Checklist de preparação concluído até publicação. Próximo passo: executar somente a ingestão Bronze no notebook em modo Teacher. Nenhuma EDA ou transformação realizada.

## Motor de execução no GitHub
- Decisão do Julio: executar o motor analítico dentro do GitHub. GitHub Actions executa Python/Jupyter/DuckDB em runner temporário; notebook Bronze cria banco bronze.duckdb, carrega as cinco abas sem tratamento e reconcilia dimensões. Artefatos por 14 dias; sem commit automático de dados derivados. Codespaces é opção interativa.
- Status: workflow preparado; execução remota ainda precisa ser verificada. Não marcar ingestão remota concluída até evidência dos logs e dos testes. Não avançar para profiling.

- Run #1 (47702199097): dependências instaladas, incluindo DuckDB 1.5.6; notebook falhou por colisão catálogo/schema bronze (BinderException). Ajuste: qualificar o catálogo e schema como bronze.bronze. Nova execução necessária; não marcar etapa concluída sem confirmação.

## Bronze validada — 2026-12-06
- Run #2 (47702325062), commit 17c1ef15b216123e90cf223e393c40a8805cc7d0: concluído com sucesso. Logs comprovam execução completa do notebook, reconciliação de linhas e colunas e upload do artefato 16009483026 (42650 bytes; expira em 20/12/2026). Link: https://github.com/julio-n-gouveia/data-revops-GTM-engineer-case/actions/runs/47702325062/artifacts/16009483026
- Dimensões brutas incluindo cabeçalhos: Opportunity Data 254x17; Call Data 868x4; Channel Activity 36x4; Summary Template 16x10; Tracker Template 1x14. Todas reconciliadas entre Pandas/CSV/DuckDB. SHA-256 do XLSX conferido. Ainda não houve verificação célula a célula, profiling ou correções semânticas.
- Bronze usa catálogo bronze e schema bronze; tabelas raw com campos VARCHAR e cabeçalho preservado como linha. Banco e notebook executado no artefato, não versionados automaticamente.
- Próxima etapa Teacher: Data Profiling (inventário de cabeçalhos, grão, tipos, nulos, cardinalidades, cobertura temporal); não iniciar Silver até quality gate.

## Data Profiling — início
- Julio solicitou código executado e resultados visíveis no notebook, com interpretação explícita de cada distribuição e implicações analíticas; distinguir evidência, hipótese e decisão. Criado notebook 02 separado, workflow remoto reproduz Bronze e executa os seis blocos, sem corrigir ou modelar dados. Validação pendente dos logs/artefatos.
