# 06.3 | Validação integrada - caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../../notebooks/executed/06_3_model_validation.executed.ipynb)

# 06.3 | Auditoria integrada do modelo dimensional

Modo Teacher. Baseline 440787db1fc5d132d6faebd968b8c9fcbdeeb81d. Auditar os 12 Parquet efetivamente publicados, sem reconstruir dimensões, fatos ou bridge. Verificar schema/hash, chaves, domínios, reversão de atributos, agregações e restrições. Conceito complementar: testes metamórficos, que verificam relações esperadas entre resultados sob transformação controlada da consulta. Sem marts ou fórmulas finais.

#### In [1] · Python


````python
from pathlib import Path
from decimal import Decimal
import hashlib,json,os,itertools
import pandas as pd
import duckdb
from IPython.display import display,Markdown
ROOT=next(p for p in [Path.cwd(),*Path.cwd().parents] if (p/"data/gold/facts_manifest.csv").is_file())
SILVER=ROOT/"data/silver"
GOLD=ROOT/"data/gold"
OUT=ROOT/"outputs"
OUT.mkdir(exist_ok=True)
source=next((ROOT/"data/source").glob("*.xlsx"))
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
before={p:sha(p) for p in [source,*SILVER.glob("*.parquet"),*GOLD.glob("*.parquet"),SILVER/"silver_manifest.csv",GOLD/"dimensions_manifest.csv",GOLD/"facts_manifest.csv"]}
sm=pd.read_csv(SILVER/"silver_manifest.csv")
dm=pd.read_csv(GOLD/"dimensions_manifest.csv")
fm=pd.read_csv(GOLD/"facts_manifest.csv")
con=duckdb.connect(":memory:")
con.execute("CREATE SCHEMA gold")
tests=[]
findings=["# 06.3 | Validação integrada", "Baseline: 440787db1fc5d132d6faebd968b8c9fcbdeeb81d",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def check(group,name,actual,expected):
    ok=bool(actual==expected)
    tests.append({"group":group,"test":name,"actual":str(actual),"expected":str(expected),"passed":ok})
    assert ok,(group,name,actual,expected)
def query(sql):
    print("SQL executado:\n"+sql.strip())
    r=con.execute(sql).df()
    display(r)
    return r
def scalar(group,name,sql,expected):
    print("SQL executado:",sql)
    v=con.execute(sql).fetchone()[0]
    print("Resultado:",v)
    check(group,name,v,expected)
def note(s):
    findings.append(s)
    display(Markdown(s))
check("provenance","source hash",sha(source),"42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede")
check("provenance","fact manifest bound to dimension manifest",bool(fm.dimensions_manifest_sha256.eq(sha(GOLD/"dimensions_manifest.csv")).all()),True)
check("provenance","dimensions count",len(dm),8)
check("provenance","facts and bridge count",len(fm),4)
check("provenance","silver count",len(sm),6)
check("provenance","gold inventory",{p.stem for p in GOLD.glob("*.parquet")},set(dm.table)|set(fm.table))
inventory=[]
for manifest,folder,prefix in [(sm,SILVER,""),(dm,GOLD,"gold."),(fm,GOLD,"gold.")]:
    for row in manifest.itertuples():
        path=folder/(row.table+".parquet")
        check("provenance",prefix+row.table+" hash",sha(path),row.parquet_sha256)
        sql=f"CREATE VIEW {prefix}{row.table} AS SELECT * FROM read_parquet('"+str(path).replace("'","''")+"')"
        con.execute(sql)
        n=con.execute(f"SELECT COUNT(*) FROM {prefix}{row.table}").fetchone()[0]
        schema=con.execute(f"DESCRIBE {prefix}{row.table}").df()
        check("provenance",prefix+row.table+" count",n,int(row.rows))
        check("provenance",prefix+row.table+" schema",dict(zip(schema.column_name,schema.column_type)),json.loads(row.schema_json))
        inventory.append({"table":prefix+row.table,"rows":n,"columns":len(schema)})
display(pd.DataFrame(inventory))
for path,count in [("dimensions/DIMENSION_VALIDATION.csv",115),("facts/FACTS_VALIDATION.csv",102)]:
    v=pd.read_csv(ROOT/"docs/dimensional_model"/path)
    check("provenance",path+" historical passed",int(v.passed.astype(str).str.lower().eq("true").sum()),count)
    check("provenance",path+" historical total",len(v),count)
note("**A:** 12 Parquet Gold e seis Silver verificados diretamente, com schema, hash e contagens. 217 testes históricos conferidos, não reexecutados. Apenas views em memória.")
````

**Saída 1 · In [1]**


````text
                               table  rows  columns
0                          call_data   867       32
1                    call_exceptions   368       32
2                   channel_activity    35       30
3                        opportunity   160       28
4               opportunity_category   246        5
5                 opportunity_detail   253       89
6                   gold.dim_account    83        2
7                  gold.dim_category    19        2
8                   gold.dim_channel     7        2
9                      gold.dim_date  1095        9
10                    gold.dim_owner    30        3
11                  gold.dim_quarter     5        7
12                   gold.dim_status     4        2
13                     gold.dim_team     5        2
14  gold.bridge_opportunity_category   246        5
15                    gold.fact_call   499       10
16        gold.fact_channel_activity    35        8
17             gold.fact_opportunity   160       29
````

**Saída 2 · In [1]**

**A:** 12 Parquet Gold e seis Silver verificados diretamente, com schema, hash e contagens. 217 testes históricos conferidos, não reexecutados. Apenas views em memória.

## B. Chaves primárias e cobertura de dimensões
Parquet não impõe PK/FK. Auditar cada chave com SQL sobre o arquivo publicado. Conferir também o conjunto de rótulos da dimensão contra a fonte, incluindo o membro desconhecido de owner e a continuidade do calendário.

#### In [2] · Python


````python
keys={"dim_account":["account_key"],"dim_category":["category_key"],"dim_channel":["channel_key"],"dim_date":["date_key"],"dim_owner":["owner_key"],"dim_quarter":["quarter_key"],"dim_status":["status_key"],"dim_team":["team_key"],"fact_opportunity":["opportunity_id"],"fact_call":["call_id"],"fact_channel_activity":["channel_key","quarter_key"],"bridge_opportunity_category":["opportunity_id","category_key"]}
for t,cols in keys.items():
    c=", ".join(cols)
    null=" OR ".join(x+" IS NULL" for x in cols)
    scalar("keys",t+" PK",f"SELECT COUNT(*) FROM (SELECT {c} FROM gold.{t} GROUP BY {c} HAVING COUNT(*)<>1 OR {null})",0)
domains=[
("dim_account","account_name","SELECT DISTINCT account FROM opportunity"),
("dim_category","category_name","SELECT DISTINCT data_category FROM opportunity_category"),
("dim_channel","channel_name","SELECT source_channel FROM opportunity UNION SELECT source_channel FROM channel_activity"),
("dim_status","status_name","SELECT DISTINCT analytic_status FROM opportunity"),
("dim_team","team_name","SELECT DISTINCT team_name FROM opportunity"),
("dim_quarter","quarter_label","SELECT DISTINCT quarter FROM channel_activity"),
("dim_owner","owner_label","SELECT consolidated_owner FROM opportunity UNION SELECT partnerships_owner FROM opportunity UNION SELECT data_strategy_owner FROM opportunity UNION SELECT owner FROM call_data WHERE eligible_account_call")]
for table,label,sql in domains:
    scalar("domains",table+" exact domain",f"WITH a AS (SELECT {label} AS label FROM gold.{table} WHERE {label} IS NOT NULL), b AS (SELECT * FROM ({sql}) AS x(label) WHERE label IS NOT NULL) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))",0)
scalar("domains","unknown owner member","SELECT COUNT(*) FROM gold.dim_owner WHERE owner_key=0 AND owner_label IS NULL AND is_unknown",1)
scalar("domains","known owners valid","SELECT COUNT(*) FROM gold.dim_owner WHERE owner_key<>0 AND (owner_label IS NULL OR is_unknown)",0)
scalar("domains","continuous date calendar","SELECT COUNT(*)-date_diff('day',MIN(calendar_date),MAX(calendar_date))-1 FROM gold.dim_date",0)
scalar("domains","date keys encode dates","SELECT COUNT(*) FROM gold.dim_date WHERE date_key<>CAST(strftime(calendar_date,'%Y%m%d') AS INTEGER)",0)
scalar("domains","quarter coverage not certified","SELECT COUNT(*) FROM gold.dim_quarter WHERE coverage_certified",0)
note("**B:** doze chaves primárias, domínios de rótulos, membro desconhecido e calendário validados nos arquivos publicados.")
````

**Saída 1 · In [2]**


````text
SQL executado: SELECT COUNT(*) FROM (SELECT account_key FROM gold.dim_account GROUP BY account_key HAVING COUNT(*)<>1 OR account_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT category_key FROM gold.dim_category GROUP BY category_key HAVING COUNT(*)<>1 OR category_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT channel_key FROM gold.dim_channel GROUP BY channel_key HAVING COUNT(*)<>1 OR channel_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT date_key FROM gold.dim_date GROUP BY date_key HAVING COUNT(*)<>1 OR date_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT owner_key FROM gold.dim_owner GROUP BY owner_key HAVING COUNT(*)<>1 OR owner_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT quarter_key FROM gold.dim_quarter GROUP BY quarter_key HAVING COUNT(*)<>1 OR quarter_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT status_key FROM gold.dim_status GROUP BY status_key HAVING COUNT(*)<>1 OR status_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT team_key FROM gold.dim_team GROUP BY team_key HAVING COUNT(*)<>1 OR team_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT opportunity_id FROM gold.fact_opportunity GROUP BY opportunity_id HAVING COUNT(*)<>1 OR opportunity_id IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT call_id FROM gold.fact_call GROUP BY call_id HAVING COUNT(*)<>1 OR call_id IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT channel_key, quarter_key FROM gold.fact_channel_activity GROUP BY channel_key, quarter_key HAVING COUNT(*)<>1 OR channel_key IS NULL OR quarter_key IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT opportunity_id, category_key FROM gold.bridge_opportunity_category GROUP BY opportunity_id, category_key HAVING COUNT(*)<>1 OR opportunity_id IS NULL OR category_key IS NULL)
Resultado: 0
SQL executado: WITH a AS (SELECT account_name AS label FROM gold.dim_account WHERE account_name IS NOT NULL), b AS (SELECT * FROM (SELECT DISTINCT account FROM opportunity) AS x(label) WHERE label IS NOT NULL) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT category_name AS label FROM gold.dim_category WHERE category_name IS NOT NULL), b AS (SELECT * FROM (SELECT DISTINCT data_category FROM opportunity_category) AS x(label) WHERE label IS NOT NULL) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT channel_name AS label FROM gold.dim_channel WHERE channel_name IS NOT NULL), b AS (SELECT * FROM (SELECT source_channel FROM opportunity UNION SELECT source_channel FROM channel_activity) AS x(label) WHERE label IS NOT NULL) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT status_name AS label FROM gold.dim_status WHERE status_name IS NOT NULL), b AS (SELECT * FROM (SELECT DISTINCT analytic_status FROM opportunity) AS x(label) WHERE label IS NOT NULL) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT team_name AS label FROM gold.dim_team WHERE team_name IS NOT NULL), b AS (SELECT * FROM (SELECT DISTINCT team_name FROM opportunity) AS x(label) WHERE label IS NOT NULL) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT quarter_label AS label FROM gold.dim_quarter WHERE quarter_label IS NOT NULL), b AS (SELECT * FROM (SELECT DISTINCT quarter FROM channel_activity) AS x(label) WHERE label IS NOT NULL) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT owner_label AS label FROM gold.dim_owner WHERE owner_label IS NOT NULL), b AS (SELECT * FROM (SELECT consolidated_owner FROM opportunity UNION SELECT partnerships_owner FROM opportunity UNION SELECT data_strategy_owner FROM opportunity UNION SELECT owner FROM call_data WHERE eligible_account_call) AS x(label) WHERE label IS NOT NULL) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.dim_owner WHERE owner_key=0 AND owner_label IS NULL AND is_unknown
Resultado: 1
SQL executado: SELECT COUNT(*) FROM gold.dim_owner WHERE owner_key<>0 AND (owner_label IS NULL OR is_unknown)
Resultado: 0
SQL executado: SELECT COUNT(*)-date_diff('day',MIN(calendar_date),MAX(calendar_date))-1 FROM gold.dim_date
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.dim_date WHERE date_key<>CAST(strftime(calendar_date,'%Y%m%d') AS INTEGER)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.dim_quarter WHERE coverage_certified
Resultado: 0
````

**Saída 2 · In [2]**

**B:** doze chaves primárias, domínios de rótulos, membro desconhecido e calendário validados nos arquivos publicados.

## C. Integridade referencial
Cada FK obrigatória deve ter exatamente um membro de destino. As duas datas contratuais são opcionais: NULL é ausência/não aplicabilidade, não órfão. Testar 16 relacionamentos, contabilizando NULL separadamente. Conferir que o LEFT JOIN preserva o número de linhas.

#### In [3] · Python


````python
links=[]
for col,dim,key,optional in [
("account_key","dim_account","account_key",False),("channel_key","dim_channel","channel_key",False),
("team_key","dim_team","team_key",False),("status_key","dim_status","status_key",False),
("reporting_owner_key","dim_owner","owner_key",False),("partnerships_owner_key","dim_owner","owner_key",False),
("strategy_owner_key","dim_owner","owner_key",False),("contract_start_date_key","dim_date","date_key",True),
("contract_end_date_key","dim_date","date_key",True)]:
    links.append(("fact_opportunity",col,dim,key,optional))
links += [("fact_call","account_key","dim_account","account_key",False),("fact_call","call_owner_key","dim_owner","owner_key",False),("fact_call","call_date_key","dim_date","date_key",False),("fact_channel_activity","channel_key","dim_channel","channel_key",False),("fact_channel_activity","quarter_key","dim_quarter","quarter_key",False),("bridge_opportunity_category","opportunity_id","fact_opportunity","opportunity_id",False),("bridge_opportunity_category","category_key","dim_category","category_key",False)]
fk=[]
for table,col,dim,key,optional in links:
    sql=f"""SELECT COUNT(*),COUNT(*) FILTER(WHERE f.{col} IS NOT NULL AND d.{key} IS NULL),
      COUNT(*) FILTER(WHERE f.{col} IS NULL)
      FROM gold.{table} f LEFT JOIN gold.{dim} d ON f.{col}=d.{key}"""
    print("SQL executado:",sql)
    n,orphans,nulls=con.execute(sql).fetchone()
    name=table+"."+col
    check("FK",name+" orphans",orphans,0)
    check("FK",name+" joined rows",n,con.execute(f"SELECT COUNT(*) FROM gold.{table}").fetchone()[0])
    check("FK",name+" nulls",nulls,124 if optional else 0)
    fk.append({"fact":table,"foreign_key":col,"dimension":dim,"rows":n,"orphans":orphans,"nulls":nulls,"optional":optional})
fks=pd.DataFrame(fk)
display(fks)
fks.to_csv(OUT/"MODEL_FK_AUDIT.csv",index=False)
note("**C:** 16 relações auditadas, sem órfãos nem multiplicação de linhas. As duas datas opcionais possuem 124 nulos por papel, preservados.")
````

**Saída 1 · In [3]**


````text
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.account_key IS NOT NULL AND d.account_key IS NULL),
      COUNT(*) FILTER(WHERE f.account_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_account d ON f.account_key=d.account_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.channel_key IS NOT NULL AND d.channel_key IS NULL),
      COUNT(*) FILTER(WHERE f.channel_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_channel d ON f.channel_key=d.channel_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.team_key IS NOT NULL AND d.team_key IS NULL),
      COUNT(*) FILTER(WHERE f.team_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_team d ON f.team_key=d.team_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.status_key IS NOT NULL AND d.status_key IS NULL),
      COUNT(*) FILTER(WHERE f.status_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_status d ON f.status_key=d.status_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.reporting_owner_key IS NOT NULL AND d.owner_key IS NULL),
      COUNT(*) FILTER(WHERE f.reporting_owner_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_owner d ON f.reporting_owner_key=d.owner_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.partnerships_owner_key IS NOT NULL AND d.owner_key IS NULL),
      COUNT(*) FILTER(WHERE f.partnerships_owner_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_owner d ON f.partnerships_owner_key=d.owner_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.strategy_owner_key IS NOT NULL AND d.owner_key IS NULL),
      COUNT(*) FILTER(WHERE f.strategy_owner_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_owner d ON f.strategy_owner_key=d.owner_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.contract_start_date_key IS NOT NULL AND d.date_key IS NULL),
      COUNT(*) FILTER(WHERE f.contract_start_date_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_date d ON f.contract_start_date_key=d.date_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.contract_end_date_key IS NOT NULL AND d.date_key IS NULL),
      COUNT(*) FILTER(WHERE f.contract_end_date_key IS NULL)
      FROM gold.fact_opportunity f LEFT JOIN gold.dim_date d ON f.contract_end_date_key=d.date_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.account_key IS NOT NULL AND d.account_key IS NULL),
      COUNT(*) FILTER(WHERE f.account_key IS NULL)
      FROM gold.fact_call f LEFT JOIN gold.dim_account d ON f.account_key=d.account_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.call_owner_key IS NOT NULL AND d.owner_key IS NULL),
      COUNT(*) FILTER(WHERE f.call_owner_key IS NULL)
      FROM gold.fact_call f LEFT JOIN gold.dim_owner d ON f.call_owner_key=d.owner_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.call_date_key IS NOT NULL AND d.date_key IS NULL),
      COUNT(*) FILTER(WHERE f.call_date_key IS NULL)
      FROM gold.fact_call f LEFT JOIN gold.dim_date d ON f.call_date_key=d.date_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.channel_key IS NOT NULL AND d.channel_key IS NULL),
      COUNT(*) FILTER(WHERE f.channel_key IS NULL)
      FROM gold.fact_channel_activity f LEFT JOIN gold.dim_channel d ON f.channel_key=d.channel_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.quarter_key IS NOT NULL AND d.quarter_key IS NULL),
      COUNT(*) FILTER(WHERE f.quarter_key IS NULL)
      FROM gold.fact_channel_activity f LEFT JOIN gold.dim_quarter d ON f.quarter_key=d.quarter_key
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.opportunity_id IS NOT NULL AND d.opportunity_id IS NULL),
      COUNT(*) FILTER(WHERE f.opportunity_id IS NULL)
      FROM gold.bridge_opportunity_category f LEFT JOIN gold.fact_opportunity d ON f.opportunity_id=d.opportunity_id
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE f.category_key IS NOT NULL AND d.category_key IS NULL),
      COUNT(*) FILTER(WHERE f.category_key IS NULL)
      FROM gold.bridge_opportunity_category f LEFT JOIN gold.dim_category d ON f.category_key=d.category_key
````

**Saída 2 · In [3]**


````text
                           fact              foreign_key         dimension  \
0              fact_opportunity              account_key       dim_account   
1              fact_opportunity              channel_key       dim_channel   
2              fact_opportunity                 team_key          dim_team   
3              fact_opportunity               status_key        dim_status   
4              fact_opportunity      reporting_owner_key         dim_owner   
5              fact_opportunity   partnerships_owner_key         dim_owner   
6              fact_opportunity       strategy_owner_key         dim_owner   
7              fact_opportunity  contract_start_date_key          dim_date   
8              fact_opportunity    contract_end_date_key          dim_date   
9                     fact_call              account_key       dim_account   
10                    fact_call           call_owner_key         dim_owner   
11                    fact_call            call_date_key          dim_date   
12        fact_channel_activity              channel_key       dim_channel   
13        fact_channel_activity              quarter_key       dim_quarter   
14  bridge_opportunity_category           opportunity_id  fact_opportunity   
15  bridge_opportunity_category             category_key      dim_category   

    rows  orphans  nulls  optional  
0    160        0      0     False  
1    160        0      0     False  
2    160        0      0     False  
3    160        0      0     False  
4    160        0      0     False  
5    160        0      0     False  
6    160        0      0     False  
7    160        0    124      True  
8    160        0    124      True  
9    499        0      0     False  
10   499        0      0     False  
11   499        0      0     False  
12    35        0      0     False  
13    35        0      0     False  
14   246        0      0     False  
15   246        0      0     False
````

**Saída 3 · In [3]**

**C:** 16 relações auditadas, sem órfãos nem multiplicação de linhas. As duas datas opcionais possuem 124 nulos por papel, preservados.

## D. Reversão dos fatos para Silver
Reconstruir a visão lógica da fonte por joins dimensionais, sem persistir dados. EXCEPT ALL em ambas as direções compara também multiplicidade. Conferir todos os atributos preservados, incluindo flags e linhagem. A Silver é referência analítica aprovada com restrições, não o CRM original.

#### In [4] · Python


````python
def equality(name,a,b):
    sql=f"WITH a AS ({a}),b AS ({b}) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))"
    scalar("fidelity",name,sql,0)
fields="annual_deal_value,contract_duration_days,opportunity_type,partner_status,loss_reason,observed_stages_json,categories_json,integration_models_json,loss_reasons_observed_json,term_start_raw_values_json,term_end_raw_values_json,evaluation_end_raw_values_json,detail_rows,source_rows_json,source_sha256,dq_stage_conflict,dq_id_format_alert,dq_owner_missing"
fcols=", ".join("f."+x for x in fields.split(","))
equality("opportunity complete reverse",
f"""SELECT f.opportunity_id,a.account_name,c.channel_name,t.team_name,s.status_name,
r.owner_label,p.owner_label,g.owner_label,ds.calendar_date,de.calendar_date,{fcols}
FROM gold.fact_opportunity f
JOIN gold.dim_account a USING(account_key)
JOIN gold.dim_channel c USING(channel_key)
JOIN gold.dim_team t USING(team_key)
JOIN gold.dim_status s USING(status_key)
JOIN gold.dim_owner r ON f.reporting_owner_key=r.owner_key
JOIN gold.dim_owner p ON f.partnerships_owner_key=p.owner_key
JOIN gold.dim_owner g ON f.strategy_owner_key=g.owner_key
LEFT JOIN gold.dim_date ds ON f.contract_start_date_key=ds.date_key
LEFT JOIN gold.dim_date de ON f.contract_end_date_key=de.date_key""",
f"SELECT opportunity_id,account,source_channel,team_name,analytic_status,consolidated_owner,partnerships_owner,data_strategy_owner,contract_start,contract_end,{fields} FROM opportunity")
equality("call complete reverse",
"""SELECT f.call_id,a.account_name,o.owner_label,d.calendar_date,f.in_last_6_months,f.in_last_12_months,f.window_cutoff,f.source_row,f.source_sha256
FROM gold.fact_call f JOIN gold.dim_account a USING(account_key) JOIN gold.dim_owner o ON f.call_owner_key=o.owner_key JOIN gold.dim_date d ON f.call_date_key=d.date_key""",
"SELECT unique_id,account,owner,call_date,in_last_6_months,in_last_12_months,window_cutoff,source_row,source_sha256 FROM call_data WHERE eligible_account_call")
equality("channel complete reverse",
"""SELECT d.channel_name,q.quarter_label,f.outreach_volume,f.meetings_held,f.outreach_denominator_positive,f.dq_outreach_iqr_candidate,f.source_row,f.source_sha256
FROM gold.fact_channel_activity f JOIN gold.dim_channel d USING(channel_key) JOIN gold.dim_quarter q USING(quarter_key)""",
"SELECT source_channel,quarter,outreach_volume,meetings_held,outreach_denominator_positive,dq_channel_outreach_iqr_candidate,source_row,source_sha256 FROM channel_activity")
equality("bridge complete reverse",
"SELECT b.opportunity_id,d.category_name,b.detail_rows,b.source_rows_json,b.source_sha256 FROM gold.bridge_opportunity_category b JOIN gold.dim_category d USING(category_key)",
"SELECT opportunity_id,data_category,detail_rows,source_rows_json,source_sha256 FROM opportunity_category")
scalar("fidelity","every opportunity has category","SELECT COUNT(*) FROM gold.fact_opportunity f WHERE NOT EXISTS(SELECT 1 FROM gold.bridge_opportunity_category b WHERE b.opportunity_id=f.opportunity_id)",0)
scalar("fidelity","opportunity measure equals one","SELECT COUNT(*) FROM gold.fact_opportunity WHERE opportunity_count IS DISTINCT FROM 1",0)
scalar("fidelity","call measure equals one","SELECT COUNT(*) FROM gold.fact_call WHERE call_count IS DISTINCT FROM 1",0)
scalar("fidelity","annual value Decimal","SELECT typeof(annual_deal_value) FROM gold.fact_opportunity LIMIT 1","DECIMAL(38,6)")
scalar("fidelity","call eligibility partition","SELECT (SELECT COUNT(*) FROM gold.fact_call)+(SELECT COUNT(*) FROM call_exceptions)",867)
note("**D:** fatos e bridge reconciliados bidirecionalmente com a Silver por conteúdo completo. Nenhuma transformação aplicada.")
````

**Saída 1 · In [4]**


````text
SQL executado: WITH a AS (SELECT f.opportunity_id,a.account_name,c.channel_name,t.team_name,s.status_name,
r.owner_label,p.owner_label,g.owner_label,ds.calendar_date,de.calendar_date,f.annual_deal_value, f.contract_duration_days, f.opportunity_type, f.partner_status, f.loss_reason, f.observed_stages_json, f.categories_json, f.integration_models_json, f.loss_reasons_observed_json, f.term_start_raw_values_json, f.term_end_raw_values_json, f.evaluation_end_raw_values_json, f.detail_rows, f.source_rows_json, f.source_sha256, f.dq_stage_conflict, f.dq_id_format_alert, f.dq_owner_missing
FROM gold.fact_opportunity f
JOIN gold.dim_account a USING(account_key)
JOIN gold.dim_channel c USING(channel_key)
JOIN gold.dim_team t USING(team_key)
JOIN gold.dim_status s USING(status_key)
JOIN gold.dim_owner r ON f.reporting_owner_key=r.owner_key
JOIN gold.dim_owner p ON f.partnerships_owner_key=p.owner_key
JOIN gold.dim_owner g ON f.strategy_owner_key=g.owner_key
LEFT JOIN gold.dim_date ds ON f.contract_start_date_key=ds.date_key
LEFT JOIN gold.dim_date de ON f.contract_end_date_key=de.date_key),b AS (SELECT opportunity_id,account,source_channel,team_name,analytic_status,consolidated_owner,partnerships_owner,data_strategy_owner,contract_start,contract_end,annual_deal_value,contract_duration_days,opportunity_type,partner_status,loss_reason,observed_stages_json,categories_json,integration_models_json,loss_reasons_observed_json,term_start_raw_values_json,term_end_raw_values_json,evaluation_end_raw_values_json,detail_rows,source_rows_json,source_sha256,dq_stage_conflict,dq_id_format_alert,dq_owner_missing FROM opportunity) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT f.call_id,a.account_name,o.owner_label,d.calendar_date,f.in_last_6_months,f.in_last_12_months,f.window_cutoff,f.source_row,f.source_sha256
FROM gold.fact_call f JOIN gold.dim_account a USING(account_key) JOIN gold.dim_owner o ON f.call_owner_key=o.owner_key JOIN gold.dim_date d ON f.call_date_key=d.date_key),b AS (SELECT unique_id,account,owner,call_date,in_last_6_months,in_last_12_months,window_cutoff,source_row,source_sha256 FROM call_data WHERE eligible_account_call) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT d.channel_name,q.quarter_label,f.outreach_volume,f.meetings_held,f.outreach_denominator_positive,f.dq_outreach_iqr_candidate,f.source_row,f.source_sha256
FROM gold.fact_channel_activity f JOIN gold.dim_channel d USING(channel_key) JOIN gold.dim_quarter q USING(quarter_key)),b AS (SELECT source_channel,quarter,outreach_volume,meetings_held,outreach_denominator_positive,dq_channel_outreach_iqr_candidate,source_row,source_sha256 FROM channel_activity) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: WITH a AS (SELECT b.opportunity_id,d.category_name,b.detail_rows,b.source_rows_json,b.source_sha256 FROM gold.bridge_opportunity_category b JOIN gold.dim_category d USING(category_key)),b AS (SELECT opportunity_id,data_category,detail_rows,source_rows_json,source_sha256 FROM opportunity_category) SELECT COUNT(*) FROM ((SELECT * FROM a EXCEPT ALL SELECT * FROM b) UNION ALL (SELECT * FROM b EXCEPT ALL SELECT * FROM a))
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity f WHERE NOT EXISTS(SELECT 1 FROM gold.bridge_opportunity_category b WHERE b.opportunity_id=f.opportunity_id)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.fact_opportunity WHERE opportunity_count IS DISTINCT FROM 1
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.fact_call WHERE call_count IS DISTINCT FROM 1
Resultado: 0
SQL executado: SELECT typeof(annual_deal_value) FROM gold.fact_opportunity LIMIT 1
Resultado: DECIMAL(38,6)
SQL executado: SELECT (SELECT COUNT(*) FROM gold.fact_call)+(SELECT COUNT(*) FROM call_exceptions)
Resultado: 867
````

**Saída 2 · In [4]**

**D:** fatos e bridge reconciliados bidirecionalmente com a Silver por conteúdo completo. Nenhuma transformação aplicada.

## E. Testes de consumo e teste metamórfico
Conceito complementar: quando o resultado correto de uma consulta arbitrária é difícil de antecipar, testar relações que devem se manter. Aqui, alterar a ordem de filtros, repetir categorias, ampliar um conjunto ou dividir uma partição exclusiva não deveria criar duplicação. Comparar semijoin a um caminho independente na Silver. Não confundir evidência destes testes com prova universal de correção.

#### In [5] · Python


````python
# Partition by exclusive dimensions: additive count/value.
total=con.execute("SELECT SUM(opportunity_count),SUM(annual_deal_value) FROM gold.fact_opportunity").fetchone()
check("aggregation","total direct",total,(160,Decimal("57423170")))
for key in ["account_key","team_key","channel_key","status_key"]:
    actual=con.execute(f"SELECT SUM(n),SUM(v) FROM (SELECT {key},SUM(opportunity_count) n,SUM(annual_deal_value) v FROM gold.fact_opportunity GROUP BY 1)").fetchone()
    check("aggregation",key+" exclusive partition",actual,total)
# Channel drill-across, independent of joins to categories.
drill=query("""WITH o AS (SELECT channel_key,SUM(opportunity_count) n,SUM(annual_deal_value) v FROM gold.fact_opportunity GROUP BY 1),
c AS (SELECT channel_key,SUM(outreach_volume) outreach,SUM(meetings_held) meetings FROM gold.fact_channel_activity GROUP BY 1)
SELECT COUNT(*) channels,SUM(n) ids,SUM(v) annual_value,SUM(outreach) outreach,SUM(meetings) meetings FROM o FULL JOIN c USING(channel_key)""")
check("aggregation","channel drill across",tuple(int(x) for x in drill.iloc[0]),(7,160,57423170,3016,310))
scalar("aggregation","6m calls","SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_6_months",242)
scalar("aggregation","12m calls","SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_12_months",499)
scalar("aggregation","window subset","SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months AND NOT in_last_12_months",0)
scalar("aggregation","zero denominator N/A","SELECT COUNT(*) FROM gold.fact_channel_activity WHERE outreach_volume=0 AND meetings_held/NULLIF(outreach_volume,0) IS NULL",1)
cats=con.execute("SELECT category_key,category_name FROM gold.dim_category ORDER BY 1").fetchall()
lookup=dict(cats)
def category_result(keys):
    placeholders=",".join("?" for _ in keys)
    return con.execute(f"""SELECT COUNT(*),COALESCE(SUM(annual_deal_value),0) FROM gold.fact_opportunity o WHERE EXISTS(SELECT 1 FROM gold.bridge_opportunity_category b WHERE b.opportunity_id=o.opportunity_id AND category_key IN ({placeholders}))""",keys).fetchone()
def silver_result(keys):
    names=[lookup[k] for k in keys]
    placeholders=",".join("?" for _ in names)
    return con.execute(f"""SELECT COUNT(*),COALESCE(SUM(annual_deal_value),0) FROM opportunity o WHERE EXISTS(SELECT 1 FROM opportunity_category b WHERE b.opportunity_id=o.opportunity_id AND data_category IN ({placeholders}))""",names).fetchone()
allkeys=list(lookup)
# Every singleton, every pair, and all categories against an independent source.
subsets=[[k] for k in allkeys]+[list(p) for p in itertools.combinations(allkeys,2)]+[allkeys]
for keys in subsets:
    check("metamorphic","silver equivalence "+str(keys),category_result(keys),silver_result(keys))
for a,b in itertools.combinations(allkeys,2):
    pair=category_result([a,b])
    check("metamorphic","order and repeat invariant "+str((a,b)),category_result([b,a,a]),pair)
    single_a=category_result([a])
    single_b=category_result([b])
    check("metamorphic","union bounds "+str((a,b)),all(max(x,y)<=z<=x+y for x,y,z in zip(single_a,single_b,pair)),True)
check("metamorphic","all categories exact total",category_result(allkeys),total)
# Account-based calls by category: DISTINCT accounts before aggregating.
nonadd=query("""
WITH cat AS (SELECT b.category_key,COUNT(*) n,SUM(o.annual_deal_value) v FROM gold.bridge_opportunity_category b JOIN gold.fact_opportunity o USING(opportunity_id) GROUP BY 1),
ac AS (SELECT DISTINCT b.category_key,o.account_key FROM gold.bridge_opportunity_category b JOIN gold.fact_opportunity o USING(opportunity_id)),
cc AS (SELECT account_key,SUM(call_count) n FROM gold.fact_call WHERE in_last_12_months GROUP BY 1),
catcalls AS (SELECT category_key,SUM(COALESCE(n,0)) n FROM ac LEFT JOIN cc USING(account_key) GROUP BY 1)
SELECT (SELECT SUM(n) FROM cat) category_ids,(SELECT SUM(v) FROM cat) category_value,(SELECT SUM(n) FROM catcalls) category_calls
""")
check("aggregation","nonadditive segment sum",tuple(int(x) for x in nonadd.iloc[0]),(246,97404675,1374))
# Find real overlap for an explainable counterexample, deterministic maximum shared IDs.
overlap=query("""
SELECT a.category_key AS key_a,b.category_key AS key_b,COUNT(*) AS shared_ids
FROM gold.bridge_opportunity_category a JOIN gold.bridge_opportunity_category b ON a.opportunity_id=b.opportunity_id AND a.category_key<b.category_key
GROUP BY 1,2 ORDER BY shared_ids DESC,key_a,key_b LIMIT 1
""")
a,b=int(overlap.key_a.iloc[0]),int(overlap.key_b.iloc[0])
ra,rb,ru=category_result([a]),category_result([b]),category_result([a,b])
example={"category_a":lookup[a],"category_b":lookup[b],"a_ids":int(ra[0]),"b_ids":int(rb[0]),"union_ids":int(ru[0]),"shared_ids":int(ra[0]+rb[0]-ru[0]),"a_value":str(ra[1]),"b_value":str(rb[1]),"union_value":str(ru[1])}
check("metamorphic","inclusion exclusion example",example["shared_ids"],int(overlap.shared_ids.iloc[0]))
print("OVERLAP_JSON",json.dumps(example))
note(f"**E:** {len(subsets)} conjuntos de categorias confrontados com Silver; {len(list(itertools.combinations(allkeys,2)))} pares testados para invariância por ordem/repetição e limites de união. Aditividade de partições exclusivas e não aditividade de categorias confirmadas.")
````

**Saída 1 · In [5]**


````text
SQL executado:
WITH o AS (SELECT channel_key,SUM(opportunity_count) n,SUM(annual_deal_value) v FROM gold.fact_opportunity GROUP BY 1),
c AS (SELECT channel_key,SUM(outreach_volume) outreach,SUM(meetings_held) meetings FROM gold.fact_channel_activity GROUP BY 1)
SELECT COUNT(*) channels,SUM(n) ids,SUM(v) annual_value,SUM(outreach) outreach,SUM(meetings) meetings FROM o FULL JOIN c USING(channel_key)
````

**Saída 2 · In [5]**


````text
   channels    ids  annual_value  outreach  meetings
0         7  160.0    57423170.0    3016.0     310.0
````

**Saída 3 · In [5]**


````text
SQL executado: SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_6_months
Resultado: 242
SQL executado: SELECT SUM(call_count) FROM gold.fact_call WHERE in_last_12_months
Resultado: 499
SQL executado: SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months AND NOT in_last_12_months
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.fact_channel_activity WHERE outreach_volume=0 AND meetings_held/NULLIF(outreach_volume,0) IS NULL
Resultado: 1
````

**Saída 4 · In [5]**


````text
SQL executado:
WITH cat AS (SELECT b.category_key,COUNT(*) n,SUM(o.annual_deal_value) v FROM gold.bridge_opportunity_category b JOIN gold.fact_opportunity o USING(opportunity_id) GROUP BY 1),
ac AS (SELECT DISTINCT b.category_key,o.account_key FROM gold.bridge_opportunity_category b JOIN gold.fact_opportunity o USING(opportunity_id)),
cc AS (SELECT account_key,SUM(call_count) n FROM gold.fact_call WHERE in_last_12_months GROUP BY 1),
catcalls AS (SELECT category_key,SUM(COALESCE(n,0)) n FROM ac LEFT JOIN cc USING(account_key) GROUP BY 1)
SELECT (SELECT SUM(n) FROM cat) category_ids,(SELECT SUM(v) FROM cat) category_value,(SELECT SUM(n) FROM catcalls) category_calls
````

**Saída 5 · In [5]**


````text
   category_ids  category_value  category_calls
0         246.0      97404675.0          1374.0
````

**Saída 6 · In [5]**


````text
SQL executado:
SELECT a.category_key AS key_a,b.category_key AS key_b,COUNT(*) AS shared_ids
FROM gold.bridge_opportunity_category a JOIN gold.bridge_opportunity_category b ON a.opportunity_id=b.opportunity_id AND a.category_key<b.category_key
GROUP BY 1,2 ORDER BY shared_ids DESC,key_a,key_b LIMIT 1
````

**Saída 7 · In [5]**


````text
   key_a  key_b  shared_ids
0      4      6          14
````

**Saída 8 · In [5]**


````text
OVERLAP_JSON {"category_a": "E-commerce Transaction Data", "category_b": "Food Delivery Order Data", "a_ids": 32, "b_ids": 27, "union_ids": 45, "shared_ids": 14, "a_value": "14227212.000000", "b_value": "13367892.000000", "union_value": "22004925.000000"}
````

**Saída 9 · In [5]**

**E:** 191 conjuntos de categorias confrontados com Silver; 171 pares testados para invariância por ordem/repetição e limites de união. Aditividade de partições exclusivas e não aditividade de categorias confirmadas.

## F. Liberação para Data Marts
Manter matriz de elegibilidade do gate Silver. O modelo dimensional está validado, mas os cálculos finais, sensibilidades, fórmulas de planilha e recomendações ainda não estão. Não usar dimensão temporal de contrato como coorte de aquisição. Registrar contrato de consumo e os testes realizados.

#### In [6] · Python


````python
kpis=pd.read_csv(ROOT/"docs/silver_exit_gate/EXIT_KPI_MATRIX.csv")
check("contract","KPI matrix counts",kpis.status.value_counts().to_dict(),{"CONDITIONAL":15,"BLOCKED":4,"ELIGIBLE":2})
kpis["dimensional_model_status"]=kpis.status.map({"ELIGIBLE":"READY_FOR_MART","CONDITIONAL":"READY_FOR_MART_WITH_RESTRICTIONS","BLOCKED":"BLOCKED"})
kpis["mart_validated"]=False
kpis["spreadsheet_validated"]=False
kpis.to_csv(OUT/"MODEL_KPI_HANDOFF.csv",index=False)
display(kpis[["kpi","dimensional_model_status","limitation"]])
con.close()
check("provenance","all input bytes unchanged",all(sha(p)==h for p,h in before.items()),True)
audit=pd.DataFrame(tests)
audit.to_csv(OUT/"MODEL_VALIDATION.csv",index=False)
summary=audit.groupby("group").passed.agg(["size","sum"]).reset_index()
display(summary)
result={"gate":"APPROVED_WITH_RESTRICTIONS_FOR_MARTS","tables":12,"tests":len(audit),"passed":int(audit.passed.sum()),"foreign_keys":len(fks),"orphans":int(fks.orphans.sum()),"historical_tests":217,"category_subsets":len(subsets),"category_pairs":len(list(itertools.combinations(allkeys,2))),"kpi_status":kpis.status.value_counts().to_dict(),"inputs_unchanged":True}
print("MODEL_GATE_JSON",json.dumps(result))
note(f"**F:** {result['passed']}/{result['tests']} novas verificações aprovadas; 12 tabelas auditadas, 16 FKs sem órfãos. Liberado com restrições para Data Marts. Silver, modelo e XLSX intactos. Não certifica CRM externo, não valida marts ou planilha final.")
(OUT/"MODEL_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("MODEL_GATE_COMPLETE")
````

**Saída 1 · In [6]**


````text
                             kpi          dimensional_model_status  \
0              Tracker por conta  READY_FOR_MART_WITH_RESTRICTIONS   
1                Outreach Volume                    READY_FOR_MART   
2                  Meetings Held                    READY_FOR_MART   
3                  Opportunities  READY_FOR_MART_WITH_RESTRICTIONS   
4              Won Opportunities  READY_FOR_MART_WITH_RESTRICTIONS   
5             Lost Opportunities  READY_FOR_MART_WITH_RESTRICTIONS   
6               Live Evaluations  READY_FOR_MART_WITH_RESTRICTIONS   
7            Evaluation Pipeline  READY_FOR_MART_WITH_RESTRICTIONS   
8                       Win Rate  READY_FOR_MART_WITH_RESTRICTIONS   
9                 Won Deal Value  READY_FOR_MART_WITH_RESTRICTIONS   
10         Won Value per Meeting  READY_FOR_MART_WITH_RESTRICTIONS   
11           Calls Last 6 Months  READY_FOR_MART_WITH_RESTRICTIONS   
12          Calls Last 12 Months  READY_FOR_MART_WITH_RESTRICTIONS   
13              Term Start / End  READY_FOR_MART_WITH_RESTRICTIONS   
14                   Loss Reason  READY_FOR_MART_WITH_RESTRICTIONS   
15    Owner/Team/Category/Source  READY_FOR_MART_WITH_RESTRICTIONS   
16           Meetings / Outreach  READY_FOR_MART_WITH_RESTRICTIONS   
17  Sales Cycle / Stage Velocity                           BLOCKED   
18                     ROI / CAC                           BLOCKED   
19          Conversão por coorte                           BLOCKED   
20     Vigência atual / retenção                           BLOCKED   

                                           limitation  
0   identidade externa não certificada; chamadas i...  
1                   cobertura real Q4 não certificada  
2                                     não é Call Data  
3                               ID anômalo preservado  
4                                      5 IDs ambíguos  
5                                      5 IDs ambíguos  
6   estado observado, não snapshot histórico compr...  
7          valor anual estimado, moeda não confirmada  
8                     não é conversão temporal/coorte  
9                         974667 ambíguo; não receita  
10  não produtividade causal/ROI; janela de oportu...  
11   367 sem identidade; 1 data inválida identificada  
12                não somar entre categorias ou times  
13            4 linhas Won não elegíveis para duração  
14                           múltiplos motivos por ID  
15            owners ausentes, atribuição não aditiva  
16  touches heterogêneos, lag; não conversão por lead  
17               sem criação, fechamento ou histórico  
18                     custos e receita indisponíveis  
19     sem ligação temporal e identificação de coorte  
20                   sem estado contratual atualizado
````

**Saída 2 · In [6]**


````text
         group  size  sum
0           FK    48   48
1  aggregation    11   11
2     contract     1    1
3      domains    12   12
4     fidelity     9    9
5         keys    12   12
6  metamorphic   535  535
7   provenance    65   65
````

**Saída 3 · In [6]**


````text
MODEL_GATE_JSON {"gate": "APPROVED_WITH_RESTRICTIONS_FOR_MARTS", "tables": 12, "tests": 693, "passed": 693, "foreign_keys": 16, "orphans": 0, "historical_tests": 217, "category_subsets": 191, "category_pairs": 171, "kpi_status": {"CONDITIONAL": 15, "BLOCKED": 4, "ELIGIBLE": 2}, "inputs_unchanged": true}
````

**Saída 4 · In [6]**

**F:** 693/693 novas verificações aprovadas; 12 tabelas auditadas, 16 FKs sem órfãos. Liberado com restrições para Data Marts. Silver, modelo e XLSX intactos. Não certifica CRM externo, não valida marts ou planilha final.

**Saída 5 · In [6]**


````text
MODEL_GATE_COMPLETE
````

