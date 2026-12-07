# 06.1 | Dimensões — caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/06_1_dimensions.executed.ipynb)

# 06.1 | Dimensões e chaves substitutas

Modo Teacher. Implementar somente as oito dimensões do desenho 06, usando Parquet Silver validado. Chaves naturais são rótulos observados, não cadastros mestres certificados. Chaves substitutas ordenadas determinísticas para a fotografia fixa; não renumerar numa carga incremental futura. Owner ausente recebe membro 0, sem imputar pessoa. Data contratual ausente fica NULL no futuro fato. Novo conceito: Role-Playing Dimension. Sem fatos, bridge materializada ou KPIs finais nesta fase.

#### In [1] · Python


````python
from pathlib import Path
import hashlib,json,os
import pandas as pd
import duckdb
from IPython.display import display,Markdown
ROOT=next(p for p in [Path.cwd(),*Path.cwd().parents] if (p/"data/silver/silver_manifest.csv").is_file())
SILVER=ROOT/"data/silver"
GOLD=ROOT/"data/gold"
GOLD.mkdir(parents=True,exist_ok=True)
OUT=ROOT/"outputs"
OUT.mkdir(exist_ok=True)
source=next((ROOT/"data/source").glob("*.xlsx"))
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
before={p:sha(p) for p in [*SILVER.glob("*.parquet"),SILVER/"silver_manifest.csv",source]}
manifest=pd.read_csv(SILVER/"silver_manifest.csv")
assert sha(source)=="42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede"
assert len(manifest)==6
con=duckdb.connect(":memory:")
con.execute("CREATE SCHEMA gold")
tests=[]
findings=["# 06.1 | Dimensões",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def check(name,actual,expected):
    ok=bool(actual==expected)
    tests.append({"test":name,"actual":str(actual),"expected":str(expected),"passed":ok})
    assert ok,(name,actual,expected)
def query(sql):
    print("SQL executado:\n"+sql.strip())
    df=con.execute(sql).df()
    display(df)
    return df
def scalar(name,sql,expected):
    print("SQL executado:",sql)
    v=con.execute(sql).fetchone()[0]
    print("Resultado:",v)
    check(name,v,expected)
def note(s):
    findings.append(s)
    display(Markdown(s))
for row in manifest.itertuples():
    path=SILVER/(row.table+".parquet")
    check(row.table+" silver hash",sha(path),row.parquet_sha256)
    con.execute("CREATE VIEW "+row.table+" AS SELECT * FROM read_parquet('"+str(path).replace("'","''")+"')")
    check(row.table+" silver rows",con.execute("SELECT COUNT(*) FROM "+row.table).fetchone()[0],int(row.rows))
print("DuckDB",duckdb.__version__,"| Silver verificada")
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | Silver verificada
````

## A. Domínios e chaves
Escolher um membro por rótulo observado. Rótulos de conta e responsável não são identificadores externos validados. dim_channel usa união de duas fontes. dim_owner usa nomes distintos de quatro papéis, incluindo somente chamadas elegíveis. Não inferir que nomes iguais comprovam a mesma pessoa. Chave 0 é ausência observada, não um responsável real. A PK e a restrição UNIQUE são efetivamente impostas no DuckDB.

#### In [2] · Python


````python
definitions={
"dim_account":("account_key","account_name","SELECT DISTINCT account AS label FROM opportunity",83),
"dim_channel":("channel_key","channel_name","SELECT source_channel AS label FROM opportunity UNION SELECT source_channel AS label FROM channel_activity",7),
"dim_team":("team_key","team_name","SELECT DISTINCT team_name AS label FROM opportunity",5),
"dim_category":("category_key","category_name","SELECT DISTINCT data_category AS label FROM opportunity_category",19),
"dim_status":("status_key","status_name","SELECT DISTINCT analytic_status AS label FROM opportunity",4),
"dim_owner":("owner_key","owner_label","SELECT consolidated_owner AS label FROM opportunity UNION SELECT partnerships_owner FROM opportunity UNION SELECT data_strategy_owner FROM opportunity UNION SELECT owner FROM call_data WHERE eligible_account_call",None)
}
def build_labels():
    for name,(key,label,domain,expected) in definitions.items():
        con.execute(f"DROP TABLE IF EXISTS gold.{name}")
        unknown=name=="dim_owner"
        notnull="" if unknown else "NOT NULL"
        extra=", is_unknown BOOLEAN NOT NULL" if unknown else ""
        ddl=f"CREATE TABLE gold.{name} ({key} INTEGER PRIMARY KEY, {label} VARCHAR {notnull} UNIQUE{extra})"
        print("SQL executado:",ddl)
        con.execute(ddl)
        unknown_expr=", FALSE" if unknown else ""
        sql=f"INSERT INTO gold.{name} SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label{unknown_expr} FROM ({domain}) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label"
        print("SQL executado:",sql)
        con.execute(sql)
        if unknown:
            con.execute(f"INSERT INTO gold.{name} VALUES (0,NULL,TRUE)")
        if name!="dim_owner":
            check(name+" size",con.execute(f"SELECT COUNT(*) FROM gold.{name}").fetchone()[0],expected)
build_labels()
for name in definitions:
    query(f"SELECT * FROM gold.{name} ORDER BY 1 LIMIT 5")
note("**A:** dimensões de rótulos criadas com PK e unicidade; owner 0 reservado para ausência. O tamanho da dimensão Owner será medido, não presumido.")
````

**Saída 1 · In [2]**


````text
SQL executado: CREATE TABLE gold.dim_account (account_key INTEGER PRIMARY KEY, account_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_account SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT DISTINCT account AS label FROM opportunity) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_channel (channel_key INTEGER PRIMARY KEY, channel_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_channel SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT source_channel AS label FROM opportunity UNION SELECT source_channel AS label FROM channel_activity) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_team (team_key INTEGER PRIMARY KEY, team_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_team SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT DISTINCT team_name AS label FROM opportunity) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_category (category_key INTEGER PRIMARY KEY, category_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_category SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT DISTINCT data_category AS label FROM opportunity_category) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_status (status_key INTEGER PRIMARY KEY, status_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_status SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT DISTINCT analytic_status AS label FROM opportunity) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_owner (owner_key INTEGER PRIMARY KEY, owner_label VARCHAR  UNIQUE, is_unknown BOOLEAN NOT NULL)
SQL executado: INSERT INTO gold.dim_owner SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label, FALSE FROM (SELECT consolidated_owner AS label FROM opportunity UNION SELECT partnerships_owner FROM opportunity UNION SELECT data_strategy_owner FROM opportunity UNION SELECT owner FROM call_data WHERE eligible_account_call) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado:
SELECT * FROM gold.dim_account ORDER BY 1 LIMIT 5
````

**Saída 2 · In [2]**


````text
   account_key               account_name
0            1  AisleWorks Retail Systems
1            2     AndesCart Technologies
2            3           ArchipelCommerce
3            4         Arclight Analytics
4            5        ArtisanCart Systems
````

**Saída 3 · In [2]**


````text
SQL executado:
SELECT * FROM gold.dim_channel ORDER BY 1 LIMIT 5
````

**Saída 4 · In [2]**


````text
   channel_key      channel_name
0            1           Advisor
1            2     Cold Outbound
2            3        Conference
3            4    Expert Network
4            5  Referral Partner
````

**Saída 5 · In [2]**


````text
SQL executado:
SELECT * FROM gold.dim_team ORDER BY 1 LIMIT 5
````

**Saída 6 · In [2]**


````text
   team_key      team_name
0         1   Deal Dollars
1         2    Gold Golems
2         3  Market Makers
3         4       The Mavs
4         5        Up Only
````

**Saída 7 · In [2]**


````text
SQL executado:
SELECT * FROM gold.dim_category ORDER BY 1 LIMIT 5
````

**Saída 8 · In [2]**


````text
   category_key                category_name
0             1   BNPL Loan Origination Data
1             2        China E-commerce Data
2             3  China Retail Logistics Data
3             4  E-commerce Transaction Data
4             5  Enterprise Cloud Spend Data
````

**Saída 9 · In [2]**


````text
SQL executado:
SELECT * FROM gold.dim_status ORDER BY 1 LIMIT 5
````

**Saída 10 · In [2]**


````text
   status_key      status_name
0           1        Ambiguous
1           2      Closed Lost
2           3       Closed Won
3           4  Data Evaluation
````

**Saída 11 · In [2]**


````text
SQL executado:
SELECT * FROM gold.dim_owner ORDER BY 1 LIMIT 5
````

**Saída 12 · In [2]**


````text
   owner_key       owner_label  is_unknown
0          0               NaN        True
1          1     Abigail Adams       False
2          2  Alexander Walker       False
3          3      Amelia White       False
4          4       Avery Allen       False
````

**Saída 13 · In [2]**

**A:** dimensões de rótulos criadas com PK e unicidade; owner 0 reservado para ausência. O tamanho da dimensão Owner será medido, não presumido.

## B. Calendário
Dim_date: cobrir anos completos que contêm datas contratuais válidas, chamadas elegíveis, janelas de 6/12 meses e intervalos trimestrais observados. Não criar eventos inexistentes. Date key YYYYMMDD é uma chave inteligente derivada da data (não uma surrogate opaca). Dim_quarter cobre os cinco trimestres observados; quarter key YYYYQ. Início/fim são calendário, não certificação de cobertura. Sem usar datas de contrato como aquisição.

#### In [3] · Python


````python
bounds=query("""
WITH dates AS (
 SELECT contract_start AS d FROM opportunity UNION ALL SELECT contract_end FROM opportunity
 UNION ALL SELECT call_date FROM call_data WHERE eligible_account_call
 UNION ALL SELECT quarter_start FROM channel_activity
 UNION ALL SELECT CAST(quarter_start + INTERVAL '3 months' - INTERVAL '1 day' AS DATE) FROM channel_activity
 UNION ALL SELECT DATE '2025-11-30' UNION ALL SELECT DATE '2026-05-30' UNION ALL SELECT DATE '2026-11-30'
)
SELECT MIN(d) AS min_date,MAX(d) AS max_date FROM dates
""")
first_year=int(bounds.min_date.iloc[0].year)
last_year=int(bounds.max_date.iloc[0].year)
def build_calendar():
    con.execute("DROP TABLE IF EXISTS gold.dim_date")
    con.execute("DROP TABLE IF EXISTS gold.dim_quarter")
    con.execute("""CREATE TABLE gold.dim_date (
      date_key INTEGER PRIMARY KEY, calendar_date DATE NOT NULL UNIQUE,
      calendar_year INTEGER NOT NULL, calendar_quarter INTEGER NOT NULL,
      month_number INTEGER NOT NULL, day_of_month INTEGER NOT NULL,
      iso_week INTEGER NOT NULL, iso_week_year INTEGER NOT NULL, iso_weekday INTEGER NOT NULL
    )""")
    sql=f"""INSERT INTO gold.dim_date
    SELECT CAST(strftime(d,'%Y%m%d') AS INTEGER),CAST(d AS DATE),
      CAST(year(d) AS INTEGER),CAST(quarter(d) AS INTEGER),CAST(month(d) AS INTEGER),
      CAST(day(d) AS INTEGER),CAST(week(d) AS INTEGER),CAST(isoyear(d) AS INTEGER),CAST(isodow(d) AS INTEGER)
    FROM generate_series(DATE '{first_year}-01-01',DATE '{last_year}-12-31',INTERVAL '1 day') AS t(d)
    ORDER BY d"""
    print("SQL executado:",sql)
    con.execute(sql)
    con.execute("""CREATE TABLE gold.dim_quarter (
      quarter_key INTEGER PRIMARY KEY, quarter_label VARCHAR NOT NULL UNIQUE,
      calendar_year INTEGER NOT NULL, quarter_number INTEGER NOT NULL,
      quarter_start DATE NOT NULL, quarter_end DATE NOT NULL,
      coverage_certified BOOLEAN NOT NULL
    )""")
    sql="""INSERT INTO gold.dim_quarter
    SELECT DISTINCT CAST(year(quarter_start)*10+quarter(quarter_start) AS INTEGER),quarter,
      CAST(year(quarter_start) AS INTEGER),CAST(quarter(quarter_start) AS INTEGER),
      quarter_start,CAST(quarter_start+INTERVAL '3 months'-INTERVAL '1 day' AS DATE),FALSE
    FROM channel_activity ORDER BY 1"""
    print("SQL executado:",sql)
    con.execute(sql)
build_calendar()
query("SELECT MIN(calendar_date) first_day,MAX(calendar_date) last_day,COUNT(*) AS total_days FROM gold.dim_date")
query("SELECT * FROM gold.dim_quarter ORDER BY quarter_key")
note("**B:** calendário contínuo cobre as datas usadas e os limites das janelas. Nenhum evento foi inventado; cobertura do trimestre continua não certificada.")
````

**Saída 1 · In [3]**


````text
SQL executado:
WITH dates AS (
 SELECT contract_start AS d FROM opportunity UNION ALL SELECT contract_end FROM opportunity
 UNION ALL SELECT call_date FROM call_data WHERE eligible_account_call
 UNION ALL SELECT quarter_start FROM channel_activity
 UNION ALL SELECT CAST(quarter_start + INTERVAL '3 months' - INTERVAL '1 day' AS DATE) FROM channel_activity
 UNION ALL SELECT DATE '2025-11-30' UNION ALL SELECT DATE '2026-05-30' UNION ALL SELECT DATE '2026-11-30'
)
SELECT MIN(d) AS min_date,MAX(d) AS max_date FROM dates
````

**Saída 2 · In [3]**


````text
    min_date   max_date
0 2025-10-01 2027-07-30
````

**Saída 3 · In [3]**


````text
SQL executado: INSERT INTO gold.dim_date
    SELECT CAST(strftime(d,'%Y%m%d') AS INTEGER),CAST(d AS DATE),
      CAST(year(d) AS INTEGER),CAST(quarter(d) AS INTEGER),CAST(month(d) AS INTEGER),
      CAST(day(d) AS INTEGER),CAST(week(d) AS INTEGER),CAST(isoyear(d) AS INTEGER),CAST(isodow(d) AS INTEGER)
    FROM generate_series(DATE '2025-01-01',DATE '2027-12-31',INTERVAL '1 day') AS t(d)
    ORDER BY d
SQL executado: INSERT INTO gold.dim_quarter
    SELECT DISTINCT CAST(year(quarter_start)*10+quarter(quarter_start) AS INTEGER),quarter,
      CAST(year(quarter_start) AS INTEGER),CAST(quarter(quarter_start) AS INTEGER),
      quarter_start,CAST(quarter_start+INTERVAL '3 months'-INTERVAL '1 day' AS DATE),FALSE
    FROM channel_activity ORDER BY 1
SQL executado:
SELECT MIN(calendar_date) first_day,MAX(calendar_date) last_day,COUNT(*) AS total_days FROM gold.dim_date
````

**Saída 4 · In [3]**


````text
   first_day   last_day  total_days
0 2025-01-01 2027-12-31        1095
````

**Saída 5 · In [3]**


````text
SQL executado:
SELECT * FROM gold.dim_quarter ORDER BY quarter_key
````

**Saída 6 · In [3]**


````text
   quarter_key quarter_label  calendar_year  quarter_number quarter_start  \
0        20254       2025 Q4           2025               4    2025-10-01   
1        20261       2026 Q1           2026               1    2026-01-01   
2        20262       2026 Q2           2026               2    2026-04-01   
3        20263       2026 Q3           2026               3    2026-07-01   
4        20264       2026 Q4           2026               4    2026-10-01   

  quarter_end  coverage_certified  
0  2025-12-31               False  
1  2026-03-31               False  
2  2026-06-30               False  
3  2026-09-30               False  
4  2026-12-31               False
````

**Saída 7 · In [3]**

**B:** calendário contínuo cobre as datas usadas e os limites das janelas. Nenhum evento foi inventado; cobertura do trimestre continua não certificada.

## C. Cobertura de futuras FKs e papéis
Role-playing dimension: uma mesma dimensão é referenciada várias vezes com funções distintas. No futuro fato, reporting_owner_key, partnerships_owner_key, data_strategy_owner_key apontam para dim_owner. A ausência recebe 0, enquanto contrato_start_date_key/end_date_key podem ser NULL. Testar JOINs de cobertura em consultas temporárias sem persistir fatos. Não confundir papéis nem atribuir owner ausente de outra função.

#### In [4] · Python


````python
coverage=[]
def coverage_test(label,sql,expected_rows,expected_unknown=None):
    print("SQL executado:",sql)
    v=con.execute(sql).fetchone()
    check(label+" rows",v[0],expected_rows)
    check(label+" unresolved FK",v[1],0)
    if expected_unknown is not None:
        check(label+" missing/unknown",v[2],expected_unknown)
    coverage.append({"relationship":label,"rows":v[0],"unresolved":v[1],"unknown_or_not_applicable":v[2] if len(v)>2 else 0})
for name,key,src in [("account","account_key","account"),("channel","channel_key","source_channel"),("team","team_key","team_name"),("status","status_key","analytic_status")]:
    dim="dim_"+name
    dest=definitions[dim][1]
    coverage_test("opportunity."+src,f"SELECT COUNT(*),COUNT(*) FILTER(WHERE d.{key} IS NULL) FROM opportunity o LEFT JOIN gold.{dim} d ON o.{src}=d.{dest}",160)
coverage_test("category bridge","SELECT COUNT(*),COUNT(*) FILTER(WHERE d.category_key IS NULL) FROM opportunity_category b LEFT JOIN gold.dim_category d ON b.data_category=d.category_name",246)
coverage_test("eligible call account","SELECT COUNT(*),COUNT(*) FILTER(WHERE d.account_key IS NULL) FROM call_data c LEFT JOIN gold.dim_account d ON c.account=d.account_name WHERE c.eligible_account_call",499)
coverage_test("eligible call date","SELECT COUNT(*),COUNT(*) FILTER(WHERE d.date_key IS NULL) FROM call_data c LEFT JOIN gold.dim_date d ON c.call_date=d.calendar_date WHERE c.eligible_account_call",499)
coverage_test("activity channel","SELECT COUNT(*),COUNT(*) FILTER(WHERE d.channel_key IS NULL) FROM channel_activity c LEFT JOIN gold.dim_channel d ON c.source_channel=d.channel_name",35)
coverage_test("activity quarter","SELECT COUNT(*),COUNT(*) FILTER(WHERE d.quarter_key IS NULL) FROM channel_activity c LEFT JOIN gold.dim_quarter d ON c.quarter=d.quarter_label",35)
for col in ["consolidated_owner","partnerships_owner","data_strategy_owner"]:
    missing=con.execute(f"SELECT COUNT(*) FROM opportunity WHERE {col} IS NULL").fetchone()[0]
    coverage_test("opportunity."+col,f"""SELECT COUNT(*),COUNT(*) FILTER(WHERE d.owner_key IS NULL),
      COUNT(*) FILTER(WHERE d.owner_key=0)
      FROM opportunity o LEFT JOIN gold.dim_owner d ON (o.{col}=d.owner_label OR (o.{col} IS NULL AND d.is_unknown))""",160,missing)
missing_call=con.execute("SELECT COUNT(*) FROM call_data WHERE eligible_account_call AND owner IS NULL").fetchone()[0]
coverage_test("call.owner", """SELECT COUNT(*),COUNT(*) FILTER(WHERE d.owner_key IS NULL),COUNT(*) FILTER(WHERE d.owner_key=0) FROM call_data c LEFT JOIN gold.dim_owner d ON (c.owner=d.owner_label OR (c.owner IS NULL AND d.is_unknown)) WHERE eligible_account_call""",499,missing_call)
for role in ["contract_start","contract_end"]:
    missing=con.execute(f"SELECT COUNT(*) FROM opportunity WHERE {role} IS NULL").fetchone()[0]
    coverage_test("opportunity."+role,f"""SELECT COUNT(*),COUNT(*) FILTER(WHERE o.{role} IS NOT NULL AND d.date_key IS NULL),
      COUNT(*) FILTER(WHERE o.{role} IS NULL)
      FROM opportunity o LEFT JOIN gold.dim_date d ON o.{role}=d.calendar_date""",160,missing)
cov=pd.DataFrame(coverage)
display(cov)
cov.to_csv(OUT/"DIMENSION_COVERAGE.csv",index=False)
print("COVERAGE_JSON",cov.to_json(orient="records"))
note("**C:** 15 relacionamentos candidatos verificados sem multiplicar linhas e sem chaves não resolvidas na população elegível. NULL de data não aplicável e owner desconhecido são distintos de FK órfã.")
````

**Saída 1 · In [4]**


````text
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.account_key IS NULL) FROM opportunity o LEFT JOIN gold.dim_account d ON o.account=d.account_name
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.channel_key IS NULL) FROM opportunity o LEFT JOIN gold.dim_channel d ON o.source_channel=d.channel_name
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.team_key IS NULL) FROM opportunity o LEFT JOIN gold.dim_team d ON o.team_name=d.team_name
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.status_key IS NULL) FROM opportunity o LEFT JOIN gold.dim_status d ON o.analytic_status=d.status_name
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.category_key IS NULL) FROM opportunity_category b LEFT JOIN gold.dim_category d ON b.data_category=d.category_name
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.account_key IS NULL) FROM call_data c LEFT JOIN gold.dim_account d ON c.account=d.account_name WHERE c.eligible_account_call
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.date_key IS NULL) FROM call_data c LEFT JOIN gold.dim_date d ON c.call_date=d.calendar_date WHERE c.eligible_account_call
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.channel_key IS NULL) FROM channel_activity c LEFT JOIN gold.dim_channel d ON c.source_channel=d.channel_name
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.quarter_key IS NULL) FROM channel_activity c LEFT JOIN gold.dim_quarter d ON c.quarter=d.quarter_label
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.owner_key IS NULL),
      COUNT(*) FILTER(WHERE d.owner_key=0)
      FROM opportunity o LEFT JOIN gold.dim_owner d ON (o.consolidated_owner=d.owner_label OR (o.consolidated_owner IS NULL AND d.is_unknown))
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.owner_key IS NULL),
      COUNT(*) FILTER(WHERE d.owner_key=0)
      FROM opportunity o LEFT JOIN gold.dim_owner d ON (o.partnerships_owner=d.owner_label OR (o.partnerships_owner IS NULL AND d.is_unknown))
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.owner_key IS NULL),
      COUNT(*) FILTER(WHERE d.owner_key=0)
      FROM opportunity o LEFT JOIN gold.dim_owner d ON (o.data_strategy_owner=d.owner_label OR (o.data_strategy_owner IS NULL AND d.is_unknown))
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE d.owner_key IS NULL),COUNT(*) FILTER(WHERE d.owner_key=0) FROM call_data c LEFT JOIN gold.dim_owner d ON (c.owner=d.owner_label OR (c.owner IS NULL AND d.is_unknown)) WHERE eligible_account_call
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE o.contract_start IS NOT NULL AND d.date_key IS NULL),
      COUNT(*) FILTER(WHERE o.contract_start IS NULL)
      FROM opportunity o LEFT JOIN gold.dim_date d ON o.contract_start=d.calendar_date
SQL executado: SELECT COUNT(*),COUNT(*) FILTER(WHERE o.contract_end IS NOT NULL AND d.date_key IS NULL),
      COUNT(*) FILTER(WHERE o.contract_end IS NULL)
      FROM opportunity o LEFT JOIN gold.dim_date d ON o.contract_end=d.calendar_date
````

**Saída 2 · In [4]**


````text
                       relationship  rows  unresolved  \
0               opportunity.account   160           0   
1        opportunity.source_channel   160           0   
2             opportunity.team_name   160           0   
3       opportunity.analytic_status   160           0   
4                   category bridge   246           0   
5             eligible call account   499           0   
6                eligible call date   499           0   
7                  activity channel    35           0   
8                  activity quarter    35           0   
9    opportunity.consolidated_owner   160           0   
10   opportunity.partnerships_owner   160           0   
11  opportunity.data_strategy_owner   160           0   
12                       call.owner   499           0   
13       opportunity.contract_start   160           0   
14         opportunity.contract_end   160           0   

    unknown_or_not_applicable  
0                           0  
1                           0  
2                           0  
3                           0  
4                           0  
5                           0  
6                           0  
7                           0  
8                           0  
9                           0  
10                         17  
11                          4  
12                          0  
13                        124  
14                        124
````

**Saída 3 · In [4]**


````text
COVERAGE_JSON [{"relationship":"opportunity.account","rows":160,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"opportunity.source_channel","rows":160,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"opportunity.team_name","rows":160,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"opportunity.analytic_status","rows":160,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"category bridge","rows":246,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"eligible call account","rows":499,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"eligible call date","rows":499,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"activity channel","rows":35,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"activity quarter","rows":35,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"opportunity.consolidated_owner","rows":160,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"opportunity.partnerships_owner","rows":160,"unresolved":0,"unknown_or_not_applicable":17},{"relationship":"opportunity.data_strategy_owner","rows":160,"unresolved":0,"unknown_or_not_applicable":4},{"relationship":"call.owner","rows":499,"unresolved":0,"unknown_or_not_applicable":0},{"relationship":"opportunity.contract_start","rows":160,"unresolved":0,"unknown_or_not_applicable":124},{"relationship":"opportunity.contract_end","rows":160,"unresolved":0,"unknown_or_not_applicable":124}]
````

**Saída 4 · In [4]**

**C:** 15 relacionamentos candidatos verificados sem multiplicar linhas e sem chaves não resolvidas na população elegível. NULL de data não aplicável e owner desconhecido são distintos de FK órfã.

## D. Persistência e reexecução
Publicar oito Parquet e manifesto. Banco DuckDB em memória para validar o DDL, sem materializar fatos. Guardar DDL/carga no notebook. Testar PK, chaves naturais, membro desconhecido, calendário contínuo, reexecução do mesmo snapshot e igualdade de hashes. A ordem de ROW_NUMBER é determinística apenas para o conjunto fixo; futura carga incremental deve manter tabela de mapeamento, não renumerar chaves.

#### In [5] · Python


````python
dim_names=list(definitions)+["dim_date","dim_quarter"]
def persist():
    rows=[]
    for name in dim_names:
        key=definitions[name][0] if name in definitions else ("date_key" if name=="dim_date" else "quarter_key")
        path=GOLD/(name+".parquet")
        if path.exists(): path.unlink()
        con.execute(f"COPY (SELECT * FROM gold.{name} ORDER BY {key}) TO ? (FORMAT PARQUET, COMPRESSION ZSTD)",[str(path)])
        n=con.execute(f"SELECT COUNT(*) FROM gold.{name}").fetchone()[0]
        schema=con.execute(f"DESCRIBE gold.{name}").df()
        scalar(name+" PK",f"SELECT COUNT(*)-COUNT(DISTINCT {key}) FROM gold.{name}",0)
        check(name+" null keys",con.execute(f"SELECT COUNT(*) FROM gold.{name} WHERE {key} IS NULL").fetchone()[0],0)
        diff=con.execute(f"SELECT COUNT(*) FROM ((SELECT * FROM gold.{name} EXCEPT ALL SELECT * FROM read_parquet(?)) UNION ALL (SELECT * FROM read_parquet(?) EXCEPT ALL SELECT * FROM gold.{name}))",[str(path),str(path)]).fetchone()[0]
        check(name+" parquet roundtrip",diff,0)
        rows.append({"table":name,"rows":n,"parquet_sha256":sha(path),"schema_json":json.dumps(dict(zip(schema.column_name,schema.column_type)),sort_keys=True)})
    m=pd.DataFrame(rows).sort_values("table").reset_index(drop=True)
    m.to_csv(GOLD/"dimensions_manifest.csv",index=False)
    return m
scalar("owner unknown member exact","SELECT COUNT(*) FROM gold.dim_owner WHERE owner_key=0 AND owner_label IS NULL AND is_unknown",1)
scalar("owner known members nonnull","SELECT COUNT(*) FROM gold.dim_owner WHERE owner_key<>0 AND (owner_label IS NULL OR is_unknown)",0)
scalar("owner labels distinct","SELECT COUNT(owner_label)-COUNT(DISTINCT owner_label) FROM gold.dim_owner",0)
scalar("date calendar gap free","SELECT COUNT(*)-date_diff('day',MIN(calendar_date),MAX(calendar_date))-1 FROM gold.dim_date",0)
scalar("quarter domain count","SELECT COUNT(*) FROM gold.dim_quarter",5)
first=persist()
hash_first=sha(GOLD/"dimensions_manifest.csv")
build_labels()
build_calendar()
second=persist()
check("rebuild Parquet hashes",first.parquet_sha256.tolist(),second.parquet_sha256.tolist())
check("rebuild manifest hash",sha(GOLD/"dimensions_manifest.csv"),hash_first)
check("Silver and XLSX unchanged",all(sha(p)==v for p,v in before.items()),True)
check("only dimensions materialized",set(con.execute("SELECT table_name FROM information_schema.tables WHERE table_schema='gold'").df().table_name),set(dim_names))
display(second[["table","rows","parquet_sha256"]])
owner_info=query("SELECT COUNT(*) AS total_members,COUNT(owner_label) AS observed_labels,COUNT(*) FILTER(WHERE is_unknown) AS unknown_members FROM gold.dim_owner")
dates=query("SELECT MIN(calendar_date) AS first_date,MAX(calendar_date) AS last_date,COUNT(*) AS total_days FROM gold.dim_date")
result={"dimensions":dict(zip(second.table,second.rows.astype(int))),"owner_labels":int(owner_info.observed_labels.iloc[0]),"unknown_owner_members":int(owner_info.unknown_members.iloc[0]),"calendar_start":str(dates.first_date.iloc[0].date()),"calendar_end":str(dates.last_date.iloc[0].date()),"tests":len(tests),"passed":sum(t["passed"] for t in tests),"relationships":len(cov),"unresolved":int(cov.unresolved.sum()),"idempotent_parquet":True}
print("DIMENSIONS_JSON",json.dumps(result))
pd.DataFrame(tests).to_csv(OUT/"DIMENSION_VALIDATION.csv",index=False)
note(f"**D:** {result['passed']}/{result['tests']} verificações aprovadas, {len(dim_names)} dimensões persistidas, {result['relationships']} relacionamentos testados, zero FK não resolvida e hashes idênticos após reexecução. Silver e XLSX preservados. Gold parcial: somente dimensões. Próximo bloco: fact tables e bridge, sem KPI final.")
(OUT/"DIMENSION_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
con.close()
print("DIMENSIONS_BUILD_COMPLETE")
````

**Saída 1 · In [5]**


````text
SQL executado: SELECT COUNT(*) FROM gold.dim_owner WHERE owner_key=0 AND owner_label IS NULL AND is_unknown
Resultado: 1
SQL executado: SELECT COUNT(*) FROM gold.dim_owner WHERE owner_key<>0 AND (owner_label IS NULL OR is_unknown)
Resultado: 0
SQL executado: SELECT COUNT(owner_label)-COUNT(DISTINCT owner_label) FROM gold.dim_owner
Resultado: 0
SQL executado: SELECT COUNT(*)-date_diff('day',MIN(calendar_date),MAX(calendar_date))-1 FROM gold.dim_date
Resultado: 0
SQL executado: SELECT COUNT(*) FROM gold.dim_quarter
Resultado: 5
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT account_key) FROM gold.dim_account
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT channel_key) FROM gold.dim_channel
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT team_key) FROM gold.dim_team
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT category_key) FROM gold.dim_category
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT status_key) FROM gold.dim_status
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT owner_key) FROM gold.dim_owner
Resultado: 0
````

**Saída 2 · In [5]**


````text
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT date_key) FROM gold.dim_date
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT quarter_key) FROM gold.dim_quarter
Resultado: 0
SQL executado: CREATE TABLE gold.dim_account (account_key INTEGER PRIMARY KEY, account_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_account SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT DISTINCT account AS label FROM opportunity) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_channel (channel_key INTEGER PRIMARY KEY, channel_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_channel SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT source_channel AS label FROM opportunity UNION SELECT source_channel AS label FROM channel_activity) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_team (team_key INTEGER PRIMARY KEY, team_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_team SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT DISTINCT team_name AS label FROM opportunity) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_category (category_key INTEGER PRIMARY KEY, category_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_category SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT DISTINCT data_category AS label FROM opportunity_category) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_status (status_key INTEGER PRIMARY KEY, status_name VARCHAR NOT NULL UNIQUE)
SQL executado: INSERT INTO gold.dim_status SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label FROM (SELECT DISTINCT analytic_status AS label FROM opportunity) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: CREATE TABLE gold.dim_owner (owner_key INTEGER PRIMARY KEY, owner_label VARCHAR  UNIQUE, is_unknown BOOLEAN NOT NULL)
SQL executado: INSERT INTO gold.dim_owner SELECT CAST(ROW_NUMBER() OVER(ORDER BY label) AS INTEGER), label, FALSE FROM (SELECT consolidated_owner AS label FROM opportunity UNION SELECT partnerships_owner FROM opportunity UNION SELECT data_strategy_owner FROM opportunity UNION SELECT owner FROM call_data WHERE eligible_account_call) t WHERE label IS NOT NULL AND trim(label)<>'' ORDER BY label
SQL executado: INSERT INTO gold.dim_date
    SELECT CAST(strftime(d,'%Y%m%d') AS INTEGER),CAST(d AS DATE),
      CAST(year(d) AS INTEGER),CAST(quarter(d) AS INTEGER),CAST(month(d) AS INTEGER),
      CAST(day(d) AS INTEGER),CAST(week(d) AS INTEGER),CAST(isoyear(d) AS INTEGER),CAST(isodow(d) AS INTEGER)
    FROM generate_series(DATE '2025-01-01',DATE '2027-12-31',INTERVAL '1 day') AS t(d)
    ORDER BY d
SQL executado: INSERT INTO gold.dim_quarter
    SELECT DISTINCT CAST(year(quarter_start)*10+quarter(quarter_start) AS INTEGER),quarter,
      CAST(year(quarter_start) AS INTEGER),CAST(quarter(quarter_start) AS INTEGER),
      quarter_start,CAST(quarter_start+INTERVAL '3 months'-INTERVAL '1 day' AS DATE),FALSE
    FROM channel_activity ORDER BY 1
````

**Saída 3 · In [5]**


````text
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT account_key) FROM gold.dim_account
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT channel_key) FROM gold.dim_channel
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT team_key) FROM gold.dim_team
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT category_key) FROM gold.dim_category
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT status_key) FROM gold.dim_status
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT owner_key) FROM gold.dim_owner
Resultado: 0
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT date_key) FROM gold.dim_date
Resultado: 0
````

**Saída 4 · In [5]**


````text
SQL executado: SELECT COUNT(*)-COUNT(DISTINCT quarter_key) FROM gold.dim_quarter
Resultado: 0
````

**Saída 5 · In [5]**


````text
          table  rows                                     parquet_sha256
0   dim_account    83  d400dc9c4226107bc19b845ace436654d06481fcb517fb...
1  dim_category    19  426d210f503c3aa9c8fc84a8ed2878882934891ad8b505...
2   dim_channel     7  499bbf0f84adda5174a530c2ed826d987b87e12dd6648f...
3      dim_date  1095  e575715cc8badb8e1a99a02514cce5e5d5880d61967242...
4     dim_owner    30  1a7318deba8386fdd4a80463b958c9ae5f3f859a5286a1...
5   dim_quarter     5  a5395e480aff6f51a2b288e140f39c54c04f90ed0c06d7...
6    dim_status     4  300d9aca5ecf68b60c041f324afa998eb401cae89f691c...
7      dim_team     5  3b873d328fd6f7dfe57afe083d771448ae119717313386...
````

**Saída 6 · In [5]**


````text
SQL executado:
SELECT COUNT(*) AS total_members,COUNT(owner_label) AS observed_labels,COUNT(*) FILTER(WHERE is_unknown) AS unknown_members FROM gold.dim_owner
````

**Saída 7 · In [5]**


````text
   total_members  observed_labels  unknown_members
0             30               29                1
````

**Saída 8 · In [5]**


````text
SQL executado:
SELECT MIN(calendar_date) AS first_date,MAX(calendar_date) AS last_date,COUNT(*) AS total_days FROM gold.dim_date
````

**Saída 9 · In [5]**


````text
  first_date  last_date  total_days
0 2025-01-01 2027-12-31        1095
````

**Saída 10 · In [5]**


````text
DIMENSIONS_JSON {"dimensions": {"dim_account": 83, "dim_category": 19, "dim_channel": 7, "dim_date": 1095, "dim_owner": 30, "dim_quarter": 5, "dim_status": 4, "dim_team": 5}, "owner_labels": 29, "unknown_owner_members": 1, "calendar_start": "2025-01-01", "calendar_end": "2027-12-31", "tests": 115, "passed": 115, "relationships": 15, "unresolved": 0, "idempotent_parquet": true}
````

**Saída 11 · In [5]**

**D:** 115/115 verificações aprovadas, 8 dimensões persistidas, 15 relacionamentos testados, zero FK não resolvida e hashes idênticos após reexecução. Silver e XLSX preservados. Gold parcial: somente dimensões. Próximo bloco: fact tables e bridge, sem KPI final.

**Saída 12 · In [5]**


````text
DIMENSIONS_BUILD_COMPLETE
````

