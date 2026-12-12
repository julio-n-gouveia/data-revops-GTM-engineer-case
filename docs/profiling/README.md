# Data Profiling | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/02_data_profiling.executed.ipynb)

# 02 | Data Profiling — YipitData
**Modo Teacher | Pergunta → método → código → evidência → interpretação → próxima investigação.**

Objetivo: descrever as três fontes de negócio, confrontar o modelo conceitual com a evidência e preparar testes de Data Quality. Não corrigir, deduplicar ou produzir KPIs finais. Templates são referências, não fatos. Toda análise é sobre os registros fornecidos; não representa necessariamente a população de empresas-alvo. Os resultados são descritivos, não causais.

**Leitura:** cada consulta SQL é exibida antes da resposta; células Python e saídas são preservadas. Os resultados também ficam no relatório de leitura `docs/profiling/README.md`.

#### In [1] · Python


````python
from pathlib import Path
import hashlib
import re
import pandas as pd
import numpy as np
import os
import duckdb
import matplotlib.pyplot as plt
pd.set_option('display.max_columns', None)
pd.set_option('display.max_rows', 200)
pd.set_option('display.width', 160)
from IPython.display import display, Markdown

ROOT = next(p for p in [Path.cwd(), *Path.cwd().parents] if (p / "data/bronze/bronze.duckdb").is_file())
BRONZE = ROOT / "data/bronze"
OUT = ROOT / "outputs"
OUT.mkdir(exist_ok=True)
source = next((ROOT / "data/source").glob("*.xlsx"))
source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
assert source_hash == "42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede"
files = {"opportunities": "opportunity_data.csv", "calls": "call_data.csv", "channels": "channel_activity.csv"}
hashes = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in BRONZE.iterdir() if p.is_file()}
tables = {k: pd.read_csv(BRONZE / v, dtype=str, keep_default_na=False, skip_blank_lines=False) for k,v in files.items()}
opp, calls, channels = (tables[k] for k in files)
con = duckdb.connect(str(BRONZE / "bronze.duckdb"), read_only=True)
for k, df in tables.items():
    con.register(k, df)
    sql = f'SELECT COUNT(*) FROM bronze.bronze."{Path(files[k]).stem}"'
    print(sql)
    raw = con.execute(sql).fetchone()[0]
    print(f'  Resultado: {raw} linhas brutas; {len(df)} sem cabeçalho')
    assert raw == len(df) + 1, (k, raw, len(df))
findings = ["# Data Profiling | Resultados executados", "Escopo: linhas de dados das três fontes; sem tratamento persistente e sem KPIs finais."]
def note(text):
    findings.append(text)
    display(Markdown(text))
def query(sql):
    print('SQL executado:\n' + sql.strip() + '\n')
    result = con.execute(sql).df()
    print(f"Resultado: {len(result)} linha(s)")
    display(result)
    return result
def present(series):
    return series.notna() & series.astype("string").str.strip().ne("").fillna(False)
print("Pandas/DuckDB:", pd.__version__, duckdb.__version__)
print("Commit de execução:", os.environ.get("GITHUB_SHA", "local"))
print("SHA256 da fonte:", source_hash)
````

**Saída 1 · In [1]**


````text
SELECT COUNT(*) FROM bronze.bronze."opportunity_data"
  Resultado: 254 linhas brutas; 253 sem cabeçalho
SELECT COUNT(*) FROM bronze.bronze."call_data"
  Resultado: 868 linhas brutas; 867 sem cabeçalho
SELECT COUNT(*) FROM bronze.bronze."channel_activity"
  Resultado: 36 linhas brutas; 35 sem cabeçalho
Pandas/DuckDB: 3.1.2 1.5.6
Commit de execução: 283ef7750f54d976cbe6ffa909ec865981c439be
SHA256 da fonte: 42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede
````

## 1. Structural Profiling — o que existe?
**Perguntas:** quantas linhas e colunas? Quais campos, tipos físicos e semânticos? Qual o grão declarado? Qual o volume em memória?

O dtype físico é texto por escolha da Bronze. O tipo semântico é o significado do campo; inferência e conversões aqui são apenas sondagens. O grão observado depende de validar chaves, não apenas ler cabeçalhos.

#### In [2] · Python


````python
inventory = pd.DataFrame([{"table": k, "rows": len(df), "columns": len(df.columns), "cells": df.size, "memory_bytes": df.memory_usage(deep=True).sum()} for k,df in tables.items()])
display(inventory)
sem = {
    "opportunities": {"Account":"account label", "Est. Annual Deal Value":"monetary measure", "Consolidated Owner":"reporting owner", "Partnerships Owner":"partnership owner", "Data Strategy Owner":"data strategy owner", "Opportunity ID":"identifier", "Opportunity Stage":"stage", "Data Category":"category", "Term Start":"contract start date", "Term End":"contract end date", "Team Name":"team", "Partner Status":"account relationship status", "Integration Model":"delivery method", "Evaluation End Date":"evaluation end date", "Opportunity Type":"new/expansion", "Loss Reason":"loss reason", "Source Channel":"source channel"},
    "calls": {"Unique ID":"call identifier", "Account":"account label", "Owner":"call owner", "Date":"call date"},
    "channels": {"Source Channel":"source channel", "Quarter":"quarter", "Outreach Volume":"count", "Meetings Held":"count"}
}
for k,df in tables.items():
    assert set(df.columns) == set(sem[k]), (k, list(df.columns))
dictionary = pd.DataFrame([{"table":k,"field":c,"dtype":str(df[c].dtype),"semantic_type":sem[k][c],"nonblank_distinct":df.loc[present(df[c]),c].nunique()} for k,df in tables.items() for c in df.columns])
display(dictionary)
note("### Evidência estrutural\n" + "; ".join(f"{r.table}: {r.rows} linhas × {r.columns} campos" for r in inventory.itertuples()) + ". Os campos correspondem ao dicionário do enunciado; a unicidade e validade ainda precisam ser avaliadas. Não existe coluna explícita de criação da oportunidade ou histórico de mudanças de etapa; velocidade de progressão não é diretamente observável. Não há porte ou setor da empresa como atributos explícitos.")
````

**Saída 1 · In [2]**


````text
           table  rows  columns  cells  memory_bytes
0  opportunities   253       17   4301         97822
1          calls   867        4   3468         61771
2       channels    35        4    140          2156
````

**Saída 2 · In [2]**


````text
            table                   field dtype                semantic_type  nonblank_distinct
0   opportunities                 Account   str                account label                 83
1   opportunities  Est. Annual Deal Value   str             monetary measure                 72
2   opportunities      Consolidated Owner   str              reporting owner                 15
3   opportunities      Partnerships Owner   str            partnership owner                  7
4   opportunities     Data Strategy Owner   str          data strategy owner                 22
5   opportunities          Opportunity ID   str                   identifier                160
6   opportunities       Opportunity Stage   str                        stage                  3
7   opportunities           Data Category   str                     category                 19
8   opportunities              Term Start   str          contract start date                 80
9   opportunities                Term End   str            contract end date                 34
10  opportunities               Team Name   str                         team                  5
11  opportunities          Partner Status   str  account relationship status                  2
12  opportunities       Integration Model   str              delivery method                  3
13  opportunities     Evaluation End Date   str          evaluation end date                 59
14  opportunities        Opportunity Type   str                new/expansion                  2
15  opportunities             Loss Reason   str                  loss reason                 15
16  opportunities          Source Channel   str               source channel                  7
17          calls               Unique ID   str              call identifier                500
18          calls                 Account   str                account label                 83
19          calls                   Owner   str                   call owner                 14
20          calls                    Date   str                    call date                362
21       channels          Source Channel   str               source channel                  7
22       channels                 Quarter   str                      quarter                  5
23       channels         Outreach Volume   str                        count                 27
24       channels           Meetings Held   str                        count                 17
````

**Saída 3 · In [2]**

### Evidência estrutural
opportunities: 253 linhas × 17 campos; calls: 867 linhas × 4 campos; channels: 35 linhas × 4 campos. Os campos correspondem ao dicionário do enunciado; a unicidade e validade ainda precisam ser avaliadas. Não existe coluna explícita de criação da oportunidade ou histórico de mudanças de etapa; velocidade de progressão não é diretamente observável. Não há porte ou setor da empresa como atributos explícitos.

## 2. Completeness Profiling — o que está preenchido?
**Pergunta:** onde temos ausência física, string vazia, espaços ou possíveis sentinelas? Qual a diferença entre ausência e valor válido?

O percentual de preenchimento usa o total de linhas de cada tabela como denominador. Candidatos a sentinelas (NA, unknown etc.) não serão recodificados. Para Loss Reason, estratificar por estágio ajuda a distinguir um campo condicional de uma possível lacuna.

#### In [3] · Python


````python
rows = []
for k,df in tables.items():
    for c in df.columns:
        s = df[c].astype("string")
        empty = s.eq("").fillna(False)
        whitespace = s.str.strip().eq("").fillna(False) & ~empty
        candidates = s.str.strip().str.casefold().isin(["na","n/a","null","none","unknown","-"])
        rows.append({"table":k,"field":c,"physical_null":int(s.isna().sum()),"empty":int(empty.sum()),"whitespace":int(whitespace.sum()),"sentinel_candidate":int(candidates.sum()),"filled_pct":round(100*present(s).mean(),2)})
completeness = pd.DataFrame(rows).sort_values(["table","filled_pct"])
display(completeness)
for k in tables:
    z = completeness[completeness.table.eq(k)].sort_values("filled_pct")
    ax = z.plot.barh(x="field",y="filled_pct",legend=False,figsize=(8,max(2.5,len(z)*.30)),title=f"{k} | preenchimento (% das linhas)")
    ax.set_xlim(0,100)
    plt.tight_layout()
    plt.show()
loss = opp.assign(loss_filled=present(opp["Loss Reason"])).groupby("Opportunity Stage",dropna=False).loss_filled.agg(["size","sum"])
display(loss)
low = completeness[completeness.filled_pct.lt(100)]
note("### Evidência de completude\n" + (", ".join(f"{r.table}.{r.field}: {r.filled_pct:.2f}% preenchido" for r in low.itertuples()) if len(low) else "Todos os campos estão preenchidos.") + ". Ausências podem ser válidas conforme estágio ou contrato. A tabela de Loss Reason por estágio é evidência para os testes condicionais de Data Quality, não uma ordem de preenchimento.")
````

**Saída 1 · In [3]**


````text
            table                   field  physical_null  empty  whitespace  sentinel_candidate  filled_pct
17          calls               Unique ID              0    367           0                   0       57.67
18          calls                 Account              0    367           0                   0       57.67
19          calls                   Owner              0    367           0                   0       57.67
20          calls                    Date              0      0           0                   0      100.00
21       channels          Source Channel              0      0           0                   0      100.00
22       channels                 Quarter              0      0           0                   0      100.00
23       channels         Outreach Volume              0      0           0                   0      100.00
24       channels           Meetings Held              0      0           0                   0      100.00
9   opportunities                Term End              0    177           0                   0       30.04
15  opportunities             Loss Reason              0     61           0                   0       75.89
13  opportunities     Evaluation End Date              0     38           0                   0       84.98
3   opportunities      Partnerships Owner              0     21           0                   0       91.70
4   opportunities     Data Strategy Owner              0     15           0                   0       94.07
0   opportunities                 Account              0      0           0                   0      100.00
1   opportunities  Est. Annual Deal Value              0      0           0                   0      100.00
2   opportunities      Consolidated Owner              0      0           0                   0      100.00
5   opportunities          Opportunity ID              0      0           0                   0      100.00
6   opportunities       Opportunity Stage              0      0           0                   0      100.00
7   opportunities           Data Category              0      0           0                   0      100.00
8   opportunities              Term Start              0      0           0                   0      100.00
10  opportunities               Team Name              0      0           0                   0      100.00
11  opportunities          Partner Status              0      0           0                   0      100.00
12  opportunities       Integration Model              0      0           0                   0      100.00
14  opportunities        Opportunity Type              0      0           0                   0      100.00
16  opportunities          Source Channel              0      0           0                   0      100.00
````

**Saída 2 · In [3]**

![Gráfico da célula 3](assets/cell_03_output_02.png)

**Saída 3 · In [3]**

![Gráfico da célula 3](assets/cell_03_output_03.png)

**Saída 4 · In [3]**

![Gráfico da célula 3](assets/cell_03_output_04.png)

**Saída 5 · In [3]**


````text
                   size  sum
Opportunity Stage           
Closed Lost         192  192
Closed Won           43    0
Data Evaluation      18    0
````

**Saída 6 · In [3]**

### Evidência de completude
calls.Unique ID: 57.67% preenchido, calls.Account: 57.67% preenchido, calls.Owner: 57.67% preenchido, opportunities.Term End: 30.04% preenchido, opportunities.Loss Reason: 75.89% preenchido, opportunities.Evaluation End Date: 84.98% preenchido, opportunities.Partnerships Owner: 91.70% preenchido, opportunities.Data Strategy Owner: 94.07% preenchido. Ausências podem ser válidas conforme estágio ou contrato. A tabela de Loss Reason por estágio é evidência para os testes condicionais de Data Quality, não uma ordem de preenchimento.

## 3. Cardinality & Uniqueness — o que uma linha representa?
**Hipótese:** Opportunity ID pode repetir por categoria; o mesmo ID não pode representar contas diferentes. Um ID de chamada deve identificar uma chamada; canal e trimestre são chave candidata de Channel Activity.

COUNT DISTINCT conta entidades, não linhas. Para chaves compostas, groupby/SQL conta combinações completas. Se um ID tem várias categorias, a repetição pode ser legítima. Chaves em conflito são investigadas, não removidas.

### 3.1. Chaves candidatas e duplicatas
Investigar as combinações preenchidas, sem tratar duplicatas.

#### In [4] · Python


````python
keys = {"opportunities":[["Opportunity ID"],["Opportunity ID","Data Category"],["Account","Opportunity ID","Data Category"]],"calls":[["Unique ID"]],"channels":[["Source Channel","Quarter"]]}
key_rows=[]
for k, sets in keys.items():
    df = tables[k]
    for cols in sets:
        valid = df.loc[pd.concat([present(df[c]) for c in cols],axis=1).all(axis=1), cols]
        sizes = valid.groupby(cols,dropna=False).size()
        key_rows.append({"table":k,"candidate":" + ".join(cols),"valid_rows":len(valid),"distinct_keys":len(sizes),"missing_key_rows":len(df)-len(valid),"repeated_keys":int(sizes.gt(1).sum()),"rows_in_repeated_keys":int(sizes[sizes.gt(1)].sum()),"excess_rows":int((sizes-1).sum()),"max_rows_per_key":int(sizes.max()) if len(sizes) else 0})
key_profile=pd.DataFrame(key_rows)
display(key_profile)
exact=pd.DataFrame([{"table":k,"rows_in_exact_duplicates":int(df.duplicated(keep=False).sum()),"excess_exact_duplicates":int(df.duplicated().sum())} for k,df in tables.items()])
display(exact)
````

**Saída 1 · In [4]**


````text
           table                                 candidate  valid_rows  distinct_keys  missing_key_rows  repeated_keys  rows_in_repeated_keys  excess_rows  \
0  opportunities                            Opportunity ID         253            160                 0             34                    127           93   
1  opportunities            Opportunity ID + Data Category         253            246                 0              7                     14            7   
2  opportunities  Account + Opportunity ID + Data Category         253            246                 0              7                     14            7   
3          calls                                 Unique ID         500            500               367              0                      0            0   
4       channels                  Source Channel + Quarter          35             35                 0              0                      0            0   

   max_rows_per_key  
0                 9  
1                 2  
2                 2  
3                 1  
4                 1
````

**Saída 2 · In [4]**


````text
           table  rows_in_exact_duplicates  excess_exact_duplicates
0  opportunities                         0                        0
1          calls                       230                      132
2       channels                         0                        0
````

### 3.2. SQL: granularidade de Opportunity ID
`GROUP BY` produz uma linha por ID; `COUNT(DISTINCT ...)` mede as variações dos atributos por ID. O resultado completo tem uma linha por ID.

#### In [5] · Python


````python
id_profile = query("""
SELECT "Opportunity ID" AS opportunity_id, count(*) AS row_count,
       count(DISTINCT NULLIF(trim("Account"), '')) AS accounts,
       count(DISTINCT NULLIF(trim("Data Category"), '')) AS categories,
       count(DISTINCT NULLIF(trim("Opportunity Stage"), '')) AS stages,
       count(DISTINCT NULLIF(trim("Est. Annual Deal Value"), '')) AS value_variants
FROM opportunities WHERE trim("Opportunity ID") <> ''
GROUP BY 1
ORDER BY row_count DESC, opportunity_id
""")
````

**Saída 1 · In [5]**


````text
SQL executado:
SELECT "Opportunity ID" AS opportunity_id, count(*) AS row_count,
       count(DISTINCT NULLIF(trim("Account"), '')) AS accounts,
       count(DISTINCT NULLIF(trim("Data Category"), '')) AS categories,
       count(DISTINCT NULLIF(trim("Opportunity Stage"), '')) AS stages,
       count(DISTINCT NULLIF(trim("Est. Annual Deal Value"), '')) AS value_variants
FROM opportunities WHERE trim("Opportunity ID") <> ''
GROUP BY 1
ORDER BY row_count DESC, opportunity_id

Resultado: 160 linha(s)
````

**Saída 2 · In [5]**


````text
          opportunity_id  row_count  accounts  categories  stages  value_variants
0     006EY000002eqKxYAI          9         1           5       1               1
1     006EY000002qcKoYAI          8         1           8       1               1
2     006EY000002UZKXYA4          5         1           5       1               1
3     006EY000002Yng7YAC          5         1           5       1               1
4     006EY000002agGOYAY          5         1           4       1               1
5     006EY000002bnFZYAY          5         1           5       1               1
6     006EY000002edFCYAY          5         1           5       1               1
7     006EY000002fO9mYAE          5         1           5       1               1
8     006EY000002fjiLYAQ          5         1           5       1               1
9     006EY000002gUNhYAM          5         1           5       1               1
10    006EY000002plEpYAI          5         1           5       1               1
11    006EY000002Y9qCYAS          4         1           4       1               1
12    006EY000002ZBQ2YAO          4         1           4       1               1
13    006EY000002eQ34YAE          4         1           4       1               1
14    006EY000002eZt2YAE          4         1           4       1               1
15    006EY000002eqLkYAI          4         1           4       1               1
16    006EY000002fni4YAA          4         1           4       1               1
17    006EY000002gcRiYAI          4         1           4       1               1
18    006EY000002pjTWYAY          4         1           4       1               1
19    006EY000002YoB4YAK          3         1           3       1               1
20    006EY000002e3y7YAA          3         1           3       1               1
21    006EY000002eVXLYA2          3         1           3       1               1
22    006EY000002ZCxOYAW          2         1           2       1               1
23    006EY000002dMpiYAE          2         1           2       1               1
24    006EY000002do9DYAQ          2         1           2       1               1
25    006EY000002e3fwYAA          2         1           2       1               1
26    006EY000002fCDRYA2          2         1           2       2               1
27    006EY000002hR5AYAU          2         1           2       1               1
28    006EY000002j59qYAA          2         1           2       1               1
29    006EY000002l1FdYAI          2         1           1       2               1
30    006EY000002ojDcYAI          2         1           2       2               1
31    006EY000002qNA4YAM          2         1           2       1               1
32    006EY0000033Rz3YAE          2         1           1       2               1
33    006EY0000037UbQYAU          2         1           2       2               1
34    006EY000002UZKXYAL          1         1           1       1               1
35    006EY000002XybjYAC          1         1           1       1               1
36    006EY000002XyoaYAC          1         1           1       1               1
37    006EY000002Y9qCYAG          1         1           1       1               1
38    006EY000002Y9qCYAP          1         1           1       1               1
39    006EY000002YVSRYA4          1         1           1       1               1
40    006EY000002Yng7YA9          1         1           1       1               1
41    006EY000002YrqXYAS          1         1           1       1               1
42    006EY000002Yy5bYAC          1         1           1       1               1
43    006EY000002Z2O1YAK          1         1           1       1               1
44    006EY000002ZBQ2YAI          1         1           1       1               1
45    006EY000002ZCxOYAT          1         1           1       1               1
46    006EY000002ZeV2YAK          1         1           1       1               1
47    006EY000002ZeV2YAZ          1         1           1       1               1
48    006EY000002Zh2OYAS          1         1           1       1               1
49    006EY000002ZhkeYAC          1         1           1       1               1
50    006EY000002ZhomYAC          1         1           1       1               1
51    006EY000002aRBVYA2          1         1           1       1               1
52    006EY000002agGOYA9          1         1           1       1               1
53    006EY000002b95bYAA          1         1           1       1               1
54    006EY000002b95bYAZ          1         1           1       1               1
55    006EY000002bFzkYAE          1         1           1       1               1
56    006EY000002bnFZYAG          1         1           1       1               1
57    006EY000002dMpiYAT          1         1           1       1               1
58    006EY000002do9DYAI          1         1           1       1               1
59    006EY000002e1uuYAA          1         1           1       1               1
60    006EY000002e2i8YAA          1         1           1       1               1
61    006EY000002e3fwYAT          1         1           1       1               1
62    006EY000002e3y7YAZ          1         1           1       1               1
63    006EY000002e5cOYAQ          1         1           1       1               1
64    006EY000002e8hgYAA          1         1           1       1               1
65    006EY000002e8hgYAU          1         1           1       1               1
66    006EY000002eQ34YAP          1         1           1       1               1
67    006EY000002eTdLYA9          1         1           1       1               1
68    006EY000002eTdLYAU          1         1           1       1               1
69    006EY000002eUMOYA2          1         1           1       1               1
70    006EY000002eVXLYA9          1         1           1       1               1
71    006EY000002eVhwYAE          1         1           1       1               1
72    006EY000002eZt2YAG          1         1           1       1               1
73    006EY000002ecLVYAY          1         1           1       1               1
74    006EY000002ecLVYQW          1         1           1       1               1
75    006EY000002epKuYAI          1         1           1       1               1
76    006EY000002eqKxYAZ          1         1           1       1               1
77    006EY000002eqLkYA9          1         1           1       1               1
78    006EY000002f3bEYAQ          1         1           1       1               1
79    006EY000002fBZQYA2          1         1           1       1               1
80    006EY000002fNvqYAE          1         1           1       1               1
81    006EY000002fO9mYAT          1         1           1       1               1
82    006EY000002fjiLYAZ          1         1           1       1               1
83    006EY000002fni4YAO          1         1           1       1               1
84    006EY000002g2EbYAI          1         1           1       1               1
85    006EY000002g2FyYAI          1         1           1       1               1
86    006EY000002g3TfYAI          1         1           1       1               1
87    006EY000002gBCfYAM          1         1           1       1               1
88    006EY000002gBhVYAU          1         1           1       1               1
89    006EY000002gTitYAE          1         1           1       1               1
90    006EY000002gUNhYAG          1         1           1       1               1
91    006EY000002gaQQYAY          1         1           1       1               1
92    006EY000002gcRiYAG          1         1           1       1               1
93    006EY000002hj0MYAQ          1         1           1       1               1
94    006EY000002hzfmYAA          1         1           1       1               1
95    006EY000002hzfmYAG          1         1           1       1               1
96    006EY000002i74oYAA          1         1           1       1               1
97    006EY000002ifk0YAA          1         1           1       1               1
98    006EY000002j4eXYAQ          1         1           1       1               1
99    006EY000002j59qYAT          1         1           1       1               1
100   006EY000002jicNYAQ          1         1           1       1               1
101   006EY000002lLd2YAE          1         1           1       1               1
102   006EY000002mldoYAA          1         1           1       1               1
103   006EY000002mmUQYAY          1         1           1       1               1
104   006EY000002nomaYAA          1         1           1       1               1
105   006EY000002oN8HYAU          1         1           1       1               1
106   006EY000002oUEKYA2          1         1           1       1               1
107   006EY000002pPYXYA2          1         1           1       1               1
108   006EY000002pjc9YAA          1         1           1       1               1
109   006EY000002pjcxYAA          1         1           1       1               1
110   006EY000002psDYYAY          1         1           1       1               1
111   006EY000002q16nYAA          1         1           1       1               1
112   006EY000002qJn5YAE          1         1           1       1               1
113   006EY000002qNZAYA2          1         1           1       1               1
114   006EY000002qNc9YAE          1         1           1       1               1
115   006EY000002qOCVYA2          1         1           1       1               1
116   006EY000002qSjDYAU          1         1           1       1               1
117   006EY000002qW2pYAE          1         1           1       1               1
118   006EY000002qbJEYAY          1         1           1       1               1
119   006EY000002qtXuYAI          1         1           1       1               1
120   006EY000002qu5LYAQ          1         1           1       1               1
121   006EY000002qwPOYAY          1         1           1       1               1
122   006EY000002qxVsYAI          1         1           1       1               1
123   006EY000002qxVsYAT          1         1           1       1               1
124   006EY000002rYLFYA2          1         1           1       1               1
125   006EY000002ra1GYAQ          1         1           1       1               1
126   006EY000002rtOcYAI          1         1           1       1               1
127   006EY000002sO8ZYAU          1         1           1       1               1
128   006EY000002sOiPYAU          1         1           1       1               1
129   006EY000002sPqXYAU          1         1           1       1               1
130   006EY000002siU9YAI          1         1           1       1               1
131   006EY000002sjcuYAA          1         1           1       1               1
132   006EY000002sqWgYAI          1         1           1       1               1
133   006EY000002te8LYAQ          1         1           1       1               1
134   006EY000002u2iwYAA          1         1           1       1               1
135   006EY000002uCcsYAE          1         1           1       1               1
136   006EY000002uKG6YAM          1         1           1       1               1
137   006EY000002v528YAA          1         1           1       1               1
138   006EY000002wtpnYAA          1         1           1       1               1
139   006EY000002wy1qYAA          1         1           1       1               1
140   006EY000002xEDOYA2          1         1           1       1               1
141   006EY000002xuhsYAA          1         1           1       1               1
142   006EY000002y5hzYAA          1         1           1       1               1
143   006EY000002y6HvYAI          1         1           1       1               1
144   006EY000002yE1mYAE          1         1           1       1               1
145   006EY000002zRtZYAU          1         1           1       1               1
146   006EY000002zRtZYAY          1         1           1       1               1
147   006EY0000030KWeYAM          1         1           1       1               1
148   006EY0000031CGQYA2          1         1           1       1               1
149   006EY00000326RGYAY          1         1           1       1               1
150   006EY00000331XhYAI          1         1           1       1               1
151   006EY0000033RiQYAU          1         1           1       1               1
152   006EY0000037lUiYAI          1         1           1       1               1
153   006EY0000037lUiYAZ          1         1           1       1               1
154   006EY00000383BzYAI          1         1           1       1               1
155   006EY0000039C53YAE          1         1           1       1               1
156   006EY000003DhdoYAC          1         1           1       1               1
157   006EY000003FuwBYAS          1         1           1       1               1
158   006PL000005Kid7YAC          1         1           1       1               1
159  9006EY000002qcKoYAI          1         1           1       1               1
````

### 3.3. Resumo e IDs com conflitos
A tabela filtrada identifica os registros a investigar em Quality.

#### In [6] · Python


````python
id_summary = {"distinct_ids":len(id_profile),"multirow_ids":int(id_profile.row_count.gt(1).sum()),"multicategory_ids":int(id_profile.categories.gt(1).sum()),"cross_account_ids":int(id_profile.accounts.gt(1).sum()),"multistage_ids":int(id_profile.stages.gt(1).sum()),"ids_with_multiple_values":int(id_profile.value_variants.gt(1).sum())}
display(id_summary)
display(id_profile.loc[id_profile.accounts.gt(1) | id_profile.stages.gt(1) | id_profile.value_variants.gt(1)])
````

**Saída 1 · In [6]**


````text
{'distinct_ids': 160,
 'multirow_ids': 34,
 'multicategory_ids': 32,
 'cross_account_ids': 0,
 'multistage_ids': 5,
 'ids_with_multiple_values': 0}
````

**Saída 2 · In [6]**


````text
        opportunity_id  row_count  accounts  categories  stages  value_variants
26  006EY000002fCDRYA2          2         1           2       2               1
29  006EY000002l1FdYAI          2         1           1       2               1
30  006EY000002ojDcYAI          2         1           2       2               1
32  006EY0000033Rz3YAE          2         1           1       2               1
33  006EY0000037UbQYAU          2         1           2       2               1
````

### 3.4. SQL: oportunidades por conta
Contar IDs distintos em cada conta para não confundir linhas de categoria com negócios.

#### In [7] · Python


````python
per_account = query('SELECT "Account", count(*) AS source_rows, count(DISTINCT NULLIF(trim("Opportunity ID"), \'\')) AS opportunities FROM opportunities WHERE trim("Account") <> \'\' GROUP BY 1 ORDER BY opportunities DESC, "Account"')
display(per_account.opportunities.describe())
````

**Saída 1 · In [7]**


````text
SQL executado:
SELECT "Account", count(*) AS source_rows, count(DISTINCT NULLIF(trim("Opportunity ID"), '')) AS opportunities FROM opportunities WHERE trim("Account") <> '' GROUP BY 1 ORDER BY opportunities DESC, "Account"

Resultado: 83 linha(s)
````

**Saída 2 · In [7]**


````text
                      Account  source_rows  opportunities
0           Covalent Insights           10              5
1         ArtisanCart Systems           15              4
2      CoreSpend Technologies            5              4
3           DataHarvest Group            4              4
4          NimbusOps Software            6              4
5        ServerSage Analytics            7              4
6     ShopStream Technologies            7              4
7          StaySignal Systems            8              4
8         SwipeWorks Payments           11              4
9            TableTap Systems            4              4
10         BlueStack Software            7              3
11            CloudTally Labs            7              3
12        Panorama Data Group            3              3
13        Parcelmint Commerce            3              3
14    SpendScope Technologies            3              3
15        StackAudit Software            7              3
16        StoreCraft Software            3              3
17         TallyStack Systems            4              3
18         TripLedger Systems            6              3
19           Vectorpath Group            7              3
20          VoyageIQ Software            4              3
21     AndesCart Technologies            2              2
22       CapacityHub Software            2              2
23         Cartwheel Commerce            2              2
24            Checkout Harbor            3              2
25   CloudLedger Technologies            2              2
26        CourierDish Systems            6              2
27           DashKitchen Labs            5              2
28       FareHarbor Analytics            3              2
29      Halcyon Commerce Tech            2              2
30       InfraSpend Analytics            2              2
31        InstallMint Lending            5              2
32         MealRoute Software            4              2
33          Measurelane Group            2              2
34        MeterPoint Software            2              2
35          OrderLoop Systems            5              2
36              PayLater Labs            5              2
37   PlateRunner Technologies            2              2
38         PlatformPulse Labs            6              2
39      RateCard Technologies            2              2
40   RetailRiver Technologies           10              2
41             Signal Foundry            2              2
42         SpendGrid Software            2              2
43         SplitPay Financial            6              2
44  WorkloadWise Technologies            2              2
45  AisleWorks Retail Systems            1              1
46           ArchipelCommerce            1              1
47         Arclight Analytics            1              1
48          BasketIQ Software            1              1
49         BillPrism Software            1              1
50            Brightmesh Data            1              1
51        Broadside Analytics            1              1
52     Claritas Commerce Data            1              1
53        CloudHarbor Systems            1              1
54        CloudQuanta Systems            1              1
55         Crosspoint Signals            1              1
56         Datagrove Holdings            1              1
57            Fathomline Data            1              1
58    Harborview Technologies            1              1
59         InfraTrack Systems            1              1
60         Insightly Commerce            1              1
61   Keystone Data Collective            1              1
62       Lumenfield Analytics            1              1
63        MakerStall Commerce            1              1
64       MerchantNest Systems            1              1
65   MonsoonCart Technologies            1              1
66          NodeMeter Systems            1              1
67     Northgate Data Systems            1              1
68     OpsLedger Technologies            1              1
69        OptiCloud Analytics            1              1
70    OrderFleet Technologies            1              1
71      PacificBasket Systems            1              1
72         Pinefield Software            1              1
73             Quantale Group            1              1
74     Redline Retail Systems            1              1
75      RoomRate Technologies            1              1
76              Seamline Data            1              1
77            Signalwood Data            1              1
78            StackMeter Labs            1              1
79             SurMarket Data            1              1
80          TrueNorth Signals            1              1
81           UsageIQ Software            1              1
82          Vantiv IT Systems            1              1
````

**Saída 3 · In [7]**


````text
count    83.000000
mean      1.927711
std       1.068200
min       1.000000
25%       1.000000
50%       2.000000
75%       2.500000
max       5.000000
Name: opportunities, dtype: float64
````

#### In [8] · Python


````python
note("### Evidência de granularidade\n" + ", ".join(f"{k}: {v}" for k,v in id_summary.items()) + f". Contas distintas na visão textual original: {len(per_account)}. Repetição legítima por categoria sustenta a hipótese de bridge; IDs multi-conta, conflitos de estágio e valor exigem testes específicos. A contagem de valores distintos usa texto com trim, não equivalência monetária já validada. Não somar valor por linha antes de resolver o grão.")
````

**Saída 1 · In [8]**

### Evidência de granularidade
distinct_ids: 160, multirow_ids: 34, multicategory_ids: 32, cross_account_ids: 0, multistage_ids: 5, ids_with_multiple_values: 0. Contas distintas na visão textual original: 83. Repetição legítima por categoria sustenta a hipótese de bridge; IDs multi-conta, conflitos de estágio e valor exigem testes específicos. A contagem de valores distintos usa texto com trim, não equivalência monetária já validada. Não somar valor por linha antes de resolver o grão.

## 4. Distribution Profiling — o que os padrões nos dizem?
### 4A. Numérico
**Pergunta:** qual é o centro, dispersão, assimetria, concentração e presença de extremos?

- Mediana: valor típico robusto a extremos; média: sensível a contratos grandes.
- Quartis: intervalos que contêm a metade central da distribuição; IQR: Q3 − Q1.
- Desvio padrão: dispersão em torno da média; assimetria positiva sugere cauda à direita; negativa, à esquerda.
- Histograma: forma e concentração; boxplot: mediana, IQR e candidatos a extremos.
- Simetria não prova normalidade; normalidade não é requisito para somar valores. Outlier estatístico não prova erro.
- Aqui os valores de oportunidade estão no grão bruto, não por negócio único. Outreach e meetings estão no grão canal-trimestre. A unidade monetária não é assumida além do valor anual informado.

#### In [9] · Python


````python
measures = [(opp,"opportunities","Est. Annual Deal Value"),(channels,"channels","Outreach Volume"),(channels,"channels","Meetings Held")]
stats=[]
for df, table, field in measures:
    raw = df[field]
    numeric = pd.to_numeric(raw,errors="coerce")
    x = numeric.dropna()
    assert len(x)>0, field
    q1,q3=x.quantile([.25,.75])
    iqr=q3-q1
    low,high=q1-1.5*iqr,q3+1.5*iqr
    flags=(x.lt(low)|x.gt(high))
    skew=float(x.skew()) if len(x)>2 else float("nan")
    record={"table":table,"measure":field,"valid_n":len(x),"nonblank_parse_fail":int((present(raw)&numeric.isna()).sum()),"min":float(x.min()),"q1":float(q1),"median":float(x.median()),"mean":float(x.mean()),"q3":float(q3),"max":float(x.max()),"std":float(x.std()),"skew":skew,"iqr":float(iqr),"iqr_low":float(low),"iqr_high":float(high),"outlier_candidates":int(flags.sum()),"zeros":int(x.eq(0).sum()),"negative":int(x.lt(0).sum())}
    stats.append(record)
    display(pd.DataFrame([record]).round(2))
    plt.figure(figsize=(8,3.6))
    plt.hist(x,bins="auto",edgecolor="white")
    plt.axvline(x.mean(), color="#B45309", linewidth=2, linestyle="--", label=f"Média: {x.mean():,.2f}")
    plt.axvline(x.median(), color="#15803D", linewidth=2, linestyle="-", label=f"Mediana: {x.median():,.2f}")
    plt.title(f"{field} | {table}, n={len(x)} linhas válidas")
    plt.xlabel(field)
    plt.ylabel("Frequência de linhas")
    plt.legend()
    plt.tight_layout()
    plt.show()
    plt.figure(figsize=(8,2.2))
    plt.boxplot(x,orientation="horizontal")
    plt.title(f"{field} | boxplot (registros brutos)")
    plt.tight_layout()
    plt.show()
    shape = "cauda à direita" if skew>.5 else "cauda à esquerda" if skew<-.5 else "assimetria pequena pela regra exploratória |skew|≤0,5"
    center = "a média supera a mediana" if x.mean()>x.median() else "a média fica abaixo da mediana" if x.mean()<x.median() else "média e mediana coincidem"
    note(f"**{field}:** n={len(x)}, média={x.mean():,.2f}, mediana={x.median():,.2f}, assimetria={skew:.2f} ({shape}); {center}. A faixa central Q1–Q3 vai de {q1:,.2f} a {q3:,.2f}; {int(flags.sum())} candidatos pelo IQR e {record['nonblank_parse_fail']} valores não vazios não convertíveis. Isso orienta o exame dos extremos e da representatividade da média. Não prova normalidade, erro ou desempenho comercial; neste grão repetições podem influenciar a distribuição.")
numeric_profile=pd.DataFrame(stats)
````

**Saída 1 · In [9]**


````text
           table                 measure  valid_n  nonblank_parse_fail      min        q1    median       mean        q3        max        std  skew  \
0  opportunities  Est. Annual Deal Value      253                    0  15000.0  100000.0  396667.0  401285.68  680004.0  1188900.0  291411.91  0.34   

        iqr   iqr_low   iqr_high  outlier_candidates  zeros  negative  
0  580004.0 -770006.0  1550010.0                   0      0         0
````

**Saída 2 · In [9]**

![Gráfico da célula 9](assets/cell_09_output_02.png)

**Saída 3 · In [9]**

![Gráfico da célula 9](assets/cell_09_output_03.png)

**Saída 4 · In [9]**

**Est. Annual Deal Value:** n=253, média=401,285.68, mediana=396,667.00, assimetria=0.34 (assimetria pequena pela regra exploratória |skew|≤0,5); a média supera a mediana. A faixa central Q1–Q3 vai de 100,000.00 a 680,004.00; 0 candidatos pelo IQR e 0 valores não vazios não convertíveis. Isso orienta o exame dos extremos e da representatividade da média. Não prova normalidade, erro ou desempenho comercial; neste grão repetições podem influenciar a distribuição.

**Saída 5 · In [9]**


````text
      table          measure  valid_n  nonblank_parse_fail  min   q1  median   mean    q3    max    std  skew   iqr  iqr_low  iqr_high  outlier_candidates  \
0  channels  Outreach Volume       35                    0  0.0  9.0    13.0  86.17  37.5  560.0  166.5  2.14  28.5   -33.75     80.25                   7   

   zeros  negative  
0      1         0
````

**Saída 6 · In [9]**

![Gráfico da célula 9](assets/cell_09_output_06.png)

**Saída 7 · In [9]**

![Gráfico da célula 9](assets/cell_09_output_07.png)

**Saída 8 · In [9]**

**Outreach Volume:** n=35, média=86.17, mediana=13.00, assimetria=2.14 (cauda à direita); a média supera a mediana. A faixa central Q1–Q3 vai de 9.00 a 37.50; 7 candidatos pelo IQR e 0 valores não vazios não convertíveis. Isso orienta o exame dos extremos e da representatividade da média. Não prova normalidade, erro ou desempenho comercial; neste grão repetições podem influenciar a distribuição.

**Saída 9 · In [9]**


````text
      table        measure  valid_n  nonblank_parse_fail  min   q1  median  mean    q3   max   std  skew  iqr  iqr_low  iqr_high  outlier_candidates  zeros  \
0  channels  Meetings Held       35                    0  0.0  5.0     7.0  8.86  11.0  23.0  6.03  1.05  6.0     -4.0      20.0                   2      1   

   negative  
0         0
````

**Saída 10 · In [9]**

![Gráfico da célula 9](assets/cell_09_output_10.png)

**Saída 11 · In [9]**

![Gráfico da célula 9](assets/cell_09_output_11.png)

**Saída 12 · In [9]**

**Meetings Held:** n=35, média=8.86, mediana=7.00, assimetria=1.05 (cauda à direita); a média supera a mediana. A faixa central Q1–Q3 vai de 5.00 a 11.00; 2 candidatos pelo IQR e 0 valores não vazios não convertíveis. Isso orienta o exame dos extremos e da representatividade da média. Não prova normalidade, erro ou desempenho comercial; neste grão repetições podem influenciar a distribuição.

### 4A.1. Outreach Volume em detalhe
Histograma com classes de largura constante (50 atividades), média e mediana na mesma escala. As classes vazias também fazem parte da distribuição; a soma das frequências deve ser igual a 35.

#### In [10] · Python


````python
# Um registro = uma combinação canal-trimestre.
x = pd.to_numeric(channels["Outreach Volume"], errors="raise")
width = 50
edges = np.arange(0, (int(x.max()) // width + 1)*width + 1, width)
counts, edges = np.histogram(x, bins=edges)
assert counts.sum() == len(x)
bins_table = pd.DataFrame({"from_inclusive": edges[:-1], "to_exclusive": edges[1:], "frequency": counts})
display(bins_table)
print("OUTREACH_HISTOGRAM_JSON", bins_table.to_json(orient="records"))
print("OUTREACH_CENTER_JSON", x.agg(["mean","median","min","max"]).to_json())
fig, ax = plt.subplots(figsize=(10,4.4))
ax.hist(x, bins=edges, color="#648fbc", edgecolor="white", alpha=.9)
ax.axvline(x.median(), color="#15803D", linewidth=2.4, label=f"Mediana: {x.median():.0f}")
ax.axvline(x.mean(), color="#B45309", linewidth=2.4, linestyle="--", label=f"Média: {x.mean():.2f}")
ax.set_xticks(edges[::2])
ax.set(xlabel="Outreach por canal-trimestre", ylabel="Frequência (linhas)", title=f"Outreach Volume: distribuição observada | n={len(x)}")
ax.legend()
fig.tight_layout()
fig.savefig(OUT/"outreach_histogram.png",dpi=160,bbox_inches="tight")
plt.show()
note(f"**Leitura:** a mediana de {x.median():.0f} está na região dos valores baixos; a média de {x.mean():.2f} desloca-se para a direita. Os poucos valores altos influenciam a média. A unidade é canal-trimestre, não oportunidade; verificar as diferenças estruturais entre canais antes de interpretar extremos como erros.")
````

**Saída 1 · In [10]**


````text
    from_inclusive  to_exclusive  frequency
0                0            50         27
1               50           100          3
2              100           150          0
3              150           200          0
4              200           250          0
5              250           300          0
6              300           350          0
7              350           400          0
8              400           450          2
9              450           500          1
10             500           550          1
11             550           600          1
````

**Saída 2 · In [10]**


````text
OUTREACH_HISTOGRAM_JSON [{"from_inclusive":0,"to_exclusive":50,"frequency":27},{"from_inclusive":50,"to_exclusive":100,"frequency":3},{"from_inclusive":100,"to_exclusive":150,"frequency":0},{"from_inclusive":150,"to_exclusive":200,"frequency":0},{"from_inclusive":200,"to_exclusive":250,"frequency":0},{"from_inclusive":250,"to_exclusive":300,"frequency":0},{"from_inclusive":300,"to_exclusive":350,"frequency":0},{"from_inclusive":350,"to_exclusive":400,"frequency":0},{"from_inclusive":400,"to_exclusive":450,"frequency":2},{"from_inclusive":450,"to_exclusive":500,"frequency":1},{"from_inclusive":500,"to_exclusive":550,"frequency":1},{"from_inclusive":550,"to_exclusive":600,"frequency":1}]
OUTREACH_CENTER_JSON {"mean":86.1714285714,"median":13.0,"min":0.0,"max":560.0}
````

**Saída 3 · In [10]**

![Gráfico da célula 10](assets/cell_10_output_03.png)

**Saída 4 · In [10]**

**Leitura:** a mediana de 13 está na região dos valores baixos; a média de 86.17 desloca-se para a direita. Os poucos valores altos influenciam a média. A unidade é canal-trimestre, não oportunidade; verificar as diferenças estruturais entre canais antes de interpretar extremos como erros.

### 4B. Categórico
**Pergunta:** quais categorias existem? Quanto da base se concentra nas mais frequentes? Há classes raras ou valores ausentes?

Frequência e participação descrevem composição da amostra, não taxa de conversão. Uma categoria muito frequente pode refletir estratégia histórica, maior oferta de dados ou repetição por oportunidade. Classes raras têm menor suporte para comparações. Variantes de escrita são candidatas a padronização, não correções automáticas.

#### In [11] · Python


````python
cat_fields={"opportunities":["Opportunity Stage","Data Category","Source Channel","Team Name","Partner Status","Integration Model","Opportunity Type","Loss Reason","Consolidated Owner","Partnerships Owner","Data Strategy Owner"],"calls":["Owner"],"channels":["Source Channel","Quarter"]}
cats=[]
for k, fields in cat_fields.items():
    for field in fields:
        raw=tables[k][field]
        counts=raw.where(present(raw),"<MISSING>").value_counts(dropna=False)
        f=counts.rename_axis("value").reset_index(name="rows")
        f["share_pct"]=100*f.rows/len(raw)
        f.insert(0,"field",field)
        f.insert(0,"table",k)
        cats.append(f)
        display(f.round(2))
        valid=f[f.value.ne("<MISSING>")]
        if len(valid):
            top=valid.iloc[0]
            rare=int(valid.rows.le(2).sum())
            note(f"**{k}.{field}:** {len(valid)} categorias preenchidas; maior frequência: {top.value} ({int(top.rows)} linhas, {top.share_pct:.1f}% de todas as linhas); {rare} categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.")
        if field in ["Data Category","Source Channel","Team Name","Loss Reason"] and k=="opportunities":
            fchart=f.head(15).sort_values("rows")
            ax=fchart.plot.barh(x="value",y="rows",legend=False,figsize=(8,max(2.6,len(fchart)*.34)),title=f"{field} | até 15 categorias mais frequentes (linhas brutas)")
            ax.set_xlabel("Linhas")
            plt.tight_layout()
            plt.show()
category_profile=pd.concat(cats,ignore_index=True)
````

**Saída 1 · In [11]**


````text
           table              field            value  rows  share_pct
0  opportunities  Opportunity Stage      Closed Lost   192      75.89
1  opportunities  Opportunity Stage       Closed Won    43      17.00
2  opportunities  Opportunity Stage  Data Evaluation    18       7.11
````

**Saída 2 · In [11]**

**opportunities.Opportunity Stage:** 3 categorias preenchidas; maior frequência: Closed Lost (192 linhas, 75.9% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 3 · In [11]**


````text
            table          field                            value  rows  share_pct
0   opportunities  Data Category      Enterprise Cloud Spend Data    49      19.37
1   opportunities  Data Category      E-commerce Transaction Data    33      13.04
2   opportunities  Data Category            Multi-Dataset Package    32      12.65
3   opportunities  Data Category              Travel Booking Data    29      11.46
4   opportunities  Data Category         Food Delivery Order Data    28      11.07
5   opportunities  Data Category         Payments Processing Data    23       9.09
6   opportunities  Data Category       BNPL Loan Origination Data    18       7.11
7   opportunities  Data Category   Southeast Asia E-commerce Data     9       3.56
8   opportunities  Data Category          Marketplace Seller Data     6       2.37
9   opportunities  Data Category              Restaurant POS Data     4       1.58
10  opportunities  Data Category         Pet Retail Purchase Data     4       1.58
11  opportunities  Data Category            China E-commerce Data     3       1.19
12  opportunities  Data Category            Ridesharing Trip Data     3       1.19
13  opportunities  Data Category          SMB Merchant Sales Data     3       1.19
14  opportunities  Data Category   Latin America Marketplace Data     2       0.79
15  opportunities  Data Category        Short Video Commerce Data     2       0.79
16  opportunities  Data Category      China Retail Logistics Data     2       0.79
17  opportunities  Data Category         Livestream Commerce Data     2       0.79
18  opportunities  Data Category  General Merchandise Retail Data     1       0.40
````

**Saída 4 · In [11]**

**opportunities.Data Category:** 19 categorias preenchidas; maior frequência: Enterprise Cloud Spend Data (49 linhas, 19.4% de todas as linhas); 5 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 5 · In [11]**

![Gráfico da célula 11](assets/cell_11_output_05.png)

**Saída 6 · In [11]**


````text
           table           field                          value  rows  share_pct
0  opportunities  Source Channel                  Cold Outbound   113      44.66
1  opportunities  Source Channel                     Conference    49      19.37
2  opportunities  Source Channel               Referral Partner    30      11.86
3  opportunities  Source Channel          Warm Intro (Internal)    26      10.28
4  opportunities  Source Channel  Warm Intro (Investor Network)    15       5.93
5  opportunities  Source Channel                        Advisor    12       4.74
6  opportunities  Source Channel                 Expert Network     8       3.16
````

**Saída 7 · In [11]**

**opportunities.Source Channel:** 7 categorias preenchidas; maior frequência: Cold Outbound (113 linhas, 44.7% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 8 · In [11]**

![Gráfico da célula 11](assets/cell_11_output_08.png)

**Saída 9 · In [11]**


````text
           table      field          value  rows  share_pct
0  opportunities  Team Name    Gold Golems   195      77.08
1  opportunities  Team Name       The Mavs    26      10.28
2  opportunities  Team Name        Up Only    21       8.30
3  opportunities  Team Name  Market Makers    10       3.95
4  opportunities  Team Name   Deal Dollars     1       0.40
````

**Saída 10 · In [11]**

**opportunities.Team Name:** 5 categorias preenchidas; maior frequência: Gold Golems (195 linhas, 77.1% de todas as linhas); 1 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 11 · In [11]**

![Gráfico da célula 11](assets/cell_11_output_11.png)

**Saída 12 · In [11]**


````text
           table           field           value  rows  share_pct
0  opportunities  Partner Status        Prospect   183      72.33
1  opportunities  Partner Status  Signed Partner    70      27.67
````

**Saída 13 · In [11]**

**opportunities.Partner Status:** 2 categorias preenchidas; maior frequência: Prospect (183 linhas, 72.3% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 14 · In [11]**


````text
           table              field                  value  rows  share_pct
0  opportunities  Integration Model   Aggregated Flat File   202      79.84
1  opportunities  Integration Model  Multi-Dataset License    32      12.65
2  opportunities  Integration Model    Raw Data Feed (API)    19       7.51
````

**Saída 15 · In [11]**

**opportunities.Integration Model:** 3 categorias preenchidas; maior frequência: Aggregated Flat File (202 linhas, 79.8% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 16 · In [11]**


````text
           table             field            value  rows  share_pct
0  opportunities  Opportunity Type  New Partnership   133      52.57
1  opportunities  Opportunity Type        Expansion   120      47.43
````

**Saída 17 · In [11]**

**opportunities.Opportunity Type:** 2 categorias preenchidas; maior frequência: New Partnership (133 linhas, 52.6% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 18 · In [11]**


````text
            table        field                                          value  rows  share_pct
0   opportunities  Loss Reason                                      <MISSING>    61      24.11
1   opportunities  Loss Reason      Bad Fit/Timing - Not a need/Deprioritized    58      22.92
2   opportunities  Loss Reason                              Error / Duplicate    23       9.09
3   opportunities  Loss Reason  Unresponsive - Stopped responding to outreach    21       8.30
4   opportunities  Loss Reason      Bad Fit/Timing - Data not part of process    21       8.30
5   opportunities  Loss Reason              Price/Budget - Budget constraints    19       7.51
6   opportunities  Loss Reason     Price/Budget - Insufficient value for cost    16       6.32
7   opportunities  Loss Reason           Unresponsive - Meeting didn't happen     6       2.37
8   opportunities  Loss Reason       Product - Doesn't answer key question(s)     6       2.37
9   opportunities  Loss Reason                 Product - Insufficient overlap     6       2.37
10  opportunities  Loss Reason              Bad Fit/Timing - Compliance issue     5       1.98
11  opportunities  Loss Reason     Bad Fit/Timing - Engagement model concerns     4       1.58
12  opportunities  Loss Reason                   Product - Short-term focused     3       1.19
13  opportunities  Loss Reason                                  Shutting down     2       0.79
14  opportunities  Loss Reason                             Product - Accuracy     1       0.40
15  opportunities  Loss Reason                     Product - Product Shutdown     1       0.40
````

**Saída 19 · In [11]**

**opportunities.Loss Reason:** 15 categorias preenchidas; maior frequência: Bad Fit/Timing - Not a need/Deprioritized (58 linhas, 22.9% de todas as linhas); 3 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 20 · In [11]**

![Gráfico da célula 11](assets/cell_11_output_20.png)

**Saída 21 · In [11]**


````text
            table               field             value  rows  share_pct
0   opportunities  Consolidated Owner     Sophia Wilson    84      33.20
1   opportunities  Consolidated Owner     Noah Williams    51      20.16
2   opportunities  Consolidated Owner   Benjamin Garcia    33      13.04
3   opportunities  Consolidated Owner   Charlotte Lewis    27      10.67
4   opportunities  Consolidated Owner       James Davis    22       8.70
5   opportunities  Consolidated Owner   Henry Rodriguez    12       4.74
6   opportunities  Consolidated Owner    Matthew Turner     6       2.37
7   opportunities  Consolidated Owner    Mason Thompson     5       1.98
8   opportunities  Consolidated Owner      Lilly Geroge     3       1.19
9   opportunities  Consolidated Owner       Avery Allen     2       0.79
10  opportunities  Consolidated Owner      Amelia White     2       0.79
11  opportunities  Consolidated Owner      Ethan Harris     2       0.79
12  opportunities  Consolidated Owner        Zoe Rivera     2       0.79
13  opportunities  Consolidated Owner  Alexander Walker     1       0.40
14  opportunities  Consolidated Owner     Abigail Adams     1       0.40
````

**Saída 22 · In [11]**

**opportunities.Consolidated Owner:** 15 categorias preenchidas; maior frequência: Sophia Wilson (84 linhas, 33.2% de todas as linhas); 6 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 23 · In [11]**


````text
           table               field            value  rows  share_pct
0  opportunities  Partnerships Owner    Sophia Wilson    84      33.20
1  opportunities  Partnerships Owner    Noah Williams    51      20.16
2  opportunities  Partnerships Owner  Benjamin Garcia    33      13.04
3  opportunities  Partnerships Owner  Charlotte Lewis    27      10.67
4  opportunities  Partnerships Owner      James Davis    22       8.70
5  opportunities  Partnerships Owner        <MISSING>    21       8.30
6  opportunities  Partnerships Owner  Henry Rodriguez    12       4.74
7  opportunities  Partnerships Owner     Lilly Geroge     3       1.19
````

**Saída 24 · In [11]**

**opportunities.Partnerships Owner:** 7 categorias preenchidas; maior frequência: Sophia Wilson (84 linhas, 33.2% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 25 · In [11]**


````text
            table                field             value  rows  share_pct
0   opportunities  Data Strategy Owner     Abigail Adams    60      23.72
1   opportunities  Data Strategy Owner      Ethan Harris    25       9.88
2   opportunities  Data Strategy Owner      Amelia White    24       9.49
3   opportunities  Data Strategy Owner        Harper Lee    20       7.91
4   opportunities  Data Strategy Owner         <MISSING>    15       5.93
5   opportunities  Data Strategy Owner    William Wright    14       5.53
6   opportunities  Data Strategy Owner        Ella Scott    14       5.53
7   opportunities  Data Strategy Owner        Grace King    12       4.74
8   opportunities  Data Strategy Owner    Mason Thompson    11       4.35
9   opportunities  Data Strategy Owner        Lily Green     8       3.16
10  opportunities  Data Strategy Owner     Michael Perez     8       3.16
11  opportunities  Data Strategy Owner       Chloe Baker     8       3.16
12  opportunities  Data Strategy Owner    Matthew Turner     6       2.37
13  opportunities  Data Strategy Owner   Samuel Campbell     5       1.98
14  opportunities  Data Strategy Owner      Jackson Hill     5       1.98
15  opportunities  Data Strategy Owner   Hannah Phillips     5       1.98
16  opportunities  Data Strategy Owner  Alexander Walker     3       1.19
17  opportunities  Data Strategy Owner       Avery Allen     2       0.79
18  opportunities  Data Strategy Owner       Daniel Hall     2       0.79
19  opportunities  Data Strategy Owner      Logan Taylor     2       0.79
20  opportunities  Data Strategy Owner        Zoe Rivera     2       0.79
21  opportunities  Data Strategy Owner       Jacob Young     1       0.40
22  opportunities  Data Strategy Owner  Natalie Mitchell     1       0.40
````

**Saída 26 · In [11]**

**opportunities.Data Strategy Owner:** 22 categorias preenchidas; maior frequência: Abigail Adams (60 linhas, 23.7% de todas as linhas); 6 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 27 · In [11]**


````text
    table  field             value  rows  share_pct
0   calls  Owner         <MISSING>   367      42.33
1   calls  Owner     Sophia Wilson   119      13.73
2   calls  Owner   Benjamin Garcia    89      10.27
3   calls  Owner     Noah Williams    79       9.11
4   calls  Owner   Charlotte Lewis    57       6.57
5   calls  Owner       James Davis    38       4.38
6   calls  Owner      Lilly Geroge    24       2.77
7   calls  Owner   Henry Rodriguez    21       2.42
8   calls  Owner    Mason Thompson    19       2.19
9   calls  Owner      Amelia White    16       1.85
10  calls  Owner       Avery Allen    13       1.50
11  calls  Owner      Ethan Harris     8       0.92
12  calls  Owner     Abigail Adams     7       0.81
13  calls  Owner  Alexander Walker     6       0.69
14  calls  Owner        Zoe Rivera     4       0.46
````

**Saída 28 · In [11]**

**calls.Owner:** 14 categorias preenchidas; maior frequência: Sophia Wilson (119 linhas, 13.7% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 29 · In [11]**


````text
      table           field                          value  rows  share_pct
0  channels  Source Channel                  Cold Outbound     5      14.29
1  channels  Source Channel                     Conference     5      14.29
2  channels  Source Channel               Referral Partner     5      14.29
3  channels  Source Channel                        Advisor     5      14.29
4  channels  Source Channel          Warm Intro (Internal)     5      14.29
5  channels  Source Channel  Warm Intro (Investor Network)     5      14.29
6  channels  Source Channel                 Expert Network     5      14.29
````

**Saída 30 · In [11]**

**channels.Source Channel:** 7 categorias preenchidas; maior frequência: Cold Outbound (5 linhas, 14.3% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Saída 31 · In [11]**


````text
      table    field    value  rows  share_pct
0  channels  Quarter  2025 Q4     7       20.0
1  channels  Quarter  2026 Q1     7       20.0
2  channels  Quarter  2026 Q2     7       20.0
3  channels  Quarter  2026 Q3     7       20.0
4  channels  Quarter  2026 Q4     7       20.0
````

**Saída 32 · In [11]**

**channels.Quarter:** 5 categorias preenchidas; maior frequência: 2025 Q4 (7 linhas, 20.0% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

### 4B.1. SQL: composição dos estágios e cascata
A barra inicial representa o total de linhas. Subtraímos as linhas perdidas e em avaliação para reconciliar as ganhas. Esta é uma decomposição aritmética, **não um funil temporal**.

#### In [12] · Python


````python
stage_sql = """
SELECT "Opportunity Stage" AS stage, COUNT(*) AS raw_rows
FROM opportunities
GROUP BY 1
ORDER BY raw_rows DESC
"""
stage_counts = query(stage_sql)
s = stage_counts.set_index("stage")["raw_rows"].to_dict()
total = len(opp)
lost, evaluation, won = (int(s[k]) for k in ["Closed Lost","Data Evaluation","Closed Won"])
assert total == lost + evaluation + won
print("STAGE_COUNTS_JSON", stage_counts.to_json(orient="records"))
labels = ["Total bruto","Closed Lost","Data Evaluation","Closed Won"]
remaining = total-lost
heights = [total,lost,evaluation,won]
bottoms = [0,remaining,won,0]
colors = ["#648fbc","#D65A58","#D4A43D","#479E79"]
fig, ax = plt.subplots(figsize=(9,4.8))
ax.bar(range(4),heights,bottom=bottoms,color=colors,width=.66)
for i,level in enumerate([total,remaining,won]):
    ax.plot([i+.33,i+1-.33],[level,level],color="#777777",linestyle="--",linewidth=1)
for i,(v,b) in enumerate(zip(heights,bottoms)):
    label = f"{v:,}" if i in (0,3) else f"−{v:,}"
    ax.text(i,b+v/2,label,ha="center",va="center",fontweight="bold",color="white" if i!=2 else "#222222")
ax.set_xticks(range(4),labels)
ax.set_ylabel("Linhas brutas")
ax.set_title("Composição dos status | reconciliação em cascata")
ax.text(.5,-.18,"Desfechos alternativos; não representa transições nem conversão.",transform=ax.transAxes,ha="center",fontsize=10)
ax.set_ylim(0,total*1.10)
fig.tight_layout()
fig.savefig(OUT/"stage_waterfall.png",dpi=160,bbox_inches="tight")
plt.show()
note(f"**Leitura:** das {total} linhas, {lost} são Closed Lost, {evaluation} estão em Data Evaluation e {won} são Closed Won. A cascata reconcilia categorias mutuamente exclusivas por linha; não é histórico de avanço. Há IDs repetidos e conflitos de estágio; não calcular conversão por este gráfico.")
````

**Saída 1 · In [12]**


````text
SQL executado:
SELECT "Opportunity Stage" AS stage, COUNT(*) AS raw_rows
FROM opportunities
GROUP BY 1
ORDER BY raw_rows DESC

Resultado: 3 linha(s)
````

**Saída 2 · In [12]**


````text
             stage  raw_rows
0      Closed Lost       192
1       Closed Won        43
2  Data Evaluation        18
````

**Saída 3 · In [12]**


````text
STAGE_COUNTS_JSON [{"stage":"Closed Lost","raw_rows":192},{"stage":"Closed Won","raw_rows":43},{"stage":"Data Evaluation","raw_rows":18}]
````

**Saída 4 · In [12]**

![Gráfico da célula 12](assets/cell_12_output_04.png)

**Saída 5 · In [12]**

**Leitura:** das 253 linhas, 192 são Closed Lost, 18 estão em Data Evaluation e 43 são Closed Won. A cascata reconcilia categorias mutuamente exclusivas por linha; não é histórico de avanço. Há IDs repetidos e conflitos de estágio; não calcular conversão por este gráfico.

## 5. Temporal Profiling — qual período foi observado?
**Perguntas:** quais as datas mínimas/máximas, formatos, ausências, falhas de parsing e cobertura mensal/trimestral? Temos informação suficiente para medir velocidade?

A interpretação é temporária: strings numéricas são sondadas como seriais Excel; demais strings são parseadas com month-first, pois o enunciado usa contexto americano. Datas ambíguas e parsing inválido exigem validação. Não imputamos datas. Term Start/End são contratuais, não criação/fechamento de oportunidade.

#### In [13] · Python


````python
def parse_date(s):
    clean=s.astype("string").str.strip()
    serial=clean.str.fullmatch(r"[0-9]{5}(?:\\.0+)?").fillna(False)
    dt=pd.to_datetime(clean.where(~serial),errors="coerce",format="mixed",dayfirst=False)
    if serial.any():
        dt.loc[serial]=pd.to_datetime(pd.to_numeric(clean.loc[serial]),unit="D",origin="1899-12-30",errors="coerce")
    return dt
date_rows=[]
for k,fields in {"opportunities":["Term Start","Term End","Evaluation End Date"],"calls":["Date"]}.items():
    for field in fields:
        raw=tables[k][field]
        dt=parse_date(raw)
        bad=present(raw)&dt.isna()
        months=dt.dropna().dt.to_period("M").value_counts().sort_index()
        gaps=[] if not len(months) else [str(x) for x in pd.period_range(months.index.min(),months.index.max(),freq="M").difference(months.index)]
        date_rows.append({"table":k,"field":field,"valid":int(dt.notna().sum()),"missing":int((~present(raw)).sum()),"parse_fail_nonblank":int(bad.sum()),"min":str(dt.min().date()) if dt.notna().any() else None,"max":str(dt.max().date()) if dt.notna().any() else None,"distinct_dates":int(dt.nunique()),"months_observed":len(months),"missing_months_inside_range":len(gaps)})
        display(raw[bad].value_counts().rename("parse_fail_rows").to_frame())
        if len(months):
            ax=months.plot.bar(figsize=(10,3),title=f"{k}.{field} | linhas por mês de data válida")
            ax.set_ylabel("Linhas")
            plt.tight_layout()
            plt.show()
        note(f"**{k}.{field}:** {date_rows[-1]['min']} a {date_rows[-1]['max']}; {int(bad.sum())} falhas de parsing não vazias; {len(gaps)} meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa {sem[k][field]}.")
dates=pd.DataFrame(date_rows)
display(dates)
````

**Saída 1 · In [13]**


````text
            parse_fail_rows
Term Start                 
2026-06-31                2
````

**Saída 2 · In [13]**

![Gráfico da célula 13](assets/cell_13_output_02.png)

**Saída 3 · In [13]**

**opportunities.Term Start:** 2025-10-28 a 2027-02-01; 2 falhas de parsing não vazias; 2 meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa contract start date.

**Saída 4 · In [13]**


````text
Empty DataFrame
Columns: [parse_fail_rows]
Index: []
````

**Saída 5 · In [13]**

![Gráfico da célula 13](assets/cell_13_output_05.png)

**Saída 6 · In [13]**

**opportunities.Term End:** 2025-12-27 a 2027-07-30; 0 falhas de parsing não vazias; 3 meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa contract end date.

**Saída 7 · In [13]**


````text
                     parse_fail_rows
Evaluation End Date                 
9/31/2026                          1
````

**Saída 8 · In [13]**

![Gráfico da célula 13](assets/cell_13_output_08.png)

**Saída 9 · In [13]**

**opportunities.Evaluation End Date:** 2025-12-20 a 2027-07-07; 1 falhas de parsing não vazias; 6 meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa evaluation end date.

**Saída 10 · In [13]**


````text
            parse_fail_rows
Date                       
09/31/2026                4
````

**Saída 11 · In [13]**

![Gráfico da célula 13](assets/cell_13_output_11.png)

**Saída 12 · In [13]**

**calls.Date:** 2025-12-01 a 2026-11-30; 4 falhas de parsing não vazias; 0 meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa call date.

**Saída 13 · In [13]**


````text
           table                field  valid  missing  parse_fail_nonblank         min         max  distinct_dates  months_observed  \
0  opportunities           Term Start    251        0                    2  2025-10-28  2027-02-01              79               15   
1  opportunities             Term End     76      177                    0  2025-12-27  2027-07-30              34               17   
2  opportunities  Evaluation End Date    214       38                    1  2025-12-20  2027-07-07              58               14   
3          calls                 Date    863        0                    4  2025-12-01  2026-11-30             361               12   

   missing_months_inside_range  
0                            2  
1                            3  
2                            6  
3                            0
````

### 5.1. SQL: cobertura por trimestre

#### In [14] · Python


````python
quarters=query('SELECT "Quarter", count(*) AS rows, count(DISTINCT "Source Channel") AS channels FROM channels GROUP BY 1 ORDER BY 1')
````

**Saída 1 · In [14]**


````text
SQL executado:
SELECT "Quarter", count(*) AS rows, count(DISTINCT "Source Channel") AS channels FROM channels GROUP BY 1 ORDER BY 1

Resultado: 5 linha(s)
````

**Saída 2 · In [14]**


````text
   Quarter  rows  channels
0  2025 Q4     7         7
1  2026 Q1     7         7
2  2026 Q2     7         7
3  2026 Q3     7         7
4  2026 Q4     7         7
````

#### In [15] · Python


````python
note("**Channel Activity:** trimestres observados: "+", ".join(quarters.Quarter.astype(str))+". A contagem de canais por trimestre indica cobertura do arquivo, não se houve ausência operacional. Falta confirmar data de corte e comparabilidade das janelas de chamadas, oportunidades e atividades. Velocidade de progressão não pode ser inferida das datas contratuais.")
````

**Saída 1 · In [15]**

**Channel Activity:** trimestres observados: 2025 Q4, 2026 Q1, 2026 Q2, 2026 Q3, 2026 Q4. A contagem de canais por trimestre indica cobertura do arquivo, não se houve ausência operacional. Falta confirmar data de corte e comparabilidade das janelas de chamadas, oportunidades e atividades. Velocidade de progressão não pode ser inferida das datas contratuais.

## 6. Relationship Profiling — os dados se conectam?
**Perguntas:** quais chaves textuais existem de ambos os lados? Existem registros sem correspondência? Quanto um JOIN cru multiplica as linhas?

Um INNER JOIN entre fatos por conta pode produzir n × m registros por conta. Oportunidades e chamadas têm grãos diferentes; isso pode multiplicar valores e chamadas. Canal-trimestre também não é equivalente ao grão oportunidade. A comparação textual é diagnóstica; não cria ID de conta nem normaliza a Bronze.

#### In [16] · Python


````python
relations=[]
for a,af,b,bf in [("opportunities","Account","calls","Account"),("opportunities","Source Channel","channels","Source Channel")]:
    x,y=tables[a][af],tables[b][bf]
    left=set(x[present(x)])
    right=set(y[present(y)])
    only_l,only_r=left-right,right-left
    relations.append({"left":a,"right":b,"key":af,"left_distinct":len(left),"right_distinct":len(right),"matched":len(left&right),"left_only":len(only_l),"right_only":len(only_r),"left_only_rows":int(x.isin(only_l).sum()),"right_only_rows":int(y.isin(only_r).sum()),"matched_trim_casefold":len({z.strip().casefold() for z in left}&{z.strip().casefold() for z in right})})
display(pd.DataFrame(relations))
````

**Saída 1 · In [16]**


````text
            left     right             key  left_distinct  right_distinct  matched  left_only  right_only  left_only_rows  right_only_rows  \
0  opportunities     calls         Account             83              83       83          0           0               0                0   
1  opportunities  channels  Source Channel              7               7        7          0           0               0                0   

   matched_trim_casefold  
0                     83  
1                      7
````

### 6.1. SQL: fan-out entre as duas tabelas
A soma de n×m por conta é a cardinalidade que um JOIN direto produziria. O teste é diagnóstico; não materializa um join na Bronze.

#### In [17] · Python


````python
fanout=query("""
WITH o AS (SELECT "Account", count(*) AS n FROM opportunities WHERE trim("Account") <> '' GROUP BY 1),
     c AS (SELECT "Account", count(*) AS m FROM calls WHERE trim("Account") <> '' GROUP BY 1)
SELECT count(*) AS matched_accounts, sum(n) AS opportunity_rows_matched,
       sum(m) AS call_rows_matched, sum(n*m) AS naive_join_rows,
       max(n*m) AS max_rows_one_account
FROM o JOIN c USING ("Account")
""")
````

**Saída 1 · In [17]**


````text
SQL executado:
WITH o AS (SELECT "Account", count(*) AS n FROM opportunities WHERE trim("Account") <> '' GROUP BY 1),
     c AS (SELECT "Account", count(*) AS m FROM calls WHERE trim("Account") <> '' GROUP BY 1)
SELECT count(*) AS matched_accounts, sum(n) AS opportunity_rows_matched,
       sum(m) AS call_rows_matched, sum(n*m) AS naive_join_rows,
       max(n*m) AS max_rows_one_account
FROM o JOIN c USING ("Account")

Resultado: 1 linha(s)
````

**Saída 2 · In [17]**


````text
   matched_accounts  opportunity_rows_matched  call_rows_matched  naive_join_rows  max_rows_one_account
0                83                     253.0              500.0           1493.0                    90
````

#### In [18] · Python


````python
for r in relations:
    note(f"**{r['left']} ↔ {r['right']} ({r['key']}):** {r['matched']} chaves em comum, {r['left_only']} apenas na esquerda e {r['right_only']} apenas na direita. Correspondência após trim/casefold: {r['matched_trim_casefold']}. Não correspondência pode ser legítima (ex.: conta sem chamada registrada) ou problema de identidade.")
f=fanout.iloc[0]
note(f"**Fan-out observado:** para {int(f.matched_accounts)} contas correspondentes, um JOIN cru produziria {int(f.naive_join_rows)} linhas a partir de {int(f.opportunity_rows_matched)} linhas de oportunidades e {int(f.call_rows_matched)} linhas de chamadas correspondentes. Isso demonstra por que devemos agregar chamadas por conta antes de enriquecer o tracker; não somar diretamente medidas após esse join.")
````

**Saída 1 · In [18]**

**opportunities ↔ calls (Account):** 83 chaves em comum, 0 apenas na esquerda e 0 apenas na direita. Correspondência após trim/casefold: 83. Não correspondência pode ser legítima (ex.: conta sem chamada registrada) ou problema de identidade.

**Saída 2 · In [18]**

**opportunities ↔ channels (Source Channel):** 7 chaves em comum, 0 apenas na esquerda e 0 apenas na direita. Correspondência após trim/casefold: 7. Não correspondência pode ser legítima (ex.: conta sem chamada registrada) ou problema de identidade.

**Saída 3 · In [18]**

**Fan-out observado:** para 83 contas correspondentes, um JOIN cru produziria 1493 linhas a partir de 253 linhas de oportunidades e 500 linhas de chamadas correspondentes. Isso demonstra por que devemos agregar chamadas por conta antes de enriquecer o tracker; não somar diretamente medidas após esse join.

## 7. Síntese e hipóteses para Data Quality
**Decisão:** mapear o observado e propor testes; nenhuma ação de limpeza é aprovada por este notebook.

A modelagem conceitual continua candidata. Validar a consistência da identidade da oportunidade, granularidade do valor, atributos por oportunidade, cobertura de chamadas e significado dos campos vazios. Comparar IDs e categorias em conflito antes de escolher a chave física. A qualidade será avaliada por indicador, não apenas pelo número de nulos.

#### In [19] · Python


````python
note("### Testes para a próxima etapa\n- Identidade: uma oportunidade não pode pertencer a várias contas; investigar IDs conflitantes e combinações repetidas.\n- Atributos e valor: verificar estágio, owners, canal, categorias e natureza de valores diferentes/repetidos por ID.\n- Completude condicional: Loss Reason conforme estágio; datas contratuais conforme status.\n- Validade temporal: parsing, ordem e janela de referência documentada.\n- Integridade relacional: cobertura de contas/canais e efeito dos joins.\n- Numéricos: domínio, unidade, extremos e reconciliação antes de escolher política de agregação.")
con.close()
assert all(hashlib.sha256((BRONZE / name).read_bytes()).hexdigest()==h for name,h in hashes.items()), "Bronze changed"
assert hashlib.sha256(source.read_bytes()).hexdigest()==source_hash
note("**Gate de profiling:** inventário, completude, chaves, distribuições, tempo e relações executados. Hashes Bronze e fonte preservados. Próxima etapa: Data Quality; não houve tratamento, certificação dos KPIs ou decisão comercial.")
(OUT/"PROFILING_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("PROFILING COMPLETE; source and Bronze unchanged")
````

**Saída 1 · In [19]**

### Testes para a próxima etapa
- Identidade: uma oportunidade não pode pertencer a várias contas; investigar IDs conflitantes e combinações repetidas.
- Atributos e valor: verificar estágio, owners, canal, categorias e natureza de valores diferentes/repetidos por ID.
- Completude condicional: Loss Reason conforme estágio; datas contratuais conforme status.
- Validade temporal: parsing, ordem e janela de referência documentada.
- Integridade relacional: cobertura de contas/canais e efeito dos joins.
- Numéricos: domínio, unidade, extremos e reconciliação antes de escolher política de agregação.

**Saída 2 · In [19]**

**Gate de profiling:** inventário, completude, chaves, distribuições, tempo e relações executados. Hashes Bronze e fonte preservados. Próxima etapa: Data Quality; não houve tratamento, certificação dos KPIs ou decisão comercial.

**Saída 3 · In [19]**


````text
PROFILING COMPLETE; source and Bronze unchanged
````

