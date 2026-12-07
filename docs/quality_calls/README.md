# Data Quality 03.3 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/03_3_quality_calls.executed.ipynb)

# 03.3 | Data Quality — Call Data
**Modo Teacher.** Enunciado: cada linha representa uma chamada. Validar identidade, preenchimento, duplicatas, datas, relacionamento e aptidão para Calls Last 6/12 Months. Não excluir, corrigir ou imputar registros. A data de corte não foi definida explicitamente no enunciado consultado; usaremos a maior data válida observada como cenário diagnóstico, comparando com 07/12/2026 (prazo de entrega) se necessário. Não equivale a KPI certificado.

#### In [1] · Python


````python
from pathlib import Path
import hashlib, os, json
import pandas as pd
import duckdb
from IPython.display import display, Markdown
pd.set_option("display.max_rows", 200)
pd.set_option("display.max_columns", None)
pd.set_option("display.max_colwidth", 150)
ROOT = next(p for p in [Path.cwd(), *Path.cwd().parents] if (p/"data/bronze/bronze.duckdb").is_file())
BRONZE = ROOT/"data/bronze"
OUT = ROOT/"outputs"
OUT.mkdir(exist_ok=True)
source = next((ROOT/"data/source").glob("*.xlsx"))
source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
assert source_hash == "42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede"
hashes={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in BRONZE.iterdir() if p.is_file()}
opp = pd.read_csv(BRONZE/"opportunity_data.csv",dtype=str,keep_default_na=False,skip_blank_lines=False)
calls = pd.read_csv(BRONZE/"call_data.csv",dtype=str,keep_default_na=False,skip_blank_lines=False)
calls.insert(0,"source_row",range(2,len(calls)+2))
con=duckdb.connect(str(BRONZE/"bronze.duckdb"),read_only=True)
con.register("opportunities",opp)
con.register("calls",calls)
assert con.execute('SELECT COUNT(*) FROM bronze.bronze.opportunity_data').fetchone()[0] == len(opp)+1
assert con.execute("SELECT COUNT(*) FROM bronze.bronze.call_data").fetchone()[0] == len(calls)+1
findings=["# Data Quality 03.3 | Call Data",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def query(sql):
    print("SQL executado:\n"+sql.strip()+"\n")
    r=con.execute(sql).df()
    print(f"Resultado: {len(r)} linha(s)")
    display(r)
    return r
def note(s):
    findings.append(s)
    display(Markdown(s))
print("DuckDB",duckdb.__version__,"| Linhas Call Data",len(calls),"| SHA256",source_hash)
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | Linhas Call Data 867 | SHA256 42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede
````

## A. Identidade e padrões de ausência
A contagem de nulos isoladamente não informa se as mesmas linhas têm múltiplos campos ausentes. Construir uma matriz de padrões de preenchimento, distinguindo vazio e whitespace. Uma linha que contém só a data não permite identificar a empresa.

#### In [2] · Python


````python
identity=query("""
SELECT COUNT(*) AS raw_rows,
 COUNT(*) FILTER(WHERE trim("Unique ID")='') AS missing_id,
 COUNT(DISTINCT "Unique ID") FILTER(WHERE trim("Unique ID")<>'') AS distinct_nonblank_id,
 COUNT(*) FILTER(WHERE trim("Unique ID")<>'') AS nonblank_id_rows,
 COUNT(*) FILTER(WHERE trim("Account")='') AS missing_account,
 COUNT(*) FILTER(WHERE trim("Owner")='') AS missing_owner,
 COUNT(*) FILTER(WHERE trim("Date")='') AS missing_date
FROM calls
""")
repeated=query("""
SELECT "Unique ID",COUNT(*) AS n,COUNT(DISTINCT "Account") AS accounts,
 COUNT(DISTINCT "Owner") AS owners,COUNT(DISTINCT "Date") AS dates
FROM calls WHERE trim("Unique ID")<>'' GROUP BY 1 HAVING COUNT(*)>1
""")
fields=["Unique ID","Account","Owner","Date"]
flags=pd.DataFrame({c:calls[c].str.strip().eq("") for c in fields},index=calls.index)
patterns=flags.apply(lambda row:", ".join(row.index[row]) or "Nenhum",axis=1).value_counts().rename_axis("missing_fields").reset_index(name="rows")
display(patterns)
print("MISSING_PATTERNS_JSON",patterns.to_json(orient="records"))
i=identity.iloc[0]
note(f"**A — identidade:** {int(i.raw_rows)} linhas; {int(i.nonblank_id_rows)} IDs preenchidos e {int(i.distinct_nonblank_id)} IDs distintos não vazios; {len(repeated)} IDs repetidos não vazios. Ausências: "+ "; ".join(f"{r.missing_fields}: {r.rows} linhas" for r in patterns.itertuples())+". Não é seguro atribuir chamada a uma conta sem evidência de vínculo.")
````

**Saída 1 · In [2]**


````text
SQL executado:
SELECT COUNT(*) AS raw_rows,
 COUNT(*) FILTER(WHERE trim("Unique ID")='') AS missing_id,
 COUNT(DISTINCT "Unique ID") FILTER(WHERE trim("Unique ID")<>'') AS distinct_nonblank_id,
 COUNT(*) FILTER(WHERE trim("Unique ID")<>'') AS nonblank_id_rows,
 COUNT(*) FILTER(WHERE trim("Account")='') AS missing_account,
 COUNT(*) FILTER(WHERE trim("Owner")='') AS missing_owner,
 COUNT(*) FILTER(WHERE trim("Date")='') AS missing_date
FROM calls

Resultado: 1 linha(s)
````

**Saída 2 · In [2]**


````text
   raw_rows  missing_id  distinct_nonblank_id  nonblank_id_rows  \
0       867         367                   500               500   

   missing_account  missing_owner  missing_date  
0              367            367             0
````

**Saída 3 · In [2]**


````text
SQL executado:
SELECT "Unique ID",COUNT(*) AS n,COUNT(DISTINCT "Account") AS accounts,
 COUNT(DISTINCT "Owner") AS owners,COUNT(DISTINCT "Date") AS dates
FROM calls WHERE trim("Unique ID")<>'' GROUP BY 1 HAVING COUNT(*)>1

Resultado: 0 linha(s)
````

**Saída 4 · In [2]**


````text
Empty DataFrame
Columns: [Unique ID, n, accounts, owners, dates]
Index: []
````

**Saída 5 · In [2]**


````text
              missing_fields  rows
0                     Nenhum   500
1  Unique ID, Account, Owner   367
````

**Saída 6 · In [2]**


````text
MISSING_PATTERNS_JSON [{"missing_fields":"Nenhum","rows":500},{"missing_fields":"Unique ID, Account, Owner","rows":367}]
````

**Saída 7 · In [2]**

**A — identidade:** 867 linhas; 500 IDs preenchidos e 500 IDs distintos não vazios; 0 IDs repetidos não vazios. Ausências: Nenhum: 500 linhas; Unique ID, Account, Owner: 367 linhas. Não é seguro atribuir chamada a uma conta sem evidência de vínculo.

## B. Duplicatas exatas e possibilidade de recuperação
Duplicata exata significa mesma combinação dos quatro campos, mas duas chamadas legítimas no mesmo dia podem ter os mesmos atributos se o ID faltar. A contagem de linhas excedentes é um diagnóstico, não uma ordem para excluir. Verificar se as duplicatas se concentram em linhas sem ID e se a data permite uma correspondência inequívoca (não prova identidade mesmo quando a correspondência é única).

#### In [3] · Python


````python
dup_all=calls.duplicated(subset=fields,keep=False)
dup_excess=calls.duplicated(subset=fields,keep="first")
dup_groups=query("""
SELECT "Unique ID","Account","Owner","Date",COUNT(*) AS n
FROM calls GROUP BY 1,2,3,4 HAVING COUNT(*)>1 ORDER BY n DESC,"Date"
""")
dup_summary=pd.DataFrame([{"group":label,"rows":int(mask.sum()),"rows_in_exact_duplicate":int((mask&dup_all).sum()),"excess":int((mask&dup_excess).sum())} for label,mask in [("ID presente",~flags["Unique ID"]),("ID ausente",flags["Unique ID"])]])
display(dup_summary)
print("DUP_SUMMARY_JSON",dup_summary.to_json(orient="records"))
# Candidatos usando todos os atributos disponíveis sem ID: data, conta e owner.
known=calls.loc[~flags["Unique ID"],["Date","Account","Owner","Unique ID"]]
missing=calls.loc[flags["Unique ID"]].copy()
candidates=[]
for idx,row in missing.iterrows():
    available=[c for c in ["Date","Account","Owner"] if row[c].strip()]
    possible=known
    for c in available:
        possible=possible[possible[c].eq(row[c])]
    candidates.append({"source_row":int(row.source_row),"available_fields":len(available),"raw_matches":len(possible) if available else 0})
candidates=pd.DataFrame(candidates)
match_counts=candidates.raw_matches.value_counts().sort_index().rename_axis("candidate_matches").reset_index(name="rows")
display(match_counts)
print("RAW_MATCHES_JSON",match_counts.to_json(orient="records"))
note(f"**B — duplicatas:** {int(dup_all.sum())} linhas em grupos de duplicatas exatas; {int(dup_excess.sum())} excedentes. Por ID ausente/presente, consultar a tabela de distribuição. Entre as {len(missing)} linhas sem ID, {int(candidates.raw_matches.eq(1).sum())} têm uma única correspondência textual usando os atributos disponíveis e {int(candidates.raw_matches.gt(1).sum())} múltiplas. Mesmo uma correspondência única por data não permite recuperar ID/conta com segurança.")
````

**Saída 1 · In [3]**


````text
SQL executado:
SELECT "Unique ID","Account","Owner","Date",COUNT(*) AS n
FROM calls GROUP BY 1,2,3,4 HAVING COUNT(*)>1 ORDER BY n DESC,"Date"

Resultado: 98 linha(s)
````

**Saída 2 · In [3]**


````text
   Unique ID Account Owner                 Date  n
0                           2026-02-17 00:00:00  5
1                           2025-12-31 00:00:00  4
2                           2026-02-28 00:00:00  4
3                           2026-04-14 00:00:00  4
4                           2026-06-30 00:00:00  4
5                           2026-07-21 00:00:00  4
6                                    09/31/2026  3
7                           2026-01-11 00:00:00  3
8                           2026-01-21 00:00:00  3
9                           2026-02-15 00:00:00  3
10                          2026-02-21 00:00:00  3
11                          2026-04-19 00:00:00  3
12                          2026-04-21 00:00:00  3
13                          2026-04-22 00:00:00  3
14                          2026-04-28 00:00:00  3
15                          2026-04-30 00:00:00  3
16                          2026-05-25 00:00:00  3
17                          2026-06-03 00:00:00  3
18                          2026-06-05 00:00:00  3
19                          2026-06-12 00:00:00  3
20                          2026-06-22 00:00:00  3
21                          2026-07-28 00:00:00  3
22                          2026-08-18 00:00:00  3
23                          2026-08-30 00:00:00  3
24                          2026-09-13 00:00:00  3
25                          2026-09-28 00:00:00  3
26                          2026-11-25 00:00:00  3
27                          2025-12-09 00:00:00  2
28                          2025-12-12 00:00:00  2
29                          2025-12-17 00:00:00  2
30                          2025-12-21 00:00:00  2
31                          2025-12-22 00:00:00  2
32                          2025-12-26 00:00:00  2
33                          2025-12-29 00:00:00  2
34                          2026-01-01 00:00:00  2
35                          2026-01-07 00:00:00  2
36                          2026-01-10 00:00:00  2
37                          2026-01-12 00:00:00  2
38                          2026-01-14 00:00:00  2
39                          2026-01-18 00:00:00  2
40                          2026-01-19 00:00:00  2
41                          2026-01-20 00:00:00  2
42                          2026-01-26 00:00:00  2
43                          2026-02-01 00:00:00  2
44                          2026-02-12 00:00:00  2
45                          2026-03-08 00:00:00  2
46                          2026-03-13 00:00:00  2
47                          2026-03-15 00:00:00  2
48                          2026-03-19 00:00:00  2
49                          2026-03-20 00:00:00  2
50                          2026-03-25 00:00:00  2
51                          2026-03-27 00:00:00  2
52                          2026-03-28 00:00:00  2
53                          2026-04-08 00:00:00  2
54                          2026-04-13 00:00:00  2
55                          2026-04-25 00:00:00  2
56                          2026-04-26 00:00:00  2
57                          2026-04-27 00:00:00  2
58                          2026-05-03 00:00:00  2
59                          2026-05-07 00:00:00  2
60                          2026-05-14 00:00:00  2
61                          2026-05-29 00:00:00  2
62                          2026-05-30 00:00:00  2
63                          2026-05-31 00:00:00  2
64                          2026-06-08 00:00:00  2
65                          2026-06-09 00:00:00  2
66                          2026-06-14 00:00:00  2
67                          2026-07-08 00:00:00  2
68                          2026-07-10 00:00:00  2
69                          2026-07-16 00:00:00  2
70                          2026-07-20 00:00:00  2
71                          2026-07-23 00:00:00  2
72                          2026-07-24 00:00:00  2
73                          2026-07-26 00:00:00  2
74                          2026-07-29 00:00:00  2
75                          2026-08-19 00:00:00  2
76                          2026-08-20 00:00:00  2
77                          2026-08-23 00:00:00  2
78                          2026-08-31 00:00:00  2
79                          2026-09-12 00:00:00  2
80                          2026-09-19 00:00:00  2
81                          2026-09-20 00:00:00  2
82                          2026-09-21 00:00:00  2
83                          2026-09-23 00:00:00  2
84                          2026-10-06 00:00:00  2
85                          2026-10-11 00:00:00  2
86                          2026-10-15 00:00:00  2
87                          2026-10-20 00:00:00  2
88                          2026-10-22 00:00:00  2
89                          2026-10-23 00:00:00  2
90                          2026-10-24 00:00:00  2
91                          2026-10-25 00:00:00  2
92                          2026-10-28 00:00:00  2
93                          2026-11-14 00:00:00  2
94                          2026-11-15 00:00:00  2
95                          2026-11-18 00:00:00  2
96                          2026-11-23 00:00:00  2
97                          2026-11-29 00:00:00  2
````

**Saída 3 · In [3]**


````text
         group  rows  rows_in_exact_duplicate  excess
0  ID presente   500                        0       0
1   ID ausente   367                      230     132
````

**Saída 4 · In [3]**


````text
DUP_SUMMARY_JSON [{"group":"ID presente","rows":500,"rows_in_exact_duplicate":0,"excess":0},{"group":"ID ausente","rows":367,"rows_in_exact_duplicate":230,"excess":132}]
````

**Saída 5 · In [3]**


````text
   candidate_matches  rows
0                  0    12
1                  1   213
2                  2   131
3                  3     7
4                  6     4
````

**Saída 6 · In [3]**


````text
RAW_MATCHES_JSON [{"candidate_matches":0,"rows":12},{"candidate_matches":1,"rows":213},{"candidate_matches":2,"rows":131},{"candidate_matches":3,"rows":7},{"candidate_matches":6,"rows":4}]
````

**Saída 7 · In [3]**

**B — duplicatas:** 230 linhas em grupos de duplicatas exatas; 132 excedentes. Por ID ausente/presente, consultar a tabela de distribuição. Entre as 367 linhas sem ID, 213 têm uma única correspondência textual usando os atributos disponíveis e 142 múltiplas. Mesmo uma correspondência única por data não permite recuperar ID/conta com segurança.

## C. Validade temporal
Preservar Date original. Sondar seriais de Excel e formatos ISO ou americanos explicitamente (fonte em inglês dos EUA). Não ajustar automaticamente datas impossíveis, nem reinterpretar dia/mês para forçar conversão. Identificar formatos e ambiguidades, comparar intervalos de registros identificados e sem ID.

#### In [4] · Python


````python
raw=calls["Date"].str.strip()
serial=raw.str.fullmatch(r"[0-9]{5}(?:\.0+)?")
iso=raw.str.fullmatch(r"\d{4}-\d{2}-\d{2}(?:[ T]\d{2}:\d{2}:\d{2}(?:\.\d+)?)?")
us=raw.str.fullmatch(r"\d{1,2}/\d{1,2}/\d{4}(?:[ T]\d{2}:\d{2}:\d{2})?")
dt=pd.Series(pd.NaT,index=calls.index,dtype="datetime64[ns]")
dt.loc[serial]=pd.to_datetime(pd.to_numeric(raw.loc[serial]),unit="D",origin="1899-12-30",errors="coerce").astype("datetime64[ns]")
dt.loc[iso]=pd.to_datetime(raw.loc[iso],format="ISO8601",errors="coerce").astype("datetime64[ns]")
# Accepted syntax: month/day/year, optional HH:MM:SS.
us_date=raw.loc[us].str.split().str[0].str.split("T").str[0]
dt.loc[us]=pd.to_datetime(us_date,format="%m/%d/%Y",errors="coerce").astype("datetime64[ns]")
parts=raw.str.extract(r"^(\d{1,2})/(\d{1,2})/(\d{4})")
ambiguous=us & pd.to_numeric(parts[0],errors="coerce").between(1,12) & pd.to_numeric(parts[1],errors="coerce").between(1,12) & parts[0].ne(parts[1])
invalid=~flags.Date & dt.isna()
format_counts=pd.DataFrame({"format":["Excel serial","ISO","US slash","Other nonblank","Blank"],"rows":[int(serial.sum()),int(iso.sum()),int(us.sum()),int((~(serial|iso|us|flags.Date)).sum()),int(flags.Date.sum())]})
display(format_counts)
display(calls.loc[invalid,["source_row","Unique ID","Account","Owner","Date"]])
temporal=[]
for label,mask in [("ID presente",~flags["Unique ID"]),("ID ausente",flags["Unique ID"])]:
    d=dt[mask].dropna()
    temporal.append({"group":label,"rows":int(mask.sum()),"valid_date":len(d),"invalid_nonblank":int((mask&invalid).sum()),"ambiguous_slash_format":int((mask&ambiguous).sum()),"min":str(d.min().date()) if len(d) else None,"max":str(d.max().date()) if len(d) else None})
temporal=pd.DataFrame(temporal)
display(temporal)
print("DATE_SUMMARY_JSON",temporal.to_json(orient="records"))
print("INVALID_DATE_JSON",calls.loc[invalid,["source_row","Unique ID","Date"]].to_json(orient="records"))
note(f"**C — datas:** {int(dt.notna().sum())} datas convertidas com formatos explícitos; {int(invalid.sum())} não vazias não convertíveis; {int(ambiguous.sum())} datas com mês/dia potencialmente ambíguos. Formato US é premissa; não corrigir datas impossíveis. Consultar a distribuição por presença de ID.")
````

**Saída 1 · In [4]**


````text
           format  rows
0    Excel serial     0
1             ISO   863
2        US slash     4
3  Other nonblank     0
4           Blank     0
````

**Saída 2 · In [4]**


````text
     source_row Unique ID                   Account        Owner        Date
293         295       294  MonsoonCart Technologies  Avery Allen  09/31/2026
549         551                                                   09/31/2026
852         854                                                   09/31/2026
864         866                                                   09/31/2026
````

**Saída 3 · In [4]**


````text
         group  rows  valid_date  invalid_nonblank  ambiguous_slash_format  \
0  ID presente   500         499                 1                       0   
1   ID ausente   367         364                 3                       0   

          min         max  
0  2025-12-01  2026-11-30  
1  2025-12-01  2026-11-30
````

**Saída 4 · In [4]**


````text
DATE_SUMMARY_JSON [{"group":"ID presente","rows":500,"valid_date":499,"invalid_nonblank":1,"ambiguous_slash_format":0,"min":"2025-12-01","max":"2026-11-30"},{"group":"ID ausente","rows":367,"valid_date":364,"invalid_nonblank":3,"ambiguous_slash_format":0,"min":"2025-12-01","max":"2026-11-30"}]
INVALID_DATE_JSON [{"source_row":295,"Unique ID":"294","Date":"09\/31\/2026"},{"source_row":551,"Unique ID":"","Date":"09\/31\/2026"},{"source_row":854,"Unique ID":"","Date":"09\/31\/2026"},{"source_row":866,"Unique ID":"","Date":"09\/31\/2026"}]
````

**Saída 5 · In [4]**

**C — datas:** 863 datas convertidas com formatos explícitos; 4 não vazias não convertíveis; 0 datas com mês/dia potencialmente ambíguos. Formato US é premissa; não corrigir datas impossíveis. Consultar a distribuição por presença de ID.

#### In [5] · Python


````python
import matplotlib.pyplot as plt
valid_dates=pd.DataFrame({"month":dt.dt.to_period("M").astype(str),"id_group":flags["Unique ID"].map({True:"Sem ID",False:"Com ID"})}).loc[dt.notna()]
monthly=pd.crosstab(valid_dates.month,valid_dates.id_group)
display(monthly)
ax=monthly.plot.bar(stacked=True,figsize=(11,4.2),color={"Com ID":"#648fbc","Sem ID":"#d97706"},title="Registros por mês e presença de ID | somente datas convertíveis")
ax.set_xlabel("Mês da chamada")
ax.set_ylabel("Linhas brutas")
plt.tight_layout()
plt.show()
note("**Leitura:** a distribuição temporal compara cobertura dos registros com e sem ID. Não representa volume certificado de chamadas; concentração ou lacunas podem refletir o processo de exportação.")
````

**Saída 1 · In [5]**


````text
id_group  Com ID  Sem ID
month                   
2025-12       42      27
2026-01       42      34
2026-02       43      30
2026-03       43      31
2026-04       48      37
2026-05       40      29
2026-06       36      32
2026-07       42      35
2026-08       44      29
2026-09       36      24
2026-10       44      28
2026-11       39      28
````

**Saída 2 · In [5]**

![Gráfico da célula 5](assets/cell_05_output_02.png)

**Saída 3 · In [5]**

**Leitura:** a distribuição temporal compara cobertura dos registros com e sem ID. Não representa volume certificado de chamadas; concentração ou lacunas podem refletir o processo de exportação.

## D. Integridade referencial e elegibilidade
Uma chamada para o tracker deve possuir uma conta que corresponda a Opportunity Data, um identificador não vazio e sem conflito, data válida e dentro da janela. Owner não é obrigatório para volume por conta (é obrigatório para atribuição por responsável). Não presumir que linha sem ID é chamada inexistente. Comparar cenário estrito com alternativa de contar linhas com conta e data, caso haja registros sem ID recuperáveis. Data de corte diagnóstica: maior data válida observada. Janela: (corte − N meses, corte], início exclusivo, fim inclusivo.

#### In [6] · Python


````python
links=query("""
WITH account_set AS (SELECT DISTINCT "Account" FROM opportunities WHERE trim("Account")<>'')
SELECT
 COUNT(*) FILTER(WHERE trim(c."Account")='') AS missing_account_rows,
 COUNT(*) FILTER(WHERE trim(c."Account")<>'' AND a."Account" IS NULL) AS unmatched_nonblank_rows,
 COUNT(*) FILTER(WHERE a."Account" IS NOT NULL) AS matched_rows,
 COUNT(DISTINCT c."Account") FILTER(WHERE a."Account" IS NOT NULL) AS matched_accounts
FROM calls c LEFT JOIN account_set a ON c."Account"=a."Account"
""")
account_set=set(opp.loc[opp["Account"].str.strip().ne(""),"Account"])
account_match=calls["Account"].isin(account_set)
id_unique=(~flags["Unique ID"]) & ~calls["Unique ID"].duplicated(keep=False)
eligible=id_unique & account_match & dt.notna()
owner_eligible=eligible & ~flags.Owner
asof=dt.max().normalize()
assert pd.notna(asof)
windows=[]
for cutoff_label,cutoff in [("Max observed valid date",asof),("Submission date scenario",pd.Timestamp("2026-12-07"))]:
    for months in [6,12]:
        start=cutoff-pd.DateOffset(months=months)
        in_window=dt.gt(start)&dt.le(cutoff+pd.Timedelta(days=1)-pd.Timedelta(nanoseconds=1))
        windows.append({"cutoff_basis":cutoff_label,"start_exclusive":str(start.date()),"end_inclusive":str(cutoff.date()),"months":months,"raw_rows_with_valid_date":int(in_window.sum()),"strict_eligible_calls":int((eligible&in_window).sum()),"strict_eligible_accounts":int(calls.loc[eligible&in_window,"Account"].nunique()),"account_date_rows_without_id_requirement":int((account_match&in_window).sum()),"excluded_missing_account":int((flags.Account&in_window).sum())})
windows=pd.DataFrame(windows)
display(windows)
print("WINDOWS_JSON",windows.to_json(orient="records"))
print("ELIGIBLE",int(eligible.sum()),"OWNER_ELIGIBLE",int(owner_eligible.sum()),"ACCOUNTS",int(calls.loc[eligible,"Account"].nunique()))
note(f"**D — integridade e elegibilidade:** {int(account_match.sum())} linhas vinculáveis a contas; {int(eligible.sum())} elegíveis sob a política estrita de ID único, conta correspondente e data convertível; {int(owner_eligible.sum())} também possuem owner. Data de corte candidata {asof.date()}. A tabela compara janelas diagnósticas, não KPIs finais; datas ambíguas dependem de confirmação da convenção US. Sem conta, não é possível atribuir chamada ao tracker.")
````

**Saída 1 · In [6]**


````text
SQL executado:
WITH account_set AS (SELECT DISTINCT "Account" FROM opportunities WHERE trim("Account")<>'')
SELECT
 COUNT(*) FILTER(WHERE trim(c."Account")='') AS missing_account_rows,
 COUNT(*) FILTER(WHERE trim(c."Account")<>'' AND a."Account" IS NULL) AS unmatched_nonblank_rows,
 COUNT(*) FILTER(WHERE a."Account" IS NOT NULL) AS matched_rows,
 COUNT(DISTINCT c."Account") FILTER(WHERE a."Account" IS NOT NULL) AS matched_accounts
FROM calls c LEFT JOIN account_set a ON c."Account"=a."Account"

Resultado: 1 linha(s)
````

**Saída 2 · In [6]**


````text
   missing_account_rows  unmatched_nonblank_rows  matched_rows  \
0                   367                        0           500   

   matched_accounts  
0                83
````

**Saída 3 · In [6]**


````text
               cutoff_basis start_exclusive end_inclusive  months  \
0   Max observed valid date      2026-05-30    2026-11-30       6   
1   Max observed valid date      2025-11-30    2026-11-30      12   
2  Submission date scenario      2026-06-07    2026-12-07       6   
3  Submission date scenario      2025-12-07    2026-12-07      12   

   raw_rows_with_valid_date  strict_eligible_calls  strict_eligible_accounts  \
0                       420                    242                        79   
1                       863                    499                        83   
2                       399                    233                        79   
3                       850                    489                        83   

   account_date_rows_without_id_requirement  excluded_missing_account  
0                                       242                       178  
1                                       499                       364  
2                                       233                       166  
3                                       489                       361
````

**Saída 4 · In [6]**


````text
WINDOWS_JSON [{"cutoff_basis":"Max observed valid date","start_exclusive":"2026-05-30","end_inclusive":"2026-11-30","months":6,"raw_rows_with_valid_date":420,"strict_eligible_calls":242,"strict_eligible_accounts":79,"account_date_rows_without_id_requirement":242,"excluded_missing_account":178},{"cutoff_basis":"Max observed valid date","start_exclusive":"2025-11-30","end_inclusive":"2026-11-30","months":12,"raw_rows_with_valid_date":863,"strict_eligible_calls":499,"strict_eligible_accounts":83,"account_date_rows_without_id_requirement":499,"excluded_missing_account":364},{"cutoff_basis":"Submission date scenario","start_exclusive":"2026-06-07","end_inclusive":"2026-12-07","months":6,"raw_rows_with_valid_date":399,"strict_eligible_calls":233,"strict_eligible_accounts":79,"account_date_rows_without_id_requirement":233,"excluded_missing_account":166},{"cutoff_basis":"Submission date scenario","start_exclusive":"2025-12-07","end_inclusive":"2026-12-07","months":12,"raw_rows_with_valid_date":850,"strict_eligible_calls":489,"strict_eligible_accounts":83,"account_date_rows_without_id_requirement":489,"excluded_missing_account":361}]
ELIGIBLE 499 OWNER_ELIGIBLE 499 ACCOUNTS 83
````

**Saída 5 · In [6]**

**D — integridade e elegibilidade:** 500 linhas vinculáveis a contas; 499 elegíveis sob a política estrita de ID único, conta correspondente e data convertível; 499 também possuem owner. Data de corte candidata 2026-11-30. A tabela compara janelas diagnósticas, não KPIs finais; datas ambíguas dependem de confirmação da convenção US. Sem conta, não é possível atribuir chamada ao tracker.

## E. Registro e disposição candidata
Flags são independentes e podem se sobrepor. Preservar as 867 linhas na Bronze; futuro tratamento poderá separar registros não atribuíveis e datas inválidas em tabela de exceções. Não inferir ID ou conta apenas pela data; não declarar que duplicatas sem ID representam a mesma chamada. Agregar apenas registros elegíveis por conta antes de juntar ao tracker. Não confundir ausência de chamada observável com ausência de interação comercial.

#### In [7] · Python


````python
audit=pd.DataFrame({"source_row":calls.source_row,"missing_id":flags["Unique ID"],"missing_account":flags.Account,"missing_owner":flags.Owner,"missing_date":flags.Date,"invalid_date":invalid,"ambiguous_date_format":ambiguous,"exact_duplicate_group":dup_all,"matched_account":account_match,"unique_nonblank_id":id_unique,"eligible_account_call_candidate":eligible,"eligible_owner_candidate":owner_eligible})
assert len(audit)==len(calls) and audit.source_row.is_unique
audit.to_csv(OUT/"DQ_CALL_FLAGS.csv",index=False)
windows.to_csv(OUT/"DQ_CALL_WINDOWS.csv",index=False)
note("**Disposição candidata:** preservar todos os registros brutos. Não contar chamadas sem identidade/conta recuperável no tracker; registrar separadamente a cobertura e os motivos de exclusão. Manter datas brutas e flags; não imputar data. Adotar a maior data observada apenas como premissa candidata, não confirmação externa. Agregar por conta antes do join. Próximo bloco: qualidade temporal das oportunidades; não iniciar Silver.")
con.close()
assert all(hashlib.sha256((BRONZE/name).read_bytes()).hexdigest()==h for name,h in hashes.items())
assert hashlib.sha256(source.read_bytes()).hexdigest()==source_hash
note("Fonte e Bronze preservadas. Nenhuma correção aplicada.")
(OUT/"DQ_CALL_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("CALL QUALITY TESTS COMPLETE")
````

**Saída 1 · In [7]**

**Disposição candidata:** preservar todos os registros brutos. Não contar chamadas sem identidade/conta recuperável no tracker; registrar separadamente a cobertura e os motivos de exclusão. Manter datas brutas e flags; não imputar data. Adotar a maior data observada apenas como premissa candidata, não confirmação externa. Agregar por conta antes do join. Próximo bloco: qualidade temporal das oportunidades; não iniciar Silver.

**Saída 2 · In [7]**

Fonte e Bronze preservadas. Nenhuma correção aplicada.

**Saída 3 · In [7]**


````text
CALL QUALITY TESTS COMPLETE
````

