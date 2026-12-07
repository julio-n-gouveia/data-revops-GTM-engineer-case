# Quality Gate de saída 05 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/05_silver_exit_gate.executed.ipynb)

# 05 | Quality Gate de saída — auditoria independente da Silver

**Modo Teacher:** verificar os artefatos efetivamente publicados, não executar novamente a transformação. Contrato de entrada: 19 regras e 21 usos analíticos (03.7). Baseline Silver: commit f060822fc72a6f8bfb0a2897eb9269bef2063152. A auditoria usa Python e DuckDB em memória sobre os seis Parquet imutáveis; não modifica Bronze, Silver ou XLSX. Gate de saída libera somente modelagem dimensional, não KPIs de Gold ou fórmulas finais. As premissas comerciais permanecem não certificadas externamente.

#### In [1] · Python


````python
from pathlib import Path
from decimal import Decimal
import pandas as pd
import duckdb, hashlib, json, os, io, re
from IPython.display import display, Markdown
ROOT=next(p for p in [Path.cwd(),*Path.cwd().parents] if (p/"data/silver/silver_manifest.csv").is_file())
SILVER=ROOT/"data/silver"
OUT=ROOT/"outputs"
OUT.mkdir(exist_ok=True)
SOURCE=next((ROOT/"data/source").glob("*.xlsx"))
SOURCE_HASH="42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede"
BASELINE="f060822fc72a6f8bfb0a2897eb9269bef2063152"
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
files=sorted(SILVER.glob("*.parquet"))+[SILVER/"silver_manifest.csv",SOURCE]
before={str(p):sha(p) for p in files}
manifest=pd.read_csv(SILVER/"silver_manifest.csv")
rules=pd.read_csv(ROOT/"docs/quality_gate/DQ_GATE_RULES.csv",dtype=str)
kpis=pd.read_csv(ROOT/"docs/quality_gate/DQ_GATE_KPI_MATRIX.csv",dtype=str)
previous=pd.read_csv(ROOT/"docs/silver/SILVER_VALIDATION.csv")
con=duckdb.connect(":memory:")
tests=[]
findings=["# Quality Gate de saída",f"Baseline Silver: {BASELINE}",f"Commit auditado: {os.environ.get('GITHUB_SHA','local')}"]
def check(rule,name,actual,expected):
    ok=bool(actual==expected)
    tests.append({"rule":rule,"test":name,"actual":str(actual),"expected":str(expected),"passed":ok})
    assert ok,(rule,name,actual,expected)
def query(sql):
    print("SQL executado:\n"+sql.strip())
    r=con.execute(sql).df()
    display(r)
    return r
def scalar(rule,name,sql,expected):
    print("SQL executado:",sql)
    v=con.execute(sql).fetchone()[0]
    print("Resultado:",v)
    check(rule,name,v,expected)
    return v
def note(s):
    findings.append(s)
    display(Markdown(s))
check("PROVENANCE","source SHA256",sha(SOURCE),SOURCE_HASH)
check("PROVENANCE","19 unique rules",rules.rule_id.nunique(),19)
check("PROVENANCE","21 analytical uses",len(kpis),21)
check("PROVENANCE","previous build tests passed",int(previous.passed.astype(str).str.lower().eq("true").sum()),80)
check("PROVENANCE","previous build tests total",len(previous),80)
check("PROVENANCE","manifest source matches",bool(manifest.source_sha256.eq(SOURCE_HASH).all()),True)
print("DuckDB",duckdb.__version__,"| baseline",BASELINE)
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | baseline f060822fc72a6f8bfb0a2897eb9269bef2063152
````

## A. Integridade dos arquivos publicados
Abrir cada Parquet e comparar SHA256, schema e número de linhas com o manifesto; validar com a evidência de repetição da execução anterior. Criar apenas views temporárias em memória. O hash de um arquivo prova identidade de bytes, não correção comercial. Os 80 testes da construção são evidência histórica; os testes deste gate são novos.

#### In [2] · Python


````python
expected_tables={"opportunity_detail":253,"opportunity":160,"opportunity_category":246,"call_data":867,"call_exceptions":368,"channel_activity":35}
check("PROVENANCE","exact table inventory",set(manifest.table),set(expected_tables))
check("PROVENANCE","manifest unique tables",manifest.table.is_unique,True)
check("PROVENANCE","exact parquet inventory",{p.stem for p in SILVER.glob("*.parquet")},set(expected_tables))
inventory=[]
for row in manifest.itertuples():
    name=row.table
    file=SILVER/(name+".parquet")
    check("PROVENANCE",name+" file hash",sha(file),row.parquet_sha256)
    hist=previous.loc[previous.test.eq(name+" repeated parquet hash")]
    check("PROVENANCE",name+" idempotence evidence",len(hist),1)
    check("PROVENANCE",name+" repeated hash equals published",str(hist.actual.iloc[0]),sha(file))
    sql=f"CREATE VIEW {name} AS SELECT * FROM read_parquet('"+str(file).replace("'","''")+"')"
    print("SQL executado:",sql)
    con.execute(sql)
    count=con.execute(f"SELECT COUNT(*) FROM {name}").fetchone()[0]
    schema=con.execute(f"DESCRIBE {name}").df()
    check("PROVENANCE",name+" row count",count,expected_tables[name])
    check("PROVENANCE",name+" manifest count",count,int(row.rows))
    check("PROVENANCE",name+" typed schema",dict(zip(schema.column_name,schema.column_type)),json.loads(row.schema_json))
    check("PROVENANCE",name+" column count",len(schema),int(row.columns))
    inventory.append({"table":name,"rows":count,"columns":len(schema),"sha256":sha(file)})
display(pd.DataFrame(inventory))
check("PROVENANCE","manifest repeated hash",sha(SILVER/"silver_manifest.csv"),previous.loc[previous.test.eq("manifest repeated hash"),"actual"].iloc[0])
note("**A:** seis Parquet publicados reconciliados com manifesto, schemas e hashes da repetição histórica; views em memória, sem reconstrução.")
````

**Saída 1 · In [2]**


````text
SQL executado: CREATE VIEW call_data AS SELECT * FROM read_parquet('/home/runner/work/data-revops-GTM-engineer-case/data-revops-GTM-engineer-case/data/silver/call_data.parquet')
SQL executado: CREATE VIEW call_exceptions AS SELECT * FROM read_parquet('/home/runner/work/data-revops-GTM-engineer-case/data-revops-GTM-engineer-case/data/silver/call_exceptions.parquet')
SQL executado: CREATE VIEW channel_activity AS SELECT * FROM read_parquet('/home/runner/work/data-revops-GTM-engineer-case/data-revops-GTM-engineer-case/data/silver/channel_activity.parquet')
SQL executado: CREATE VIEW opportunity AS SELECT * FROM read_parquet('/home/runner/work/data-revops-GTM-engineer-case/data-revops-GTM-engineer-case/data/silver/opportunity.parquet')
SQL executado: CREATE VIEW opportunity_category AS SELECT * FROM read_parquet('/home/runner/work/data-revops-GTM-engineer-case/data-revops-GTM-engineer-case/data/silver/opportunity_category.parquet')
SQL executado: CREATE VIEW opportunity_detail AS SELECT * FROM read_parquet('/home/runner/work/data-revops-GTM-engineer-case/data-revops-GTM-engineer-case/data/silver/opportunity_detail.parquet')
````

**Saída 2 · In [2]**


````text
                  table  rows  columns  \
0             call_data   867       32   
1       call_exceptions   368       32   
2      channel_activity    35       30   
3           opportunity   160       28   
4  opportunity_category   246        5   
5    opportunity_detail   253       89   

                                              sha256  
0  eb67acce24bf4af8e9476113fd8357236b4b53cf1962de...  
1  0496d398c3fb7bce6efa43cd73d6b290dbeb8dca2d7843...  
2  c794e94968bead0844f992d4bdef0710a93f92d893a038...  
3  835e9ba368ccd8306ad5d0e99e1a742c116381b6637f70...  
4  aaf819cce952dea72a21e3fba892594afc7aeb03fc8cf0...  
5  fdc21e42bf5fbb810d97d7af4da0643ea91e6922e602a3...
````

**Saída 3 · In [2]**

**A:** seis Parquet publicados reconciliados com manifesto, schemas e hashes da repetição histórica; views em memória, sem reconstrução.

## B. Preservação direta do XLSX e linhagem
Reproduzir apenas a leitura CSV em memória com a mesma convenção de ingestão (não reconstruir Bronze). Comparar cada célula original com o respectivo campo raw da Silver por número de linha, e verificar aba e SHA256. Não confundir preservação textual da exportação com preservação de formatação Excel; XLSX permanece autoridade.

#### In [3] · Python


````python
def snake(s):
    return re.sub(r"[^a-z0-9]+","_",s.lower()).strip("_")
for sheet,table in [("Opportunity Data","opportunity_detail"),("Call Data","call_data"),("Channel Activity","channel_activity")]:
    raw=pd.read_excel(SOURCE,sheet_name=sheet,header=None,dtype=object,keep_default_na=False)
    buf=io.StringIO()
    raw.to_csv(buf,index=False,header=False)
    buf.seek(0)
    original=pd.read_csv(buf,dtype=str,keep_default_na=False,skip_blank_lines=False)
    persisted=con.execute(f"SELECT * FROM {table} ORDER BY source_row").df()
    check("PROVENANCE",table+" line positions",persisted.source_row.tolist(),list(range(2,len(original)+2)))
    check("PROVENANCE",table+" sheet lineage",bool(persisted.source_sheet.eq(sheet).all()),True)
    check("PROVENANCE",table+" source hash lineage",bool(persisted.source_sha256.eq(SOURCE_HASH).all()),True)
    for col in original:
        check("PROVENANCE",table+" raw "+col,bool(persisted[snake(col)+"_raw"].eq(original[col]).all()),True)
    print(sheet,":",len(original),"linhas,",len(original.columns),"campos originais comparados")
note("**B:** os 25 campos brutos das três fontes foram confrontados diretamente com o XLSX, em todas as linhas, sem alterar a Bronze.")
````

**Saída 1 · In [3]**


````text
Opportunity Data : 253 linhas, 17 campos originais comparados
Call Data : 867 linhas, 4 campos originais comparados
Channel Activity : 35 linhas, 4 campos originais comparados
````

**Saída 2 · In [3]**

**B:** os 25 campos brutos das três fontes foram confrontados diretamente com o XLSX, em todas as linhas, sem alterar a Bronze.

## C. Identidade, status e valores (DQ-OP-01 a 06)
Testar chaves, correspondência de conta, associação de categorias, atributos singulares, status derivado e valores por ID. A regra de estágio Ambiguous é política do case. A anomalia de formato continua visível e não certificada. A matriz de flags permite preservar variações, não tratar todas como erro.

#### In [4] · Python


````python
scalar("DQ-OP-01","nonnull unique IDs","SELECT COUNT(*) FROM (SELECT opportunity_id FROM opportunity GROUP BY 1 HAVING opportunity_id IS NULL OR COUNT(*)<>1)",0)
scalar("DQ-OP-01","one account per ID","SELECT COUNT(*) FROM (SELECT opportunity_id FROM opportunity_detail GROUP BY 1 HAVING COUNT(DISTINCT account)<>1 OR COUNT(account)<>COUNT(*))",0)
scalar("DQ-OP-01","no account mismatch","SELECT COUNT(*) FROM opportunity_detail d LEFT JOIN opportunity o USING(opportunity_id) WHERE o.opportunity_id IS NULL OR d.account IS DISTINCT FROM o.account",0)
scalar("DQ-OP-02","complete unique detail triple","SELECT COUNT(*) FROM (SELECT opportunity_id,data_category,integration_model FROM opportunity_detail GROUP BY 1,2,3 HAVING COUNT(*)<>1 OR opportunity_id IS NULL OR data_category IS NULL OR integration_model IS NULL)",0)
scalar("DQ-OP-02","bridge exact set","SELECT COUNT(*) FROM ((SELECT DISTINCT opportunity_id,data_category FROM opportunity_detail EXCEPT SELECT opportunity_id,data_category FROM opportunity_category) UNION ALL (SELECT opportunity_id,data_category FROM opportunity_category EXCEPT SELECT DISTINCT opportunity_id,data_category FROM opportunity_detail))",0)
scalar("DQ-OP-02","bridge unique","SELECT COUNT(*) FROM (SELECT opportunity_id,data_category FROM opportunity_category GROUP BY 1,2 HAVING COUNT(*)<>1 OR opportunity_id IS NULL OR data_category IS NULL)",0)
scalar("DQ-OP-03","stage policy matches source","WITH g AS (SELECT opportunity_id,CASE WHEN COUNT(DISTINCT opportunity_stage)=1 THEN MIN(opportunity_stage) ELSE 'Ambiguous' END AS status FROM opportunity_detail GROUP BY 1) SELECT COUNT(*) FROM g FULL JOIN opportunity o USING(opportunity_id) WHERE g.status IS DISTINCT FROM o.analytic_status",0)
scalar("DQ-OP-03","ambiguous count","SELECT COUNT(*) FROM opportunity WHERE analytic_status='Ambiguous' AND dq_stage_conflict",5)
scalar("DQ-OP-03","ambiguous value","SELECT SUM(annual_deal_value) FROM opportunity WHERE analytic_status='Ambiguous'",Decimal("974667"))
st=query("SELECT analytic_status,COUNT(*) ids,SUM(annual_deal_value) annual_value FROM opportunity GROUP BY 1 ORDER BY 1")
check("DQ-OP-03","status reconciliation",dict(zip(st.analytic_status,st.ids)),{"Ambiguous":5,"Closed Lost":101,"Closed Won":36,"Data Evaluation":18})
scalar("DQ-OP-04","forensic union IDs","SELECT COUNT(DISTINCT opportunity_id) FROM opportunity_detail WHERE dq_id_flag_count>0",18)
scalar("DQ-OP-04","forensic union detail rows","SELECT COUNT(*) FROM opportunity_detail WHERE dq_id_flag_count>0",68)
scalar("DQ-OP-04","detail lineage counts","SELECT COUNT(*) FROM opportunity o JOIN (SELECT opportunity_id,COUNT(*) n FROM opportunity_detail GROUP BY 1) d USING(opportunity_id) WHERE o.detail_rows<>d.n",0)
d=con.execute("SELECT * FROM opportunity_detail ORDER BY source_row").df()
o=con.execute("SELECT * FROM opportunity ORDER BY opportunity_id").df().set_index("opportunity_id")
bridge=con.execute("SELECT * FROM opportunity_category").df()
for field,col in [("observed_stages_json","opportunity_stage"),("categories_json","data_category"),("integration_models_json","integration_model"),("loss_reasons_observed_json","loss_reason"),("term_start_raw_values_json","term_start_raw"),("term_end_raw_values_json","term_end_raw"),("evaluation_end_raw_values_json","evaluation_end_date_raw")]:
    sets=d.groupby("opportunity_id")[col].agg(lambda s:sorted({str(v) for v in s if pd.notna(v) and str(v).strip()}))
    check("DQ-OP-04",field+" complete observed set",all(json.loads(o.loc[oid,field])==v for oid,v in sets.items()),True)
check("DQ-OP-04","source row JSON complete",all(json.loads(o.loc[oid,"source_rows_json"])==sorted(g.source_row.tolist()) for oid,g in d.groupby("opportunity_id")),True)
check("DQ-OP-02","bridge source rows exact",all(json.loads(row.source_rows_json)==sorted(d.loc[d.opportunity_id.eq(row.opportunity_id)&d.data_category.eq(row.data_category),"source_row"].tolist()) for row in bridge.itertuples()),True)
scalar("DQ-OP-05","one value per ID matches detail","SELECT COUNT(*) FROM opportunity_detail d JOIN opportunity o USING(opportunity_id) WHERE d.annual_deal_value IS DISTINCT FROM o.annual_deal_value",0)
scalar("DQ-OP-05","decimal type","SELECT typeof(annual_deal_value) FROM opportunity LIMIT 1","DECIMAL(38,6)")
scalar("DQ-OP-05","consolidated annual value","SELECT SUM(annual_deal_value) FROM opportunity",Decimal("57423170"))
scalar("DQ-OP-05","detail annual value","SELECT SUM(annual_deal_value) FROM opportunity_detail",Decimal("101525276"))
scalar("DQ-OP-06","anomalous ID preserved","SELECT COUNT(*) FROM opportunity WHERE opportunity_id='9006EY000002qcKoYAI' AND dq_id_format_alert",1)
scalar("DQ-OP-06","no merge of distinct accounts","SELECT COUNT(DISTINCT account) FROM opportunity WHERE opportunity_id IN ('9006EY000002qcKoYAI','006EY000002qcKoYAI')",2)
note("**C:** regras de identidade, valor e status verificadas por ID. Conjuntos de atributos e linhagem preservados. A ambiguidade de cinco IDs e o formato anômalo continuam riscos semânticos tratados por política, não dados recuperados.")
````

**Saída 1 · In [4]**


````text
SQL executado: SELECT COUNT(*) FROM (SELECT opportunity_id FROM opportunity GROUP BY 1 HAVING opportunity_id IS NULL OR COUNT(*)<>1)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT opportunity_id FROM opportunity_detail GROUP BY 1 HAVING COUNT(DISTINCT account)<>1 OR COUNT(account)<>COUNT(*))
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail d LEFT JOIN opportunity o USING(opportunity_id) WHERE o.opportunity_id IS NULL OR d.account IS DISTINCT FROM o.account
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT opportunity_id,data_category,integration_model FROM opportunity_detail GROUP BY 1,2,3 HAVING COUNT(*)<>1 OR opportunity_id IS NULL OR data_category IS NULL OR integration_model IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM ((SELECT DISTINCT opportunity_id,data_category FROM opportunity_detail EXCEPT SELECT opportunity_id,data_category FROM opportunity_category) UNION ALL (SELECT opportunity_id,data_category FROM opportunity_category EXCEPT SELECT DISTINCT opportunity_id,data_category FROM opportunity_detail))
Resultado: 0
SQL executado: SELECT COUNT(*) FROM (SELECT opportunity_id,data_category FROM opportunity_category GROUP BY 1,2 HAVING COUNT(*)<>1 OR opportunity_id IS NULL OR data_category IS NULL)
Resultado: 0
SQL executado: WITH g AS (SELECT opportunity_id,CASE WHEN COUNT(DISTINCT opportunity_stage)=1 THEN MIN(opportunity_stage) ELSE 'Ambiguous' END AS status FROM opportunity_detail GROUP BY 1) SELECT COUNT(*) FROM g FULL JOIN opportunity o USING(opportunity_id) WHERE g.status IS DISTINCT FROM o.analytic_status
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity WHERE analytic_status='Ambiguous' AND dq_stage_conflict
Resultado: 5
SQL executado: SELECT SUM(annual_deal_value) FROM opportunity WHERE analytic_status='Ambiguous'
Resultado: 974667.000000
SQL executado:
SELECT analytic_status,COUNT(*) ids,SUM(annual_deal_value) annual_value FROM opportunity GROUP BY 1 ORDER BY 1
````

**Saída 2 · In [4]**


````text
   analytic_status  ids  annual_value
0        Ambiguous    5      974667.0
1      Closed Lost  101    39482334.0
2       Closed Won   36    15989661.0
3  Data Evaluation   18      976508.0
````

**Saída 3 · In [4]**


````text
SQL executado: SELECT COUNT(DISTINCT opportunity_id) FROM opportunity_detail WHERE dq_id_flag_count>0
Resultado: 18
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_id_flag_count>0
Resultado: 68
SQL executado: SELECT COUNT(*) FROM opportunity o JOIN (SELECT opportunity_id,COUNT(*) n FROM opportunity_detail GROUP BY 1) d USING(opportunity_id) WHERE o.detail_rows<>d.n
Resultado: 0
````

**Saída 4 · In [4]**


````text
SQL executado: SELECT COUNT(*) FROM opportunity_detail d JOIN opportunity o USING(opportunity_id) WHERE d.annual_deal_value IS DISTINCT FROM o.annual_deal_value
Resultado: 0
SQL executado: SELECT typeof(annual_deal_value) FROM opportunity LIMIT 1
Resultado: DECIMAL(38,6)
SQL executado: SELECT SUM(annual_deal_value) FROM opportunity
Resultado: 57423170.000000
SQL executado: SELECT SUM(annual_deal_value) FROM opportunity_detail
Resultado: 101525276.000000
SQL executado: SELECT COUNT(*) FROM opportunity WHERE opportunity_id='9006EY000002qcKoYAI' AND dq_id_format_alert
Resultado: 1
SQL executado: SELECT COUNT(DISTINCT account) FROM opportunity WHERE opportunity_id IN ('9006EY000002qcKoYAI','006EY000002qcKoYAI')
Resultado: 2
````

**Saída 5 · In [4]**

**C:** regras de identidade, valor e status verificadas por ID. Conjuntos de atributos e linhagem preservados. A ambiguidade de cinco IDs e o formato anômalo continuam riscos semânticos tratados por política, não dados recuperados.

## D. Chamadas, temporal, owners e domínios (DQ-CALL, DQ-TIME, DQ-OWNER, DQ-DOM)
A elegibilidade é por uso. Conferir exceções em ambas as direções, inclusive conteúdo, janelas a partir das datas tipadas e ausência de imputação. Flag false significa teste negativo para população avaliada; fora de aplicabilidade, não usar a flag como prova de validade (ex.: ordem quando faltam datas).

#### In [5] · Python


````python
scalar("DQ-CALL-01","missing identity count","SELECT COUNT(*) FROM call_data WHERE dq_missing_identity",367)
scalar("DQ-CALL-01","missing identity not eligible","SELECT COUNT(*) FROM call_data WHERE dq_missing_identity AND (eligible_account_call OR unique_id IS NOT NULL OR account IS NOT NULL OR owner IS NOT NULL)",0)
scalar("DQ-CALL-01","exception subset exact","SELECT COUNT(*) FROM ((SELECT * FROM call_data WHERE NOT eligible_account_call EXCEPT ALL SELECT * FROM call_exceptions) UNION ALL (SELECT * FROM call_exceptions EXCEPT ALL SELECT * FROM call_data WHERE NOT eligible_account_call))",0)
scalar("DQ-CALL-01","exception unique source row","SELECT COUNT(*)-COUNT(DISTINCT source_row) FROM call_exceptions",0)
scalar("DQ-CALL-01","raw duplicate group preserved","SELECT COUNT(*) FROM call_data WHERE dq_call_exact_duplicate_group",230)
scalar("DQ-CALL-02","invalid date null","SELECT COUNT(*) FROM call_data WHERE dq_invalid_date AND call_date IS NULL AND NOT eligible_account_call",4)
scalar("DQ-CALL-02","invalid date not interpreted","SELECT COUNT(*) FROM call_data WHERE dq_invalid_date AND (call_date IS NOT NULL OR eligible_account_call)",0)
scalar("DQ-CALL-02","eligible unique calls","SELECT COUNT(DISTINCT unique_id) FROM call_data WHERE eligible_account_call",499)
scalar("DQ-CALL-02","exception count","SELECT COUNT(*) FROM call_exceptions",368)
scalar("DQ-CALL-03","eligibility computed from keys/date","WITH ids AS (SELECT unique_id,COUNT(*) n FROM call_data WHERE unique_id IS NOT NULL GROUP BY 1) SELECT COUNT(*) FROM call_data c LEFT JOIN ids USING(unique_id) WHERE c.eligible_account_call IS DISTINCT FROM (COALESCE(ids.n=1,FALSE) AND c.call_date IS NOT NULL AND EXISTS(SELECT 1 FROM opportunity o WHERE o.account=c.account))",0)
scalar("DQ-CALL-03","6m exact predicate","SELECT COUNT(*) FROM call_data WHERE in_last_6_months IS DISTINCT FROM (eligible_account_call AND COALESCE(call_date>DATE '2026-05-30' AND call_date<=DATE '2026-11-30',FALSE))",0)
scalar("DQ-CALL-03","12m exact predicate","SELECT COUNT(*) FROM call_data WHERE in_last_12_months IS DISTINCT FROM (eligible_account_call AND COALESCE(call_date>DATE '2025-11-30' AND call_date<=DATE '2026-11-30',FALSE))",0)
scalar("DQ-CALL-03","cutoff fixed","SELECT COUNT(*) FROM call_data WHERE window_cutoff IS DISTINCT FROM DATE '2026-11-30'",0)
scalar("DQ-CALL-03","6m population","SELECT COUNT(*) FROM call_data WHERE in_last_6_months",242)
scalar("DQ-CALL-03","12m population","SELECT COUNT(*) FROM call_data WHERE in_last_12_months",499)
for flag,parsed,n in [("dq_term_start_invalid","term_start_parsed",2),("dq_term_end_invalid","term_end_parsed",0),("dq_evaluation_end_date_invalid","evaluation_end_date_parsed",1)]:
    scalar("DQ-TIME-01",flag+" count",f"SELECT COUNT(*) FROM opportunity_detail WHERE {flag}",n)
    scalar("DQ-TIME-01",flag+" null parsed",f"SELECT COUNT(*) FROM opportunity_detail WHERE {flag} AND {parsed} IS NOT NULL",0)
scalar("DQ-TIME-02","inverted pairs","SELECT COUNT(*) FROM opportunity_detail WHERE dq_temporal_end_before_start",3)
scalar("DQ-TIME-02","inverted duration blocked","SELECT COUNT(*) FROM opportunity_detail WHERE dq_temporal_end_before_start AND contract_duration_days IS NOT NULL",0)
scalar("DQ-TIME-02","consolidated duration logically valid","SELECT COUNT(*) FROM opportunity WHERE contract_duration_days IS NOT NULL AND (analytic_status<>'Closed Won' OR contract_start IS NULL OR contract_end IS NULL OR contract_end<contract_start OR contract_duration_days<>date_diff('day',contract_start,contract_end))",0)
scalar("DQ-TIME-03","non-Won terms not analytical contracts","SELECT COUNT(*) FROM opportunity_detail WHERE opportunity_stage<>'Closed Won' AND (contract_start IS NOT NULL OR contract_end IS NOT NULL)",0)
scalar("DQ-TIME-03","non-Won consolidated terms null","SELECT COUNT(*) FROM opportunity WHERE analytic_status<>'Closed Won' AND (contract_start IS NOT NULL OR contract_end IS NOT NULL)",0)
scalar("DQ-TIME-03","original semantic alerts retained","SELECT COUNT(*) FROM opportunity_detail WHERE dq_temporal_nonwon_contract_fields",210)
for role,n in [("partnerships_owner",21),("data_strategy_owner",15)]:
    scalar("DQ-OWNER-01",role+" null rows",f"SELECT COUNT(*) FROM opportunity_detail WHERE {role} IS NULL",n)
    scalar("DQ-OWNER-01",role+" no cross-role imputation",f"SELECT COUNT(*) FROM opportunity_detail WHERE {role} IS DISTINCT FROM CASE WHEN trim({role}_raw)='' THEN NULL ELSE {role}_raw END",0)
scalar("DQ-OWNER-01","owner missing IDs","SELECT COUNT(*) FROM opportunity WHERE dq_owner_missing",21)
scalar("DQ-OWNER-01","reporting owner present","SELECT COUNT(*) FROM opportunity WHERE consolidated_owner IS NULL",0)
scalar("DQ-DOM-01","closed domains and amount","SELECT COUNT(*) FROM opportunity_detail WHERE opportunity_stage NOT IN ('Closed Won','Closed Lost','Data Evaluation') OR partner_status NOT IN ('Signed Partner','Prospect') OR opportunity_type NOT IN ('New Partnership','Expansion') OR annual_deal_value IS NULL OR annual_deal_value<=0",0)
scalar("DQ-DOM-01","loss reason conditional","SELECT COUNT(*) FROM opportunity_detail WHERE (opportunity_stage='Closed Lost' AND loss_reason IS NULL) OR (opportunity_stage<>'Closed Lost' AND loss_reason IS NOT NULL)",0)
display(query("SELECT exception_reason,COUNT(*) AS rows FROM call_exceptions GROUP BY 1 ORDER BY 1"))
note("**D:** exceções preservadas e não atribuíveis; janelas reproduzidas; datas inválidas não interpretadas; lacunas de owners não imputadas. Uma data ruim não elimina o negócio de contagens válidas.")
````

**Saída 1 · In [5]**


````text
SQL executado: SELECT COUNT(*) FROM call_data WHERE dq_missing_identity
Resultado: 367
SQL executado: SELECT COUNT(*) FROM call_data WHERE dq_missing_identity AND (eligible_account_call OR unique_id IS NOT NULL OR account IS NOT NULL OR owner IS NOT NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM ((SELECT * FROM call_data WHERE NOT eligible_account_call EXCEPT ALL SELECT * FROM call_exceptions) UNION ALL (SELECT * FROM call_exceptions EXCEPT ALL SELECT * FROM call_data WHERE NOT eligible_account_call))
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT source_row) FROM call_exceptions
Resultado: 0
SQL executado: SELECT COUNT(*) FROM call_data WHERE dq_call_exact_duplicate_group
Resultado: 230
SQL executado: SELECT COUNT(*) FROM call_data WHERE dq_invalid_date AND call_date IS NULL AND NOT eligible_account_call
Resultado: 4
SQL executado: SELECT COUNT(*) FROM call_data WHERE dq_invalid_date AND (call_date IS NOT NULL OR eligible_account_call)
Resultado: 0
SQL executado: SELECT COUNT(DISTINCT unique_id) FROM call_data WHERE eligible_account_call
Resultado: 499
SQL executado: SELECT COUNT(*) FROM call_exceptions
Resultado: 368
SQL executado: WITH ids AS (SELECT unique_id,COUNT(*) n FROM call_data WHERE unique_id IS NOT NULL GROUP BY 1) SELECT COUNT(*) FROM call_data c LEFT JOIN ids USING(unique_id) WHERE c.eligible_account_call IS DISTINCT FROM (COALESCE(ids.n=1,FALSE) AND c.call_date IS NOT NULL AND EXISTS(SELECT 1 FROM opportunity o WHERE o.account=c.account))
Resultado: 0
SQL executado: SELECT COUNT(*) FROM call_data WHERE in_last_6_months IS DISTINCT FROM (eligible_account_call AND COALESCE(call_date>DATE '2026-05-30' AND call_date<=DATE '2026-11-30',FALSE))
Resultado: 0
SQL executado: SELECT COUNT(*) FROM call_data WHERE in_last_12_months IS DISTINCT FROM (eligible_account_call AND COALESCE(call_date>DATE '2025-11-30' AND call_date<=DATE '2026-11-30',FALSE))
Resultado: 0
SQL executado: SELECT COUNT(*) FROM call_data WHERE window_cutoff IS DISTINCT FROM DATE '2026-11-30'
Resultado: 0
SQL executado: SELECT COUNT(*) FROM call_data WHERE in_last_6_months
Resultado: 242
SQL executado: SELECT COUNT(*) FROM call_data WHERE in_last_12_months
Resultado: 499
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_term_start_invalid
Resultado: 2
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_term_start_invalid AND term_start_parsed IS NOT NULL
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_term_end_invalid
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_term_end_invalid AND term_end_parsed IS NOT NULL
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_evaluation_end_date_invalid
Resultado: 1
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_evaluation_end_date_invalid AND evaluation_end_date_parsed IS NOT NULL
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_temporal_end_before_start
Resultado: 3
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_temporal_end_before_start AND contract_duration_days IS NOT NULL
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity WHERE contract_duration_days IS NOT NULL AND (analytic_status<>'Closed Won' OR contract_start IS NULL OR contract_end IS NULL OR contract_end<contract_start OR contract_duration_days<>date_diff('day',contract_start,contract_end))
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE opportunity_stage<>'Closed Won' AND (contract_start IS NOT NULL OR contract_end IS NOT NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity WHERE analytic_status<>'Closed Won' AND (contract_start IS NOT NULL OR contract_end IS NOT NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE dq_temporal_nonwon_contract_fields
Resultado: 210
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE partnerships_owner IS NULL
Resultado: 21
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE partnerships_owner IS DISTINCT FROM CASE WHEN trim(partnerships_owner_raw)='' THEN NULL ELSE partnerships_owner_raw END
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE data_strategy_owner IS NULL
Resultado: 15
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE data_strategy_owner IS DISTINCT FROM CASE WHEN trim(data_strategy_owner_raw)='' THEN NULL ELSE data_strategy_owner_raw END
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity WHERE dq_owner_missing
Resultado: 21
SQL executado: SELECT COUNT(*) FROM opportunity WHERE consolidated_owner IS NULL
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE opportunity_stage NOT IN ('Closed Won','Closed Lost','Data Evaluation') OR partner_status NOT IN ('Signed Partner','Prospect') OR opportunity_type NOT IN ('New Partnership','Expansion') OR annual_deal_value IS NULL OR annual_deal_value<=0
Resultado: 0
SQL executado: SELECT COUNT(*) FROM opportunity_detail WHERE (opportunity_stage='Closed Lost' AND loss_reason IS NULL) OR (opportunity_stage<>'Closed Lost' AND loss_reason IS NOT NULL)
Resultado: 0
SQL executado:
SELECT exception_reason,COUNT(*) AS rows FROM call_exceptions GROUP BY 1 ORDER BY 1
````

**Saída 2 · In [5]**


````text
                exception_reason  rows
0                   invalid_date     1
1               missing_identity   364
2  missing_identity;invalid_date     3
````

**Saída 3 · In [5]**


````text
                exception_reason  rows
0                   invalid_date     1
1               missing_identity   364
2  missing_identity;invalid_date     3
````

**Saída 4 · In [5]**

**D:** exceções preservadas e não atribuíveis; janelas reproduzidas; datas inválidas não interpretadas; lacunas de owners não imputadas. Uma data ruim não elimina o negócio de contagens válidas.

## E. Channel Activity e integridade entre fatos
Verificar domínio, zeros e extremos; mostrar como agregações independentes evitam fan-out. As consultas são provas de reconciliação, não tabelas Gold. DQ-JOIN-01: agregação por conta antes do enriquecimento; agregação por canal antes da combinação. DQ-ATTR-01: categoria multivalorada requer contagem distinta e total direto do fato. Medidas de chamadas por categoria contam contas distintas, não chamadas específicas daquele dataset.

#### In [6] · Python


````python
scalar("DQ-CH-01","unique channel quarter","SELECT COUNT(*) FROM (SELECT source_channel,quarter FROM channel_activity GROUP BY 1,2 HAVING COUNT(*)<>1 OR source_channel IS NULL OR quarter IS NULL)",0)
scalar("DQ-CH-01","integer nonnegative values","SELECT COUNT(*) FROM channel_activity WHERE outreach_volume<0 OR meetings_held<0 OR outreach_volume IS NULL OR meetings_held IS NULL OR outreach_volume IS DISTINCT FROM TRY_CAST(outreach_volume_raw AS BIGINT) OR meetings_held IS DISTINCT FROM TRY_CAST(meetings_held_raw AS BIGINT)",0)
scalar("DQ-CH-01","zero denominator yields NULL","SELECT COUNT(*) FROM channel_activity WHERE outreach_volume=0 AND meetings_held/NULLIF(outreach_volume,0) IS NULL",1)
scalar("DQ-CH-01","outreach total","SELECT SUM(outreach_volume) FROM channel_activity",3016)
scalar("DQ-CH-01","meeting total","SELECT SUM(meetings_held) FROM channel_activity",310)
scalar("DQ-CH-02","extremes flagged preserved","SELECT COUNT(*) FROM channel_activity WHERE dq_channel_outreach_iqr_candidate",7)
scalar("DQ-JOIN-01","account aggregate safe left join rows","WITH a AS (SELECT DISTINCT account FROM opportunity), c AS (SELECT account,COUNT(*) n FROM call_data WHERE eligible_account_call GROUP BY 1) SELECT COUNT(*) FROM a LEFT JOIN c USING(account)",83)
scalar("DQ-JOIN-01","account aggregate calls preserved","WITH a AS (SELECT DISTINCT account FROM opportunity), c AS (SELECT account,COUNT(*) n FROM call_data WHERE eligible_account_call GROUP BY 1) SELECT SUM(COALESCE(c.n,0)) FROM a LEFT JOIN c USING(account)",499)
scalar("DQ-JOIN-01","channel aggregate safe join rows","WITH o AS (SELECT source_channel,COUNT(*) n,SUM(annual_deal_value) v FROM opportunity GROUP BY 1), c AS (SELECT source_channel,SUM(outreach_volume) outreach,SUM(meetings_held) meetings FROM channel_activity GROUP BY 1) SELECT COUNT(*) FROM o FULL JOIN c USING(source_channel)",7)
safe=query("""
WITH o AS (SELECT source_channel,COUNT(*) n,SUM(annual_deal_value) v FROM opportunity GROUP BY 1),
c AS (SELECT source_channel,SUM(outreach_volume) outreach,SUM(meetings_held) meetings FROM channel_activity GROUP BY 1)
SELECT SUM(n) ids,SUM(v) annual_value,SUM(outreach) outreach,SUM(meetings) meetings,
COUNT(*) FILTER(WHERE n IS NULL OR outreach IS NULL) unmatched_channels
FROM o FULL JOIN c USING(source_channel)
""")
check("DQ-JOIN-01","channel safe ID count",int(safe.ids.iloc[0]),160)
check("DQ-JOIN-01","channel safe annual value",Decimal(str(safe.annual_value.iloc[0])),Decimal("57423170"))
check("DQ-JOIN-01","channel safe outreach",int(safe.outreach.iloc[0]),3016)
check("DQ-JOIN-01","channel safe meetings",int(safe.meetings.iloc[0]),310)
check("DQ-JOIN-01","channel no orphans",int(safe.unmatched_channels.iloc[0]),0)
nonadd=query("""
WITH cats AS (SELECT b.data_category,COUNT(DISTINCT o.opportunity_id) ids,SUM(o.annual_deal_value) v
FROM opportunity_category b JOIN opportunity o USING(opportunity_id) GROUP BY 1),
ac AS (SELECT DISTINCT o.account,b.data_category FROM opportunity_category b JOIN opportunity o USING(opportunity_id)),
calls AS (SELECT account,COUNT(*) n FROM call_data WHERE in_last_12_months GROUP BY 1),
catcalls AS (SELECT data_category,SUM(COALESCE(n,0)) n FROM ac LEFT JOIN calls USING(account) GROUP BY 1)
SELECT (SELECT SUM(ids) FROM cats) sum_category_ids,
(SELECT COUNT(*) FROM opportunity) distinct_ids,
(SELECT SUM(v) FROM cats) sum_category_value,
(SELECT SUM(annual_deal_value) FROM opportunity) total_value,
(SELECT SUM(n) FROM catcalls) sum_category_calls,
(SELECT COUNT(*) FROM call_data WHERE in_last_12_months) total_calls
""")
check("DQ-ATTR-01","category associations reconciled",int(nonadd.sum_category_ids.iloc[0]),246)
check("DQ-ATTR-01","total IDs direct",int(nonadd.distinct_ids.iloc[0]),160)
check("DQ-ATTR-01","category totals intentionally nonadditive",bool(nonadd.sum_category_value.iloc[0]>nonadd.total_value.iloc[0] and nonadd.sum_category_calls.iloc[0]>nonadd.total_calls.iloc[0]),True)
print("NONADDITIVE_JSON",nonadd.to_json(orient="records"))
note("**E:** agregações independentes reconciliadas sem fan-out. A soma de segmentos de categoria excede o total por fato; este é um risco de consumo resolvido por contrato de medida, não por eliminar categorias.")
````

**Saída 1 · In [6]**


````text
SQL executado: SELECT COUNT(*) FROM (SELECT source_channel,quarter FROM channel_activity GROUP BY 1,2 HAVING COUNT(*)<>1 OR source_channel IS NULL OR quarter IS NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM channel_activity WHERE outreach_volume<0 OR meetings_held<0 OR outreach_volume IS NULL OR meetings_held IS NULL OR outreach_volume IS DISTINCT FROM TRY_CAST(outreach_volume_raw AS BIGINT) OR meetings_held IS DISTINCT FROM TRY_CAST(meetings_held_raw AS BIGINT)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM channel_activity WHERE outreach_volume=0 AND meetings_held/NULLIF(outreach_volume,0) IS NULL
Resultado: 1
SQL executado: SELECT SUM(outreach_volume) FROM channel_activity
Resultado: 3016
SQL executado: SELECT SUM(meetings_held) FROM channel_activity
Resultado: 310
SQL executado: SELECT COUNT(*) FROM channel_activity WHERE dq_channel_outreach_iqr_candidate
Resultado: 7
SQL executado: WITH a AS (SELECT DISTINCT account FROM opportunity), c AS (SELECT account,COUNT(*) n FROM call_data WHERE eligible_account_call GROUP BY 1) SELECT COUNT(*) FROM a LEFT JOIN c USING(account)
Resultado: 83
SQL executado: WITH a AS (SELECT DISTINCT account FROM opportunity), c AS (SELECT account,COUNT(*) n FROM call_data WHERE eligible_account_call GROUP BY 1) SELECT SUM(COALESCE(c.n,0)) FROM a LEFT JOIN c USING(account)
Resultado: 499
SQL executado: WITH o AS (SELECT source_channel,COUNT(*) n,SUM(annual_deal_value) v FROM opportunity GROUP BY 1), c AS (SELECT source_channel,SUM(outreach_volume) outreach,SUM(meetings_held) meetings FROM channel_activity GROUP BY 1) SELECT COUNT(*) FROM o FULL JOIN c USING(source_channel)
Resultado: 7
SQL executado:
WITH o AS (SELECT source_channel,COUNT(*) n,SUM(annual_deal_value) v FROM opportunity GROUP BY 1),
c AS (SELECT source_channel,SUM(outreach_volume) outreach,SUM(meetings_held) meetings FROM channel_activity GROUP BY 1)
SELECT SUM(n) ids,SUM(v) annual_value,SUM(outreach) outreach,SUM(meetings) meetings,
COUNT(*) FILTER(WHERE n IS NULL OR outreach IS NULL) unmatched_channels
FROM o FULL JOIN c USING(source_channel)
````

**Saída 2 · In [6]**


````text
     ids  annual_value  outreach  meetings  unmatched_channels
0  160.0    57423170.0    3016.0     310.0                   0
````

**Saída 3 · In [6]**


````text
SQL executado:
WITH cats AS (SELECT b.data_category,COUNT(DISTINCT o.opportunity_id) ids,SUM(o.annual_deal_value) v
FROM opportunity_category b JOIN opportunity o USING(opportunity_id) GROUP BY 1),
ac AS (SELECT DISTINCT o.account,b.data_category FROM opportunity_category b JOIN opportunity o USING(opportunity_id)),
calls AS (SELECT account,COUNT(*) n FROM call_data WHERE in_last_12_months GROUP BY 1),
catcalls AS (SELECT data_category,SUM(COALESCE(n,0)) n FROM ac LEFT JOIN calls USING(account) GROUP BY 1)
SELECT (SELECT SUM(ids) FROM cats) sum_category_ids,
(SELECT COUNT(*) FROM opportunity) distinct_ids,
(SELECT SUM(v) FROM cats) sum_category_value,
(SELECT SUM(annual_deal_value) FROM opportunity) total_value,
(SELECT SUM(n) FROM catcalls) sum_category_calls,
(SELECT COUNT(*) FROM call_data WHERE in_last_12_months) total_calls
````

**Saída 4 · In [6]**


````text
   sum_category_ids  distinct_ids  sum_category_value  total_value  \
0             246.0           160          97404675.0   57423170.0   

   sum_category_calls  total_calls  
0              1374.0          499
````

**Saída 5 · In [6]**


````text
NONADDITIVE_JSON [{"sum_category_ids":246.0,"distinct_ids":160,"sum_category_value":97404675.0,"total_value":57423170.0,"sum_category_calls":1374.0,"total_calls":499}]
````

**Saída 6 · In [6]**

**E:** agregações independentes reconciliadas sem fan-out. A soma de segmentos de categoria excede o total por fato; este é um risco de consumo resolvido por contrato de medida, não por eliminar categorias.

## F. Revisão de restrições e fechamento das 19 regras
Registrar evidência técnica, disposição residual, responsável semântico e validação ainda necessária. DQ-PERIOD-01 é uma limitação semântica, não erro técnico a corrigir. O gate não pode aprovar custos, coortes, vigência ou velocidade que não existem na fonte. DQ-ATTR-01 e DQ-JOIN-01 exigem nova validação em Gold, mesmo com provas seguras aqui. Nenhuma métrica de produção é publicada.

#### In [7] · Python


````python
blocked=kpis.loc[kpis.status.eq("BLOCKED"),"kpi"].tolist()
check("DQ-PERIOD-01","blocked interpretations retained",set(blocked),{"Sales Cycle / Stage Velocity","ROI / CAC","Conversão por coorte","Vigência atual / retenção"})
check("DQ-PERIOD-01","period caveats retained",bool(kpis.loc[kpis.kpi.eq("Won Value per Meeting"),"limitation"].str.contains("janela").all()),True)
residual={
"DQ-OP-01":("CONTROLLED","Acurácia de identidade externa não certificada."),
"DQ-OP-02":("CONTROLLED","Grão triplo observado; sem garantia de chave futura."),
"DQ-OP-03":("RESTRICTED","5 IDs Ambiguous; origem do estágio final desconhecida; sensibilidade em Gold."),
"DQ-OP-04":("CONTROLLED","Variações preservadas; não assumir causa única."),
"DQ-OP-05":("RESTRICTED","Valor anual de acordo por ID é premissa; moeda e alocação por categoria não confirmadas."),
"DQ-OP-06":("RESTRICTED","ID anômalo preservado; confirmar chave na origem."),
"DQ-CALL-01":("RESTRICTED","367 linhas sem identidade; cobertura comercial não certificada."),
"DQ-CALL-02":("CONTROLLED","4 datas inválidas preservadas; 1 chamada identificada não utilizável em janela."),
"DQ-CALL-03":("RESTRICTED","Corte 30/11/2026 é premissa; contagem observável, não total real."),
"DQ-TIME-01":("CONTROLLED","Datas inválidas nulas; valores corretos desconhecidos."),
"DQ-TIME-02":("CONTROLLED","3 pares invertidos sem duração; origem não confirmada."),
"DQ-TIME-03":("RESTRICTED","Termos fora de Won não comprovam contrato; snapshot/renovações desconhecidos."),
"DQ-OWNER-01":("RESTRICTED","21 IDs com lacunas de função; sem imputação."),
"DQ-DOM-01":("CONTROLLED","Domínios internos válidos; cadastro externo não certificado."),
"DQ-CH-01":("CONTROLLED","Volumes observados; Q4 não necessariamente completo; N/A para denom. zero."),
"DQ-CH-02":("CONTROLLED","7 extremos preservados; sem prova de erro."),
"DQ-JOIN-01":("CONTROLLED","Provas de agregação segura passaram; repetir testes em cada modelo Gold."),
"DQ-ATTR-01":("RESTRICTED","Categoria não aditiva; chamadas por conta; total direto do fato; testar Gold."),
"DQ-PERIOD-01":("RESTRICTED","Bloquear interpretações de coorte, ROI/CAC, ciclo e vigência; janelas incompatíveis explícitas.")
}
check("PROVENANCE","rule coverage exact",set(rules.rule_id),set(residual))
audit=pd.DataFrame(tests)
closure=rules.copy()
closure["exit_status"]=closure.rule_id.map(lambda r:residual[r][0])
closure["residual_risk"]=closure.rule_id.map(lambda r:residual[r][1])
closure["exit_tests"]=closure.rule_id.map(audit.groupby("rule").size()).fillna(0).astype(int)
closure["exit_passed"]=closure.rule_id.map(audit.groupby("rule").passed.sum()).fillna(0).astype(int)
check("PROVENANCE","every rule has executed evidence",bool(closure.exit_tests.gt(0).all()),True)
check("PROVENANCE","every rule test passed",bool(closure.exit_tests.eq(closure.exit_passed).all()),True)
closure["status"]="validated_control_with_residual_restrictions"
closure["validation_required"]="Confirm semantic assumptions with source owner if available; verify Gold formulas and grain before release"
display(closure[["rule_id","exit_status","exit_tests","exit_passed","residual_risk"]])
closure.to_csv(OUT/"EXIT_RULE_REGISTER.csv",index=False)
kpis["silver_exit_status"]=kpis.status.map({"ELIGIBLE":"READY_FOR_MODELING","CONDITIONAL":"RESTRICTED_FOR_MODELING","BLOCKED":"BLOCKED"})
kpis["release_validation"]=kpis.status.map({"ELIGIBLE":"Reconcile Gold totals and spreadsheet formulas before publishing","CONDITIONAL":"Validate Gold formulas, denominators, grain, and disclose stated limitation","BLOCKED":"Require missing source/history/cost evidence; return N/A, not zero"})
kpis["gold_validated"]=False
kpis.to_csv(OUT/"EXIT_KPI_MATRIX.csv",index=False)
display(kpis[["kpi","silver_exit_status","limitation","release_validation"]])
note("**F:** 19 regras com evidência técnica e disposição residual. A matriz preserva 2 usos elegíveis, 15 condicionais e 4 bloqueados. Nenhuma validação de Gold/planilha final foi simulada.")
````

**Saída 1 · In [7]**


````text
         rule_id exit_status  exit_tests  exit_passed  \
0       DQ-OP-01  CONTROLLED           3            3   
1       DQ-OP-02  CONTROLLED           4            4   
2       DQ-OP-03  RESTRICTED           4            4   
3       DQ-OP-04  CONTROLLED          11           11   
4       DQ-OP-05  RESTRICTED           4            4   
5       DQ-OP-06  RESTRICTED           2            2   
6     DQ-CALL-01  RESTRICTED           5            5   
7     DQ-CALL-02  CONTROLLED           4            4   
8     DQ-CALL-03  RESTRICTED           6            6   
9     DQ-TIME-01  CONTROLLED           6            6   
10    DQ-TIME-02  CONTROLLED           3            3   
11    DQ-TIME-03  RESTRICTED           3            3   
12   DQ-OWNER-01  RESTRICTED           6            6   
13     DQ-DOM-01  CONTROLLED           2            2   
14      DQ-CH-01  CONTROLLED           5            5   
15      DQ-CH-02  CONTROLLED           1            1   
16    DQ-JOIN-01  CONTROLLED           8            8   
17    DQ-ATTR-01  RESTRICTED           3            3   
18  DQ-PERIOD-01  RESTRICTED           2            2   

                                        residual_risk  
0     Acurácia de identidade externa não certificada.  
1   Grão triplo observado; sem garantia de chave f...  
2   5 IDs Ambiguous; origem do estágio final desco...  
3     Variações preservadas; não assumir causa única.  
4   Valor anual de acordo por ID é premissa; moeda...  
5   ID anômalo preservado; confirmar chave na origem.  
6   367 linhas sem identidade; cobertura comercial...  
7   4 datas inválidas preservadas; 1 chamada ident...  
8   Corte 30/11/2026 é premissa; contagem observáv...  
9   Datas inválidas nulas; valores corretos descon...  
10  3 pares invertidos sem duração; origem não con...  
11  Termos fora de Won não comprovam contrato; sna...  
12       21 IDs com lacunas de função; sem imputação.  
13  Domínios internos válidos; cadastro externo nã...  
14  Volumes observados; Q4 não necessariamente com...  
15         7 extremos preservados; sem prova de erro.  
16  Provas de agregação segura passaram; repetir t...  
17  Categoria não aditiva; chamadas por conta; tot...  
18  Bloquear interpretações de coorte, ROI/CAC, ci...
````

**Saída 2 · In [7]**


````text
                             kpi       silver_exit_status  \
0              Tracker por conta  RESTRICTED_FOR_MODELING   
1                Outreach Volume       READY_FOR_MODELING   
2                  Meetings Held       READY_FOR_MODELING   
3                  Opportunities  RESTRICTED_FOR_MODELING   
4              Won Opportunities  RESTRICTED_FOR_MODELING   
5             Lost Opportunities  RESTRICTED_FOR_MODELING   
6               Live Evaluations  RESTRICTED_FOR_MODELING   
7            Evaluation Pipeline  RESTRICTED_FOR_MODELING   
8                       Win Rate  RESTRICTED_FOR_MODELING   
9                 Won Deal Value  RESTRICTED_FOR_MODELING   
10         Won Value per Meeting  RESTRICTED_FOR_MODELING   
11           Calls Last 6 Months  RESTRICTED_FOR_MODELING   
12          Calls Last 12 Months  RESTRICTED_FOR_MODELING   
13              Term Start / End  RESTRICTED_FOR_MODELING   
14                   Loss Reason  RESTRICTED_FOR_MODELING   
15    Owner/Team/Category/Source  RESTRICTED_FOR_MODELING   
16           Meetings / Outreach  RESTRICTED_FOR_MODELING   
17  Sales Cycle / Stage Velocity                  BLOCKED   
18                     ROI / CAC                  BLOCKED   
19          Conversão por coorte                  BLOCKED   
20     Vigência atual / retenção                  BLOCKED   

                                           limitation  \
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

                                   release_validation  
0   Validate Gold formulas, denominators, grain, a...  
1   Reconcile Gold totals and spreadsheet formulas...  
2   Reconcile Gold totals and spreadsheet formulas...  
3   Validate Gold formulas, denominators, grain, a...  
4   Validate Gold formulas, denominators, grain, a...  
5   Validate Gold formulas, denominators, grain, a...  
6   Validate Gold formulas, denominators, grain, a...  
7   Validate Gold formulas, denominators, grain, a...  
8   Validate Gold formulas, denominators, grain, a...  
9   Validate Gold formulas, denominators, grain, a...  
10  Validate Gold formulas, denominators, grain, a...  
11  Validate Gold formulas, denominators, grain, a...  
12  Validate Gold formulas, denominators, grain, a...  
13  Validate Gold formulas, denominators, grain, a...  
14  Validate Gold formulas, denominators, grain, a...  
15  Validate Gold formulas, denominators, grain, a...  
16  Validate Gold formulas, denominators, grain, a...  
17  Require missing source/history/cost evidence; ...  
18  Require missing source/history/cost evidence; ...  
19  Require missing source/history/cost evidence; ...  
20  Require missing source/history/cost evidence; ...
````

**Saída 3 · In [7]**

**F:** 19 regras com evidência técnica e disposição residual. A matriz preserva 2 usos elegíveis, 15 condicionais e 4 bloqueados. Nenhuma validação de Gold/planilha final foi simulada.

## G. Handoff e decisão
Baseline imutável, contrato de grãos e relações para modelagem Kimball. Não começar modelagem dimensional neste notebook. Registrar também que tabelas derivadas de linhas Won com ID ambíguo não equivalem a oportunidades Won consolidadas. Métricas devem usar o estágio analítico por ID. O tracker solicitado será agrupado por conta mantendo todos os negócios/status visíveis. Todas as fórmulas serão validadas na entrega final.

#### In [8] · Python


````python
con.close()
check("PROVENANCE","published source and Silver files unchanged",all(sha(Path(p))==h for p,h in before.items()),True)
audit=pd.DataFrame(tests)
audit.to_csv(OUT/"EXIT_VALIDATION.csv",index=False)
display(audit.groupby("rule").passed.agg(["size","sum"]))
result={"gate":"APPROVED_WITH_RESTRICTIONS_FOR_DIMENSIONAL_MODELING","tests":len(audit),"passed":int(audit.passed.sum()),"rules":len(closure),"rule_status":closure.exit_status.value_counts().to_dict(),"kpi_status":kpis.status.value_counts().to_dict(),"baseline":BASELINE,"silver_unchanged":True,"historical_build_tests":80,"gold_validated":False}
print("EXIT_GATE_JSON",json.dumps(result))
note(f"**G — decisão:** APROVADO COM RESTRIÇÕES PARA MODELAGEM DIMENSIONAL. {result['passed']}/{result['tests']} verificações novas passaram, 19 regras com disposição e evidência, 80 testes históricos conferidos. Nenhuma mudança em Silver/XLSX; Bronze não foi reconstruída. Acurácia externa não certificada; Gold e fórmulas de entrega ainda não validadas.")
(OUT/"EXIT_GATE_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
handoff="""# Handoff Silver → Modelagem dimensional

Baseline: f060822fc72a6f8bfb0a2897eb9269bef2063152.
Gate: aprovado com restrições para modelagem, não publicação de KPIs finais.

| Tabela | Grão/chave | Linhas |
|---|---|---:|
| opportunity | opportunity_id | 160 |
| opportunity_detail | ID + categoria + integração; source_row | 253 |
| opportunity_category | ID + categoria | 246 |
| call_data | source_row; unique_id único apenas na população identificada | 867 |
| call_exceptions | source_row; subconjunto call_data | 368 |
| channel_activity | canal + trimestre | 35 |

- Dimensões candidatas: conta, canal, time, categoria, data, integração, responsáveis por função. Validar atributos e chaves antes de materializar; não iniciar SCD sem histórico.
- Fatos candidatos: oportunidade (valor anual DECIMAL por ID), chamada elegível (conta/data), atividade (canal/trimestre); detalhe e bridge preservam relações multivaloradas. Nunca juntar fatos diretamente e somar medidas.
- Cinco IDs Ambiguous: manter no total, excluir de Won/Lost classificados e do denominador de Win Rate classificado, mostrar cobertura e sensibilidade. O estado da linha de detalhe não substitui estado consolidado.
- Categoria: atribuição integral por ID, não aditiva. Chamadas por segmento: contas distintas; total geral direto da fonte. Time/canal únicos por ID, conta pode ter vários canais.
- Chamadas: 499 elegíveis, corte 30/11/2026, 242/499 em 6/12 meses, início exclusivo e fim inclusivo. 368 exceções preservadas, não extrapolar.
- Termos inválidos não imputados; duração bloqueada quando ordem inválida. Owner ausente permanece nulo; não inferir vigência.
- Moeda desconhecida, valor anual estimado não é receita realizada; Q4 pode ser parcial; janelas de aquisição não conciliáveis.
- 4 usos bloqueados: Sales Cycle/Stage Velocity, ROI/CAC, conversão por coorte, vigência/retenção atual.
- Próximo passo: declarar processo, grão, dimensões, fatos e medidas, desenhar modelo antes de construir Gold; testar cardinalidade, totais, não aditividade, fórmulas do tracker e resumos exigidos.
- Sem confirmação de CRM externo. Não alegar certificação comercial ou conclusão do case.
"""
(OUT/"SILVER_HANDOFF.md").write_text(handoff,encoding="utf-8")
print("EXIT_GATE_COMPLETE")
````

**Saída 1 · In [8]**


````text
              size  sum
rule                   
DQ-ATTR-01       3    3
DQ-CALL-01       5    5
DQ-CALL-02       4    4
DQ-CALL-03       6    6
DQ-CH-01         5    5
DQ-CH-02         1    1
DQ-DOM-01        2    2
DQ-JOIN-01       8    8
DQ-OP-01         3    3
DQ-OP-02         4    4
DQ-OP-03         4    4
DQ-OP-04        11   11
DQ-OP-05         4    4
DQ-OP-06         2    2
DQ-OWNER-01      6    6
DQ-PERIOD-01     2    2
DQ-TIME-01       6    6
DQ-TIME-02       3    3
DQ-TIME-03       3    3
PROVENANCE      90   90
````

**Saída 2 · In [8]**


````text
EXIT_GATE_JSON {"gate": "APPROVED_WITH_RESTRICTIONS_FOR_DIMENSIONAL_MODELING", "tests": 172, "passed": 172, "rules": 19, "rule_status": {"CONTROLLED": 10, "RESTRICTED": 9}, "kpi_status": {"CONDITIONAL": 15, "BLOCKED": 4, "ELIGIBLE": 2}, "baseline": "f060822fc72a6f8bfb0a2897eb9269bef2063152", "silver_unchanged": true, "historical_build_tests": 80, "gold_validated": false}
````

**Saída 3 · In [8]**

**G — decisão:** APROVADO COM RESTRIÇÕES PARA MODELAGEM DIMENSIONAL. 172/172 verificações novas passaram, 19 regras com disposição e evidência, 80 testes históricos conferidos. Nenhuma mudança em Silver/XLSX; Bronze não foi reconstruída. Acurácia externa não certificada; Gold e fórmulas de entrega ainda não validadas.

**Saída 4 · In [8]**


````text
EXIT_GATE_COMPLETE
````

