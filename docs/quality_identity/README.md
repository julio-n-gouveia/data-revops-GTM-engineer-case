# Data Quality 03.1 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/03_1_quality_identity.executed.ipynb)

# 03.1 | Data Quality — Identidade de oportunidades

**Pergunta de negócio:** podemos contar e atribuir oportunidades únicas sem perder categorias, status e valor?

Contrato do PDF, Part 1A: um ID pode aparecer em várias linhas para categorias diferentes, mas não pode pertencer a várias contas. O PDF define Opportunity ID como identificador único, e Opportunity Stage como estágio do negócio.

Escopo: somente a primeira investigação de qualidade. Não aplicar Silver, não imputar, não escolher status arbitrariamente, não declarar win rate. O workbook e a Bronze permanecem imutáveis. As comparações textuais de atributos usam valores brutos; trim apenas identifica ausência, quando indicado.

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
opp.insert(0,"source_row",range(2,len(opp)+2))
con=duckdb.connect(str(BRONZE/"bronze.duckdb"),read_only=True)
con.register("opportunities",opp)
assert con.execute('SELECT COUNT(*) FROM bronze.bronze.opportunity_data').fetchone()[0] == len(opp)+1
findings=["# Data Quality 03.1 | Identidade",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def query(sql):
    print("SQL executado:\n"+sql.strip()+"\n")
    r=con.execute(sql).df()
    print(f"Resultado: {len(r)} linha(s)")
    display(r)
    return r
def note(s):
    findings.append(s)
    display(Markdown(s))
print("DuckDB",duckdb.__version__,"| Linhas",len(opp),"| SHA256",source_hash)
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | Linhas 253 | SHA256 42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede
````

## DQ-OP-01 | Identidade e conta

**Teste:** cada ID não vazio deve estar associado a uma única conta não vazia. Medimos ausências, quantidade de IDs, colisões entre contas e linhas envolvidas. IDs permanecem texto. Uma conta é uma chave textual da fonte, não um ID mestre externo.

#### In [2] · Python


````python
identity = query("""
WITH g AS (
 SELECT "Opportunity ID" AS id, COUNT(*) AS n,
 COUNT(DISTINCT "Account") FILTER (WHERE trim("Account") <> '') AS accounts,
 COUNT(*) FILTER (WHERE trim("Account") = '') AS missing_account
 FROM opportunities WHERE trim("Opportunity ID") <> '' GROUP BY 1
)
SELECT (SELECT COUNT(*) FROM opportunities) AS raw_rows,
 (SELECT COUNT(*) FROM opportunities WHERE trim("Opportunity ID") = '') AS missing_id_rows,
 COUNT(*) AS distinct_ids,
 COUNT(*) FILTER (WHERE accounts > 1) AS cross_account_ids,
 COALESCE(SUM(n) FILTER (WHERE accounts > 1),0) AS cross_account_rows,
 COUNT(*) FILTER (WHERE missing_account > 0) AS ids_with_missing_account
FROM g
""")
i=identity.iloc[0]
note(f"**DQ-OP-01:** {int(i.distinct_ids)} IDs; {int(i.missing_id_rows)} linhas sem ID, {int(i.cross_account_ids)} IDs multi-conta ({int(i.cross_account_rows)} linhas), {int(i.ids_with_missing_account)} IDs com conta ausente. {'Teste de identidade aprovado para a regra do enunciado.' if i.missing_id_rows==0 and i.cross_account_ids==0 and i.ids_with_missing_account==0 else 'Existem violações que exigem revisão.'} Não certifica acurácia externa.")
````

**Saída 1 · In [2]**


````text
SQL executado:
WITH g AS (
 SELECT "Opportunity ID" AS id, COUNT(*) AS n,
 COUNT(DISTINCT "Account") FILTER (WHERE trim("Account") <> '') AS accounts,
 COUNT(*) FILTER (WHERE trim("Account") = '') AS missing_account
 FROM opportunities WHERE trim("Opportunity ID") <> '' GROUP BY 1
)
SELECT (SELECT COUNT(*) FROM opportunities) AS raw_rows,
 (SELECT COUNT(*) FROM opportunities WHERE trim("Opportunity ID") = '') AS missing_id_rows,
 COUNT(*) AS distinct_ids,
 COUNT(*) FILTER (WHERE accounts > 1) AS cross_account_ids,
 COALESCE(SUM(n) FILTER (WHERE accounts > 1),0) AS cross_account_rows,
 COUNT(*) FILTER (WHERE missing_account > 0) AS ids_with_missing_account
FROM g

Resultado: 1 linha(s)
````

**Saída 2 · In [2]**


````text
   raw_rows  missing_id_rows  distinct_ids  cross_account_ids  \
0       253                0           160                  0   

   cross_account_rows  ids_with_missing_account  
0                 0.0                         0
````

**Saída 3 · In [2]**

**DQ-OP-01:** 160 IDs; 0 linhas sem ID, 0 IDs multi-conta (0 linhas), 0 IDs com conta ausente. Teste de identidade aprovado para a regra do enunciado. Não certifica acurácia externa.

## DQ-OP-02 | Chave composta e duplicatas
**Hipótese:** Opportunity ID + Data Category identifica cada associação. Uma duplicata exata é diferente de duas linhas com a mesma chave e atributos diferentes. O número da linha Excel é apenas linhagem; não participa da comparação.

#### In [3] · Python


````python
pair_counts=query("""
SELECT "Opportunity ID" AS opportunity_id, "Data Category" AS category,
 COUNT(*) AS n, COUNT(DISTINCT "Opportunity Stage") AS stages
FROM opportunities
GROUP BY 1,2 HAVING COUNT(*)>1
ORDER BY n DESC, opportunity_id, category
""")
exact_mask=opp.drop(columns="source_row").duplicated(keep=False)
excess=opp.drop(columns="source_row").duplicated().sum()
print("Linhas em duplicatas exatas:",int(exact_mask.sum()),"| Excedentes:",int(excess))
pair_rows=query("""
WITH repeated AS (
 SELECT "Opportunity ID", "Data Category" FROM opportunities
 GROUP BY 1,2 HAVING COUNT(*)>1
)
SELECT o.* FROM opportunities o JOIN repeated r
USING ("Opportunity ID","Data Category")
ORDER BY o."Opportunity ID",o."Data Category",source_row
""")
diffs=[]
for (id_,cat),g in pair_rows.groupby(["Opportunity ID","Data Category"],dropna=False):
    fields=[c for c in opp.columns if c not in ["source_row","Opportunity ID","Data Category"] and g[c].nunique(dropna=False)>1]
    diffs.append({"opportunity_id":id_,"category":cat,"source_rows":",".join(g.source_row.astype(str)),"different_fields":"; ".join(fields)})
display(pd.DataFrame(diffs))
note(f"**DQ-OP-02:** {len(pair_counts)} combinações repetidas, {len(pair_rows)} linhas envolvidas e {int((pair_counts.n-1).sum())} ocorrências excedentes da chave. Duplicatas exatas: {int(exact_mask.sum())} linhas. Se os atributos diferem, deduplicar por chave apagaria evidência; uma bridge futura pode guardar associações distintas, mas a resolução dos atributos do negócio é outra decisão.")
````

**Saída 1 · In [3]**


````text
SQL executado:
SELECT "Opportunity ID" AS opportunity_id, "Data Category" AS category,
 COUNT(*) AS n, COUNT(DISTINCT "Opportunity Stage") AS stages
FROM opportunities
GROUP BY 1,2 HAVING COUNT(*)>1
ORDER BY n DESC, opportunity_id, category

Resultado: 7 linha(s)
````

**Saída 2 · In [3]**


````text
       opportunity_id                     category  n  stages
0  006EY000002agGOYAY          Travel Booking Data  2       1
1  006EY000002eqKxYAI   BNPL Loan Origination Data  2       1
2  006EY000002eqKxYAI  E-commerce Transaction Data  2       1
3  006EY000002eqKxYAI     Food Delivery Order Data  2       1
4  006EY000002eqKxYAI          Travel Booking Data  2       1
5  006EY000002l1FdYAI  Enterprise Cloud Spend Data  2       2
6  006EY0000033Rz3YAE  Enterprise Cloud Spend Data  2       2
````

**Saída 3 · In [3]**


````text
Linhas em duplicatas exatas: 0 | Excedentes: 0
SQL executado:
WITH repeated AS (
 SELECT "Opportunity ID", "Data Category" FROM opportunities
 GROUP BY 1,2 HAVING COUNT(*)>1
)
SELECT o.* FROM opportunities o JOIN repeated r
USING ("Opportunity ID","Data Category")
ORDER BY o."Opportunity ID",o."Data Category",source_row

Resultado: 14 linha(s)
````

**Saída 4 · In [3]**


````text
    source_row                   Account Est. Annual Deal Value  \
0          208        StaySignal Systems                 574601   
1          210        StaySignal Systems                 574601   
2          243  RetailRiver Technologies                 854000   
3          248  RetailRiver Technologies                 854000   
4          240  RetailRiver Technologies                 854000   
5          241  RetailRiver Technologies                 854000   
6          242  RetailRiver Technologies                 854000   
7          245  RetailRiver Technologies                 854000   
8          244  RetailRiver Technologies                 854000   
9          247  RetailRiver Technologies                 854000   
10          67        NimbusOps Software                  65000   
11          68        NimbusOps Software                  65000   
12          69        NimbusOps Software                  65000   
13          70        NimbusOps Software                  65000   

   Consolidated Owner Partnerships Owner Data Strategy Owner  \
0     Henry Rodriguez    Henry Rodriguez         Chloe Baker   
1     Henry Rodriguez    Henry Rodriguez         Chloe Baker   
2       Sophia Wilson      Sophia Wilson       Abigail Adams   
3       Sophia Wilson      Sophia Wilson       Abigail Adams   
4       Sophia Wilson      Sophia Wilson       Abigail Adams   
5       Sophia Wilson      Sophia Wilson       Abigail Adams   
6       Sophia Wilson      Sophia Wilson       Abigail Adams   
7       Sophia Wilson      Sophia Wilson       Abigail Adams   
8       Sophia Wilson      Sophia Wilson       Abigail Adams   
9       Sophia Wilson      Sophia Wilson       Abigail Adams   
10      Sophia Wilson      Sophia Wilson      William Wright   
11      Sophia Wilson      Sophia Wilson      William Wright   
12      Sophia Wilson      Sophia Wilson      William Wright   
13      Sophia Wilson      Sophia Wilson      William Wright   

        Opportunity ID Opportunity Stage                Data Category  \
0   006EY000002agGOYAY       Closed Lost          Travel Booking Data   
1   006EY000002agGOYAY       Closed Lost          Travel Booking Data   
2   006EY000002eqKxYAI       Closed Lost   BNPL Loan Origination Data   
3   006EY000002eqKxYAI       Closed Lost   BNPL Loan Origination Data   
4   006EY000002eqKxYAI       Closed Lost  E-commerce Transaction Data   
5   006EY000002eqKxYAI       Closed Lost  E-commerce Transaction Data   
6   006EY000002eqKxYAI       Closed Lost     Food Delivery Order Data   
7   006EY000002eqKxYAI       Closed Lost     Food Delivery Order Data   
8   006EY000002eqKxYAI       Closed Lost          Travel Booking Data   
9   006EY000002eqKxYAI       Closed Lost          Travel Booking Data   
10  006EY000002l1FdYAI       Closed Lost  Enterprise Cloud Spend Data   
11  006EY000002l1FdYAI        Closed Won  Enterprise Cloud Spend Data   
12  006EY0000033Rz3YAE        Closed Won  Enterprise Cloud Spend Data   
13  006EY0000033Rz3YAE       Closed Lost  Enterprise Cloud Spend Data   

             Term Start             Term End    Team Name  Partner Status  \
0   2026-01-30 00:00:00                           Up Only        Prospect   
1   2026-01-30 00:00:00                           Up Only        Prospect   
2   2026-01-30 00:00:00                       Gold Golems        Prospect   
3   2026-01-30 00:00:00                       Gold Golems        Prospect   
4   2026-01-30 00:00:00                       Gold Golems        Prospect   
5   2026-01-30 00:00:00                       Gold Golems        Prospect   
6   2026-01-30 00:00:00                       Gold Golems        Prospect   
7   2026-01-30 00:00:00                       Gold Golems        Prospect   
8   2026-01-30 00:00:00                       Gold Golems        Prospect   
9   2026-01-30 00:00:00                       Gold Golems        Prospect   
10  2026-05-01 00:00:00  2027-04-30 00:00:00     The Mavs  Signed Partner   
11  2026-05-01 00:00:00  2026-04-30 00:00:00     The Mavs  Signed Partner   
12  2026-02-05 00:00:00  2026-04-30 00:00:00     The Mavs  Signed Partner   
13  2026-02-05 00:00:00                          The Mavs  Signed Partner   

       Integration Model  Evaluation End Date Opportunity Type  \
0    Raw Data Feed (API)                             Expansion   
1   Aggregated Flat File  2026-01-21 00:00:00        Expansion   
2   Aggregated Flat File  2026-01-29 00:00:00  New Partnership   
3    Raw Data Feed (API)  2026-01-29 00:00:00  New Partnership   
4   Aggregated Flat File  2026-01-29 00:00:00  New Partnership   
5    Raw Data Feed (API)  2026-01-29 00:00:00  New Partnership   
6   Aggregated Flat File  2026-01-29 00:00:00  New Partnership   
7    Raw Data Feed (API)  2026-01-29 00:00:00  New Partnership   
8   Aggregated Flat File  2026-01-29 00:00:00  New Partnership   
9    Raw Data Feed (API)  2026-01-29 00:00:00  New Partnership   
10   Raw Data Feed (API)  2026-04-25 00:00:00        Expansion   
11  Aggregated Flat File                             Expansion   
12   Raw Data Feed (API)                       New Partnership   
13  Aggregated Flat File                       New Partnership   

                                  Loss Reason         Source Channel  
0           Price/Budget - Budget constraints       Referral Partner  
1   Bad Fit/Timing - Not a need/Deprioritized       Referral Partner  
2   Bad Fit/Timing - Not a need/Deprioritized             Conference  
3   Bad Fit/Timing - Not a need/Deprioritized             Conference  
4   Bad Fit/Timing - Not a need/Deprioritized             Conference  
5   Bad Fit/Timing - Not a need/Deprioritized             Conference  
6   Bad Fit/Timing - Not a need/Deprioritized             Conference  
7   Bad Fit/Timing - Not a need/Deprioritized             Conference  
8   Bad Fit/Timing - Not a need/Deprioritized             Conference  
9   Bad Fit/Timing - Not a need/Deprioritized             Conference  
10  Bad Fit/Timing - Not a need/Deprioritized             Conference  
11                                                        Conference  
12                                             Warm Intro (Internal)  
13                              Shutting down  Warm Intro (Internal)
````

**Saída 5 · In [3]**


````text
       opportunity_id                     category source_rows  \
0  006EY000002agGOYAY          Travel Booking Data     208,210   
1  006EY000002eqKxYAI   BNPL Loan Origination Data     243,248   
2  006EY000002eqKxYAI  E-commerce Transaction Data     240,241   
3  006EY000002eqKxYAI     Food Delivery Order Data     242,245   
4  006EY000002eqKxYAI          Travel Booking Data     244,247   
5  006EY000002l1FdYAI  Enterprise Cloud Spend Data       67,68   
6  006EY0000033Rz3YAE  Enterprise Cloud Spend Data       69,70   

                                                                   different_fields  
0                               Integration Model; Evaluation End Date; Loss Reason  
1                                                                 Integration Model  
2                                                                 Integration Model  
3                                                                 Integration Model  
4                                                                 Integration Model  
5  Opportunity Stage; Term End; Integration Model; Evaluation End Date; Loss Reason  
6                       Opportunity Stage; Term End; Integration Model; Loss Reason
````

**Saída 6 · In [3]**

**DQ-OP-02:** 7 combinações repetidas, 14 linhas envolvidas e 7 ocorrências excedentes da chave. Duplicatas exatas: 0 linhas. Se os atributos diferem, deduplicar por chave apagaria evidência; uma bridge futura pode guardar associações distintas, mas a resolução dos atributos do negócio é outra decisão.

## DQ-OP-03 | Consistência de estágio por oportunidade
**Hipótese:** Opportunity Stage representa o estado do negócio, portanto múltiplos estágios no mesmo ID geram ambiguidade. Não há timestamp de alteração de estágio. Datas contratuais e fim de avaliação não provam recência do estado. O teste identifica conflito, mas não escolhe um vencedor.

#### In [4] · Python


````python
stage_conflicts=query("""
WITH conflicted AS (
 SELECT "Opportunity ID" FROM opportunities
 GROUP BY 1 HAVING COUNT(DISTINCT "Opportunity Stage")>1
)
SELECT o."Opportunity ID",o."Account",o."Opportunity Stage",
       COUNT(*) AS rows, COUNT(DISTINCT o."Data Category") AS categories
FROM opportunities o JOIN conflicted USING ("Opportunity ID")
GROUP BY 1,2,3 ORDER BY 1,3
""")
conflict_detail=query("""
WITH conflicted AS (
 SELECT "Opportunity ID" FROM opportunities
 GROUP BY 1 HAVING COUNT(DISTINCT "Opportunity Stage")>1
)
SELECT o.source_row,o."Opportunity ID",o."Account",o."Data Category",
 o."Opportunity Stage",o."Partner Status",o."Term Start",o."Term End",
 o."Evaluation End Date",o."Loss Reason",o."Opportunity Type",o."Source Channel",
 o."Est. Annual Deal Value"
FROM opportunities o JOIN conflicted USING ("Opportunity ID")
ORDER BY o."Opportunity ID",o.source_row
""")
stage_sets=(stage_conflicts.groupby("Opportunity ID")["Opportunity Stage"].agg(lambda s:" + ".join(sorted(s))).value_counts().rename_axis("stage_combination").reset_index(name="ids"))
display(stage_sets)
note(f"**DQ-OP-03:** {stage_conflicts['Opportunity ID'].nunique()} IDs com múltiplos estágios, envolvendo {len(conflict_detail)} linhas. Combinações: "+ "; ".join(f"{r.stage_combination}: {r.ids} IDs" for r in stage_sets.itertuples()) + ". Sem histórico, não é seguro impor prioridade Won/Lost/Evaluation. Bloquear classificação definitiva desses IDs até definir política documentada; não excluir as linhas brutas.")
````

**Saída 1 · In [4]**


````text
SQL executado:
WITH conflicted AS (
 SELECT "Opportunity ID" FROM opportunities
 GROUP BY 1 HAVING COUNT(DISTINCT "Opportunity Stage")>1
)
SELECT o."Opportunity ID",o."Account",o."Opportunity Stage",
       COUNT(*) AS rows, COUNT(DISTINCT o."Data Category") AS categories
FROM opportunities o JOIN conflicted USING ("Opportunity ID")
GROUP BY 1,2,3 ORDER BY 1,3

Resultado: 10 linha(s)
````

**Saída 2 · In [4]**


````text
       Opportunity ID               Account Opportunity Stage  rows  \
0  006EY000002fCDRYA2  FareHarbor Analytics       Closed Lost     1   
1  006EY000002fCDRYA2  FareHarbor Analytics        Closed Won     1   
2  006EY000002l1FdYAI    NimbusOps Software       Closed Lost     1   
3  006EY000002l1FdYAI    NimbusOps Software        Closed Won     1   
4  006EY000002ojDcYAI    TallyStack Systems       Closed Lost     1   
5  006EY000002ojDcYAI    TallyStack Systems        Closed Won     1   
6  006EY0000033Rz3YAE    NimbusOps Software       Closed Lost     1   
7  006EY0000033Rz3YAE    NimbusOps Software        Closed Won     1   
8  006EY0000037UbQYAU  ServerSage Analytics       Closed Lost     1   
9  006EY0000037UbQYAU  ServerSage Analytics        Closed Won     1   

   categories  
0           1  
1           1  
2           1  
3           1  
4           1  
5           1  
6           1  
7           1  
8           1  
9           1
````

**Saída 3 · In [4]**


````text
SQL executado:
WITH conflicted AS (
 SELECT "Opportunity ID" FROM opportunities
 GROUP BY 1 HAVING COUNT(DISTINCT "Opportunity Stage")>1
)
SELECT o.source_row,o."Opportunity ID",o."Account",o."Data Category",
 o."Opportunity Stage",o."Partner Status",o."Term Start",o."Term End",
 o."Evaluation End Date",o."Loss Reason",o."Opportunity Type",o."Source Channel",
 o."Est. Annual Deal Value"
FROM opportunities o JOIN conflicted USING ("Opportunity ID")
ORDER BY o."Opportunity ID",o.source_row

Resultado: 10 linha(s)
````

**Saída 4 · In [4]**


````text
   source_row      Opportunity ID               Account  \
0          41  006EY000002fCDRYA2  FareHarbor Analytics   
1          42  006EY000002fCDRYA2  FareHarbor Analytics   
2          67  006EY000002l1FdYAI    NimbusOps Software   
3          68  006EY000002l1FdYAI    NimbusOps Software   
4         157  006EY000002ojDcYAI    TallyStack Systems   
5         158  006EY000002ojDcYAI    TallyStack Systems   
6          69  006EY0000033Rz3YAE    NimbusOps Software   
7          70  006EY0000033Rz3YAE    NimbusOps Software   
8         138  006EY0000037UbQYAU  ServerSage Analytics   
9         139  006EY0000037UbQYAU  ServerSage Analytics   

                 Data Category Opportunity Stage  Partner Status  \
0          Travel Booking Data        Closed Won  Signed Partner   
1     Food Delivery Order Data       Closed Lost  Signed Partner   
2  Enterprise Cloud Spend Data       Closed Lost  Signed Partner   
3  Enterprise Cloud Spend Data        Closed Won  Signed Partner   
4  E-commerce Transaction Data        Closed Won  Signed Partner   
5      Marketplace Seller Data       Closed Lost  Signed Partner   
6  Enterprise Cloud Spend Data        Closed Won  Signed Partner   
7  Enterprise Cloud Spend Data       Closed Lost  Signed Partner   
8     Food Delivery Order Data       Closed Lost  Signed Partner   
9  Enterprise Cloud Spend Data        Closed Won  Signed Partner   

            Term Start             Term End  Evaluation End Date  \
0  2025-10-28 00:00:00  2026-04-29 00:00:00                        
1  2025-10-28 00:00:00                       2026-01-24 00:00:00   
2  2026-05-01 00:00:00  2027-04-30 00:00:00  2026-04-25 00:00:00   
3  2026-05-01 00:00:00  2026-04-30 00:00:00                        
4  2026-01-29 00:00:00  2027-01-28 00:00:00  2026-01-26 00:00:00   
5  2026-05-27 00:00:00                       2026-04-08 00:00:00   
6  2026-02-05 00:00:00  2026-04-30 00:00:00                        
7  2026-02-05 00:00:00                                             
8           2026-06-31  2026-09-24 00:00:00  2026-01-15 00:00:00   
9           2026-06-31  2026-09-24 00:00:00  2026-07-07 00:00:00   

                                 Loss Reason Opportunity Type  \
0                                             New Partnership   
1                          Error / Duplicate  New Partnership   
2  Bad Fit/Timing - Not a need/Deprioritized        Expansion   
3                                                   Expansion   
4                                                   Expansion   
5  Bad Fit/Timing - Not a need/Deprioritized        Expansion   
6                                             New Partnership   
7                              Shutting down  New Partnership   
8          Bad Fit/Timing - Compliance issue        Expansion   
9                                                   Expansion   

          Source Channel Est. Annual Deal Value  
0  Warm Intro (Internal)                 293000  
1  Warm Intro (Internal)                 293000  
2             Conference                  65000  
3             Conference                  65000  
4       Referral Partner                 155000  
5       Referral Partner                 155000  
6  Warm Intro (Internal)                  65000  
7  Warm Intro (Internal)                  65000  
8             Conference                 396667  
9             Conference                 396667
````

**Saída 5 · In [4]**


````text
          stage_combination  ids
0  Closed Lost + Closed Won    5
````

**Saída 6 · In [4]**

**DQ-OP-03:** 5 IDs com múltiplos estágios, envolvendo 10 linhas. Combinações: Closed Lost + Closed Won: 5 IDs. Sem histórico, não é seguro impor prioridade Won/Lost/Evaluation. Bloquear classificação definitiva desses IDs até definir política documentada; não excluir as linhas brutas.

## DQ-OP-04 | Dependência funcional dos atributos
**Conceito:** se o ID identifica uma oportunidade, atributos do negócio deveriam ser determináveis por esse ID. A categoria pode variar legitimamente. Contar valores distintos não vazios e combinar vazios com preenchidos separa conflitos reais de lacunas de preenchimento. Uma divergência de owner ou canal pode indicar erro, atribuição distinta ou outro grão; precisa de regra de negócio.

#### In [5] · Python


````python
fields=[c for c in opp.columns if c not in ["source_row","Opportunity ID","Data Category"]]
groups=opp.groupby("Opportunity ID",dropna=False)
rows=[]
for field in fields:
    v=groups[field].agg(lambda s: s[s.str.strip().ne("")].nunique())
    missing=groups[field].agg(lambda s: s.str.strip().eq("").any())
    bad=v[v.gt(1)].index
    rows.append({"field":field,"ids_with_multiple_nonblank_values":len(bad),"rows_in_conflicting_ids":int(opp["Opportunity ID"].isin(bad).sum()),"ids_with_mixed_blank_and_filled":int((missing & v.gt(0)).sum())})
attributes=pd.DataFrame(rows)
display(attributes)
note("**DQ-OP-04:** divergências não vazias por atributo: "+ "; ".join(f"{r.field}: {r.ids_with_multiple_nonblank_values} IDs" for r in attributes.itertuples() if r.ids_with_multiple_nonblank_values>0)+". Não confundir atributo multivalorado, ausência parcial e conflito comercial. Definir uma política por atributo; não escolher primeira linha.")
````

**Saída 1 · In [5]**


````text
                     field  ids_with_multiple_nonblank_values  \
0                  Account                                  0   
1   Est. Annual Deal Value                                  0   
2       Consolidated Owner                                  0   
3       Partnerships Owner                                  0   
4      Data Strategy Owner                                  0   
5        Opportunity Stage                                  5   
6               Term Start                                  8   
7                 Term End                                  1   
8                Team Name                                  0   
9           Partner Status                                  0   
10       Integration Model                                  8   
11     Evaluation End Date                                 11   
12        Opportunity Type                                  0   
13             Loss Reason                                 10   
14          Source Channel                                  0   

    rows_in_conflicting_ids  ids_with_mixed_blank_and_filled  
0                         0                                0  
1                         0                                0  
2                         0                                0  
3                         0                                0  
4                         0                                0  
5                        10                                0  
6                        35                                0  
7                         2                                3  
8                         0                                0  
9                         0                                0  
10                       34                                0  
11                       42                                4  
12                        0                                0  
13                       43                                5  
14                        0                                0
````

**Saída 2 · In [5]**

**DQ-OP-04:** divergências não vazias por atributo: Opportunity Stage: 5 IDs; Term Start: 8 IDs; Term End: 1 IDs; Integration Model: 8 IDs; Evaluation End Date: 11 IDs; Loss Reason: 10 IDs. Não confundir atributo multivalorado, ausência parcial e conflito comercial. Definir uma política por atributo; não escolher primeira linha.

## DQ-OP-05 | Valor anual por linha versus por ID
**Hipótese:** o valor é do acordo anual, não necessariamente de cada categoria. Se os valores são constantes por ID, somar cada linha pode replicar o valor do acordo. Compararemos a soma bruta à soma de um valor por ID apenas como cenário de diagnóstico, não como KPI. A moeda não está confirmada e a interpretação comercial requer validação.

#### In [6] · Python


````python
value_test=query("""
WITH v AS (
 SELECT "Opportunity ID" AS id, COUNT(*) AS n,
 COUNT(DISTINCT TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS distinct_value,
 SUM(TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS raw_sum,
 MAX(TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS one_value,
 COUNT(*) FILTER (WHERE TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6)) IS NULL) AS invalid_rows
 FROM opportunities GROUP BY 1
)
SELECT COUNT(*) AS ids, COUNT(*) FILTER (WHERE distinct_value>1) AS conflicting_value_ids,
 SUM(invalid_rows) AS invalid_rows, SUM(raw_sum) AS raw_sum,
 SUM(one_value) FILTER (WHERE distinct_value=1 AND invalid_rows=0) AS one_per_consistent_id,
 COUNT(*) FILTER (WHERE n>1 AND distinct_value=1 AND invalid_rows=0) AS multirow_constant_value_ids
FROM v
""")
v=value_test.iloc[0]
note(f"**DQ-OP-05:** {int(v.conflicting_value_ids)} IDs com valores numéricos distintos, {int(v.invalid_rows)} linhas não convertíveis/ausentes, {int(v.multirow_constant_value_ids)} IDs multi-linha com valor constante. Soma de linhas: {float(v.raw_sum):,.2f}; cenário de um valor por ID consistente: {float(v.one_per_consistent_id):,.2f}. O contraste demonstra risco de dupla contagem; não é receita nem valor ganho, e o cenário não foi aprovado como política final.")
````

**Saída 1 · In [6]**


````text
SQL executado:
WITH v AS (
 SELECT "Opportunity ID" AS id, COUNT(*) AS n,
 COUNT(DISTINCT TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS distinct_value,
 SUM(TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS raw_sum,
 MAX(TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS one_value,
 COUNT(*) FILTER (WHERE TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6)) IS NULL) AS invalid_rows
 FROM opportunities GROUP BY 1
)
SELECT COUNT(*) AS ids, COUNT(*) FILTER (WHERE distinct_value>1) AS conflicting_value_ids,
 SUM(invalid_rows) AS invalid_rows, SUM(raw_sum) AS raw_sum,
 SUM(one_value) FILTER (WHERE distinct_value=1 AND invalid_rows=0) AS one_per_consistent_id,
 COUNT(*) FILTER (WHERE n>1 AND distinct_value=1 AND invalid_rows=0) AS multirow_constant_value_ids
FROM v

Resultado: 1 linha(s)
````

**Saída 2 · In [6]**


````text
   ids  conflicting_value_ids  invalid_rows      raw_sum  \
0  160                      0           0.0  101525276.0   

   one_per_consistent_id  multirow_constant_value_ids  
0             57423170.0                           34
````

**Saída 3 · In [6]**

**DQ-OP-05:** 0 IDs com valores numéricos distintos, 0 linhas não convertíveis/ausentes, 34 IDs multi-linha com valor constante. Soma de linhas: 101,525,276.00; cenário de um valor por ID consistente: 57,423,170.00. O contraste demonstra risco de dupla contagem; não é receita nem valor ganho, e o cenário não foi aprovado como política final.

## Registro de qualidade e decisão intermediária

Não é o Quality Gate final. Registramos evidências e impacto para decidir as próximas investigações. A qualidade é por uso: um ID pode ser contável, porém não classificável por estágio.

#### In [7] · Python


````python
issues=pd.DataFrame([
 {"rule":"DQ-OP-01","dimension":"identity","classification":"passed" if i.missing_id_rows==0 and i.cross_account_ids==0 and i.ids_with_missing_account==0 else "demonstrated_error","affected_ids":int(i.cross_account_ids),"affected_rows":int(i.cross_account_rows),"denominator_rows":len(opp),"affected_use":"opportunity/account identity","disposition":"preserve ID; investigate missing or collisions if present"},
 {"rule":"DQ-OP-02","dimension":"uniqueness","classification":"demonstrated repeated composite key","affected_ids":int(pair_rows["Opportunity ID"].nunique()),"affected_rows":len(pair_rows),"denominator_rows":len(opp),"affected_use":"category reporting","disposition":"preserve raw; investigate differing attributes; bridge candidate"},
 {"rule":"DQ-OP-03","dimension":"consistency","classification":"demonstrated ambiguity","affected_ids":int(stage_conflicts["Opportunity ID"].nunique()),"affected_rows":len(conflict_detail),"denominator_rows":len(opp),"affected_use":"win rate / counts by stage / value by stage","disposition":"block definitive classification until documented resolution policy"},
 {"rule":"DQ-OP-04","dimension":"attribute consistency","classification":"mixed; see attribute-level results","affected_ids":None,"affected_rows":None,"denominator_rows":len(opp),"affected_use":"attribution","disposition":"evaluate each field independently; tests overlap"},
 {"rule":"DQ-OP-05","dimension":"aggregation grain","classification":"hypothesis supported by constant values","affected_ids":int(v.multirow_constant_value_ids),"affected_rows":None,"denominator_rows":len(opp),"affected_use":"annual deal value / pipeline","disposition":"confirm agreement-level value and category allocation; scenario only"}
])
display(issues)
issues.to_csv(OUT/"DQ_OPPORTUNITY_REGISTER.csv",index=False)
note("**Disposição intermediária:** identidade por conta testada; a chave ID+categoria não é única no raw; estágio ambíguo exige resolução; valor constante sustenta grão por oportunidade, sem autorizar agregação final. Próximos blocos: qualidade das chamadas, datas, canais e completude condicional. Não somar contagens de regras sobrepostas.")
con.close()
assert all(hashlib.sha256((BRONZE/name).read_bytes()).hexdigest()==h for name,h in hashes.items())
assert hashlib.sha256(source.read_bytes()).hexdigest()==source_hash
note("Bronze e XLSX preservados. Nenhum tratamento executado. Data Quality permanece em andamento.")
(OUT/"DQ_OPPORTUNITY_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("QUALITY IDENTITY TESTS COMPLETE")
````

**Saída 1 · In [7]**


````text
       rule              dimension                           classification  \
0  DQ-OP-01               identity                                   passed   
1  DQ-OP-02             uniqueness      demonstrated repeated composite key   
2  DQ-OP-03            consistency                   demonstrated ambiguity   
3  DQ-OP-04  attribute consistency       mixed; see attribute-level results   
4  DQ-OP-05      aggregation grain  hypothesis supported by constant values   

   affected_ids  affected_rows  denominator_rows  \
0           0.0            0.0               253   
1           4.0           14.0               253   
2           5.0           10.0               253   
3           NaN            NaN               253   
4          34.0            NaN               253   

                                  affected_use  \
0                 opportunity/account identity   
1                           category reporting   
2  win rate / counts by stage / value by stage   
3                                  attribution   
4                 annual deal value / pipeline   

                                                            disposition  
0             preserve ID; investigate missing or collisions if present  
1      preserve raw; investigate differing attributes; bridge candidate  
2    block definitive classification until documented resolution policy  
3                      evaluate each field independently; tests overlap  
4  confirm agreement-level value and category allocation; scenario only
````

**Saída 2 · In [7]**

**Disposição intermediária:** identidade por conta testada; a chave ID+categoria não é única no raw; estágio ambíguo exige resolução; valor constante sustenta grão por oportunidade, sem autorizar agregação final. Próximos blocos: qualidade das chamadas, datas, canais e completude condicional. Não somar contagens de regras sobrepostas.

**Saída 3 · In [7]**

Bronze e XLSX preservados. Nenhum tratamento executado. Data Quality permanece em andamento.

**Saída 4 · In [7]**


````text
QUALITY IDENTITY TESTS COMPLETE
````

