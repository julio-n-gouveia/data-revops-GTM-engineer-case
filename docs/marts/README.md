# 07 | Data Marts - caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/07_data_marts.executed.ipynb)

# 07 | Gold — Data Marts
Modo Teacher. Construir cinco objetos de consumo, usando Gold dimensional auditada. Reabrir enunciado e templates. Account tracker uma linha/conta, detalhe uma linha/ID; resumos canal/time/categoria com totais diretos. Manter 5 Ambiguous separados. Razões das somas, não média das taxas. Conceito complementar: medidas não aditivas e agregação ponderada pela exposição (ratio of sums). Não criar planilha final nem recomendar canais nesta etapa; marts são referência independente para futuras fórmulas.

#### In [1] · Python


````python
from pathlib import Path
from decimal import Decimal
import hashlib,json,os
import pandas as pd
import duckdb
from IPython.display import display,Markdown
ROOT=next(p for p in [Path.cwd(),*Path.cwd().parents] if (p/"data/gold/facts_manifest.csv").is_file())
GOLD=ROOT/"data/gold"
SILVER=ROOT/"data/silver"
MART=ROOT/"data/marts"
MART.mkdir(parents=True,exist_ok=True)
OUT=ROOT/"outputs"
OUT.mkdir(exist_ok=True)
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
source=next((ROOT/"data/source").glob("*.xlsx"))
before={p:sha(p) for p in [source,*GOLD.glob("*.parquet"),*GOLD.glob("*manifest.csv"),*SILVER.glob("*.parquet"),SILVER/"silver_manifest.csv"]}
con=duckdb.connect(":memory:")
con.execute("CREATE SCHEMA gold")
con.execute("CREATE SCHEMA mart")
tests=[]
findings=["# 07 | Data Marts",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def check(name,actual,expected):
    ok=bool(actual==expected)
    tests.append({"test":name,"actual":str(actual),"expected":str(expected),"passed":ok})
    assert ok,(name,actual,expected)
def scalar(name,sql,expected):
    print("SQL executado:",sql)
    v=con.execute(sql).fetchone()[0]
    check(name,v,expected)
    return v
def query(sql):
    print("SQL executado:\n"+sql.strip())
    df=con.execute(sql).df()
    display(df)
    return df
def note(s):
    findings.append(s)
    display(Markdown(s))
check("source hash",sha(source),"42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede")
for folder,file,prefix in [(GOLD,"dimensions_manifest.csv","gold."),(GOLD,"facts_manifest.csv","gold."),(SILVER,"silver_manifest.csv","")]:
    m=pd.read_csv(folder/file)
    for row in m.itertuples():
        path=folder/(row.table+".parquet")
        check(prefix+row.table+" hash",sha(path),row.parquet_sha256)
        con.execute(f"CREATE VIEW {prefix}{row.table} AS SELECT * FROM read_parquet('"+str(path).replace("'","''")+"')")
        check(prefix+row.table+" rows",con.execute(f"SELECT COUNT(*) FROM {prefix}{row.table}").fetchone()[0],int(row.rows))
print("DuckDB",duckdb.__version__,"| baseline dimensional verified")
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | baseline dimensional verified
````

## A. Detalhe por oportunidade e tracker por conta
Construir detalhe reversível de dimensões e fatos; preservar conjuntos JSON e campos observados, owner nulo, datas contratuais opcionais. Perdas só em Closed Lost classificado; manter motivos observados de detalhe em JSON separado para auditoria. Tracker agrega contagens por estado e valores por ID; estados múltiplos visíveis. Campos de negócio multivalorados permanecem em detalhe acessível; não escolher arbitrariamente um registro. Calls são observáveis, agregadas por conta; zero significa zero chamadas elegíveis observadas, não ausência de atividade real.

#### In [2] · Python


````python
sqls={}
sqls["opportunity_detail"]="""
SELECT f.opportunity_id,f.account_key,a.account_name AS account,s.status_name AS status,
f.annual_deal_value,r.owner_label AS consolidated_owner,p.owner_label AS partnerships_owner,g.owner_label AS data_strategy_owner,
t.team_name,c.channel_name AS source_channel,ds.calendar_date AS term_start,de.calendar_date AS term_end,
f.opportunity_type,f.partner_status,f.loss_reason,f.observed_stages_json,f.categories_json,f.integration_models_json,f.loss_reasons_observed_json,
f.term_start_raw_values_json,f.term_end_raw_values_json,f.evaluation_end_raw_values_json,
f.dq_stage_conflict,f.dq_id_format_alert,f.dq_owner_missing,f.source_rows_json,f.source_sha256
FROM gold.fact_opportunity f
JOIN gold.dim_account a USING(account_key)
JOIN gold.dim_status s USING(status_key)
JOIN gold.dim_team t USING(team_key)
JOIN gold.dim_channel c USING(channel_key)
JOIN gold.dim_owner r ON f.reporting_owner_key=r.owner_key
JOIN gold.dim_owner p ON f.partnerships_owner_key=p.owner_key
JOIN gold.dim_owner g ON f.strategy_owner_key=g.owner_key
LEFT JOIN gold.dim_date ds ON f.contract_start_date_key=ds.date_key
LEFT JOIN gold.dim_date de ON f.contract_end_date_key=de.date_key
"""
def materialize(name):
    print("SQL executado:",sqls[name].strip())
    con.execute(f"CREATE OR REPLACE TABLE mart.{name} AS "+sqls[name])
materialize("opportunity_detail")
# reusable independent aggregates; sum of annual agreement values by ID, not revenue.
measures="""COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value"""
call_agg="""SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1"""
sqls["account_tracker"]=f"""
WITH o AS (SELECT account_key,{measures},
 string_agg(DISTINCT status,' | ' ORDER BY status) AS observed_analytic_statuses,
 string_agg(DISTINCT source_channel,' | ' ORDER BY source_channel) AS source_channels,
 string_agg(DISTINCT team_name,' | ' ORDER BY team_name) AS teams,
 string_agg(DISTINCT partnerships_owner,' | ' ORDER BY partnerships_owner) AS partnerships_owners_observed,
 string_agg(DISTINCT data_strategy_owner,' | ' ORDER BY data_strategy_owner) AS data_strategy_owners_observed,
 COUNT(*) FILTER(WHERE partnerships_owner IS NULL) AS missing_partnerships_owner_ids,
 COUNT(*) FILTER(WHERE data_strategy_owner IS NULL) AS missing_strategy_owner_ids,
 string_agg(DISTINCT opportunity_type,' | ' ORDER BY opportunity_type) AS opportunity_types,
 string_agg(DISTINCT CAST(term_start AS VARCHAR),' | ' ORDER BY CAST(term_start AS VARCHAR)) AS contract_starts_observed,
 string_agg(DISTINCT CAST(term_end AS VARCHAR),' | ' ORDER BY CAST(term_end AS VARCHAR)) AS contract_ends_observed
 FROM mart.opportunity_detail GROUP BY 1),
 cat AS (SELECT f.account_key,string_agg(DISTINCT d.category_name,' | ' ORDER BY d.category_name) AS data_categories FROM gold.fact_opportunity f JOIN gold.bridge_opportunity_category b USING(opportunity_id) JOIN gold.dim_category d USING(category_key) GROUP BY 1),
 loss AS (SELECT o.account_key,string_agg(DISTINCT d.loss_reason,' | ' ORDER BY d.loss_reason) AS loss_reasons_observed FROM mart.opportunity_detail o JOIN opportunity_detail d USING(opportunity_id) WHERE o.status='Closed Lost' AND d.opportunity_stage='Closed Lost' GROUP BY 1),
 calls AS ({call_agg})
SELECT a.account_key,a.account_name AS account,o.* EXCLUDE(account_key),cat.data_categories,loss.loss_reasons_observed,
 COALESCE(calls.calls_6m,0) AS calls_last_6_months,COALESCE(calls.calls_12m,0) AS calls_last_12_months,
 DATE '2026-11-30' AS call_window_cutoff
FROM gold.dim_account a JOIN o USING(account_key) LEFT JOIN cat USING(account_key) LEFT JOIN loss USING(account_key) LEFT JOIN calls USING(account_key)
"""
materialize("account_tracker")
query("SELECT account,observed_analytic_statuses,opportunities,won_opportunities,lost_opportunities,live_evaluations,ambiguous_opportunities,calls_last_6_months,calls_last_12_months FROM mart.account_tracker ORDER BY account LIMIT 8")
note("**A:** tracker conserva estados múltiplos e contagens por estado; detalhe por ID sustenta rastreabilidade. Chamadas agregadas separadamente por conta.")
````

**Saída 1 · In [2]**


````text
SQL executado: SELECT f.opportunity_id,f.account_key,a.account_name AS account,s.status_name AS status,
f.annual_deal_value,r.owner_label AS consolidated_owner,p.owner_label AS partnerships_owner,g.owner_label AS data_strategy_owner,
t.team_name,c.channel_name AS source_channel,ds.calendar_date AS term_start,de.calendar_date AS term_end,
f.opportunity_type,f.partner_status,f.loss_reason,f.observed_stages_json,f.categories_json,f.integration_models_json,f.loss_reasons_observed_json,
f.term_start_raw_values_json,f.term_end_raw_values_json,f.evaluation_end_raw_values_json,
f.dq_stage_conflict,f.dq_id_format_alert,f.dq_owner_missing,f.source_rows_json,f.source_sha256
FROM gold.fact_opportunity f
JOIN gold.dim_account a USING(account_key)
JOIN gold.dim_status s USING(status_key)
JOIN gold.dim_team t USING(team_key)
JOIN gold.dim_channel c USING(channel_key)
JOIN gold.dim_owner r ON f.reporting_owner_key=r.owner_key
JOIN gold.dim_owner p ON f.partnerships_owner_key=p.owner_key
JOIN gold.dim_owner g ON f.strategy_owner_key=g.owner_key
LEFT JOIN gold.dim_date ds ON f.contract_start_date_key=ds.date_key
LEFT JOIN gold.dim_date de ON f.contract_end_date_key=de.date_key
SQL executado: WITH o AS (SELECT account_key,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 string_agg(DISTINCT status,' | ' ORDER BY status) AS observed_analytic_statuses,
 string_agg(DISTINCT source_channel,' | ' ORDER BY source_channel) AS source_channels,
 string_agg(DISTINCT team_name,' | ' ORDER BY team_name) AS teams,
 string_agg(DISTINCT partnerships_owner,' | ' ORDER BY partnerships_owner) AS partnerships_owners_observed,
 string_agg(DISTINCT data_strategy_owner,' | ' ORDER BY data_strategy_owner) AS data_strategy_owners_observed,
 COUNT(*) FILTER(WHERE partnerships_owner IS NULL) AS missing_partnerships_owner_ids,
 COUNT(*) FILTER(WHERE data_strategy_owner IS NULL) AS missing_strategy_owner_ids,
 string_agg(DISTINCT opportunity_type,' | ' ORDER BY opportunity_type) AS opportunity_types,
 string_agg(DISTINCT CAST(term_start AS VARCHAR),' | ' ORDER BY CAST(term_start AS VARCHAR)) AS contract_starts_observed,
 string_agg(DISTINCT CAST(term_end AS VARCHAR),' | ' ORDER BY CAST(term_end AS VARCHAR)) AS contract_ends_observed
 FROM mart.opportunity_detail GROUP BY 1),
 cat AS (SELECT f.account_key,string_agg(DISTINCT d.category_name,' | ' ORDER BY d.category_name) AS data_categories FROM gold.fact_opportunity f JOIN gold.bridge_opportunity_category b USING(opportunity_id) JOIN gold.dim_category d USING(category_key) GROUP BY 1),
 loss AS (SELECT o.account_key,string_agg(DISTINCT d.loss_reason,' | ' ORDER BY d.loss_reason) AS loss_reasons_observed FROM mart.opportunity_detail o JOIN opportunity_detail d USING(opportunity_id) WHERE o.status='Closed Lost' AND d.opportunity_stage='Closed Lost' GROUP BY 1),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1)
SELECT a.account_key,a.account_name AS account,o.* EXCLUDE(account_key),cat.data_categories,loss.loss_reasons_observed,
 COALESCE(calls.calls_6m,0) AS calls_last_6_months,COALESCE(calls.calls_12m,0) AS calls_last_12_months,
 DATE '2026-11-30' AS call_window_cutoff
FROM gold.dim_account a JOIN o USING(account_key) LEFT JOIN cat USING(account_key) LEFT JOIN loss USING(account_key) LEFT JOIN calls USING(account_key)
SQL executado:
SELECT account,observed_analytic_statuses,opportunities,won_opportunities,lost_opportunities,live_evaluations,ambiguous_opportunities,calls_last_6_months,calls_last_12_months FROM mart.account_tracker ORDER BY account LIMIT 8
````

**Saída 2 · In [2]**


````text
                     account observed_analytic_statuses  opportunities  \
0  AisleWorks Retail Systems            Data Evaluation              1   
1     AndesCart Technologies                Closed Lost              2   
2           ArchipelCommerce                Closed Lost              1   
3         Arclight Analytics                 Closed Won              1   
4        ArtisanCart Systems                Closed Lost              4   
5          BasketIQ Software                Closed Lost              1   
6         BillPrism Software                 Closed Won              1   
7         BlueStack Software                Closed Lost              3   

   won_opportunities  lost_opportunities  live_evaluations  \
0                  0                   0                 1   
1                  0                   2                 0   
2                  0                   1                 0   
3                  1                   0                 0   
4                  0                   4                 0   
5                  0                   1                 0   
6                  1                   0                 0   
7                  0                   3                 0   

   ambiguous_opportunities  calls_last_6_months  calls_last_12_months  
0                        0                    1                     8  
1                        0                    2                     5  
2                        0                    3                     4  
3                        0                    2                     4  
4                        0                    3                     6  
5                        0                    3                     5  
6                        0                    3                     6  
7                        0                    6                     7
````

**Saída 3 · In [2]**

**A:** tracker conserva estados múltiplos e contagens por estado; detalhe por ID sustenta rastreabilidade. Chamadas agregadas separadamente por conta.

## B. Resumo por canal
Grão canal; outreach/meetings somados independentemente de oportunidade. Métricas exigidas no template mais colunas de ambiguidade, total anual, denominador e cenários. Total geral direto dos fatos. Win Rate classificado exclui Ambiguous; cenário low assume todos ambíguos Lost, high assume todos Won, não probabilidades. Won Value per Meeting é razão descritiva entre fontes com janela não conciliada. Sem ROI/CAC.

#### In [3] · Python


````python
ratio="""won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high"""
sqls["channel_performance"]=f"""
WITH o AS (SELECT source_channel,{measures} FROM mart.opportunity_detail GROUP BY 1),
 c AS (SELECT d.channel_name AS source_channel,SUM(f.outreach_volume) AS outreach_volume,SUM(f.meetings_held) AS meetings_held FROM gold.fact_channel_activity f JOIN gold.dim_channel d USING(channel_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,c.outreach_volume,c.meetings_held FROM o JOIN c USING(source_channel)
 UNION ALL
 SELECT TRUE,'Total',{measures},(SELECT SUM(outreach_volume) FROM gold.fact_channel_activity),(SELECT SUM(meetings_held) FROM gold.fact_channel_activity) FROM mart.opportunity_detail
 )
SELECT *,{ratio},
 won_deal_value/NULLIF(meetings_held,0) AS won_value_per_meeting,
 meetings_held/NULLIF(outreach_volume,0) AS meetings_per_outreach,
 (won_deal_value+ambiguous_value)/NULLIF(meetings_held,0) AS won_value_per_meeting_high
FROM rows
"""
materialize("channel_performance")
query("SELECT source_channel,outreach_volume,meetings_held,opportunities,won_opportunities,lost_opportunities,live_evaluations,ambiguous_opportunities,win_rate,won_deal_value,won_value_per_meeting FROM mart.channel_performance ORDER BY is_total DESC,source_channel")
note("**B:** resumo de canais com total direto e sensibilidade à classificação ambígua; razão das somas, não média de taxas.")
````

**Saída 1 · In [3]**


````text
SQL executado: WITH o AS (SELECT source_channel,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM mart.opportunity_detail GROUP BY 1),
 c AS (SELECT d.channel_name AS source_channel,SUM(f.outreach_volume) AS outreach_volume,SUM(f.meetings_held) AS meetings_held FROM gold.fact_channel_activity f JOIN gold.dim_channel d USING(channel_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,c.outreach_volume,c.meetings_held FROM o JOIN c USING(source_channel)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,(SELECT SUM(outreach_volume) FROM gold.fact_channel_activity),(SELECT SUM(meetings_held) FROM gold.fact_channel_activity) FROM mart.opportunity_detail
 )
SELECT *,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high,
 won_deal_value/NULLIF(meetings_held,0) AS won_value_per_meeting,
 meetings_held/NULLIF(outreach_volume,0) AS meetings_per_outreach,
 (won_deal_value+ambiguous_value)/NULLIF(meetings_held,0) AS won_value_per_meeting_high
FROM rows
SQL executado:
SELECT source_channel,outreach_volume,meetings_held,opportunities,won_opportunities,lost_opportunities,live_evaluations,ambiguous_opportunities,win_rate,won_deal_value,won_value_per_meeting FROM mart.channel_performance ORDER BY is_total DESC,source_channel
````

**Saída 2 · In [3]**


````text
                  source_channel  outreach_volume  meetings_held  \
0                          Total           3016.0          310.0   
1                        Advisor             52.0           26.0   
2                  Cold Outbound           2410.0           92.0   
3                     Conference            305.0           71.0   
4                 Expert Network             26.0           14.0   
5               Referral Partner             64.0           39.0   
6          Warm Intro (Internal)            118.0           46.0   
7  Warm Intro (Investor Network)             41.0           22.0   

   opportunities  won_opportunities  lost_opportunities  live_evaluations  \
0            160                 36                 101                18   
1             11                  3                   7                 1   
2             60                  5                  49                 6   
3             34                  5                  23                 4   
4              7                  4                   2                 1   
5             18                  4                  11                 2   
6             20                  8                   7                 3   
7             10                  7                   2                 1   

   ambiguous_opportunities  win_rate  won_deal_value  won_value_per_meeting  
0                        5  0.262774      15989661.0           51579.551613  
1                        0  0.300000       1157216.0           44508.307692  
2                        0  0.092593       2288400.0           24873.913043  
3                        2  0.178571       2437220.0           34327.042254  
4                        0  0.666667       1008508.0           72036.285714  
5                        1  0.266667       1802216.0           46210.666667  
6                        2  0.533333       3107001.0           67543.500000  
7                        0  0.777778       4189100.0          190413.636364
````

**Saída 3 · In [3]**

**B:** resumo de canais com total direto e sensibilidade à classificação ambígua; razão das somas, não média de taxas.

## C. Resumos time e categoria
Time: cada oportunidade possui um time observado. Categoria: bridge distinta ID-categoria; valor integral por associação, não aditivo. Chamadas por time/categoria contam conjunto de contas distintas, sem atribuição a negócio específico. Totais calculados diretamente, não somando categorias. Nenhuma alocação monetária inventada.

#### In [4] · Python


````python
for name,label,assoc in [
("team_performance","team_name","SELECT team_name AS segment, opportunity_id,account_key,status,annual_deal_value FROM mart.opportunity_detail"),
("category_performance","data_category","SELECT d.category_name AS segment,o.opportunity_id,o.account_key,o.status,o.annual_deal_value FROM mart.opportunity_detail o JOIN gold.bridge_opportunity_category b USING(opportunity_id) JOIN gold.dim_category d USING(category_key)")]:
    sqls[name]=f"""
WITH assoc AS ({assoc}), o AS (SELECT segment,{measures} FROM assoc GROUP BY 1),
 ac AS (SELECT DISTINCT segment,account_key FROM assoc),
 calls AS ({call_agg}),
 segcalls AS (SELECT segment,SUM(COALESCE(calls_6m,0)) AS calls_6m,SUM(COALESCE(calls_12m,0)) AS calls_12m FROM ac LEFT JOIN calls USING(account_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,segcalls.calls_6m AS calls_last_6_months,segcalls.calls_12m AS calls_last_12_months FROM o JOIN segcalls USING(segment)
 UNION ALL
 SELECT TRUE,'Total',{measures},
 (SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months),(SELECT COUNT(*) FROM gold.fact_call WHERE in_last_12_months) FROM mart.opportunity_detail
 )
SELECT * EXCLUDE(segment),segment AS {label},{ratio} FROM rows
"""
    materialize(name)
    query(f"SELECT {label},live_evaluations,evaluation_pipeline,won_opportunities,lost_opportunities,ambiguous_opportunities,win_rate,won_deal_value,calls_last_6_months,calls_last_12_months FROM mart.{name} ORDER BY is_total DESC,{label}")
note("**C:** time e categoria materializados com chamadas por conjunto distinto de contas e total direto; somas de categorias são não aditivas.")
````

**Saída 1 · In [4]**


````text
SQL executado: WITH assoc AS (SELECT team_name AS segment, opportunity_id,account_key,status,annual_deal_value FROM mart.opportunity_detail), o AS (SELECT segment,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM assoc GROUP BY 1),
 ac AS (SELECT DISTINCT segment,account_key FROM assoc),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1),
 segcalls AS (SELECT segment,SUM(COALESCE(calls_6m,0)) AS calls_6m,SUM(COALESCE(calls_12m,0)) AS calls_12m FROM ac LEFT JOIN calls USING(account_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,segcalls.calls_6m AS calls_last_6_months,segcalls.calls_12m AS calls_last_12_months FROM o JOIN segcalls USING(segment)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 (SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months),(SELECT COUNT(*) FROM gold.fact_call WHERE in_last_12_months) FROM mart.opportunity_detail
 )
SELECT * EXCLUDE(segment),segment AS team_name,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high FROM rows
SQL executado:
SELECT team_name,live_evaluations,evaluation_pipeline,won_opportunities,lost_opportunities,ambiguous_opportunities,win_rate,won_deal_value,calls_last_6_months,calls_last_12_months FROM mart.team_performance ORDER BY is_total DESC,team_name
````

**Saída 2 · In [4]**


````text
       team_name  live_evaluations  evaluation_pipeline  won_opportunities  \
0          Total                18             976508.0                 36   
1   Deal Dollars                 0                  0.0                  0   
2    Gold Golems                11             614996.0                 26   
3  Market Makers                 0                  0.0                  4   
4       The Mavs                 3             166512.0                  5   
5        Up Only                 4             195000.0                  1   

   lost_opportunities  ambiguous_opportunities  win_rate  won_deal_value  \
0                 101                        5  0.262774      15989661.0   
1                   1                        0  0.000000             0.0   
2                  74                        1  0.260000      13354513.0   
3                   6                        0  0.400000       1237648.0   
4                  10                        3  0.333333       1207500.0   
5                  10                        1  0.090909        190000.0   

   calls_last_6_months  calls_last_12_months  
0                242.0                 499.0  
1                  3.0                   5.0  
2                169.0                 331.0  
3                 12.0                  27.0  
4                 30.0                  66.0  
5                 28.0                  70.0
````

**Saída 3 · In [4]**


````text
SQL executado: WITH assoc AS (SELECT d.category_name AS segment,o.opportunity_id,o.account_key,o.status,o.annual_deal_value FROM mart.opportunity_detail o JOIN gold.bridge_opportunity_category b USING(opportunity_id) JOIN gold.dim_category d USING(category_key)), o AS (SELECT segment,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM assoc GROUP BY 1),
 ac AS (SELECT DISTINCT segment,account_key FROM assoc),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1),
 segcalls AS (SELECT segment,SUM(COALESCE(calls_6m,0)) AS calls_6m,SUM(COALESCE(calls_12m,0)) AS calls_12m FROM ac LEFT JOIN calls USING(account_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,segcalls.calls_6m AS calls_last_6_months,segcalls.calls_12m AS calls_last_12_months FROM o JOIN segcalls USING(segment)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 (SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months),(SELECT COUNT(*) FROM gold.fact_call WHERE in_last_12_months) FROM mart.opportunity_detail
 )
SELECT * EXCLUDE(segment),segment AS data_category,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high FROM rows
SQL executado:
SELECT data_category,live_evaluations,evaluation_pipeline,won_opportunities,lost_opportunities,ambiguous_opportunities,win_rate,won_deal_value,calls_last_6_months,calls_last_12_months FROM mart.category_performance ORDER BY is_total DESC,data_category
````

**Saída 4 · In [4]**


````text
                      data_category  live_evaluations  evaluation_pipeline  \
0                             Total                18             976508.0   
1        BNPL Loan Origination Data                 0                  0.0   
2             China E-commerce Data                 0                  0.0   
3       China Retail Logistics Data                 0                  0.0   
4       E-commerce Transaction Data                 0                  0.0   
5       Enterprise Cloud Spend Data                 3              79996.0   
6          Food Delivery Order Data                 0                  0.0   
7   General Merchandise Retail Data                 1              15000.0   
8    Latin America Marketplace Data                 1              25000.0   
9          Livestream Commerce Data                 0                  0.0   
10          Marketplace Seller Data                 0                  0.0   
11            Multi-Dataset Package                11             821512.0   
12         Payments Processing Data                 0                  0.0   
13         Pet Retail Purchase Data                 0                  0.0   
14              Restaurant POS Data                 0                  0.0   
15            Ridesharing Trip Data                 0                  0.0   
16          SMB Merchant Sales Data                 1              20000.0   
17        Short Video Commerce Data                 0                  0.0   
18   Southeast Asia E-commerce Data                 0                  0.0   
19              Travel Booking Data                 1              15000.0   

    won_opportunities  lost_opportunities  ambiguous_opportunities  win_rate  \
0                  36                 101                        5  0.262774   
1                   0                  17                        0  0.000000   
2                   0                   3                        0  0.000000   
3                   0                   2                        0  0.000000   
4                   3                  28                        1  0.096774   
5                  14                  27                        3  0.341463   
6                   2                  23                        2  0.080000   
7                   0                   0                        0       NaN   
8                   0                   1                        0  0.000000   
9                   0                   2                        0  0.000000   
10                  1                   4                        1  0.200000   
11                 10                  11                        0  0.476190   
12                  0                  23                        0  0.000000   
13                  0                   4                        0  0.000000   
14                  1                   3                        0  0.250000   
15                  0                   3                        0  0.000000   
16                  1                   1                        0  0.500000   
17                  0                   2                        0  0.000000   
18                  3                   6                        0  0.333333   
19                  3                  22                        1  0.120000   

    won_deal_value  calls_last_6_months  calls_last_12_months  
0       15989661.0                242.0                 499.0  
1              0.0                 54.0                 107.0  
2              0.0                  7.0                  19.0  
3              0.0                  6.0                  14.0  
4        1536224.0                 91.0                 187.0  
5        4577485.0                 99.0                 221.0  
6        1196008.0                 83.0                 161.0  
7              0.0                  1.0                   8.0  
8              0.0                  8.0                  13.0  
9              0.0                  6.0                  14.0  
10         63000.0                 20.0                  33.0  
11       6643304.0                 87.0                 180.0  
12             0.0                 63.0                 128.0  
13             0.0                 11.0                  25.0  
14        145200.0                 11.0                  23.0  
15             0.0                  8.0                  14.0  
16        340216.0                  9.0                  15.0  
17             0.0                  6.0                  14.0  
18       1073216.0                 29.0                  53.0  
19       1611016.0                 81.0                 145.0
````

**Saída 5 · In [4]**

**C:** time e categoria materializados com chamadas por conjunto distinto de contas e total direto; somas de categorias são não aditivas.

## D. Reconciliação independente com Silver
Comparar cada linha de resumo a cálculos Python sobre Silver, não apenas total geral. Usar Decimal para valores, tolerância apenas para razões. Verificar status, value, pipeline, denominadores, chamadas e canais; validar tracker e totais. Comparar as razões de cada grupo e preservar N/A quando denominador zero.

#### In [5] · Python


````python
o=con.execute("SELECT * FROM opportunity").df()
# DuckDB fetchall preserves Decimal, unlike df() for DECIMAL.
o["annual_deal_value"]=pd.Series([x[0] for x in con.execute("SELECT annual_deal_value FROM opportunity").fetchall()],dtype=object)
c=con.execute("SELECT * FROM call_data WHERE eligible_account_call").df()
ch=con.execute("SELECT * FROM channel_activity").df()
b=con.execute("SELECT * FROM opportunity_category").df()
def expected_for(ids):
    sub=o[o.opportunity_id.isin(ids)]
    state=sub.analytic_status
    won=state.eq("Closed Won"); lost=state.eq("Closed Lost"); live=state.eq("Data Evaluation"); amb=state.eq("Ambiguous")
    return {"opportunities":len(sub),"won_opportunities":int(won.sum()),"lost_opportunities":int(lost.sum()),"live_evaluations":int(live.sum()),"ambiguous_opportunities":int(amb.sum()),"annual_deal_value":sum(sub.annual_deal_value,Decimal(0)),"won_deal_value":sum(sub.loc[won,"annual_deal_value"],Decimal(0)),"evaluation_pipeline":sum(sub.loc[live,"annual_deal_value"],Decimal(0)),"ambiguous_value":sum(sub.loc[amb,"annual_deal_value"],Decimal(0))}
def ratio_py(n,d): return n/d if d else None
def compare_ratio(label,actual,expected):
    check(label,(actual is None if expected is None else actual is not None and abs(float(actual)-float(expected))<1e-10),True)
def dict_rows(name):
    cursor=con.execute(f"SELECT * FROM mart.{name}")
    cols=[x[0] for x in cursor.description]
    return [dict(zip(cols,r)) for r in cursor.fetchall()]
def calls_expected(ids):
    accounts=set(o.loc[o.opportunity_id.isin(ids),"account"])
    v=c[c.account.isin(accounts)]
    return int(v.in_last_6_months.sum()),int(v.in_last_12_months.sum())
for name,label in [("account_tracker","account"),("channel_performance","source_channel"),("team_performance","team_name"),("category_performance","data_category")]:
    rows=dict_rows(name)
    expected_rows={"account_tracker":83,"channel_performance":8,"team_performance":6,"category_performance":20}[name]
    check(name+" row count",len(rows),expected_rows)
    check(name+" unique labels",len({r[label] for r in rows}),expected_rows)
    for r in rows:
        seg=r[label]
        total=r.get("is_total",False)
        if total: ids=set(o.opportunity_id)
        elif label=="data_category": ids=set(b.loc[b.data_category.eq(seg),"opportunity_id"])
        else: ids=set(o.loc[o[label].eq(seg),"opportunity_id"])
        ex=expected_for(ids)
        for k,v in ex.items(): check(name+" "+seg+" "+k,r[k],v)
        if name!="channel_performance":
            a6,a12=calls_expected(ids)
            check(name+" "+seg+" calls6",r["calls_last_6_months"],a6)
            check(name+" "+seg+" calls12",r["calls_last_12_months"],a12)
        if name!="account_tracker":
            W,L,A=ex["won_opportunities"],ex["lost_opportunities"],ex["ambiguous_opportunities"]
            for k,v in [("win_rate",ratio_py(W,W+L)),("win_rate_low",ratio_py(W,W+L+A)),("win_rate_high",ratio_py(W+A,W+L+A))]:
                compare_ratio(name+" "+seg+" "+k,r[k],v)
        if name=="channel_performance":
            act=ch if total else ch[ch.source_channel.eq(seg)]
            outreach=int(act.outreach_volume.sum()); meetings=int(act.meetings_held.sum())
            check(name+" "+seg+" outreach",r["outreach_volume"],outreach)
            check(name+" "+seg+" meetings",r["meetings_held"],meetings)
            compare_ratio(name+" "+seg+" value per meeting",r["won_value_per_meeting"],ratio_py(ex["won_deal_value"],meetings))
            compare_ratio(name+" "+seg+" meetings per outreach",r["meetings_per_outreach"],ratio_py(meetings,outreach))
            compare_ratio(name+" "+seg+" high value per meeting",r["won_value_per_meeting_high"],ratio_py(ex["won_deal_value"]+ex["ambiguous_value"],meetings))
scalar("detail rows","SELECT COUNT(*) FROM mart.opportunity_detail",160)
scalar("detail unique IDs","SELECT COUNT(DISTINCT opportunity_id) FROM mart.opportunity_detail",160)
scalar("tracker multiple statuses","SELECT COUNT(*) FROM mart.account_tracker WHERE observed_analytic_statuses LIKE '% | %'",17)
scalar("category nonadditive opportunities","SELECT SUM(opportunities) FROM mart.category_performance WHERE NOT is_total",246)
scalar("category nonadditive annual value","SELECT SUM(annual_deal_value) FROM mart.category_performance WHERE NOT is_total",Decimal("97404675"))
scalar("category nonadditive calls","SELECT SUM(calls_last_12_months) FROM mart.category_performance WHERE NOT is_total",1374)
scalar("tracker total calls","SELECT SUM(calls_last_12_months) FROM mart.account_tracker",499)
scalar("tracker total value","SELECT SUM(annual_deal_value) FROM mart.account_tracker",Decimal("57423170"))
note("**D:** cada segmento e total confrontado com agregações independentes da Silver, incluindo contagens, valores, chamadas, razões e sensibilidade.")
````

**Saída 1 · In [5]**


````text
SQL executado: SELECT COUNT(*) FROM mart.opportunity_detail
SQL executado: SELECT COUNT(DISTINCT opportunity_id) FROM mart.opportunity_detail
SQL executado: SELECT COUNT(*) FROM mart.account_tracker WHERE observed_analytic_statuses LIKE '% | %'
SQL executado: SELECT SUM(opportunities) FROM mart.category_performance WHERE NOT is_total
SQL executado: SELECT SUM(annual_deal_value) FROM mart.category_performance WHERE NOT is_total
SQL executado: SELECT SUM(calls_last_12_months) FROM mart.category_performance WHERE NOT is_total
SQL executado: SELECT SUM(calls_last_12_months) FROM mart.account_tracker
SQL executado: SELECT SUM(annual_deal_value) FROM mart.account_tracker
````

**Saída 2 · In [5]**

**D:** cada segmento e total confrontado com agregações independentes da Silver, incluindo contagens, valores, chamadas, razões e sensibilidade.

## E. Expansão Teacher: razão das somas e média ponderada
Win Rate geral é uma razão de contagens. Média aritmética das taxas dos canais trata canais com 1 e 100 fechados como equivalentes. A média ponderada pelo número de fechados classificados reproduz a razão das somas. Não é causal e não corrige vieses de seleção. Mostrar comparação real. Canais sem fechados ficam N/A e têm peso zero.

#### In [6] · Python


````python
weighted=query("""
SELECT AVG(win_rate) AS simple_mean_channel_rate,
 SUM(win_rate*(won_opportunities+lost_opportunities))/NULLIF(SUM(won_opportunities+lost_opportunities),0) AS weighted_rate,
 SUM(won_opportunities)/NULLIF(SUM(won_opportunities+lost_opportunities),0) AS ratio_of_sums
FROM mart.channel_performance WHERE NOT is_total
""")
compare_ratio("weighted equals pooled",float(weighted.weighted_rate.iloc[0]),float(weighted.ratio_of_sums.iloc[0]))
print("WEIGHTED_JSON",weighted.to_json(orient="records"))
note("**E:** o total usa razão das somas (equivalente a média ponderada pelos fechados classificados), não média simples das taxas.")
````

**Saída 1 · In [6]**


````text
SQL executado:
SELECT AVG(win_rate) AS simple_mean_channel_rate,
 SUM(win_rate*(won_opportunities+lost_opportunities))/NULLIF(SUM(won_opportunities+lost_opportunities),0) AS weighted_rate,
 SUM(won_opportunities)/NULLIF(SUM(won_opportunities+lost_opportunities),0) AS ratio_of_sums
FROM mart.channel_performance WHERE NOT is_total
````

**Saída 2 · In [6]**


````text
   simple_mean_channel_rate  weighted_rate  ratio_of_sums
0                   0.40223       0.262774       0.262774
````

**Saída 3 · In [6]**


````text
WEIGHTED_JSON [{"simple_mean_channel_rate":0.4022297808,"weighted_rate":0.2627737226,"ratio_of_sums":0.2627737226}]
````

**Saída 4 · In [6]**

**E:** o total usa razão das somas (equivalente a média ponderada pelos fechados classificados), não média simples das taxas.

## F. Persistência e contrato de consumo
Exportar cinco Parquet em data/marts, CSVs de referência e SQL de reprodução. Manter Gold original. Reexecutar e comparar hashes. CSVs são referências de validação, não a planilha formula-driven pedida. Matriz KPI: cálculos contemplados nos marts, uso bloqueado permanece bloqueado; planilha não validada. A recomendação de canais pertence ao bloco Business Analytics.

#### In [7] · Python


````python
orders={"opportunity_detail":"opportunity_id","account_tracker":"account","channel_performance":"is_total DESC,source_channel","team_performance":"is_total DESC,team_name","category_performance":"is_total DESC,data_category"}
def persist():
    records=[]
    for name,order in orders.items():
        p=MART/(name+".parquet")
        if p.exists(): p.unlink()
        con.execute(f"COPY (SELECT * FROM mart.{name} ORDER BY {order}) TO ? (FORMAT PARQUET, COMPRESSION ZSTD)",[str(p)])
        schema=con.execute(f"DESCRIBE mart.{name}").df()
        n=con.execute(f"SELECT COUNT(*) FROM mart.{name}").fetchone()[0]
        diff=con.execute(f"SELECT COUNT(*) FROM ((SELECT * FROM mart.{name} EXCEPT ALL SELECT * FROM read_parquet(?)) UNION ALL (SELECT * FROM read_parquet(?) EXCEPT ALL SELECT * FROM mart.{name}))",[str(p),str(p)]).fetchone()[0]
        check(name+" parquet roundtrip",diff,0)
        csv=OUT/(name.upper()+".csv")
        if csv.exists(): csv.unlink()
        con.execute(f"COPY (SELECT * FROM mart.{name} ORDER BY {order}) TO ? (HEADER, FORMAT CSV)",[str(csv)])
        records.append({"table":name,"rows":n,"parquet_sha256":sha(p),"reference_csv_sha256":sha(csv),"schema_json":json.dumps(dict(zip(schema.column_name,schema.column_type)),sort_keys=True),"facts_manifest_sha256":sha(GOLD/"facts_manifest.csv")})
    m=pd.DataFrame(records).sort_values("table").reset_index(drop=True)
    m.to_csv(MART/"marts_manifest.csv",index=False)
    return m
m1=persist()
h=sha(MART/"marts_manifest.csv")
for name in orders: materialize(name)
m2=persist()
check("repeat manifest hash",sha(MART/"marts_manifest.csv"),h)
check("repeat parquet hashes",m1.parquet_sha256.tolist(),m2.parquet_sha256.tolist())
check("repeat csv hashes",m1.reference_csv_sha256.tolist(),m2.reference_csv_sha256.tolist())
check("input bytes unchanged",all(sha(p)==h for p,h in before.items()),True)
(OUT/"MARTS_BUILD.sql").write_text("-- Requires Gold and Silver views; mart schema.\nCREATE SCHEMA IF NOT EXISTS mart;\n"+";\n\n".join("CREATE OR REPLACE TABLE mart."+name+" AS "+sqls[name].strip() for name in orders)+";\n",encoding="utf-8")
kpis=pd.read_csv(ROOT/"docs/dimensional_model/validation/MODEL_KPI_HANDOFF.csv")
# Mark calculations validated only where covered by numeric reconciliation. Other detail semantics retained, not certified.
numeric={"Tracker por conta","Outreach Volume","Meetings Held","Opportunities","Won Opportunities","Lost Opportunities","Live Evaluations","Evaluation Pipeline","Win Rate","Won Deal Value","Won Value per Meeting","Calls Last 6 Months","Calls Last 12 Months","Meetings / Outreach"}
kpis["mart_validated"]=kpis.kpi.isin(numeric)
kpis["mart_disposition"]=kpis.apply(lambda r:"BLOCKED" if r.status=="BLOCKED" else "NUMERIC_RECONCILED" if r.mart_validated else "DETAIL_PRESERVED",axis=1)
kpis["spreadsheet_validated"]=False
kpis.to_csv(OUT/"MARTS_KPI_HANDOFF.csv",index=False)
pd.DataFrame(tests).to_csv(OUT/"MARTS_VALIDATION.csv",index=False)
display(m2[["table","rows","parquet_sha256"]])
result={"tables":dict(zip(m2.table,m2.rows.astype(int))),"tests":len(tests),"passed":sum(t["passed"] for t in tests),"idempotent":True,"inputs_unchanged":True,"spreadsheet_validated":False}
print("MARTS_JSON",json.dumps(result))
note(f"**F:** {result['passed']}/{result['tests']} testes aprovados; cinco marts, CSVs de referência, SQL e manifesto publicados; idempotência verificada. Sem planilha final ou recomendação. Próximo: planilha formula-driven e Business Analytics.")
(OUT/"MARTS_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
con.close()
print("MARTS_BUILD_COMPLETE")
````

**Saída 1 · In [7]**


````text
SQL executado: SELECT f.opportunity_id,f.account_key,a.account_name AS account,s.status_name AS status,
f.annual_deal_value,r.owner_label AS consolidated_owner,p.owner_label AS partnerships_owner,g.owner_label AS data_strategy_owner,
t.team_name,c.channel_name AS source_channel,ds.calendar_date AS term_start,de.calendar_date AS term_end,
f.opportunity_type,f.partner_status,f.loss_reason,f.observed_stages_json,f.categories_json,f.integration_models_json,f.loss_reasons_observed_json,
f.term_start_raw_values_json,f.term_end_raw_values_json,f.evaluation_end_raw_values_json,
f.dq_stage_conflict,f.dq_id_format_alert,f.dq_owner_missing,f.source_rows_json,f.source_sha256
FROM gold.fact_opportunity f
JOIN gold.dim_account a USING(account_key)
JOIN gold.dim_status s USING(status_key)
JOIN gold.dim_team t USING(team_key)
JOIN gold.dim_channel c USING(channel_key)
JOIN gold.dim_owner r ON f.reporting_owner_key=r.owner_key
JOIN gold.dim_owner p ON f.partnerships_owner_key=p.owner_key
JOIN gold.dim_owner g ON f.strategy_owner_key=g.owner_key
LEFT JOIN gold.dim_date ds ON f.contract_start_date_key=ds.date_key
LEFT JOIN gold.dim_date de ON f.contract_end_date_key=de.date_key
SQL executado: WITH o AS (SELECT account_key,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 string_agg(DISTINCT status,' | ' ORDER BY status) AS observed_analytic_statuses,
 string_agg(DISTINCT source_channel,' | ' ORDER BY source_channel) AS source_channels,
 string_agg(DISTINCT team_name,' | ' ORDER BY team_name) AS teams,
 string_agg(DISTINCT partnerships_owner,' | ' ORDER BY partnerships_owner) AS partnerships_owners_observed,
 string_agg(DISTINCT data_strategy_owner,' | ' ORDER BY data_strategy_owner) AS data_strategy_owners_observed,
 COUNT(*) FILTER(WHERE partnerships_owner IS NULL) AS missing_partnerships_owner_ids,
 COUNT(*) FILTER(WHERE data_strategy_owner IS NULL) AS missing_strategy_owner_ids,
 string_agg(DISTINCT opportunity_type,' | ' ORDER BY opportunity_type) AS opportunity_types,
 string_agg(DISTINCT CAST(term_start AS VARCHAR),' | ' ORDER BY CAST(term_start AS VARCHAR)) AS contract_starts_observed,
 string_agg(DISTINCT CAST(term_end AS VARCHAR),' | ' ORDER BY CAST(term_end AS VARCHAR)) AS contract_ends_observed
 FROM mart.opportunity_detail GROUP BY 1),
 cat AS (SELECT f.account_key,string_agg(DISTINCT d.category_name,' | ' ORDER BY d.category_name) AS data_categories FROM gold.fact_opportunity f JOIN gold.bridge_opportunity_category b USING(opportunity_id) JOIN gold.dim_category d USING(category_key) GROUP BY 1),
 loss AS (SELECT o.account_key,string_agg(DISTINCT d.loss_reason,' | ' ORDER BY d.loss_reason) AS loss_reasons_observed FROM mart.opportunity_detail o JOIN opportunity_detail d USING(opportunity_id) WHERE o.status='Closed Lost' AND d.opportunity_stage='Closed Lost' GROUP BY 1),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1)
SELECT a.account_key,a.account_name AS account,o.* EXCLUDE(account_key),cat.data_categories,loss.loss_reasons_observed,
 COALESCE(calls.calls_6m,0) AS calls_last_6_months,COALESCE(calls.calls_12m,0) AS calls_last_12_months,
 DATE '2026-11-30' AS call_window_cutoff
FROM gold.dim_account a JOIN o USING(account_key) LEFT JOIN cat USING(account_key) LEFT JOIN loss USING(account_key) LEFT JOIN calls USING(account_key)
SQL executado: WITH o AS (SELECT source_channel,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM mart.opportunity_detail GROUP BY 1),
 c AS (SELECT d.channel_name AS source_channel,SUM(f.outreach_volume) AS outreach_volume,SUM(f.meetings_held) AS meetings_held FROM gold.fact_channel_activity f JOIN gold.dim_channel d USING(channel_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,c.outreach_volume,c.meetings_held FROM o JOIN c USING(source_channel)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,(SELECT SUM(outreach_volume) FROM gold.fact_channel_activity),(SELECT SUM(meetings_held) FROM gold.fact_channel_activity) FROM mart.opportunity_detail
 )
SELECT *,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high,
 won_deal_value/NULLIF(meetings_held,0) AS won_value_per_meeting,
 meetings_held/NULLIF(outreach_volume,0) AS meetings_per_outreach,
 (won_deal_value+ambiguous_value)/NULLIF(meetings_held,0) AS won_value_per_meeting_high
FROM rows
SQL executado: WITH assoc AS (SELECT team_name AS segment, opportunity_id,account_key,status,annual_deal_value FROM mart.opportunity_detail), o AS (SELECT segment,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM assoc GROUP BY 1),
 ac AS (SELECT DISTINCT segment,account_key FROM assoc),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1),
 segcalls AS (SELECT segment,SUM(COALESCE(calls_6m,0)) AS calls_6m,SUM(COALESCE(calls_12m,0)) AS calls_12m FROM ac LEFT JOIN calls USING(account_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,segcalls.calls_6m AS calls_last_6_months,segcalls.calls_12m AS calls_last_12_months FROM o JOIN segcalls USING(segment)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 (SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months),(SELECT COUNT(*) FROM gold.fact_call WHERE in_last_12_months) FROM mart.opportunity_detail
 )
SELECT * EXCLUDE(segment),segment AS team_name,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high FROM rows
SQL executado: WITH assoc AS (SELECT d.category_name AS segment,o.opportunity_id,o.account_key,o.status,o.annual_deal_value FROM mart.opportunity_detail o JOIN gold.bridge_opportunity_category b USING(opportunity_id) JOIN gold.dim_category d USING(category_key)), o AS (SELECT segment,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM assoc GROUP BY 1),
 ac AS (SELECT DISTINCT segment,account_key FROM assoc),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1),
 segcalls AS (SELECT segment,SUM(COALESCE(calls_6m,0)) AS calls_6m,SUM(COALESCE(calls_12m,0)) AS calls_12m FROM ac LEFT JOIN calls USING(account_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,segcalls.calls_6m AS calls_last_6_months,segcalls.calls_12m AS calls_last_12_months FROM o JOIN segcalls USING(segment)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 (SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months),(SELECT COUNT(*) FROM gold.fact_call WHERE in_last_12_months) FROM mart.opportunity_detail
 )
SELECT * EXCLUDE(segment),segment AS data_category,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high FROM rows
````

**Saída 2 · In [7]**


````text
                  table  rows  \
0       account_tracker    83   
1  category_performance    20   
2   channel_performance     8   
3    opportunity_detail   160   
4      team_performance     6   

                                      parquet_sha256  
0  e61898f00eb1843def7adedb0e4c3ea304fdf779239b40...  
1  5cb4e0b81e72a6cf44aad4efb86a8dbf03bb4e7644d41d...  
2  8bdbe3f6fd678dcebf754893443c734049bb8b3a6b2eda...  
3  b3b72fbd860206e2a8ae968c0dd7801b48929e1ca79a58...  
4  0e48ff8d3f1db75b3a9caada3364dc32d3d3e44289903c...
````

**Saída 3 · In [7]**


````text
MARTS_JSON {"tables": {"account_tracker": 83, "category_performance": 20, "channel_performance": 8, "opportunity_detail": 160, "team_performance": 6}, "tests": 1481, "passed": 1481, "idempotent": true, "inputs_unchanged": true, "spreadsheet_validated": false}
````

**Saída 4 · In [7]**

**F:** 1481/1481 testes aprovados; cinco marts, CSVs de referência, SQL e manifesto publicados; idempotência verificada. Sem planilha final ou recomendação. Próximo: planilha formula-driven e Business Analytics.

**Saída 5 · In [7]**


````text
MARTS_BUILD_COMPLETE
````

