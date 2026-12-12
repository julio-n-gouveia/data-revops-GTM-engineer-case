# 06 | Modelagem dimensional — desenho lógico proposto

Baseline Silver aprovada no gate de saída: c4accfe37756bf56ff53bdc937823761b1b31b3b. Status: desenho para revisão Teacher, sem materialização Gold. Fontes: data/silver/silver_manifest.csv; docs/silver_exit_gate/SILVER_HANDOFF.md; EXIT_KPI_MATRIX.csv; templates do XLSX observados em docs/quality_gate/README.md. Enunciado exige tracker consolidado por conta e três seções formula-driven (Source Channel, Team, Data Category).

## 1. Processos, grãos e tipos de fato

| Processo | Objeto | Uma linha representa | Chave natural | Tipo e origem | Linhas esperadas |
|---|---|---|---|---|---:|
| Gestão de oportunidades | fact_opportunity | uma oportunidade no estado observado no extrato | opportunity_id | estado observado único, não snapshot periódico/acumulativo comprovado; silver.opportunity | 160 |
| Interações | fact_call | uma chamada identificada, atribuível e datada | unique_id | transacional; silver.call_data eligible_account_call=true | 499 |
| Aquisição | fact_channel_activity | atividade de um canal em um trimestre | source_channel + quarter | agregado periódico de fluxo, não estoque; silver.channel_activity | 35 |
| Associação de categoria | bridge_opportunity_category | pertencimento de uma oportunidade a uma categoria | opportunity_id + category_key | associação sem medida econômica; silver.opportunity_category | 246 |

Não criar fact_stage_transition, fact_revenue, nem snapshot periódico de oportunidade: fonte não contém histórico. Detalhe de integração, loss reasons e datas originais permanecem em silver.opportunity_detail (253); acesso de auditoria por ID/linhagem, sem somar valores replicados. Exceções de chamadas (368) permanecem em Silver. Não criar outra cópia física sem necessidade.

## 2. Dimensões e chaves

| Dimensão | Chave natural observada | Chave analítica proposta | Atributos/fonte e ressalva |
|---|---|---|---|
| dim_account | account | account_key | nome exato observado; 83 contas; sem cadastro/ID externo |
| dim_channel | source_channel | channel_key | nome observado, união opportunity e channel_activity; 7 canais |
| dim_team | team_name | team_key | nome observado em opportunity; 5 times |
| dim_category | data_category | category_key | nome observado em opportunity_category; 19 categorias |
| dim_owner | owner label | owner_key | união dos nomes observados em consolidated_owner, partnerships_owner, data_strategy_owner e call.owner; identidade pessoal entre fontes não comprovada. Rotular como nome observado; não afirmar que homônimos representam a mesma pessoa. Papel distinto por FK |
| dim_status | analytic_status | status_key | 4 estados analíticos; Ambiguous é política do case, não estágio oficial. Sem ordenação de funil inventada |
| dim_date | calendar_date | date_key (YYYYMMDD) | calendário derivado de intervalos de datas válidas, inclusive limites das janelas; papéis call_date, contract_start, contract_end |
| dim_quarter | quarter | quarter_key (YYYYQ) | ano, trimestre, início/fim calendários; cinco trimestres observados; último potencialmente parcial |

Chaves substitutas inteiras determinísticas para membros observados (ordenar domínio; chave 0 para ausência de owner, preservar indicador de ausência); se atualização incremental futura, manter mapeamento estável em vez de renumerar. Datas opcionais ficam NULL ou membro Unknown explícito conforme DDL; nunca imputar. Status, tipo de oportunidade e partner status são atributos observados; manter type/partner status como colunas do fato neste escopo. Integration Model e motivos de perda multivalorados permanecem em Silver e nos conjuntos de detalhe; não criar dimensão sem necessidade atual. Sem SCD2 por falta de histórico; dimensões representam cadastro observado.

## 3. Bus Matrix

D = FK direta; P = papel de FK; B = associação via bridge; I = indireta por conjunto distinto de contas, NÃO FK e não atribuição da chamada a uma oportunidade.

| Processo | Conta | Canal | Time | Categoria | Owner | Status | Data | Trimestre |
|---|---|---|---|---|---|---|---|---|
| Opportunity | D | D | D | B | P (3 papéis) | D | P (início/fim contratual) | — |
| Call | D | — | I | I | P (call owner) | — | D (call date) | — |
| Channel Activity | — | D | — | — | — | — | — | D |

Não usar data de contrato como data de aquisição/fechamento nem relacionar trimestre de atividade a oportunidade sem evidência. Para chamadas por time/categoria, derivar conjuntos DISTINCT account_key, team_key / category_key das oportunidades observadas; semijoin com fact_call para contar cada chamada uma vez no segmento. São associações de conta, não atribuição causal ou histórica. Total geral direto de fact_call, não soma de segmentos.

## 4. Diagrama lógico (cardinalidades propostas)

```mermaid
erDiagram
    DIM_ACCOUNT ||--o{ FACT_OPPORTUNITY : account
    DIM_ACCOUNT ||--o{ FACT_CALL : account
    DIM_CHANNEL ||--o{ FACT_OPPORTUNITY : source
    DIM_CHANNEL ||--o{ FACT_CHANNEL_ACTIVITY : source
    DIM_TEAM ||--o{ FACT_OPPORTUNITY : team
    DIM_STATUS ||--o{ FACT_OPPORTUNITY : status
    DIM_OWNER ||--o{ FACT_OPPORTUNITY : reporting_partnership_strategy
    DIM_OWNER ||--o{ FACT_CALL : call_owner_label
    DIM_DATE o|--o{ FACT_OPPORTUNITY : contract_dates_optional
    DIM_DATE ||--o{ FACT_CALL : call_date
    DIM_QUARTER ||--o{ FACT_CHANNEL_ACTIVITY : quarter
    FACT_OPPORTUNITY ||--|{ BRIDGE_OPPORTUNITY_CATEGORY : id
    DIM_CATEGORY ||--o{ BRIDGE_OPPORTUNITY_CATEGORY : category
```

Degenerate dimension: manter opportunity_id e call_id no fato (identificador operacional sem atributos próprios que justifiquem uma dimensão dedicada). Bridge usa opportunity_id original, não o número de linha ou o valor do acordo. Relação multivalorada exige tratamento de medidas, não join genérico de fatos.

## 5. Medidas e contrato de consumo

- fact_opportunity: annual_deal_value DECIMAL(38,6), opportunity_count=1, status e flags de qualidade. Soma valor uma vez por ID; não receita realizada. Valor estimado no extrato, não somável através de fotografias futuras. Duração contratual opcional não aditiva para KPI de média; não é ciclo de venda.
- fact_call: call_count=1, data, account_key, call_owner_key, ID original, source_row e hash; janelas parametrizadas pelo corte candidato 2026-11-30, início exclusivo/fim inclusivo. 242 e 499 observadas. Não contar exceções.
- fact_channel_activity: outreach_volume, meetings_held (inteiros, aditivos no grão de atividade); zero legítimo, N/A para divisão por zero; janela não certificada.
- Win Rate = Won IDs/(Won+Lost classificados), excluir Ambiguous de numerador e denominador, reportar 5 casos e sensibilidade. Live Evaluations = IDs Data Evaluation; Evaluation Pipeline e Won Deal Value = soma de valor correspondente por ID.
- Won Value per Meeting = razão das somas independentes por canal; não causal, janela de oportunidades desconhecida.
- Categoria: semijoin por conjunto de IDs ou bridge com deduplicação do ID ANTES de agregar; não usar SUM(DISTINCT annual_deal_value). Valor integral por categoria, sem rateio, não aditivo. Total direto de fact_opportunity.
- Tracker: 83 linhas de conta no resumo, status e contagens por estado, detalhes por ID acessíveis, campos multivalorados exibidos em conjuntos/listas. Não escolher único status por empresa. Chamadas agregadas uma vez por conta. Part A e B finais em planilha formula-driven.
- KPI bloqueado permanece N/A: Sales Cycle/Stage Velocity, ROI/CAC, coorte, vigência/retenção.

## 6. Testes de implementação (a executar em Gold)

- PK/FK, membros desconhecidos explícitos, unicidade, cobertura sem órfãos e preservação de linhagem.
- 160 oportunidades, 499 calls, 35 atividades, 246 associações; 83 contas, 7 canais, 19 categorias, 5 times, 4 estados; domínios de owner/calendário a medir.
- 57.423.170 valor direto, 5 Ambiguous (974.667), 36 Won/101 Lost/18 Evaluation; calls 242/499, outreach 3016, meetings 310.
- Total direto por categoria versus soma não aditiva, como provado no gate de saída: 160 vs 246 IDs, 57.423.170 vs 97.404.675 valor atribuído, 499 vs 1.374 chamadas de 12m.
- Comparar drill-across com fatos independentes; zeros em denominadores N/A; fórmulas Excel/Sheets reconciliadas com Gold.
- Preservar hashes Silver e XLSX, reexecução idempotente, validar SQL e Parquet no GitHub Actions antes de publicar.

## 7. Decisão de escopo

Desenho lógico somente. Não materializar dimensões, fatos, marts ou KPIs ainda. Confirmar modelo com Julio no Teacher e construir DDL/carga na próxima etapa. O modelo não confirma acurácia de CRM, moeda, vigência ou atribuição de canal. A lista de dimensões é proposta técnica, não definição comercial da YipitData.
