# 06.2 | Fatos e bridge — caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../../notebooks/executed/06_2_facts.executed.ipynb)

# 06.2 | Fatos e Bridge Table
Teacher: materializar somente os três fatos e a associação multivalorada usando as oito dimensões verificadas. Fato de oportunidade é estado observado, chamada é evento e atividade é fluxo agregado por trimestre. Conceito complementar: factless fact table (a bridge deste case registra associação, não valor). Sem marts, KPIs finais ou planilha. DuckDB com PK/FK reais e Parquet portátil; preservar Silver e dimensões.

#### In [1] · Python


````python
from pathlib import Path
from decimal import Decimal
import hashlib,json,os
import pandas as pd
import duckdb
from IPython.display import display,Markdown
ROOT=next(p for p in [Path.cwd(),*Path.cwd().parents] if (p/"data/gold/dimensions_manifest.csv").is_file())
SILVER=ROOT/"data/silver"
GOLD=ROOT/"data/gold"
OUT=ROOT/"outputs"
OUT.mkdir(exist_ok=True)
source=next((ROOT/"data/source").glob("*.xlsx"))
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
sm=pd.read_csv(SILVER/"silver_manifest.csv")
dm=pd.read_csv(GOLD/"dimensions_manifest.csv")
before={p:sha(p) for p in [source,SILVER/"silver_manifest.csv",GOLD/"dimensions_manifest.csv",*SILVER.glob("*.parquet"),*GOLD.glob("dim_*.parquet")]}
assert sha(source)=="42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede"
con=duckdb.connect(":memory:")
con.execute("CREATE SCHEMA gold")
tests=[]
findings=["# 06.2 | Fatos e Bridge",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def check(name,actual,expected):
    ok=bool(actual==expected)
    tests.append({"test":name,"actual":str(actual),"expected":str(expected),"passed":ok})
    assert ok,(name,actual,expected)
def query(sql):
    print("SQL executado:\n"+sql.strip())
    result=con.execute(sql).df()
    display(result)
    return result
def scalar(name,sql,expected):
    print("SQL executado:",sql)
    v=con.execute(sql).fetchone()[0]
    print("Resultado:",v)
    check(name,v,expected)
def note(s):
    findings.append(s)
    display(Markdown(s))
check("six silver tables",len(sm),6)
check("eight dimensions",len(dm),8)
for row in sm.itertuples():
    p=SILVER/(row.table+".parquet")
    check(row.table+" silver hash",sha(p),row.parquet_sha256)
    con.execute("CREATE VIEW "+row.table+" AS SELECT * FROM read_parquet('"+str(p).replace("'","''")+"')")
    check(row.table+" silver count",con.execute("SELECT COUNT(*) FROM "+row.table).fetchone()[0],int(row.rows))
# Recreate dimensions with PK constraints from existing files; no key generation.
for row in dm.itertuples():
    p=GOLD/(row.table+".parquet")
    check(row.table+" dimension hash",sha(p),row.parquet_sha256)
    schema=json.loads(row.schema_json)
    key=next(c for c in schema if c.endswith("_key"))
    ddl=", ".join(f'"{c}" {t}'+(" PRIMARY KEY" if c==key else "") for c,t in schema.items())
    con.execute(f"CREATE TABLE gold.{row.table} ({ddl})")
    con.execute(f"INSERT INTO gold.{row.table} BY NAME SELECT * FROM read_parquet(?)",[str(p)])
    check(row.table+" dimension count",con.execute(f"SELECT COUNT(*) FROM gold.{row.table}").fetchone()[0],int(row.rows))
print("DuckDB",duckdb.__version__,"| Silver and dimensions verified")
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | Silver and dimensions verified
````

## A. Fact Opportunity
Cada linha representa um ID no estado observado. Usar chaves das dimensões existentes, manter ID original, valor Decimal e contagem 1; preservar campos multivalorados e linhagem para tracker. Owners ausentes mapeados ao membro 0, datas opcionais ficam NULL. Não reinterpretar status. FK real em DuckDB e CHECK para medida e quantidade. Não atribuir trimestre de aquisição.

#### In [2] · Python


````python
ddl={}
load={}
ddl["fact_opportunity"]="""
CREATE TABLE gold.fact_opportunity (
 opportunity_id VARCHAR PRIMARY KEY,
 account_key INTEGER NOT NULL REFERENCES gold.dim_account(account_key),
 channel_key INTEGER NOT NULL REFERENCES gold.dim_channel(channel_key),
 team_key INTEGER NOT NULL REFERENCES gold.dim_team(team_key),
 status_key INTEGER NOT NULL REFERENCES gold.dim_status(status_key),
 reporting_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 partnerships_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 strategy_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 contract_start_date_key INTEGER REFERENCES gold.dim_date(date_key),
 contract_end_date_key INTEGER REFERENCES gold.dim_date(date_key),
 annual_deal_value DECIMAL(38,6) NOT NULL CHECK (annual_deal_value>0),
 opportunity_count INTEGER NOT NULL CHECK (opportunity_count=1),
 contract_duration_days BIGINT CHECK (contract_duration_days>=0),
 opportunity_type VARCHAR, partner_status VARCHAR, loss_reason VARCHAR,
 observed_stages_json VARCHAR NOT NULL, categories_json VARCHAR NOT NULL,
 integration_models_json VARCHAR NOT NULL, loss_reasons_observed_json VARCHAR NOT NULL,
 term_start_raw_values_json VARCHAR NOT NULL, term_end_raw_values_json VARCHAR NOT NULL,
 evaluation_end_raw_values_json VARCHAR NOT NULL,
 detail_rows BIGINT NOT NULL, source_rows_json VARCHAR NOT NULL, source_sha256 VARCHAR NOT NULL,
 dq_stage_conflict BOOLEAN NOT NULL, dq_id_format_alert BOOLEAN NOT NULL, dq_owner_missing BOOLEAN NOT NULL
)"""
load["fact_opportunity"]="""
INSERT INTO gold.fact_opportunity
SELECT o.opportunity_id,a.account_key,c.channel_key,t.team_key,s.status_key,
 r.owner_key,p.owner_key,g.owner_key,ds.date_key,de.date_key,
 o.annual_deal_value,1,o.contract_duration_days,o.opportunity_type,o.partner_status,o.loss_reason,
 o.observed_stages_json,o.categories_json,o.integration_models_json,o.loss_reasons_observed_json,
 o.term_start_raw_values_json,o.term_end_raw_values_json,o.evaluation_end_raw_values_json,
 o.detail_rows,o.source_rows_json,o.source_sha256,o.dq_stage_conflict,o.dq_id_format_alert,o.dq_owner_missing
FROM opportunity o
LEFT JOIN gold.dim_account a ON o.account=a.account_name
LEFT JOIN gold.dim_channel c ON o.source_channel=c.channel_name
LEFT JOIN gold.dim_team t ON o.team_name=t.team_name
LEFT JOIN gold.dim_status s ON o.analytic_status=s.status_name
LEFT JOIN gold.dim_owner r ON (o.consolidated_owner=r.owner_label OR (o.consolidated_owner IS NULL AND r.is_unknown))
LEFT JOIN gold.dim_owner p ON (o.partnerships_owner=p.owner_label OR (o.partnerships_owner IS NULL AND p.is_unknown))
LEFT JOIN gold.dim_owner g ON (o.data_strategy_owner=g.owner_label OR (o.data_strategy_owner IS NULL AND g.is_unknown))
LEFT JOIN gold.dim_date ds ON o.contract_start=ds.calendar_date
LEFT JOIN gold.dim_date de ON o.contract_end=de.calendar_date
"""
def build(name):
    for sql in (ddl[name],load[name]):
        print("SQL executado:",sql.strip())
        con.execute(sql)
build("fact_opportunity")
query("SELECT opportunity_id,account_key,channel_key,status_key,annual_deal_value FROM gold.fact_opportunity ORDER BY opportunity_id LIMIT 5")
note("**A:** fact_opportunity materializada com IDs originais, dimensões e valor anual único por ID. Não usar valor como receita realizada.")
````

**Saída 1 · In [2]**


````text
SQL executado: CREATE TABLE gold.fact_opportunity (
 opportunity_id VARCHAR PRIMARY KEY,
 account_key INTEGER NOT NULL REFERENCES gold.dim_account(account_key),
 channel_key INTEGER NOT NULL REFERENCES gold.dim_channel(channel_key),
 team_key INTEGER NOT NULL REFERENCES gold.dim_team(team_key),
 status_key INTEGER NOT NULL REFERENCES gold.dim_status(status_key),
 reporting_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 partnerships_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 strategy_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 contract_start_date_key INTEGER REFERENCES gold.dim_date(date_key),
 contract_end_date_key INTEGER REFERENCES gold.dim_date(date_key),
 annual_deal_value DECIMAL(38,6) NOT NULL CHECK (annual_deal_value>0),
 opportunity_count INTEGER NOT NULL CHECK (opportunity_count=1),
 contract_duration_days BIGINT CHECK (contract_duration_days>=0),
 opportunity_type VARCHAR, partner_status VARCHAR, loss_reason VARCHAR,
 observed_stages_json VARCHAR NOT NULL, categories_json VARCHAR NOT NULL,
 integration_models_json VARCHAR NOT NULL, loss_reasons_observed_json VARCHAR NOT NULL,
 term_start_raw_values_json VARCHAR NOT NULL, term_end_raw_values_json VARCHAR NOT NULL,
 evaluation_end_raw_values_json VARCHAR NOT NULL,
 detail_rows BIGINT NOT NULL, source_rows_json VARCHAR NOT NULL, source_sha256 VARCHAR NOT NULL,
 dq_stage_conflict BOOLEAN NOT NULL, dq_id_format_alert BOOLEAN NOT NULL, dq_owner_missing BOOLEAN NOT NULL
)
SQL executado: INSERT INTO gold.fact_opportunity
SELECT o.opportunity_id,a.account_key,c.channel_key,t.team_key,s.status_key,
 r.owner_key,p.owner_key,g.owner_key,ds.date_key,de.date_key,
 o.annual_deal_value,1,o.contract_duration_days,o.opportunity_type,o.partner_status,o.loss_reason,
 o.observed_stages_json,o.categories_json,o.integration_models_json,o.loss_reasons_observed_json,
 o.term_start_raw_values_json,o.term_end_raw_values_json,o.evaluation_end_raw_values_json,
 o.detail_rows,o.source_rows_json,o.source_sha256,o.dq_stage_conflict,o.dq_id_format_alert,o.dq_owner_missing
FROM opportunity o
LEFT JOIN gold.dim_account a ON o.account=a.account_name
LEFT JOIN gold.dim_channel c ON o.source_channel=c.channel_name
LEFT JOIN gold.dim_team t ON o.team_name=t.team_name
LEFT JOIN gold.dim_status s ON o.analytic_status=s.status_name
LEFT JOIN gold.dim_owner r ON (o.consolidated_owner=r.owner_label OR (o.consolidated_owner IS NULL AND r.is_unknown))
LEFT JOIN gold.dim_owner p ON (o.partnerships_owner=p.owner_label OR (o.partnerships_owner IS NULL AND p.is_unknown))
LEFT JOIN gold.dim_owner g ON (o.data_strategy_owner=g.owner_label OR (o.data_strategy_owner IS NULL AND g.is_unknown))
LEFT JOIN gold.dim_date ds ON o.contract_start=ds.calendar_date
LEFT JOIN gold.dim_date de ON o.contract_end=de.calendar_date
SQL executado:
SELECT opportunity_id,account_key,channel_key,status_key,annual_deal_value FROM gold.fact_opportunity ORDER BY opportunity_id LIMIT 5
````

**Saída 2 · In [2]**


````text
       opportunity_id  account_key  channel_key  status_key  annual_deal_value
0  006EY000002UZKXYA4           68            2           2           690000.0
1  006EY000002UZKXYAL           38            4           2          1045000.0
2  006EY000002XybjYAC           24            7           3           850000.0
3  006EY000002XyoaYAC           34            1           4            50000.0
4  006EY000002Y9qCYAG           14            3           2           345600.0
````

**Saída 3 · In [2]**

**A:** fact_opportunity materializada com IDs originais, dimensões e valor anual único por ID. Não usar valor como receita realizada.

## B. Fact Call e Fact Channel Activity
Filtrar somente chamadas elegíveis para o fato; exceções ficam na Silver. Manter datas de evento e IDs/linhagem. Janelas calculáveis via dim_date; flags históricas preservadas com corte. Channel Activity tem PK composta (canal, trimestre), contagens não negativas e flags de denominador e extremos. Não relacionar chamada diretamente à categoria ou oportunidade.

#### In [3] · Python


````python
ddl["fact_call"]="""
CREATE TABLE gold.fact_call (
 call_id VARCHAR PRIMARY KEY,
 account_key INTEGER NOT NULL REFERENCES gold.dim_account(account_key),
 call_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 call_date_key INTEGER NOT NULL REFERENCES gold.dim_date(date_key),
 call_count INTEGER NOT NULL CHECK (call_count=1),
 in_last_6_months BOOLEAN NOT NULL, in_last_12_months BOOLEAN NOT NULL,
 window_cutoff DATE NOT NULL, source_row BIGINT NOT NULL UNIQUE, source_sha256 VARCHAR NOT NULL
)"""
load["fact_call"]="""
INSERT INTO gold.fact_call
SELECT c.unique_id,a.account_key,o.owner_key,d.date_key,1,c.in_last_6_months,c.in_last_12_months,c.window_cutoff,c.source_row,c.source_sha256
FROM call_data c
LEFT JOIN gold.dim_account a ON c.account=a.account_name
LEFT JOIN gold.dim_owner o ON (c.owner=o.owner_label OR (c.owner IS NULL AND o.is_unknown))
LEFT JOIN gold.dim_date d ON c.call_date=d.calendar_date
WHERE c.eligible_account_call
"""
ddl["fact_channel_activity"]="""
CREATE TABLE gold.fact_channel_activity (
 channel_key INTEGER NOT NULL REFERENCES gold.dim_channel(channel_key),
 quarter_key INTEGER NOT NULL REFERENCES gold.dim_quarter(quarter_key),
 outreach_volume BIGINT NOT NULL CHECK (outreach_volume>=0),
 meetings_held BIGINT NOT NULL CHECK (meetings_held>=0),
 outreach_denominator_positive BOOLEAN NOT NULL,
 dq_outreach_iqr_candidate BOOLEAN NOT NULL,
 source_row BIGINT NOT NULL UNIQUE, source_sha256 VARCHAR NOT NULL,
 PRIMARY KEY(channel_key,quarter_key)
)"""
load["fact_channel_activity"]="""
INSERT INTO gold.fact_channel_activity
SELECT d.channel_key,q.quarter_key,c.outreach_volume,c.meetings_held,c.outreach_denominator_positive,c.dq_channel_outreach_iqr_candidate,c.source_row,c.source_sha256
FROM channel_activity c
LEFT JOIN gold.dim_channel d ON c.source_channel=d.channel_name
LEFT JOIN gold.dim_quarter q ON c.quarter=q.quarter_label
"""
build("fact_call")
build("fact_channel_activity")
query("SELECT * FROM gold.fact_call ORDER BY source_row LIMIT 5")
query("SELECT * FROM gold.fact_channel_activity ORDER BY channel_key,quarter_key LIMIT 5")
note("**B:** fatos de chamadas e atividade materializados em seus próprios grãos. Nenhum join direto entre fatos.")
````

**Saída 1 · In [3]**


````text
SQL executado: CREATE TABLE gold.fact_call (
 call_id VARCHAR PRIMARY KEY,
 account_key INTEGER NOT NULL REFERENCES gold.dim_account(account_key),
 call_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 call_date_key INTEGER NOT NULL REFERENCES gold.dim_date(date_key),
 call_count INTEGER NOT NULL CHECK (call_count=1),
 in_last_6_months BOOLEAN NOT NULL, in_last_12_months BOOLEAN NOT NULL,
 window_cutoff DATE NOT NULL, source_row BIGINT NOT NULL UNIQUE, source_sha256 VARCHAR NOT NULL
)
SQL executado: INSERT INTO gold.fact_call
SELECT c.unique_id,a.account_key,o.owner_key,d.date_key,1,c.in_last_6_months,c.in_last_12_months,c.window_cutoff,c.source_row,c.source_sha256
FROM call_data c
LEFT JOIN gold.dim_account a ON c.account=a.account_name
LEFT JOIN gold.dim_owner o ON (c.owner=o.owner_label OR (c.owner IS NULL AND o.is_unknown))
LEFT JOIN gold.dim_date d ON c.call_date=d.calendar_date
WHERE c.eligible_account_call
SQL executado: CREATE TABLE gold.fact_channel_activity (
 channel_key INTEGER NOT NULL REFERENCES gold.dim_channel(channel_key),
 quarter_key INTEGER NOT NULL REFERENCES gold.dim_quarter(quarter_key),
 outreach_volume BIGINT NOT NULL CHECK (outreach_volume>=0),
 meetings_held BIGINT NOT NULL CHECK (meetings_held>=0),
 outreach_denominator_positive BOOLEAN NOT NULL,
 dq_outreach_iqr_candidate BOOLEAN NOT NULL,
 source_row BIGINT NOT NULL UNIQUE, source_sha256 VARCHAR NOT NULL,
 PRIMARY KEY(channel_key,quarter_key)
)
SQL executado: INSERT INTO gold.fact_channel_activity
SELECT d.channel_key,q.quarter_key,c.outreach_volume,c.meetings_held,c.outreach_denominator_positive,c.dq_channel_outreach_iqr_candidate,c.source_row,c.source_sha256
FROM channel_activity c
LEFT JOIN gold.dim_channel d ON c.source_channel=d.channel_name
LEFT JOIN gold.dim_quarter q ON c.quarter=q.quarter_label
SQL executado:
SELECT * FROM gold.fact_call ORDER BY source_row LIMIT 5
````

**Saída 2 · In [3]**


````text
  call_id  account_key  call_owner_key  call_date_key  call_count  \
0       1           16              27       20251217           1   
1       2           40               3       20260129           1   
2       3           64              25       20261011           1   
3       4           21              18       20260322           1   
4       5           81              10       20260517           1   

   in_last_6_months  in_last_12_months window_cutoff  source_row  \
0             False               True    2026-11-30           2   
1             False               True    2026-11-30           3   
2              True               True    2026-11-30           4   
3             False               True    2026-11-30           5   
4             False               True    2026-11-30           6   

                                       source_sha256  
0  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
1  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
2  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
3  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
4  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...
````

**Saída 3 · In [3]**


````text
SQL executado:
SELECT * FROM gold.fact_channel_activity ORDER BY channel_key,quarter_key LIMIT 5
````

**Saída 4 · In [3]**


````text
   channel_key  quarter_key  outreach_volume  meetings_held  \
0            1        20254                8              4   
1            1        20261               10              5   
2            1        20262               12              6   
3            1        20263               11              6   
4            1        20264               11              5   

   outreach_denominator_positive  dq_outreach_iqr_candidate  source_row  \
0                           True                      False          17   
1                           True                      False          18   
2                           True                      False          19   
3                           True                      False          20   
4                           True                      False          21   

                                       source_sha256  
0  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
1  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
2  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
3  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
4  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...
````

**Saída 5 · In [3]**

**B:** fatos de chamadas e atividade materializados em seus próprios grãos. Nenhum join direto entre fatos.

## C. Bridge Opportunity Category e factless fact table
Uma associação ID-categoria é um fato de pertencimento, sem medida econômica. A bridge funciona como estrutura factless de associação. O identificador da oportunidade referencia o fato e a categoria referencia a dimensão. A presença da linha é informação; não copiar annual_deal_value para a bridge. Uma contagem de associações não equivale a contagem de oportunidades.

#### In [4] · Python


````python
ddl["bridge_opportunity_category"]="""
CREATE TABLE gold.bridge_opportunity_category (
 opportunity_id VARCHAR NOT NULL REFERENCES gold.fact_opportunity(opportunity_id),
 category_key INTEGER NOT NULL REFERENCES gold.dim_category(category_key),
 detail_rows BIGINT NOT NULL CHECK (detail_rows>0),
 source_rows_json VARCHAR NOT NULL, source_sha256 VARCHAR NOT NULL,
 PRIMARY KEY(opportunity_id,category_key)
)"""
load["bridge_opportunity_category"]="""
INSERT INTO gold.bridge_opportunity_category
SELECT b.opportunity_id,d.category_key,b.detail_rows,b.source_rows_json,b.source_sha256
FROM opportunity_category b LEFT JOIN gold.dim_category d ON b.data_category=d.category_name
"""
build("bridge_opportunity_category")
query("SELECT * FROM gold.bridge_opportunity_category ORDER BY opportunity_id,category_key LIMIT 5")
query("""SELECT b.opportunity_id,COUNT(*) category_count FROM gold.bridge_opportunity_category b GROUP BY 1 ORDER BY 2 DESC,1 LIMIT 5""")
note("**C:** bridge registra associação e linhagem, sem copiar medida econômica. detail_rows é metadado de linhagem, não valor da oportunidade.")
````

**Saída 1 · In [4]**


````text
SQL executado: CREATE TABLE gold.bridge_opportunity_category (
 opportunity_id VARCHAR NOT NULL REFERENCES gold.fact_opportunity(opportunity_id),
 category_key INTEGER NOT NULL REFERENCES gold.dim_category(category_key),
 detail_rows BIGINT NOT NULL CHECK (detail_rows>0),
 source_rows_json VARCHAR NOT NULL, source_sha256 VARCHAR NOT NULL,
 PRIMARY KEY(opportunity_id,category_key)
)
SQL executado: INSERT INTO gold.bridge_opportunity_category
SELECT b.opportunity_id,d.category_key,b.detail_rows,b.source_rows_json,b.source_sha256
FROM opportunity_category b LEFT JOIN gold.dim_category d ON b.data_category=d.category_name
SQL executado:
SELECT * FROM gold.bridge_opportunity_category ORDER BY opportunity_id,category_key LIMIT 5
````

**Saída 2 · In [4]**


````text
       opportunity_id  category_key  detail_rows source_rows_json  \
0  006EY000002UZKXYA4             1            1             [44]   
1  006EY000002UZKXYA4             4            1             [45]   
2  006EY000002UZKXYA4             5            1             [46]   
3  006EY000002UZKXYA4             6            1             [47]   
4  006EY000002UZKXYA4            12            1             [48]   

                                       source_sha256  
0  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
1  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
2  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
3  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...  
4  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90...
````

**Saída 3 · In [4]**


````text
SQL executado:
SELECT b.opportunity_id,COUNT(*) category_count FROM gold.bridge_opportunity_category b GROUP BY 1 ORDER BY 2 DESC,1 LIMIT 5
````

**Saída 4 · In [4]**


````text
       opportunity_id  category_count
0  006EY000002qcKoYAI               8
1  006EY000002UZKXYA4               5
2  006EY000002Yng7YAC               5
3  006EY000002bnFZYAY               5
4  006EY000002edFCYAY               5
````

**Saída 5 · In [4]**

**C:** bridge registra associação e linhagem, sem copiar medida econômica. detail_rows é metadado de linhagem, não valor da oportunidade.

## D. Reconciliação e integridade
Comparar cada fato com a Silver por chave e atributos, inclusive papéis opcionais e flags. Testar PK/FK efetivas via catálogo, cardinalidade, domínio, cobertura de bridge e medidas. Testar a interpretação de segmentos não aditivos com consultas de prova, não criar KPI final.

#### In [5] · Python


````python
expected={"fact_opportunity":160,"fact_call":499,"fact_channel_activity":35,"bridge_opportunity_category":246}
for name,count in expected.items():
    scalar(name+" count",f"SELECT COUNT(*) FROM gold.{name}",count)
constraints=query("""SELECT table_name,constraint_type,COUNT(*) AS constraint_count FROM duckdb_constraints() WHERE schema_name='gold' AND table_name IN ('fact_opportunity','fact_call','fact_channel_activity','bridge_opportunity_category') GROUP BY 1,2 ORDER BY 1,2""")
check("four PK constraints",int(constraints.loc[constraints.constraint_type.eq("PRIMARY KEY"),"constraint_count"].sum()),4)
check("sixteen FK constraints",int(constraints.loc[constraints.constraint_type.eq("FOREIGN KEY"),"constraint_count"].sum()),16)
scalar("one opportunity each","SELECT COUNT(DISTINCT opportunity_id) FROM gold.fact_opportunity",160)
scalar("one call each","SELECT COUNT(DISTINCT call_id) FROM gold.fact_call",499)
scalar("unique channel quarter","SELECT COUNT(DISTINCT (channel_key,quarter_key)) FROM gold.fact_channel_activity",35)
scalar("unique bridge pairs","SELECT COUNT(DISTINCT (opportunity_id,category_key)) FROM gold.bridge_opportunity_category",246)
scalar("opportunity total","SELECT SUM(annual_deal_value) FROM gold.fact_opportunity",Decimal("57423170"))
scalar("opportunity count measure","SELECT SUM(opportunity_count) FROM gold.fact_opportunity",160)
scalar("call count measure","SELECT SUM(call_count) FROM gold.fact_call",499)
scalar("call 6m","SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_6_months",242)
scalar("call 12m","SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_12_months",499)
scalar("outreach total","SELECT SUM(outreach_volume) FROM gold.fact_channel_activity",3016)
scalar("meetings total","SELECT SUM(meetings_held) FROM gold.fact_channel_activity",310)
scalar("unknown partnerships owners","SELECT COUNT(*) FROM gold.fact_opportunity WHERE partnerships_owner_key=0",17)
scalar("unknown strategy owners","SELECT COUNT(*) FROM gold.fact_opportunity WHERE strategy_owner_key=0",4)
scalar("unknown reporting owner","SELECT COUNT(*) FROM gold.fact_opportunity WHERE reporting_owner_key=0",0)
scalar("optional contract starts","SELECT COUNT(*) FROM gold.fact_opportunity WHERE contract_start_date_key IS NULL",124)
scalar("optional contract ends","SELECT COUNT(*) FROM gold.fact_opportunity WHERE contract_end_date_key IS NULL",124)
scalar("zero outreach denominator","SELECT COUNT(*) FROM gold.fact_channel_activity WHERE NOT outreach_denominator_positive",1)
scalar("extreme outreach retained","SELECT COUNT(*) FROM gold.fact_channel_activity WHERE dq_outreach_iqr_candidate",7)
scalar("ambiguous value","SELECT SUM(annual_deal_value) FROM gold.fact_opportunity WHERE dq_stage_conflict",Decimal("974667"))
s=query("SELECT d.status_name, SUM(f.opportunity_count) AS ids,SUM(f.annual_deal_value) AS annual_value FROM gold.fact_opportunity f JOIN gold.dim_status d USING(status_key) GROUP BY 1 ORDER BY 1")
check("status reconciliation",dict(zip(s.status_name,s.ids)),{"Ambiguous":5,"Closed Lost":101,"Closed Won":36,"Data Evaluation":18})
# Reverse mapping every dimensional key, compare original Silver rows.
scalar("opportunity reverse mapping", """
SELECT COUNT(*) FROM opportunity o FULL JOIN gold.fact_opportunity f USING(opportunity_id)
LEFT JOIN gold.dim_account a ON f.account_key=a.account_key
LEFT JOIN gold.dim_channel c ON f.channel_key=c.channel_key
LEFT JOIN gold.dim_team t ON f.team_key=t.team_key
LEFT JOIN gold.dim_status s ON f.status_key=s.status_key
LEFT JOIN gold.dim_owner r ON f.reporting_owner_key=r.owner_key
LEFT JOIN gold.dim_owner p ON f.partnerships_owner_key=p.owner_key
LEFT JOIN gold.dim_owner g ON f.strategy_owner_key=g.owner_key
LEFT JOIN gold.dim_date ds ON f.contract_start_date_key=ds.date_key
LEFT JOIN gold.dim_date de ON f.contract_end_date_key=de.date_key
WHERE o.opportunity_id IS NULL OR f.opportunity_id IS NULL OR a.account_name IS DISTINCT FROM o.account OR c.channel_name IS DISTINCT FROM o.source_channel OR t.team_name IS DISTINCT FROM o.team_name OR s.status_name IS DISTINCT FROM o.analytic_status OR r.owner_label IS DISTINCT FROM o.consolidated_owner OR p.owner_label IS DISTINCT FROM o.partnerships_owner OR g.owner_label IS DISTINCT FROM o.data_strategy_owner OR ds.calendar_date IS DISTINCT FROM o.contract_start OR de.calendar_date IS DISTINCT FROM o.contract_end OR f.annual_deal_value IS DISTINCT FROM o.annual_deal_value
""",0)
for field in ["contract_duration_days","opportunity_type","partner_status","loss_reason","observed_stages_json","categories_json","integration_models_json","loss_reasons_observed_json","term_start_raw_values_json","term_end_raw_values_json","evaluation_end_raw_values_json","detail_rows","source_rows_json","source_sha256","dq_stage_conflict","dq_id_format_alert","dq_owner_missing"]:
    scalar("opportunity "+field+" preserved",f"SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.{field} IS DISTINCT FROM f.{field}",0)
scalar("call reverse mapping","""
SELECT COUNT(*) FROM (SELECT * FROM call_data WHERE eligible_account_call) c FULL JOIN gold.fact_call f ON c.unique_id=f.call_id
LEFT JOIN gold.dim_account a ON f.account_key=a.account_key
LEFT JOIN gold.dim_owner o ON f.call_owner_key=o.owner_key
LEFT JOIN gold.dim_date d ON f.call_date_key=d.date_key
WHERE c.unique_id IS NULL OR f.call_id IS NULL OR c.account IS DISTINCT FROM a.account_name OR c.owner IS DISTINCT FROM o.owner_label OR c.call_date IS DISTINCT FROM d.calendar_date OR c.source_row IS DISTINCT FROM f.source_row OR c.source_sha256 IS DISTINCT FROM f.source_sha256 OR c.window_cutoff IS DISTINCT FROM f.window_cutoff OR c.in_last_6_months IS DISTINCT FROM f.in_last_6_months OR c.in_last_12_months IS DISTINCT FROM f.in_last_12_months
""",0)
scalar("call windows recalculated","""SELECT COUNT(*) FROM gold.fact_call f JOIN gold.dim_date d ON f.call_date_key=d.date_key WHERE f.in_last_6_months IS DISTINCT FROM (d.calendar_date>CAST(f.window_cutoff-INTERVAL '6 months' AS DATE) AND d.calendar_date<=f.window_cutoff) OR f.in_last_12_months IS DISTINCT FROM (d.calendar_date>CAST(f.window_cutoff-INTERVAL '12 months' AS DATE) AND d.calendar_date<=f.window_cutoff)""",0)
scalar("channel reverse mapping","""
SELECT COUNT(*) FROM channel_activity c FULL JOIN gold.fact_channel_activity f USING(source_row)
LEFT JOIN gold.dim_channel d ON f.channel_key=d.channel_key LEFT JOIN gold.dim_quarter q ON f.quarter_key=q.quarter_key
WHERE c.source_row IS NULL OR f.source_row IS NULL OR c.source_channel IS DISTINCT FROM d.channel_name OR c.quarter IS DISTINCT FROM q.quarter_label OR c.outreach_volume IS DISTINCT FROM f.outreach_volume OR c.meetings_held IS DISTINCT FROM f.meetings_held OR c.source_sha256 IS DISTINCT FROM f.source_sha256 OR c.dq_channel_outreach_iqr_candidate IS DISTINCT FROM f.dq_outreach_iqr_candidate OR c.outreach_denominator_positive IS DISTINCT FROM f.outreach_denominator_positive
""",0)
scalar("bridge exact mapping","""
WITH b AS (SELECT f.opportunity_id,d.category_name AS data_category,f.detail_rows,f.source_rows_json,f.source_sha256 FROM gold.bridge_opportunity_category f JOIN gold.dim_category d USING(category_key))
SELECT COUNT(*) FROM ((SELECT * FROM b EXCEPT ALL SELECT opportunity_id,data_category,detail_rows,source_rows_json,source_sha256 FROM opportunity_category) UNION ALL (SELECT opportunity_id,data_category,detail_rows,source_rows_json,source_sha256 FROM opportunity_category EXCEPT ALL SELECT * FROM b))
""",0)
scalar("all opportunities have category","SELECT COUNT(*) FROM gold.fact_opportunity o WHERE NOT EXISTS(SELECT 1 FROM gold.bridge_opportunity_category b WHERE b.opportunity_id=o.opportunity_id)",0)
scalar("bridge lineage rows","SELECT SUM(detail_rows) FROM gold.bridge_opportunity_category",253)
note("**D:** reversão das chaves para atributos de origem reconciliada; fatos e bridge mantêm população, medidas e linhagem.")
````

**Saída 1 · In [5]**


````text
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity
Resultado: 160
SQL executado: SELECT COUNT(*) FROM gold.fact_call
Resultado: 499
SQL executado: SELECT COUNT(*) FROM gold.fact_channel_activity
Resultado: 35
SQL executado: SELECT COUNT(*) FROM gold.bridge_opportunity_category
Resultado: 246
SQL executado:
SELECT table_name,constraint_type,COUNT(*) AS constraint_count FROM duckdb_constraints() WHERE schema_name='gold' AND table_name IN ('fact_opportunity','fact_call','fact_channel_activity','bridge_opportunity_category') GROUP BY 1,2 ORDER BY 1,2
````

**Saída 2 · In [5]**


````text
                     table_name constraint_type  constraint_count
0   bridge_opportunity_category           CHECK                 1
1   bridge_opportunity_category     FOREIGN KEY                 2
2   bridge_opportunity_category        NOT NULL                 5
3   bridge_opportunity_category     PRIMARY KEY                 1
4                     fact_call           CHECK                 1
5                     fact_call     FOREIGN KEY                 3
6                     fact_call        NOT NULL                10
7                     fact_call     PRIMARY KEY                 1
8                     fact_call          UNIQUE                 1
9         fact_channel_activity           CHECK                 2
10        fact_channel_activity     FOREIGN KEY                 2
11        fact_channel_activity        NOT NULL                 8
12        fact_channel_activity     PRIMARY KEY                 1
13        fact_channel_activity          UNIQUE                 1
14             fact_opportunity           CHECK                 3
15             fact_opportunity     FOREIGN KEY                 9
16             fact_opportunity        NOT NULL                23
17             fact_opportunity     PRIMARY KEY                 1
````

**Saída 3 · In [5]**


````text
SQL executado: SELECT COUNT(DISTINCT opportunity_id) FROM gold.fact_opportunity
Resultado: 160
SQL executado: SELECT COUNT(DISTINCT call_id) FROM gold.fact_call
Resultado: 499
SQL executado: SELECT COUNT(DISTINCT (channel_key,quarter_key)) FROM gold.fact_channel_activity
Resultado: 35
SQL executado: SELECT COUNT(DISTINCT (opportunity_id,category_key)) FROM gold.bridge_opportunity_category
Resultado: 246
SQL executado: SELECT SUM(annual_deal_value) FROM gold.fact_opportunity
Resultado: 57423170.000000
SQL executado: SELECT SUM(opportunity_count) FROM gold.fact_opportunity
Resultado: 160
SQL executado: SELECT SUM(call_count) FROM gold.fact_call
Resultado: 499
SQL executado: SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_6_months
Resultado: 242
SQL executado: SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_12_months
Resultado: 499
SQL executado: SELECT SUM(outreach_volume) FROM gold.fact_channel_activity
Resultado: 3016
SQL executado: SELECT SUM(meetings_held) FROM gold.fact_channel_activity
Resultado: 310
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity WHERE partnerships_owner_key=0
Resultado: 17
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity WHERE strategy_owner_key=0
Resultado: 4
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity WHERE reporting_owner_key=0
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity WHERE contract_start_date_key IS NULL
Resultado: 124
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity WHERE contract_end_date_key IS NULL
Resultado: 124
SQL executado: SELECT COUNT(*) FROM gold.fact_channel_activity WHERE NOT outreach_denominator_positive
Resultado: 1
SQL executado: SELECT COUNT(*) FROM gold.fact_channel_activity WHERE dq_outreach_iqr_candidate
Resultado: 7
SQL executado: SELECT SUM(annual_deal_value) FROM gold.fact_opportunity WHERE dq_stage_conflict
Resultado: 974667.000000
SQL executado:
SELECT d.status_name, SUM(f.opportunity_count) AS ids,SUM(f.annual_deal_value) AS annual_value FROM gold.fact_opportunity f JOIN gold.dim_status d USING(status_key) GROUP BY 1 ORDER BY 1
````

**Saída 4 · In [5]**


````text
       status_name    ids  annual_value
0        Ambiguous    5.0      974667.0
1      Closed Lost  101.0    39482334.0
2       Closed Won   36.0    15989661.0
3  Data Evaluation   18.0      976508.0
````

**Saída 5 · In [5]**


````text
SQL executado: 
SELECT COUNT(*) FROM opportunity o FULL JOIN gold.fact_opportunity f USING(opportunity_id)
LEFT JOIN gold.dim_account a ON f.account_key=a.account_key
LEFT JOIN gold.dim_channel c ON f.channel_key=c.channel_key
LEFT JOIN gold.dim_team t ON f.team_key=t.team_key
LEFT JOIN gold.dim_status s ON f.status_key=s.status_key
LEFT JOIN gold.dim_owner r ON f.reporting_owner_key=r.owner_key
LEFT JOIN gold.dim_owner p ON f.partnerships_owner_key=p.owner_key
LEFT JOIN gold.dim_owner g ON f.strategy_owner_key=g.owner_key
LEFT JOIN gold.dim_date ds ON f.contract_start_date_key=ds.date_key
LEFT JOIN gold.dim_date de ON f.contract_end_date_key=de.date_key
WHERE o.opportunity_id IS NULL OR f.opportunity_id IS NULL OR a.account_name IS DISTINCT FROM o.account OR c.channel_name IS DISTINCT FROM o.source_channel OR t.team_name IS DISTINCT FROM o.team_name OR s.status_name IS DISTINCT FROM o.analytic_status OR r.owner_label IS DISTINCT FROM o.consolidated_owner OR p.owner_label IS DISTINCT FROM o.partnerships_owner OR g.owner_label IS DISTINCT FROM o.data_strategy_owner OR ds.calendar_date IS DISTINCT FROM o.contract_start OR de.calendar_date IS DISTINCT FROM o.contract_end OR f.annual_deal_value IS DISTINCT FROM o.annual_deal_value

Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.contract_duration_days IS DISTINCT FROM f.contract_duration_days
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.opportunity_type IS DISTINCT FROM f.opportunity_type
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.partner_status IS DISTINCT FROM f.partner_status
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.loss_reason IS DISTINCT FROM f.loss_reason
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.observed_stages_json IS DISTINCT FROM f.observed_stages_json
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.categories_json IS DISTINCT FROM f.categories_json
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.integration_models_json IS DISTINCT FROM f.integration_models_json
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.loss_reasons_observed_json IS DISTINCT FROM f.loss_reasons_observed_json
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.term_start_raw_values_json IS DISTINCT FROM f.term_start_raw_values_json
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.term_end_raw_values_json IS DISTINCT FROM f.term_end_raw_values_json
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.evaluation_end_raw_values_json IS DISTINCT FROM f.evaluation_end_raw_values_json
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.detail_rows IS DISTINCT FROM f.detail_rows
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.source_rows_json IS DISTINCT FROM f.source_rows_json
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.source_sha256 IS DISTINCT FROM f.source_sha256
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.dq_stage_conflict IS DISTINCT FROM f.dq_stage_conflict
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.dq_id_format_alert IS DISTINCT FROM f.dq_id_format_alert
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN gold.fact_opportunity f USING(opportunity_id) WHERE o.dq_owner_missing IS DISTINCT FROM f.dq_owner_missing
Resultado: 0
SQL executado: 
SELECT COUNT(*) FROM (SELECT * FROM call_data WHERE eligible_account_call) c FULL JOIN gold.fact_call f ON c.unique_id=f.call_id
LEFT JOIN gold.dim_account a ON f.account_key=a.account_key
LEFT JOIN gold.dim_owner o ON f.call_owner_key=o.owner_key
LEFT JOIN gold.dim_date d ON f.call_date_key=d.date_key
WHERE c.unique_id IS NULL OR f.call_id IS NULL OR c.account IS DISTINCT FROM a.account_name OR c.owner IS DISTINCT FROM o.owner_label OR c.call_date IS DISTINCT FROM d.calendar_date OR c.source_row IS DISTINCT FROM f.source_row OR c.source_sha256 IS DISTINCT FROM f.source_sha256 OR c.window_cutoff IS DISTINCT FROM f.window_cutoff OR c.in_last_6_months IS DISTINCT FROM f.in_last_6_months OR c.in_last_12_months IS DISTINCT FROM f.in_last_12_months

Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.fact_call f JOIN gold.dim_date d ON f.call_date_key=d.date_key WHERE f.in_last_6_months IS DISTINCT FROM (d.calendar_date>CAST(f.window_cutoff-INTERVAL '6 months' AS DATE) AND d.calendar_date<=f.window_cutoff) OR f.in_last_12_months IS DISTINCT FROM (d.calendar_date>CAST(f.window_cutoff-INTERVAL '12 months' AS DATE) AND d.calendar_date<=f.window_cutoff)
Resultado: 0
SQL executado: 
SELECT COUNT(*) FROM channel_activity c FULL JOIN gold.fact_channel_activity f USING(source_row)
LEFT JOIN gold.dim_channel d ON f.channel_key=d.channel_key LEFT JOIN gold.dim_quarter q ON f.quarter_key=q.quarter_key
WHERE c.source_row IS NULL OR f.source_row IS NULL OR c.source_channel IS DISTINCT FROM d.channel_name OR c.quarter IS DISTINCT FROM q.quarter_label OR c.outreach_volume IS DISTINCT FROM f.outreach_volume OR c.meetings_held IS DISTINCT FROM f.meetings_held OR c.source_sha256 IS DISTINCT FROM f.source_sha256 OR c.dq_channel_outreach_iqr_candidate IS DISTINCT FROM f.dq_outreach_iqr_candidate OR c.outreach_denominator_positive IS DISTINCT FROM f.outreach_denominator_positive

Resultado: 0
SQL executado: 
WITH b AS (SELECT f.opportunity_id,d.category_name AS data_category,f.detail_rows,f.source_rows_json,f.source_sha256 FROM gold.bridge_opportunity_category f JOIN gold.dim_category d USING(category_key))
SELECT COUNT(*) FROM ((SELECT * FROM b EXCEPT ALL SELECT opportunity_id,data_category,detail_rows,source_rows_json,source_sha256 FROM opportunity_category) UNION ALL (SELECT opportunity_id,data_category,detail_rows,source_rows_json,source_sha256 FROM opportunity_category EXCEPT ALL SELECT * FROM b))

Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity o WHERE NOT EXISTS(SELECT 1 FROM gold.bridge_opportunity_category b WHERE b.opportunity_id=o.opportunity_id)
Resultado: 0
SQL executado: SELECT SUM(detail_rows) FROM gold.bridge_opportunity_category
Resultado: 253
````

**Saída 6 · In [5]**

**D:** reversão das chaves para atributos de origem reconciliada; fatos e bridge mantêm população, medidas e linhagem.

## E. Testes de agregação segura e não aditividade
Somar fatos de forma independente antes de drill-across. Categoria: um ID pode estar em vários segmentos; provar diferença entre soma de categorias e total direto. Para chamadas, usar conjuntos distintos de contas por categoria. Sem produzir mart final.

#### In [6] · Python


````python
safe=query("""
WITH o AS (SELECT channel_key,SUM(opportunity_count) n,SUM(annual_deal_value) v FROM gold.fact_opportunity GROUP BY 1),
c AS (SELECT channel_key,SUM(outreach_volume) outreach,SUM(meetings_held) meetings FROM gold.fact_channel_activity GROUP BY 1)
SELECT COUNT(*) AS channels,SUM(n) AS ids,SUM(v) AS annual_value,SUM(outreach) AS outreach,SUM(meetings) AS meetings
FROM o FULL JOIN c USING(channel_key)
""")
for col,expected_value in [("channels",7),("ids",160),("annual_value",57423170),("outreach",3016),("meetings",310)]:
    check("drill-across "+col,int(safe[col].iloc[0]),expected_value)
nonadd=query("""
WITH cats AS (SELECT b.category_key,COUNT(*) n,SUM(o.annual_deal_value) v FROM gold.bridge_opportunity_category b JOIN gold.fact_opportunity o USING(opportunity_id) GROUP BY 1),
ac AS (SELECT DISTINCT b.category_key,o.account_key FROM gold.bridge_opportunity_category b JOIN gold.fact_opportunity o USING(opportunity_id)),
cc AS (SELECT account_key,SUM(call_count) n FROM gold.fact_call WHERE in_last_12_months GROUP BY 1),
catcalls AS (SELECT category_key,SUM(COALESCE(n,0)) n FROM ac LEFT JOIN cc USING(account_key) GROUP BY 1)
SELECT (SELECT SUM(n) FROM cats) AS category_ids,
 (SELECT COUNT(*) FROM gold.fact_opportunity) AS direct_ids,
 (SELECT SUM(v) FROM cats) AS category_value,
 (SELECT SUM(annual_deal_value) FROM gold.fact_opportunity) AS direct_value,
 (SELECT SUM(n) FROM catcalls) AS category_calls,
 (SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_12_months) AS direct_calls
""")
for col,v in [("category_ids",246),("direct_ids",160),("category_value",97404675),("direct_value",57423170),("category_calls",1374),("direct_calls",499)]:
    check("nonadditive "+col,int(nonadd[col].iloc[0]),v)
print("NONADDITIVE_JSON",nonadd.to_json(orient="records"))
note("**E:** drill-across sem fan-out; não aditividade reproduzida com as chaves dimensionais efetivamente materializadas.")
````

**Saída 1 · In [6]**


````text
SQL executado:
WITH o AS (SELECT channel_key,SUM(opportunity_count) n,SUM(annual_deal_value) v FROM gold.fact_opportunity GROUP BY 1),
c AS (SELECT channel_key,SUM(outreach_volume) outreach,SUM(meetings_held) meetings FROM gold.fact_channel_activity GROUP BY 1)
SELECT COUNT(*) AS channels,SUM(n) AS ids,SUM(v) AS annual_value,SUM(outreach) AS outreach,SUM(meetings) AS meetings
FROM o FULL JOIN c USING(channel_key)
````

**Saída 2 · In [6]**


````text
   channels    ids  annual_value  outreach  meetings
0         7  160.0    57423170.0    3016.0     310.0
````

**Saída 3 · In [6]**


````text
SQL executado:
WITH cats AS (SELECT b.category_key,COUNT(*) n,SUM(o.annual_deal_value) v FROM gold.bridge_opportunity_category b JOIN gold.fact_opportunity o USING(opportunity_id) GROUP BY 1),
ac AS (SELECT DISTINCT b.category_key,o.account_key FROM gold.bridge_opportunity_category b JOIN gold.fact_opportunity o USING(opportunity_id)),
cc AS (SELECT account_key,SUM(call_count) n FROM gold.fact_call WHERE in_last_12_months GROUP BY 1),
catcalls AS (SELECT category_key,SUM(COALESCE(n,0)) n FROM ac LEFT JOIN cc USING(account_key) GROUP BY 1)
SELECT (SELECT SUM(n) FROM cats) AS category_ids,
 (SELECT COUNT(*) FROM gold.fact_opportunity) AS direct_ids,
 (SELECT SUM(v) FROM cats) AS category_value,
 (SELECT SUM(annual_deal_value) FROM gold.fact_opportunity) AS direct_value,
 (SELECT SUM(n) FROM catcalls) AS category_calls,
 (SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_12_months) AS direct_calls
````

**Saída 4 · In [6]**


````text
   category_ids  direct_ids  category_value  direct_value  category_calls  \
0         246.0         160      97404675.0    57423170.0          1374.0   

   direct_calls  
0         499.0
````

**Saída 5 · In [6]**


````text
NONADDITIVE_JSON [{"category_ids":246.0,"direct_ids":160,"category_value":97404675.0,"direct_value":57423170.0,"category_calls":1374.0,"direct_calls":499.0}]
````

**Saída 6 · In [6]**

**E:** drill-across sem fan-out; não aditividade reproduzida com as chaves dimensionais efetivamente materializadas.

## F. Persistência e idempotência
Exportar os quatro Parquet e manifesto, sem alterar os oito arquivos dimensionais. Recriar somente fatos e bridge na ordem de dependência, com as mesmas dimensões. Comparar hashes e roundtrip. Publicar DDL/carga para reprodução. A PK/FK é aplicada no DuckDB, não é propriedade física do Parquet. Modelo completo ainda requer auditoria de saída e camada de consumo.

#### In [7] · Python


````python
orders={"fact_opportunity":"opportunity_id","fact_call":"call_id","fact_channel_activity":"channel_key,quarter_key","bridge_opportunity_category":"opportunity_id,category_key"}
def persist():
    rows=[]
    for name,order in orders.items():
        p=GOLD/(name+".parquet")
        if p.exists(): p.unlink()
        con.execute(f"COPY (SELECT * FROM gold.{name} ORDER BY {order}) TO ? (FORMAT PARQUET, COMPRESSION ZSTD)",[str(p)])
        n=con.execute(f"SELECT COUNT(*) FROM gold.{name}").fetchone()[0]
        schema=con.execute(f"DESCRIBE gold.{name}").df()
        diff=con.execute(f"SELECT COUNT(*) FROM ((SELECT * FROM gold.{name} EXCEPT ALL SELECT * FROM read_parquet(?)) UNION ALL (SELECT * FROM read_parquet(?) EXCEPT ALL SELECT * FROM gold.{name}))",[str(p),str(p)]).fetchone()[0]
        check(name+" Parquet roundtrip",diff,0)
        rows.append({"table":name,"rows":n,"parquet_sha256":sha(p),"schema_json":json.dumps(dict(zip(schema.column_name,schema.column_type)),sort_keys=True),"dimensions_manifest_sha256":sha(GOLD/"dimensions_manifest.csv")})
    m=pd.DataFrame(rows).sort_values("table").reset_index(drop=True)
    m.to_csv(GOLD/"facts_manifest.csv",index=False)
    return m
m1=persist()
h1=sha(GOLD/"facts_manifest.csv")
for name in reversed(list(orders)):
    con.execute(f"DROP TABLE gold.{name}")
for name in orders: build(name)
m2=persist()
check("facts hashes repeat",m1.parquet_sha256.tolist(),m2.parquet_sha256.tolist())
check("manifest repeats",sha(GOLD/"facts_manifest.csv"),h1)
check("inputs unchanged",all(sha(p)==h for p,h in before.items()),True)
display(m2[["table","rows","parquet_sha256"]])
# Store DDL and loading SQL together; expects existing dimensions and Silver views.
(OUT/"FACTS_DDL.sql").write_text("-- Requires gold dimensions with PK and Silver views in search path.\n"+";\n\n".join(ddl[x].strip() for x in orders)+";\n",encoding="utf-8")
(OUT/"FACTS_LOAD.sql").write_text("-- Load once into empty facts; existing dimensions unchanged.\n"+";\n\n".join(load[x].strip() for x in orders)+";\n",encoding="utf-8")
result={"tables":dict(zip(m2.table,m2.rows.astype(int))),"tests":len(tests),"passed":sum(t["passed"] for t in tests),"fk_constraints":16,"pk_constraints":4,"idempotent":True,"inputs_unchanged":True}
print("FACTS_JSON",json.dumps(result))
pd.DataFrame(tests).to_csv(OUT/"FACTS_VALIDATION.csv",index=False)
note(f"**F:** {result['passed']}/{result['tests']} testes aprovados; 3 fatos e bridge persistidos; hashes repetidos; Silver, dimensões e XLSX intactos. Próximo: validação integrada do modelo, depois marts e fórmulas. Nenhuma recomendação comercial ou KPI final nesta etapa.")
(OUT/"FACTS_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
con.close()
print("FACTS_BUILD_COMPLETE")
````

**Saída 1 · In [7]**


````text
SQL executado: CREATE TABLE gold.fact_opportunity (
 opportunity_id VARCHAR PRIMARY KEY,
 account_key INTEGER NOT NULL REFERENCES gold.dim_account(account_key),
 channel_key INTEGER NOT NULL REFERENCES gold.dim_channel(channel_key),
 team_key INTEGER NOT NULL REFERENCES gold.dim_team(team_key),
 status_key INTEGER NOT NULL REFERENCES gold.dim_status(status_key),
 reporting_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 partnerships_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 strategy_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 contract_start_date_key INTEGER REFERENCES gold.dim_date(date_key),
 contract_end_date_key INTEGER REFERENCES gold.dim_date(date_key),
 annual_deal_value DECIMAL(38,6) NOT NULL CHECK (annual_deal_value>0),
 opportunity_count INTEGER NOT NULL CHECK (opportunity_count=1),
 contract_duration_days BIGINT CHECK (contract_duration_days>=0),
 opportunity_type VARCHAR, partner_status VARCHAR, loss_reason VARCHAR,
 observed_stages_json VARCHAR NOT NULL, categories_json VARCHAR NOT NULL,
 integration_models_json VARCHAR NOT NULL, loss_reasons_observed_json VARCHAR NOT NULL,
 term_start_raw_values_json VARCHAR NOT NULL, term_end_raw_values_json VARCHAR NOT NULL,
 evaluation_end_raw_values_json VARCHAR NOT NULL,
 detail_rows BIGINT NOT NULL, source_rows_json VARCHAR NOT NULL, source_sha256 VARCHAR NOT NULL,
 dq_stage_conflict BOOLEAN NOT NULL, dq_id_format_alert BOOLEAN NOT NULL, dq_owner_missing BOOLEAN NOT NULL
)
SQL executado: INSERT INTO gold.fact_opportunity
SELECT o.opportunity_id,a.account_key,c.channel_key,t.team_key,s.status_key,
 r.owner_key,p.owner_key,g.owner_key,ds.date_key,de.date_key,
 o.annual_deal_value,1,o.contract_duration_days,o.opportunity_type,o.partner_status,o.loss_reason,
 o.observed_stages_json,o.categories_json,o.integration_models_json,o.loss_reasons_observed_json,
 o.term_start_raw_values_json,o.term_end_raw_values_json,o.evaluation_end_raw_values_json,
 o.detail_rows,o.source_rows_json,o.source_sha256,o.dq_stage_conflict,o.dq_id_format_alert,o.dq_owner_missing
FROM opportunity o
LEFT JOIN gold.dim_account a ON o.account=a.account_name
LEFT JOIN gold.dim_channel c ON o.source_channel=c.channel_name
LEFT JOIN gold.dim_team t ON o.team_name=t.team_name
LEFT JOIN gold.dim_status s ON o.analytic_status=s.status_name
LEFT JOIN gold.dim_owner r ON (o.consolidated_owner=r.owner_label OR (o.consolidated_owner IS NULL AND r.is_unknown))
LEFT JOIN gold.dim_owner p ON (o.partnerships_owner=p.owner_label OR (o.partnerships_owner IS NULL AND p.is_unknown))
LEFT JOIN gold.dim_owner g ON (o.data_strategy_owner=g.owner_label OR (o.data_strategy_owner IS NULL AND g.is_unknown))
LEFT JOIN gold.dim_date ds ON o.contract_start=ds.calendar_date
LEFT JOIN gold.dim_date de ON o.contract_end=de.calendar_date
````

**Saída 2 · In [7]**


````text
SQL executado: CREATE TABLE gold.fact_call (
 call_id VARCHAR PRIMARY KEY,
 account_key INTEGER NOT NULL REFERENCES gold.dim_account(account_key),
 call_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 call_date_key INTEGER NOT NULL REFERENCES gold.dim_date(date_key),
 call_count INTEGER NOT NULL CHECK (call_count=1),
 in_last_6_months BOOLEAN NOT NULL, in_last_12_months BOOLEAN NOT NULL,
 window_cutoff DATE NOT NULL, source_row BIGINT NOT NULL UNIQUE, source_sha256 VARCHAR NOT NULL
)
SQL executado: INSERT INTO gold.fact_call
SELECT c.unique_id,a.account_key,o.owner_key,d.date_key,1,c.in_last_6_months,c.in_last_12_months,c.window_cutoff,c.source_row,c.source_sha256
FROM call_data c
LEFT JOIN gold.dim_account a ON c.account=a.account_name
LEFT JOIN gold.dim_owner o ON (c.owner=o.owner_label OR (c.owner IS NULL AND o.is_unknown))
LEFT JOIN gold.dim_date d ON c.call_date=d.calendar_date
WHERE c.eligible_account_call
SQL executado: CREATE TABLE gold.fact_channel_activity (
 channel_key INTEGER NOT NULL REFERENCES gold.dim_channel(channel_key),
 quarter_key INTEGER NOT NULL REFERENCES gold.dim_quarter(quarter_key),
 outreach_volume BIGINT NOT NULL CHECK (outreach_volume>=0),
 meetings_held BIGINT NOT NULL CHECK (meetings_held>=0),
 outreach_denominator_positive BOOLEAN NOT NULL,
 dq_outreach_iqr_candidate BOOLEAN NOT NULL,
 source_row BIGINT NOT NULL UNIQUE, source_sha256 VARCHAR NOT NULL,
 PRIMARY KEY(channel_key,quarter_key)
)
SQL executado: INSERT INTO gold.fact_channel_activity
SELECT d.channel_key,q.quarter_key,c.outreach_volume,c.meetings_held,c.outreach_denominator_positive,c.dq_channel_outreach_iqr_candidate,c.source_row,c.source_sha256
FROM channel_activity c
LEFT JOIN gold.dim_channel d ON c.source_channel=d.channel_name
LEFT JOIN gold.dim_quarter q ON c.quarter=q.quarter_label
SQL executado: CREATE TABLE gold.bridge_opportunity_category (
 opportunity_id VARCHAR NOT NULL REFERENCES gold.fact_opportunity(opportunity_id),
 category_key INTEGER NOT NULL REFERENCES gold.dim_category(category_key),
 detail_rows BIGINT NOT NULL CHECK (detail_rows>0),
 source_rows_json VARCHAR NOT NULL, source_sha256 VARCHAR NOT NULL,
 PRIMARY KEY(opportunity_id,category_key)
)
SQL executado: INSERT INTO gold.bridge_opportunity_category
SELECT b.opportunity_id,d.category_key,b.detail_rows,b.source_rows_json,b.source_sha256
FROM opportunity_category b LEFT JOIN gold.dim_category d ON b.data_category=d.category_name
````

**Saída 3 · In [7]**


````text
                         table  rows  \
0  bridge_opportunity_category   246   
1                    fact_call   499   
2        fact_channel_activity    35   
3             fact_opportunity   160   

                                      parquet_sha256  
0  2b866244afdb0908d5fc5f08f4bdf92a9711509d253455...  
1  bab65c6e45eba30a6f908ead24967e2ae0ff3c236ca36f...  
2  9e1589f97068bf970f74b9a6dece70b4609a0977f4d89c...  
3  4afddcc51dd3bed612123dd73735fe2a1f1cfcf5e3a974...
````

**Saída 4 · In [7]**


````text
FACTS_JSON {"tables": {"bridge_opportunity_category": 246, "fact_call": 499, "fact_channel_activity": 35, "fact_opportunity": 160}, "tests": 102, "passed": 102, "fk_constraints": 16, "pk_constraints": 4, "idempotent": true, "inputs_unchanged": true}
````

**Saída 5 · In [7]**

**F:** 102/102 testes aprovados; 3 fatos e bridge persistidos; hashes repetidos; Silver, dimensões e XLSX intactos. Próximo: validação integrada do modelo, depois marts e fórmulas. Nenhuma recomendação comercial ou KPI final nesta etapa.

**Saída 6 · In [7]**


````text
FACTS_BUILD_COMPLETE
````

