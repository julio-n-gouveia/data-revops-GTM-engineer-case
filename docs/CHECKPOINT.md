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

## Data Profiling executado e validado — 2026-12-06
- Run 47703341895 (commit 43e49056012cd61a10121c9b25defd6d2eb29623) concluído com sucesso. Artefato 16009997012, SHA-256 92f9e6730b9f7974bd8701a4f6e6104a6ad69deebdfac2b3df6a0edc09c9fab8. Notebook executado (9 células de código, nenhuma saída de erro) preservado em notebooks/executed/02_data_profiling.executed.ipynb; relatório em docs/PROFILING_FINDINGS.md. Hashes Bronze e XLSX preservados.
- 253 linhas de oportunidades, 160 IDs, 83 contas, 34 IDs multi-linha, 32 multicategoria, 0 multi-conta; 5 IDs multiestágio, 0 com valores textuais divergentes; 7 chaves ID+categoria repetidas (14 linhas), sem duplicatas exatas de oportunidade. Bridge é candidata, não solução final.
- Call Data: 867 linhas; 500 IDs preenchidos e únicos, 367 IDs ausentes (mesma contagem de ausências em Account e Owner; cruzamento ainda precisa ser testado); 230 linhas envolvidas em duplicatas exatas, 132 excedentes. 4 datas inválidas. Channel Activity: 35 chaves canal-trimestre únicas, 7 canais × 5 trimestres. Join cru por conta produz 1493 linhas; as 83 contas e 7 canais preenchidos correspondem entre as fontes.
- Valor anual por linha: média 401285,68, mediana 396667, assimetria 0,34, 0 candidatos IQR; Outreach Volume média 86,17, mediana 13, assimetria 2,14, 7 candidatos IQR; Meetings Held média 8,86, mediana 7, assimetria 1,05, 2 candidatos IQR. Não são métricas por oportunidade consolidada. 192 linhas Closed Lost, 43 Closed Won, 18 Data Evaluation; não equivalem a taxas por oportunidade.
- Próxima etapa: Data Quality guiada; investigar IDs com conflitos de estágio e chaves repetidas, formatos de ID, chamadas incompletas e duplicatas, datas impossíveis e valor monetário por ID. Definir regras, sem alterar Bronze. Não avançar para Silver ou KPIs finais antes de Quality Gate. Modo Teacher: cada distribuição deve incluir interpretação, hipótese e implicação analítica.

## Padrão de apresentação solicitado por Julio
- Preferir histogramas reais com linhas de média e mediana e valores anotados; evitar comparação isolada por barras. Para status, usar cascata de composição com total e subtotais, não representar desfechos como etapas sequenciais sem histórico.
- Evidência de execução obrigatória: perguntas, comandos Python, SQL explícito, resposta real e interpretação na mesma ordem. Versão de leitura GitHub em docs/profiling/README.md gerada automaticamente do notebook executado, com imagens separadas; README principal aponta para ela. Preservar código-fonte e notebook executado. Reexecução de apresentação pendente de validação; não avançar para Quality.

## Apresentação do profiling validada
- Run 47708900481 concluído com sucesso; código c9eca08d4f3ab8b9f36ef80dd04bdaa9a435b751 e publicação 319e20640f90607da0cee2ffc210c4f5c9536cdc. Versão de leitura docs/profiling/README.md confirmada: código Python, consultas SQL explícitas, 98 saídas e 19 imagens; notebook executado preservado e README inicial aponta para ambos.
- Histograma Outreach Volume (35 registros canal-trimestre, classes de 50): frequências 27, 3, 0, 0, 0, 0, 0, 0, 2, 1, 1, 1; média 86,1714, mediana 13, min 0, max 560. Cascata por linhas: 253 - 192 Closed Lost - 18 Data Evaluation = 43 Closed Won. Não representa transição real nem win rate.
- Alteração de apresentação apenas, sem tratamento de dados; Data Quality continua como próxima etapa. Workflow publica automaticamente os artefatos verificados na main, sem sobrescrever alterações concorrentes.

## Data Quality 03.1 iniciado
- Em modo Teacher, investigar identidade das oportunidades antes de outras fontes. Notebook 03_1 e workflow próprio: regras DQ-OP-01 a 05, queries explícitas, saídas, registro de qualidade e cenário de agregação. Sem correção na Bronze ou decisão de status. Execução pendente de validação.

## Data Quality 03.1 — identidade executada e validada
- Run 47711432873: sucesso, código d3fe5ea79766145c498b6543fffd245c9a309877, publicação 62f1f138905624ce422813dcaa338fcbc5267aec. Caderno docs/quality_identity/README.md, notebook notebooks/executed/03_1_quality_identity.executed.ipynb, registro DQ_OPPORTUNITY_REGISTER.csv. 25 saídas de execução verificadas; Bronze e XLSX preservados.
- DQ-OP-01: 160 IDs, zero IDs ausentes ou multi-conta, zero IDs com conta ausente. Regra interna aprovada, não certifica acurácia externa.
- DQ-OP-02: 7 pares ID+categoria repetidos, 14 linhas, 7 excedentes, nenhuma duplicata exata; todos os pares divergem em Integration Model, alguns também em estágio/datas/motivo de perda. Bridge futura candidata; não excluir linhas raw.
- DQ-OP-03: cinco IDs Closed Won + Closed Lost, dez linhas. Sem histórico não se pode determinar estado final; política a definir, classificação definitiva bloqueada para esses IDs.
- DQ-OP-04: divergências não vazias por ID: estágio 5, Term Start 8, Term End 1, Integration Model 8, Evaluation End Date 11, Loss Reason 10. Investigar atributos por grão; não somar problemas sobrepostos.
- DQ-OP-05: 34 IDs multi-linha com valor numérico constante, 0 divergentes, 0 não convertíveis/ausentes. Soma bruta 101525276,00; cenário por ID 57423170,00. Cenário diagnóstico não é receita, valor ganho ou política comercial certificada. Não realizar tratamento até quality gate.
- Próxima investigação Teacher: qualidade de Call Data (identidade, linhas sem conta/ID, duplicatas, datas, elegibilidade 6/12 meses); demais regras de datas/canais/completude e gate ainda pendentes. Não avançar para Silver.

## Data Quality 03.2 — investigação forense iniciada
- Julio aprovou investigar chaves, sobreposição e conflitos de oportunidades antes de Call Data, em modo Teacher. Notebook e workflow 03.2 testam chave tripla, matriz de flags, evidências individuais e sensibilidade de classificação; sem aplicar Silver. Validação pendente.

## Data Quality 03.2 — forense executada e validada
- Run 47728804832 concluído com sucesso; código 1707899b5cffba712eaa67ae7d32cc63edb21a10, publicação f63ca346519ead45aebdc4b998228745ca0f7d39. Caderno docs/quality_forensic/README.md, notebook notebooks/executed/03_2_quality_forensic.executed.ipynb, flags e cenários CSV. 34 saídas verificadas; fonte e Bronze preservadas.
- Chave tripla ID+categoria+integração: 253 combinações em 253 linhas, zero vazios/repetições; candidato de grão técnico observado, não PK comercial certificada. 7 pares repetidos concentram-se em 4 IDs.
- Sobreposição: 47 ocorrências de 7 flags em 18 IDs (68 linhas), 16 IDs com >=2 flags. 142 IDs sem as flags analisadas; não implica ausência de outros problemas. 8 IDs compartilham divergências de Evaluation End Date e Loss Reason. Flags não são todas erros.
- 5 conflitos de estágio: 2 IDs mesma categoria e modelos diferentes, 3 IDs categorias diferentes e mesmo modelo. 0 conflitos na tripla. Todos em Signed Partner, todos Won com Term End e sem Loss Reason; todos Lost com Loss Reason, 2 com Term End. Evidência apoia hipótese de alternativas de entrega/categoria, não prova estado final nem história; não atribuir automaticamente Won.
- Sensibilidade por ID (premissa valor anual único): 36 Won, 101 Lost, 18 Evaluation, 5 Ambiguous; valor associado aos 5 = 974667. Win rate diagnóstico 36/137 = 26,28% entre fechados sem conflito; extremos 36/142 = 25,35% e 41/142 = 28,87%; valor anual Won varia 15989661 a 16964328. Não são KPIs certificados nem receita realizada.
- Decisões candidatas: preservar grão triplo e linhagem, bridge distinta ID+categoria para associação, valor no grão ID com premissa documentada; status Ambiguous com flag e cenários até regra final. Revisar no gate, não aplicar Silver agora. Próxima investigação Teacher: Call Data. O gate ainda não foi concluído.

## Data Quality 03.3 — Call Data iniciado
- Testar identidade, padrões conjuntos de ausência, duplicatas, atribuição, datas e elegibilidade por janela. Corte diagnóstico pela maior data válida e cenário de prazo de entrega. Nenhuma Silver; validação pendente.

## Data Quality 03.3 — Call Data executado e validado
- Run 47763649551: sucesso; código 5bbb69571ede08b7652befcfc17696c787535e5a, publicação 5f58fa91e5361b918341726ae1a7507cedb4dd9e. Caderno docs/quality_calls/README.md, notebook notebooks/executed/03_3_quality_calls.executed.ipynb, flags e janelas CSV. 31 saídas verificadas; Bronze e XLSX preservados.
- 867 linhas, 500 IDs preenchidos/distintos, zero repetição não vazia; 367 linhas possuem apenas Date, com ID/Account/Owner ausentes simultaneamente. 230 linhas em duplicatas exatas, 132 excedentes, todas sem ID; nenhuma duplicata exata entre as 500 identificadas. Data isolada não permite reconstruir identidade. Correspondências textuais por data: 12 sem candidato, 213 com um, 142 com múltiplos. Não inferir vínculo.
- 4 datas não convertíveis, todas 09/31/2026: uma com ID 294 (linha Excel 295), três sem ID. 863 datas válidas, 499 com ID e 364 sem ID. Nenhuma data com ambiguidade de mês/dia conforme o teste. 500 linhas associáveis a 83 contas; 499 elegíveis pela política candidata ID único+conta+data válida, também com owner.
- Corte candidato maior data válida 2026-11-30; janela (corte-N meses,corte] em dias. 6 meses: 242 elegíveis/79 contas, 420 linhas com data válida (178 sem conta); 12 meses: 499/83 contas, 863 linhas válidas (364 sem conta). Cenário prazo 2026-12-07: 233/79 e 489/83. Não são KPIs finais. Confirmar corte no gate; não confundir ausência observável com inexistência de interação.
- Disposição candidata: preservar raw e flags, separar 367 registros sem identidade/conta e 1 identificado com data impossível para revisão, sem imputação; agregar chamadas elegíveis por conta antes de enriquecer tracker. Não descartar raw. Próximo bloco Teacher: qualidade temporal de Opportunity Data; canais/completude/gate pendentes.

## Data Quality 03.4 — investigação temporal iniciada
- Testes de validade, ordem contratual, completude por estágio, variações por ID e alertas temporais. Corte de 30/11/2026 apenas candidato, não snapshot confirmado. Nenhuma Silver; execução pendente de validação.

## Data Quality 03.4 — qualidade temporal executada e validada
- Run 47798552508: sucesso; código 26b7d6d48bc665c5870fa7b934b2fa00bc4e6285, publicação 1e386dd1af6dd42cb3f1042508551a757d030261. Caderno docs/quality_temporal/README.md, notebook notebooks/executed/03_4_quality_temporal.executed.ipynb, flags e exceções CSV. 30 saídas verificadas; Bronze e XLSX preservados.
- Term Start: 251 válidas, 2 inválidas (2026-06-31 nas linhas 138/139 do mesmo ID), nenhuma ausente. Term End: 76 válidas, 177 ausentes, zero inválidas. Evaluation End: 214 válidas, 38 ausentes, 1 inválida (9/31/2026 na linha 2). Nenhuma ambiguidade mês/dia detectada pelo teste.
- 74 pares de datas contratuais convertíveis; 3 com fim anterior ao início (todos Won, diferença de um dia); zero pares de duração zero. 18 avaliações terminam depois de Term Start (1 Won), zero após Term End: alertas, não erros demonstrados. União de datas inválidas e ordem invertida: 6 linhas e 5 IDs.
- Todas as 43 linhas Won têm início/fim preenchidos; 42 pares convertíveis, 39 pares com ordem válida; 4 linhas/4 IDs não elegíveis para duração. 210 linhas não Won têm algum campo contratual preenchido (192 Lost e 18 Evaluation); 28 Lost e 5 Evaluation têm Term End preenchido. Não interpretar como vigência de contrato assinado. Variações de datas válidas por ID: start 8, end 1, evaluation 11 no conjunto geral; zero divergências no subconjunto Won.
- Corte candidato 30/11/2026 (não snapshot comprovado): 25 linhas Won/24 IDs com Term End anterior, 10 linhas/10 IDs Data Evaluation com Evaluation End anterior, 0 início Won futuro. Duração diagnóstica em 39 linhas Won: mediana 211 dias, média 219,15, Q1 107,5, Q3 341, min 57, max 364; não é ciclo de venda nem métrica por oportunidade única.
- Disposições candidatas: preservar raw; invalidar apenas interpretação das datas impossíveis; pares invertidos não elegíveis para duração sem imputar/swap; preservar status/valor, sinalizar semântica das datas fora de Won, não inferir estado final ou vigência a partir do corte. Próximo bloco Teacher: Channel Activity, completude condicional e Quality Gate; sem Silver.

## Data Quality 03.5 — Channel Activity iniciado
- Testar unicidade, cobertura, domínio, zeros, extremos por canal, integridade referencial e comparabilidade temporal. Não recomendar escala nem tratar dados; validação pendente.

## Data Quality 03.5 — Channel Activity executado e validado
- Run 47804365832: sucesso; código 197e0565f210d29a5c783119d26dfec8ef190dfa, publicação f5441e7fa2bda874bcb8d8f222f9d2133fe5fc98. Caderno docs/quality_channels/README.md, notebook notebooks/executed/03_5_quality_channels.executed.ipynb, flags e descritivos CSV; 31 saídas verificadas. Bronze e XLSX preservados.
- 35 chaves distintas canal-trimestre, zero repetidas/vazias, 7 canais × 5 trimestres (2025 Q4 a 2026 Q4), grade completa e formato válido. Cobertura real do trimestre não certificada.
- Zero falhas de domínio (ausências, não numéricos, negativos ou fracionários). Uma linha outreach=meetings=0; nenhuma reunião sem outreach, reunião > outreach ou outreach positivo sem reunião. Zero legítimo candidato, não nulo.
- IQR global: limite superior 80,25; 7 extremos: 5 Cold Outbound (420–560 touches por trimestre), 2 Conference (85 e 96). Cold Outbound mediana 480, Conference 52, demais canais medianas 6–25; diferenças estruturais de escala, não erro comprovado. Preservar extremos. Apenas 5 observações por canal, sem inferência robusta.
- Todos os 7 canais correspondem entre fontes, zero IDs com canal divergente. Join bruto por canal gera 1265 linhas; agregar fatos independentemente. Todos os canais têm denominador agregado positivo, mas linha 0/0 deve produzir N/A. Sem datas de aquisição/fechamento, coortes não conciliáveis; sem custos, não calcular ROI/CAC; Q4 2026 potencialmente parcial. Meetings/touches é razão descritiva, não conversão por lead.
- Próximo bloco Teacher: completude condicional das oportunidades e Quality Gate. Sem tratamento aplicado. Não decidir escala/teste/parada nesta fase.

## Data Quality 03.6 — completude condicional iniciada
- Testes de aplicabilidade por estágio, owners por função, domínios fechados, campos-chave e identidade residual (formato e pares candidatos), sem correção. Validação pendente.

## Data Quality 03.6 — completude condicional executada e validada
- Run 47806322178: sucesso; código be8e8084fb8d07a4acaec6ed6dd193d09e4c21e4, publicação c7ebda9d4caeb071514a907b73b1acfbde6680b4. Caderno docs/quality_conditional/README.md, notebook notebooks/executed/03_6_quality_conditional.executed.ipynb, flags e candidatos de ID CSV; 28 saídas verificadas. Bronze e XLSX preservados.
- Loss Reason: 192/192 Lost preenchidos, 61/61 não Lost vazios conforme aplicabilidade. Term Start/End: 43/43 Won preenchidos (validade e ordem são testes separados, 4 linhas não elegíveis para duração). Evaluation End Date: 18/18 Evaluation preenchidos, 1 inválida. Consolidated Owner 253/253 preenchidos.
- Owners: 217 linhas com todas funções, 21 sem Partnerships Owner (17 IDs, integralmente sem valor no próprio ID), 15 sem Data Strategy Owner (4 IDs, integralmente sem valor no próprio ID). União 36 linhas/21 IDs, sem interseção entre ausências de funções; zero recuperáveis por outra linha do mesmo ID, zero conflitos não vazios nos três campos. Ausência de Partnerships Owner: 14 Lost, 3 Won, 4 Evaluation. Data Strategy Owner: 15 Lost. Preservar nulos por função; não substituir por Consolidated Owner. Reporte por Consolidated Owner mantém completude observada.
- Domínios candidatos Stage, Partner Status e Opportunity Type aprovados (Expansion é rótulo observado compatível com definição); todos os oito campos críticos testados preenchidos; valor anual sem valores ausentes, não numéricos, não finitos, negativos ou zero. Não certifica cadastro externo.
- Identidade residual: 159 IDs com 18 caracteres e prefixo 006; um com 19 caracteres e prefixo 900. Remover o primeiro 9 de 9006EY000002qcKoYAI produziria 006EY000002qcKoYAI existente. Comparação: 1 vs 8 linhas; contas distintas, valores distintos, 8 de 15 atributos divergem, categorias sem interseção. **Não fundir nem remover o 9 automaticamente:** isso violaria a regra do enunciado de um ID por conta. Preservar ID original com flag de formato; solicitar confirmação da origem se possível. 160 IDs textuais permanecem cenário candidato, não certificados externamente.
- Próximo bloco Teacher: Quality Gate, registro integrado de regras e matriz por KPI, decidir políticas e reconciliar riscos residuais antes de Silver. Não aplicar tratamentos ainda.

## Data Quality 03.7 — Quality Gate iniciado
- Consolidar sidecars e regras, reconciliar identidade e status, testar não aditividade por segmento, registrar matriz KPI e contrato de entrada na Silver. Gate pós-tratamento não executado. Validação da execução pendente.

## Data Quality 03.7 — Quality Gate de entrada executado e validado
- Run 47807619863: sucesso; código 0e27611bce02022caf8b678589385a0c0c5e44b9, publicação 8eddc56245fc58139ff0d63b42c3a5110e6369fe. Caderno docs/quality_gate/README.md, notebook notebooks/executed/03_7_quality_gate.executed.ipynb, DQ_GATE_RULES.csv e DQ_GATE_KPI_MATRIX.csv. 33 saídas verificadas, cinco sidecars reconciliados por chave, Bronze/XLSX intactos.
- Gate de entrada aprovado com restrições para implementação da Silver, sujeito à revisão de Julio. 19 regras integradas; 21 usos na matriz (2 elegíveis, 15 condicionais, 4 bloqueados). Nenhum indicador final certificado; validação pós-tratamento e idempotência pendentes.
- Reconciliados 253 linhas de oportunidade, 160 IDs, 246 associações ID-categoria, 83 contas; 36 Won (15989661), 101 Lost (39482334), 18 Evaluation (976508), 5 Ambiguous (974667); soma candidata por ID 57423170. Preservar ID de formato anômalo e estados originais; Ambiguous não é estágio oficial do CRM. Win rate apenas entre fechados classificados e sensibilidade explícita.
- 17 contas com múltiplos status, zero com múltiplos times, 40 com múltiplos canais, 39 com múltiplas categorias; 32 IDs multategoria. Tracker por conta mantém visíveis status e detalhes de ID. Categoria usa associação distinta ID-categoria, valor integral por ID não aditivo entre categorias; chamadas contam contas distintas por segmento, não atribuir à oportunidade sem evidência. Totais diretos do fato, sem somar segmentos sobrepostos.
- 867 linhas Call Data, 499 elegíveis, 368 exceções; 242 chamadas 6m/499 12m no corte candidato 30/11/2026. 6 linhas de oportunidade com falha temporal demonstrável; 36 linhas com owner de função ausente. 35 linhas canal-trimestre preservadas. Sem inferência de ROI/CAC, ciclo/velocidade, coortes ou vigência atual.
- Próximo bloco Teacher: implementar Silver conforme regras, preservar raw/linhagem/flags, reconciliar dados e testar idempotência. Depois, gate de saída e modelagem dimensional. Entrega final XLSX/Sheets formula-driven continua obrigatória. Sincronização com Drive não verificada.

## Silver 04 — implementação iniciada
- Julio autorizou construir Silver após gate de entrada. Notebook 04 e workflow materializam seis tabelas, flags e linhagem, Decimal/DATE, Parquet e DuckDB; reconciliação e repetição completa. Gate de saída separado. Execução pendente de validação.

- Primeira execução 47809349828 interrompida na persistência: catálogo silver e schema silver ambíguos no DuckDB. Correção: referência totalmente qualificada silver.silver.<tabela> e CREATE SCHEMA silver.silver. Nenhum artefato publicado nesta primeira execução.

## Silver 04 — implementação e validação técnica concluídas
- Execução 47809550475: sucesso; código 7cd70a9288a0531e4e7b557687c42b76f2ee481a, publicação 966d274531627e1dd8c5c51a42eaafecf0a64406. Primeira tentativa 47809349828 falhou por ambiguidade do catálogo/schema; corrigida com silver.silver.<tabela>. Artefatos não publicados na tentativa falha.
- Notebook notebooks/04_silver.ipynb, executado notebooks/executed/04_silver.executed.ipynb; caderno docs/silver/README.md (30 saídas), SILVER_FINDINGS.md, SILVER_VALIDATION.csv. Parquet e manifest de schema/linhagem persistentes em data/silver; DuckDB no artifact da execução. Artefato: [{"id":16054677655,"name":"silver-build","expires_at":"2026-12-21T11:23:42Z"}].
- Seis tabelas: opportunity_detail 253, opportunity 160, opportunity_category 246, call_data 867, call_exceptions 368 (subconjunto), channel_activity 35. Raw, source_row e SHA256 preservados; cinco sidecars reconciliados; valores Decimal(38,6), datas DATE. 5 Ambiguous, 39 linhas Won com duração calculável; valor por ID 57423170. Chamadas 499 elegíveis, 242/499 nas janelas 6/12 meses com corte 30/11/26. Outreach 3016, meetings 310; 7 extremos e 1 denom. zero preservados.
- 80/80 verificações aprovadas: contagens, chaves, integridade, preservação raw, flags, valores e roundtrip Parquet. Transformações reexecutadas integralmente e tabelas substituídas no mesmo destino; hashes dos seis Parquet e do manifest idênticos; hashes Bronze e XLSX intactos. Idempotência lógica/Parquet comprovada nesta execução, não igualdade binária do DuckDB entre ambientes.
- Próximo bloco: Quality Gate de saída formal, revisar risco residual, matriz de KPIs, documentação e handoff; depois modelagem dimensional. Sem Gold, sem KPI final ou planilha formula-driven nesta etapa. Drive ainda não sincronizado/verificado.

## Quality Gate de saída 05 — iniciado
- Auditoria independente dos Parquet publicados, leitura do XLSX em memória, reconciliação por regra, joins agregados, não aditividade, matriz de elegibilidade e handoff. Não reconstruir Bronze/Silver; execução pendente.

## Quality Gate de saída 05 — concluído e validado
- Run 47810758324: sucesso; código 9fc61330f90db714eb818b2228eb94a0408b33d7; publicação 17e7b247944c9e44247578a5d9c739bb733ef8f2. Caderno docs/silver_exit_gate/README.md (28 saídas), notebook notebooks/executed/05_silver_exit_gate.executed.ipynb; EXIT_VALIDATION.csv, EXIT_RULE_REGISTER.csv, EXIT_KPI_MATRIX.csv, EXIT_GATE_FINDINGS.md e SILVER_HANDOFF.md.
- 172/172 novas verificações aprovadas; 80 testes históricos conferidos, não reexecutados. Seis Parquet, hashes, schemas, contagens e manifesto reconciliados; comparação direta dos 25 campos raw das três fontes com XLSX, toda a população. Bronze não reconstruída; Silver e XLSX inalterados.
- 19 regras com evidência: 10 controladas e 9 com restrições residuais; 2 usos elegíveis, 15 condicionais, 4 bloqueados. Gate de saída aprovado com restrições para modelagem dimensional, não publicação de KPIs finais; acurácia externa não certificada, Gold e fórmulas ainda pendentes.
- Drill-across por canal e agregação de chamadas por conta testados; totais sem fan-out. Soma por categoria: 246 IDs contabilizados por associação vs 160 distintos; 97404675 valor integral atribuído vs 57423170 total direto; 1374 chamadas somadas por categoria vs 499 distintas no período. Não aditividade explicitada. Não imputar, não ratear sem premissa e não somar segmentos sobrepostos.
- Handoff formal em docs/silver_exit_gate/SILVER_HANDOFF.md. Próximo bloco Teacher: modelagem dimensional Kimball (processos, grãos, dimensões conformadas e fatos, bridge e medidas; desenhar antes de construir). Criar branch de modelagem a partir do checkpoint conferido quando autorizado; manter baseline main estável. Sincronização Drive não verificada. Nenhuma Gold/planilha final nesta etapa.

## Modelagem dimensional 06 — desenho lógico proposto
- Branch modelagem-dimensional criada a partir de c4accfe37756bf56ff53bdc937823761b1b31b3b; main preservada. Leitura do handoff, manifest Silver e templates; proposta Kimball de três fatos, bridge de categoria, oito dimensões, Bus Matrix, contratos de medidas e testes de aceitação em docs/dimensional_model/README.md. Degenerate dimension como conceito complementar Teacher. Sem DDL materializado, execução ou Gold; revisão de Julio e implementação pendentes.

## Modelagem dimensional 06.1 — dimensões iniciadas
- Criar oito dimensões em Gold parcial, validar cobertura FK, chaves, schemas e idempotência. Role-playing dimension como conceito complementar. Sem fatos, bridge materializada, marts ou KPIs finais. Execução pendente.

- Primeira execução 47883595844 interrompida em consulta de conferência do calendário por alias reservado days. Renomeado total_days; sem publicação de dados da primeira tentativa.

## Modelagem dimensional 06.1 — dimensões construídas e validadas
- Run 47883816848: sucesso; código 5ca17ca1a5355eda1b68debd6d161f296aede00f; publicação bb47e2a4daee42b3b5a2e45084457c5e91380bbb. Primeira tentativa 47883595844 falhou por alias reservado days em consulta de calendário, corrigido para total_days. Nenhum dado publicado na tentativa falha.
- Oito dimensões Parquet: account 83, category 19, channel 7, date 1095 (2025-01-01 a 2027-12-31), owner 30 (29 rótulos observados + 1 desconhecido, key 0), quarter 5, status 4, team 5. Manifest data/gold/dimensions_manifest.csv; notebook executado notebooks/executed/06_1_dimensions.executed.ipynb e docs/dimensional_model/dimensions/README.md (37 saídas).
- 115/115 verificações aprovadas; 15 relacionamentos candidatos testados sem multiplicação e sem FK não resolvida. Owner ausente em 17 IDs de Partnerships, 4 de Data Strategy, zero reporting/call elegível; datas contratuais consolidadas ausentes em 124 IDs por papel (não aplicabilidade/qualidade, não órfãos). Parquet e manifest idênticos após reconstrução; Silver/XLSX intactos. Chaves ROW_NUMBER determinísticas apenas neste conjunto fixo; para incremental preservar mapa de chaves. Date e quarter usam chaves inteligentes, cobertura trimestral não certificada. Identidade pessoal por rótulo não confirmada.
- Conceito complementar Teacher: role-playing dimension. Próximo bloco: materializar fatos e bridge, usando as dimensões publicadas e testando PK/FK, contagens, valores, não aditividade e linhagem. Gold ainda parcial; sem fatos, marts, KPIs finais ou planilha. Main permanece baseline c4accfe37756bf56ff53bdc937823761b1b31b3b. Drive não sincronizado/verificado.

## Modelagem dimensional 06.2 — fatos e bridge iniciados
- Materializar três fatos e bridge usando dimensões publicadas; PK/FK, reversão de chaves, reconciliação, não aditividade, idempotência e SQL de carga. Execução pendente. Sem marts/KPIs finais.

## Modelagem dimensional 06.2 — fatos e bridge construídos e validados
- Run 47884776475: sucesso na primeira tentativa; código b03d88f52786d33a7b7241cd4001bd84c8395911; publicação 2c4b9ec8b875b3fec2c44cbd9beab1dde65c9d45. Notebook executado notebooks/executed/06_2_facts.executed.ipynb, caderno docs/dimensional_model/facts/README.md (32 saídas), FACTS_VALIDATION.csv, FACTS_DDL.sql, FACTS_LOAD.sql e FACTS_FINDINGS.md.
- Quatro Parquet: fact_opportunity 160, fact_call 499, fact_channel_activity 35, bridge_opportunity_category 246. Manifest data/gold/facts_manifest.csv. 102/102 testes passaram; quatro PKs e 16 FKs efetivas no DuckDB; Parquet não carrega restrições de FK, precisa auditoria independente. Reversão de chaves e atributos comparada com Silver por registro; linhagem e flags preservadas; hashes idênticos após reconstrução de fatos/bridge; Silver, dimensões e XLSX intactos.
- Totais reconciliados: 57423170 valor anual por ID, 5 Ambiguous/974667, 36 Won/101 Lost/18 Evaluation, 242/499 chamadas 6/12m, outreach 3016, meetings 310; bridge 253 linhas de origem. Não aditividade reproduzida no modelo: 246 vs 160 IDs, 97404675 vs 57423170 valor anual atribuído/direto, 1374 vs 499 chamadas somadas por categoria/diretas. Drill-across validado por canal sem fan-out. Conceito complementar Teacher: factless fact table/bridge de associação.
- Próximo bloco Teacher: validação integrada independente dos 12 Parquet (oito dimensões, três fatos, bridge), sem reconstrução; liberar modelo para marts/consumo e planilha formula-driven. Nenhum KPI final, decisão de canal ou entrega do case ainda. Main preservada em c4accfe37756bf56ff53bdc937823761b1b31b3b; Drive não sincronizado/verificado.

## Modelagem dimensional 06.3 — auditoria integrada iniciada
- Auditar 12 Parquet sem reconstrução, PK/FK, fidelidade, partições exclusivas, testes metamórficos de categorias e matriz KPI. Sem marts ou planilha. Execução pendente.

## Modelagem dimensional 06.3 — validação integrada concluída
- Run 47887485835: sucesso na primeira tentativa; código 0b67b162fd22a49692c64bd88aeb34c81345f7b3; publicação 30c3ed35d7ed48af85607b87cda690ab0d704e73. Caderno docs/dimensional_model/validation/README.md (23 saídas), notebook notebooks/executed/06_3_model_validation.executed.ipynb, MODEL_VALIDATION.csv, MODEL_FK_AUDIT.csv, MODEL_KPI_HANDOFF.csv e MODEL_FINDINGS.md.
- 693/693 novas verificações aprovadas, 217 testes históricos conferidos (não reexecutados); 12 Parquet Gold e 6 Silver verificados por hash, schema e contagem; 12 PKs e 16 relações FK auditadas, zero órfãos, sem fan-out. Fatos e bridge revertidos para conteúdo Silver com EXCEPT ALL bidirecional. Silver, Gold e XLSX intactos.
- 191 conjuntos de categorias testados contra Silver (19 individuais, 171 pares, conjunto completo), 171 pares com invariância de ordem/repetição e limites da união. Exemplo de sobreposição real: E-commerce Transaction Data 32 IDs, Food Delivery Order Data 27 IDs, interseção 14, união 45. Valores integrais por categoria 14227212 e 13367892, união 22004925. Não somar segmentos sobrepostos. Conceito complementar Teacher: metamorphic testing.
- Modelo aprovado com restrições para Data Marts, 2 usos elegíveis, 15 condicionais, 4 bloqueados. Sem certificação externa, marts, KPI final, planilha ou recomendação comercial. Próximo bloco: construir camada de consumo/Data Marts (tracker por conta e detalhe por ID, resumos channel/team/category; medidas e sensibilidade), depois planilha formula-driven e Business Analytics. Main preservada no baseline, Drive não sincronizado/verificado.

## Gold 07 — Data Marts iniciados
- Materializar tracker por conta, detalhe ID e resumos canal/time/categoria, sensibilidade, reconciliação independente Silver, razão das somas e idempotência. Sem planilha final/recomendação. Execução pendente.

## Gold 07 — Data Marts construídos e reconciliados
- Run 47889802569: sucesso; código b7f948deae1a8b0e7b1c5d4d22f061a519974ccd; publicação ab2e6c3195e1bb6559d83ad0f5bbf829f96d7c86. Caderno docs/marts/README.md (23 saídas), notebooks/executed/07_data_marts.executed.ipynb, MARTS_BUILD.sql, MARTS_VALIDATION.csv, MARTS_KPI_HANDOFF.csv, CSVs de referência e Parquet em data/marts/ com manifesto.
- 1481/1481 testes aprovados: reconciliação independente por segmento com Silver de contagens, valores, chamadas, razões e sensibilidade; hashes Parquet/CSV/manifest idênticos após reexecução, Silver/Gold/XLSX intactos. Cinco marts: account_tracker 83, opportunity_detail 160, channel_performance 8 (7+total), team_performance 6 (5+total), category_performance 20 (19+total). Tracker mostra múltiplos estados, owner observado/ausência, atributos e detalhe ID. Calls por conta distinta; total categoria direto, não soma.
- Total 160 IDs, 36 Won,101 Lost,18 Eval,5 Ambiguous; valor anual estimado 57423170, won 15989661, eval 976508, ambíguo 974667; 3016 outreach,310 meetings; win rate classificado 26.2774%, sensibilidade 25.3521–28.8732%; valor ganho por meeting 51579.55, cenário alto 54723.64. Média simples taxas de canal 40.223%, ponderada pelos fechados 26.277%, igual à razão das somas. Conceito complementar Teacher: agregação ponderada pela exposição. Sem conclusão causal nem recomendação de canais ainda.
- Próximo bloco: construir planilha formula-driven em inglês (tracker e detalhe, resumos por channel/team/category conforme template, fórmulas, notas, premissas, auditoria; reconciliar com marts). Depois recomendação comercial e Parte 2 operating cadence, apêndice AI. CSVs são referências de verificação, não entrega final. Não alegar certificação comercial. Main permanece baseline; Drive não sincronizado/verificado.

## Entrega 08 — planilha Part 1 formula-driven construída e reconciliada
- Extração dos insumos em GitHub Actions: run 47892119577, código 75515f23e0be458cfd652c152692a8a14ebb2766, artefato 16093380033 (até 21/12/2026). Script scripts/export_workbook_inputs.py verifica hashes e contagens Gold/Silver/Marts, exporta inputs, links, exceções e referências independentes.
- Arquivo XLSX criado no ambiente de preparação de arquivos com artifact_tool: YipitData_Part1_Account_Tracker_and_Performance.xlsx (268311 bytes; SHA256 b55e23b869da4ab542c53d0878771a05ea7681aaef2857f5ec763864084d4b66). 12 abas; 83 contas, 160 oportunidades, 499 calls, 35 atividades, 246 links ID/categoria, 231 links categoria/conta, 83 time/conta, 872 atributos observados, 368 exceções. Read Me, tracker, summary com 3 seções, inputs e Validation.
- 2.401/2.401 células de resultado (numéricas e textuais) reconciliadas com referência independente Gold e abas de auditoria com fórmulas; 9.897 células de fórmula no XLSX, 0 erros armazenados, 156 fórmulas de string vazia sem valor cache intencional. Primeira validação revelou 12 divergências de COUNTIFS sobre owner em branco no motor de cálculo; correção via flags ISBLANK e SUMIF, nova reconciliação sem divergências. Inspeção visual e integridade ZIP concluídas. Testado no motor artifact_tool, não aberto em Excel/Sheets de produção. Dados preparados pelo GitHub; montagem/avaliação das fórmulas no ambiente local de arquivo, sem reprocessar as análises.
- Links de atributos e associações são insumos da fotografia validada; não suportam refresh automático de novos registros ou mudanças de pertencimento sem regenerar exportação. Janelas de chamadas recalculam pelo cutoff. Referência de auditoria fixa; atualizar com cenário correspondente ao mudar cutoff. Campos e métricas solicitados no enunciado contemplados; moeda não certificada; limitações preservadas. XLSX entregue no chat, não publicado no GitHub nem sincronizado no Drive. Recomendação de canais (scale/test/stop), Part 2 operating cadence e apêndice AI/validação ainda pendentes; não submetido à YipitData.
- Próximo bloco Teacher: Business Analytics, avaliar os canais com evidência, tamanho amostral, sensibilidade e limites de atribuição; gerar recomendação curta em inglês; depois Parte 2 e apêndice. Main preservada. Deadline 07/12/2026 18h BRT.

## Business Analytics 09 — investigação iniciada
- Análise de canais com Wilson, stress de concentração, mix de tipo, perdas e critérios reversíveis de alocação. Execução pendente.

## Business Analytics 09 — decisão por canal concluída
- Run 47895641737, código d28e08212fb80d84e31a4c628a9c4cf5eaf5c362, publicação 1f555a328acc2aea1afa46b22471943ec30c6758; sucesso, 22 saídas. Notebook notebooks/executed/09_channel_decision.executed.ipynb; docs/business_analytics/CHANNEL_DECISION_EVIDENCE.csv, CHANNEL_LOSS_REASONS.csv, CHANNEL_TYPE_MIX.csv, CHANNEL_ACTIVITY_OBSERVED.csv e recomendação em CHANNEL_RECOMMENDATION.md. Hashes de inputs mantidos.
- Critério proposto (não meta oficial): escala controlada se win rate pessimista e valor/meeting sem maior win acima da referência observada 26.28% e 51579.55; amostra <10 alerta. Pausar expansão atual se último nos dois indicadores e n>=20. Resultado: Investor Network escala piloto limitado, 5 testar/manter (Internal prioridade, Expert, Referral, Advisor, Conference), Cold pausar ampliação atual e testar redesign, preservar pipeline. Investor 7/9, 8 contas fechadas, 26.2% valor ganho, 190414/meeting, sem maior conta 119414; Internal 8/15, 53.33%, low 47.06%, 67543.5/meeting, sem maior win 50565.24 (próximo do benchmark), sem maior conta 49499.67. Cold 79.9% touches, 14.3% valor ganho, 5/54, 24873.91/meeting, 39 contas fechadas; motivos Lost 13 falta de necessidade/despriorização,7 data fora do processo,8 Error/Duplicate, podem se sobrepor. Mix por tipo não elimina diferença observada, sem controle causal. Wilson 95% como diagnóstico binomial sob independência hipotética, não inferência calibrada. Valores não receita/ROI, sem moeda, custos ou coortes.
- Recomendação em inglês redigida no repo, ainda não incorporada ao XLSX ou documento final. Próximo: Part 2 operating cadence design, apêndice AI e revisão/entrega. Drive não sincronizado; main preservada.

## GTM Engineering 10 — operating cadence draft
- Consulted CXL ICP Modelling and Targeting with AI and ABM List Building with AI actual slides (private Library) plus exact exercise Part 2. Adapted buyer acquisition to data-supplier partnerships. Draft English rollout email and rationale in docs/operating_cadence/ROLLOUT_EMAIL.md and DESIGN_RATIONALE.md. Asana single operational queue, owner email digest, fit vs access, verified paths, provisional WIP cap, async week, timeout/backups/opt-out, automation with human-send boundary, cohort reporting. No external actions or implementation. Proposed SLAs/caps subject to pilot. Next: final document with recommendation + rollout email + AI disclosure, workbook and submission review. Main preserved; Drive not synchronized.

## Entrega final 11 — consolidada para revisão do candidato
- Dois entregáveis principais em inglês: YipitData_Part1_Account_Tracker_and_Performance.xlsx (SHA256 b55e23b869da4ab542c53d0878771a05ea7681aaef2857f5ec763864084d4b66, 268311 bytes), YipitData_Executive_Submission.pdf (SHA256 514377d51ef35afb4557d70732c277c3a9c6dba66257864241a52b4a90b6ee2b, 99670 bytes, seis páginas); versão Word editável YipitData_Executive_Submission.docx (SHA256 65f46edd8cec060296c74a0d20b348b4f1d1030e2994db151eeed2de58f20801, 45870 bytes). Arquivos entregues no chat, não publicados no repositório.
- Enunciado reaberto: tracker e três resumos formula-driven, recomendação curta, rollout email detalhado com exceções e automação, apêndice IA. Documento inclui recomendação revisada, cadência, premissas/tratamentos, uso de IA e limitações. Renderização e inspeção visual das seis páginas; integridade ZIP e PDF conferidas. XLSX preservado byte a byte, 12 abas, 9.897 fórmulas e zero erros armazenados; cache da aba Validation confirma 2.401/2.401. Validação de cálculo original via artifact_tool, não Microsoft Excel/Google Sheets nativos. Não confundir snapshot com integração viva.
- Repositório confirmado público; fontes e artefatos versionados anteriormente por autorização do usuário, sem confirmação de autorização da empresa para divulgação. Apêndice registra uso de IA/GitHub e necessidade de revisar acesso. Não publicar novos binários aqui, não alterar visibilidade sem autorização. Não sincronizado no Drive e não submetido. Revisão pelo candidato e autorização de compartilhamento pendentes. Deadline 07/12/2026 18h BRT.
