# Data Quality 03.2 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/03_2_quality_forensic.executed.ipynb)

# 03.2 | Data Quality — investigação forense das oportunidades

**Modo Teacher:** hipótese → código → resultado → interpretação → decisão candidata. O enunciado define Opportunity ID como identificador único, Opportunity Stage como estágio do negócio e Integration Model como forma de entrega dos dados. Não define uma chave de três campos nem garante que estados de integração sejam estágios do negócio. Testaremos essas hipóteses. Nenhuma transformação persistente será realizada.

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
findings=["# Data Quality 03.2 | Investigação forense",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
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

## A. A chave de três campos resolve a unicidade observada?
O grão é aquilo que uma linha representa. Unicidade técnica exige ausência de vazios e de combinações repetidas, mas não prova a semântica de negócio. Comparar ID+categoria e ID+categoria+integração usando exatamente os valores da fonte.

#### In [2] · Python


````python
key3 = query("""
WITH g AS (
 SELECT "Opportunity ID", "Data Category", "Integration Model", COUNT(*) AS n
 FROM opportunities GROUP BY 1,2,3
)
SELECT COUNT(*) AS distinct_triples, COUNT(*) FILTER(WHERE n>1) AS repeated_triples,
 COALESCE(SUM(n) FILTER(WHERE n>1),0) AS rows_in_repeated_triples,
 SUM(n-1) AS excess_rows,
 (SELECT COUNT(*) FROM opportunities WHERE trim("Opportunity ID")='' OR
 trim("Data Category")='' OR trim("Integration Model")='') AS missing_key_rows
FROM g
""")
repeated3=query("""
SELECT "Opportunity ID", "Data Category", "Integration Model", COUNT(*) AS n
FROM opportunities GROUP BY 1,2,3 HAVING COUNT(*)>1 ORDER BY 1,2,3
""")
k=key3.iloc[0]
assert int(k.distinct_triples+k.excess_rows)==len(opp)
note(f"**A — chave tripla:** {int(k.distinct_triples)} combinações distintas em {len(opp)} linhas; {int(k.repeated_triples)} combinações repetidas, {int(k.rows_in_repeated_triples)} linhas envolvidas, {int(k.missing_key_rows)} linhas com chave ausente. "+("A combinação é única e completa na amostra." if k.repeated_triples==0 and k.missing_key_rows==0 else "A combinação não identifica todas as linhas de forma única e completa.")+" A unicidade observada não certifica a chave comercial; preservar linhagem da linha original.")
````

**Saída 1 · In [2]**


````text
SQL executado:
WITH g AS (
 SELECT "Opportunity ID", "Data Category", "Integration Model", COUNT(*) AS n
 FROM opportunities GROUP BY 1,2,3
)
SELECT COUNT(*) AS distinct_triples, COUNT(*) FILTER(WHERE n>1) AS repeated_triples,
 COALESCE(SUM(n) FILTER(WHERE n>1),0) AS rows_in_repeated_triples,
 SUM(n-1) AS excess_rows,
 (SELECT COUNT(*) FROM opportunities WHERE trim("Opportunity ID")='' OR
 trim("Data Category")='' OR trim("Integration Model")='') AS missing_key_rows
FROM g

Resultado: 1 linha(s)
````

**Saída 2 · In [2]**


````text
   distinct_triples  repeated_triples  rows_in_repeated_triples  excess_rows  \
0               253                 0                       0.0          0.0   

   missing_key_rows  
0                 0
````

**Saída 3 · In [2]**


````text
SQL executado:
SELECT "Opportunity ID", "Data Category", "Integration Model", COUNT(*) AS n
FROM opportunities GROUP BY 1,2,3 HAVING COUNT(*)>1 ORDER BY 1,2,3

Resultado: 0 linha(s)
````

**Saída 4 · In [2]**


````text
Empty DataFrame
Columns: [Opportunity ID, Data Category, Integration Model, n]
Index: []
````

**Saída 5 · In [2]**

**A — chave tripla:** 253 combinações distintas em 253 linhas; 0 combinações repetidas, 0 linhas envolvidas, 0 linhas com chave ausente. A combinação é única e completa na amostra. A unicidade observada não certifica a chave comercial; preservar linhagem da linha original.

## B. Sobreposição de problemas por ID
Criar uma matriz booleana de inconsistências, uma linha por ID. Não contar vazios como divergência de valores preenchidos. A flag repeated_pair indica chave ID+categoria repetida, não necessariamente erro. A flag multi_integration é variação observada. A união dos flags evita somar problemas sobrepostos.

#### In [3] · Python


````python
fields={"stage_conflict":"Opportunity Stage","term_start_conflict":"Term Start","term_end_conflict":"Term End","multi_integration":"Integration Model","evaluation_end_conflict":"Evaluation End Date","loss_reason_conflict":"Loss Reason"}
g=opp.groupby("Opportunity ID",sort=True)
flags=pd.DataFrame({flag:g[col].agg(lambda x:x[x.str.strip().ne("")].nunique()>1) for flag,col in fields.items()})
pairs=opp.groupby(["Opportunity ID","Data Category"]).size()
flags["repeated_pair"]=flags.index.isin(pairs[pairs.gt(1)].index.get_level_values(0))
flags["flag_count"]=flags.sum(axis=1)
fcols=list(fields)+["repeated_pair"]
affected=flags[flags.flag_count.gt(0)].copy()
assert len(flags)==opp["Opportunity ID"].nunique()
display(affected)
display(affected.flag_count.value_counts().sort_index().rename("ids").to_frame())
overlap=flags[fcols].astype(int).T @ flags[fcols].astype(int)
display(overlap)
print("OVERLAP_JSON",overlap.to_json())
print("FLAGS_JSON",flags[fcols].sum().to_json())
print("UNION",len(affected),"TOTAL_IDS",len(flags),"ROWS_IN_UNION",int(opp["Opportunity ID"].isin(affected.index).sum()))
patterns=affected[fcols].apply(lambda row:" + ".join(row.index[row]),axis=1).value_counts().rename_axis("pattern").reset_index(name="ids")
display(patterns)
note(f"**B — sobreposição:** {len(affected)} de {len(flags)} IDs apresentam ao menos uma das sete variações/flags investigadas; {int(opp['Opportunity ID'].isin(affected.index).sum())} linhas pertencem a esses IDs. Soma das ocorrências dos flags: {int(flags[fcols].sum().sum())}; IDs com duas ou mais flags: {int(flags.flag_count.ge(2).sum())}. A união conta entidades uma vez; variação não implica erro em todos os casos.")
flags.reset_index().to_csv(OUT/"DQ_FORENSIC_FLAGS.csv",index=False)
````

**Saída 1 · In [3]**


````text
                    stage_conflict  term_start_conflict  term_end_conflict  \
Opportunity ID                                                               
006EY000002Yng7YAC           False                 True              False   
006EY000002YoB4YAK           False                False              False   
006EY000002ZBQ2YAO           False                 True              False   
006EY000002ZCxOYAW           False                False              False   
006EY000002agGOYAY           False                 True              False   
006EY000002do9DYAQ           False                 True              False   
006EY000002eZt2YAE           False                 True              False   
006EY000002edFCYAY           False                 True              False   
006EY000002eqKxYAI           False                False              False   
006EY000002fCDRYA2            True                False              False   
006EY000002j59qYAA           False                False              False   
006EY000002l1FdYAI            True                False               True   
006EY000002ojDcYAI            True                 True              False   
006EY000002pjTWYAY           False                False              False   
006EY000002plEpYAI           False                False              False   
006EY000002qcKoYAI           False                 True              False   
006EY0000033Rz3YAE            True                False              False   
006EY0000037UbQYAU            True                False              False   

                    multi_integration  evaluation_end_conflict  \
Opportunity ID                                                   
006EY000002Yng7YAC               True                     True   
006EY000002YoB4YAK              False                     True   
006EY000002ZBQ2YAO              False                     True   
006EY000002ZCxOYAW               True                    False   
006EY000002agGOYAY               True                    False   
006EY000002do9DYAQ              False                     True   
006EY000002eZt2YAE              False                    False   
006EY000002edFCYAY               True                     True   
006EY000002eqKxYAI               True                    False   
006EY000002fCDRYA2              False                    False   
006EY000002j59qYAA              False                     True   
006EY000002l1FdYAI               True                    False   
006EY000002ojDcYAI              False                     True   
006EY000002pjTWYAY               True                     True   
006EY000002plEpYAI              False                     True   
006EY000002qcKoYAI              False                     True   
006EY0000033Rz3YAE               True                    False   
006EY0000037UbQYAU              False                     True   

                    loss_reason_conflict  repeated_pair  flag_count  
Opportunity ID                                                       
006EY000002Yng7YAC                  True          False           4  
006EY000002YoB4YAK                  True          False           2  
006EY000002ZBQ2YAO                 False          False           2  
006EY000002ZCxOYAW                 False          False           1  
006EY000002agGOYAY                  True           True           4  
006EY000002do9DYAQ                  True          False           3  
006EY000002eZt2YAE                  True          False           2  
006EY000002edFCYAY                  True          False           4  
006EY000002eqKxYAI                 False           True           2  
006EY000002fCDRYA2                 False          False           1  
006EY000002j59qYAA                  True          False           2  
006EY000002l1FdYAI                 False           True           4  
006EY000002ojDcYAI                 False          False           3  
006EY000002pjTWYAY                  True          False           3  
006EY000002plEpYAI                  True          False           2  
006EY000002qcKoYAI                  True          False           3  
006EY0000033Rz3YAE                 False           True           3  
006EY0000037UbQYAU                 False          False           2
````

**Saída 2 · In [3]**


````text
            ids
flag_count     
1             2
2             7
3             5
4             4
````

**Saída 3 · In [3]**


````text
                         stage_conflict  term_start_conflict  \
stage_conflict                        5                    1   
term_start_conflict                   1                    8   
term_end_conflict                     1                    0   
multi_integration                     2                    3   
evaluation_end_conflict               2                    6   
loss_reason_conflict                  0                    6   
repeated_pair                         2                    1   

                         term_end_conflict  multi_integration  \
stage_conflict                           1                  2   
term_start_conflict                      0                  3   
term_end_conflict                        1                  1   
multi_integration                        1                  8   
evaluation_end_conflict                  0                  3   
loss_reason_conflict                     0                  4   
repeated_pair                            1                  4   

                         evaluation_end_conflict  loss_reason_conflict  \
stage_conflict                                 2                     0   
term_start_conflict                            6                     6   
term_end_conflict                              0                     0   
multi_integration                              3                     4   
evaluation_end_conflict                       11                     8   
loss_reason_conflict                           8                    10   
repeated_pair                                  0                     1   

                         repeated_pair  
stage_conflict                       2  
term_start_conflict                  1  
term_end_conflict                    1  
multi_integration                    4  
evaluation_end_conflict              0  
loss_reason_conflict                 1  
repeated_pair                        4
````

**Saída 4 · In [3]**


````text
OVERLAP_JSON {"stage_conflict":{"stage_conflict":5,"term_start_conflict":1,"term_end_conflict":1,"multi_integration":2,"evaluation_end_conflict":2,"loss_reason_conflict":0,"repeated_pair":2},"term_start_conflict":{"stage_conflict":1,"term_start_conflict":8,"term_end_conflict":0,"multi_integration":3,"evaluation_end_conflict":6,"loss_reason_conflict":6,"repeated_pair":1},"term_end_conflict":{"stage_conflict":1,"term_start_conflict":0,"term_end_conflict":1,"multi_integration":1,"evaluation_end_conflict":0,"loss_reason_conflict":0,"repeated_pair":1},"multi_integration":{"stage_conflict":2,"term_start_conflict":3,"term_end_conflict":1,"multi_integration":8,"evaluation_end_conflict":3,"loss_reason_conflict":4,"repeated_pair":4},"evaluation_end_conflict":{"stage_conflict":2,"term_start_conflict":6,"term_end_conflict":0,"multi_integration":3,"evaluation_end_conflict":11,"loss_reason_conflict":8,"repeated_pair":0},"loss_reason_conflict":{"stage_conflict":0,"term_start_conflict":6,"term_end_conflict":0,"multi_integration":4,"evaluation_end_conflict":8,"loss_reason_conflict":10,"repeated_pair":1},"repeated_pair":{"stage_conflict":2,"term_start_conflict":1,"term_end_conflict":1,"multi_integration":4,"evaluation_end_conflict":0,"loss_reason_conflict":1,"repeated_pair":4}}
FLAGS_JSON {"stage_conflict":5,"term_start_conflict":8,"term_end_conflict":1,"multi_integration":8,"evaluation_end_conflict":11,"loss_reason_conflict":10,"repeated_pair":4}
UNION 18 TOTAL_IDS 160 ROWS_IN_UNION 68
````

**Saída 5 · In [3]**


````text
                                                                                     pattern  \
0                                             evaluation_end_conflict + loss_reason_conflict   
1   term_start_conflict + multi_integration + evaluation_end_conflict + loss_reason_conflict   
2                       term_start_conflict + evaluation_end_conflict + loss_reason_conflict   
3                                              term_start_conflict + evaluation_end_conflict   
4                                                                          multi_integration   
5             term_start_conflict + multi_integration + loss_reason_conflict + repeated_pair   
6                                                 term_start_conflict + loss_reason_conflict   
7                                                          multi_integration + repeated_pair   
8                                                                             stage_conflict   
9                     stage_conflict + term_end_conflict + multi_integration + repeated_pair   
10                            stage_conflict + term_start_conflict + evaluation_end_conflict   
11                        multi_integration + evaluation_end_conflict + loss_reason_conflict   
12                                        stage_conflict + multi_integration + repeated_pair   
13                                                  stage_conflict + evaluation_end_conflict   

    ids  
0     3  
1     2  
2     2  
3     1  
4     1  
5     1  
6     1  
7     1  
8     1  
9     1  
10    1  
11    1  
12    1  
13    1
````

**Saída 6 · In [3]**

**B — sobreposição:** 18 de 160 IDs apresentam ao menos uma das sete variações/flags investigadas; 68 linhas pertencem a esses IDs. Soma das ocorrências dos flags: 47; IDs com duas ou mais flags: 16. A união conta entidades uma vez; variação não implica erro em todos os casos.

#### In [4] · Python


````python
import matplotlib.pyplot as plt
import numpy as np
fig,ax=plt.subplots(figsize=(10,max(4,len(affected)*.26)))
im=ax.imshow(affected[fcols].astype(int).values,aspect="auto",cmap="Blues",vmin=0,vmax=1)
ax.set_xticks(range(len(fcols)),[s.replace("_"," ") for s in fcols],rotation=38,ha="right")
ax.set_yticks(range(len(affected)),affected.index,fontsize=8)
ax.set_title("Flags observadas por Opportunity ID | 1 = ocorrência")
for row in range(len(affected)):
    for col in range(len(fcols)):
        if affected.iloc[row][fcols[col]]: ax.text(col,row,"1",ha="center",va="center",color="white",fontsize=8)
fig.tight_layout()
plt.show()
````

**Saída 1 · In [4]**

![Gráfico da célula 4](assets/cell_04_output_01.png)

## C. Exame forense dos conflitos de estágio
Comparar cada linha dos cinco IDs. Testar se as categorias ou modelos de integração diferem, se os campos contratuais distinguem os estados e se existem evidências contraditórias. Term End e Evaluation End Date não são timestamps de mudança de estágio. Partner Status descreve relação da conta e não comprova o resultado de uma oportunidade de expansão. Não escolher o estágio apenas pela presença de uma data.

#### In [5] · Python


````python
conflict_ids=flags.index[flags.stage_conflict]
detail=query("""
WITH bad AS (
 SELECT "Opportunity ID" FROM opportunities
 GROUP BY 1 HAVING COUNT(DISTINCT "Opportunity Stage")>1
)
SELECT o.source_row,o."Opportunity ID",o."Account",o."Opportunity Stage",
o."Data Category",o."Integration Model",o."Partner Status",o."Term Start",o."Term End",
o."Evaluation End Date",o."Loss Reason",o."Opportunity Type",o."Source Channel",
o."Est. Annual Deal Value"
FROM opportunities o JOIN bad USING ("Opportunity ID")
ORDER BY o."Opportunity ID",o."Opportunity Stage",o.source_row
""")
assert set(detail["Opportunity ID"])==set(conflict_ids)
audit=[]
for oid,d in detail.groupby("Opportunity ID"):
    won=d[d["Opportunity Stage"].eq("Closed Won")]
    lost=d[d["Opportunity Stage"].eq("Closed Lost")]
    wc,lc=set(won["Data Category"]),set(lost["Data Category"])
    wi,li=set(won["Integration Model"]),set(lost["Integration Model"])
    audit.append({"id":oid,"account":d["Account"].iloc[0],"same_category_across_stages":bool(wc&lc),"same_model_across_stages":bool(wi&li),
                  "won_categories":"; ".join(sorted(wc)),"lost_categories":"; ".join(sorted(lc)),
                  "won_models":"; ".join(sorted(wi)),"lost_models":"; ".join(sorted(li)),
                  "won_term_end_present":bool(won["Term End"].str.strip().ne("").all()),
                  "lost_term_end_present":bool(lost["Term End"].str.strip().ne("").any()),
                  "won_loss_reason_present":bool(won["Loss Reason"].str.strip().ne("").any()),
                  "lost_loss_reason_present":bool(lost["Loss Reason"].str.strip().ne("").all()),
                  "partner_statuses":"; ".join(sorted(set(d["Partner Status"])))})
forensic=pd.DataFrame(audit)
display(forensic.T)
print("CONFLICT_AUDIT_JSON",forensic.to_json(orient="records"))
note(f"**C — conflitos:** {len(forensic)} IDs; {int(forensic.same_category_across_stages.sum())} compartilham categoria entre Won/Lost, {int(forensic.same_model_across_stages.sum())} compartilham modelo de integração entre Won/Lost. Won com Term End preenchido: {int(forensic.won_term_end_present.sum())}; Lost com Term End preenchido: {int(forensic.lost_term_end_present.sum())}; Won com Loss Reason preenchido: {int(forensic.won_loss_reason_present.sum())}; Lost com Loss Reason preenchido em todas as linhas: {int(forensic.lost_loss_reason_present.sum())}. São evidências de preenchimento, não prova de ordem temporal ou validade de datas.")
````

**Saída 1 · In [5]**


````text
SQL executado:
WITH bad AS (
 SELECT "Opportunity ID" FROM opportunities
 GROUP BY 1 HAVING COUNT(DISTINCT "Opportunity Stage")>1
)
SELECT o.source_row,o."Opportunity ID",o."Account",o."Opportunity Stage",
o."Data Category",o."Integration Model",o."Partner Status",o."Term Start",o."Term End",
o."Evaluation End Date",o."Loss Reason",o."Opportunity Type",o."Source Channel",
o."Est. Annual Deal Value"
FROM opportunities o JOIN bad USING ("Opportunity ID")
ORDER BY o."Opportunity ID",o."Opportunity Stage",o.source_row

Resultado: 10 linha(s)
````

**Saída 2 · In [5]**


````text
   source_row      Opportunity ID               Account Opportunity Stage  \
0          42  006EY000002fCDRYA2  FareHarbor Analytics       Closed Lost   
1          41  006EY000002fCDRYA2  FareHarbor Analytics        Closed Won   
2          67  006EY000002l1FdYAI    NimbusOps Software       Closed Lost   
3          68  006EY000002l1FdYAI    NimbusOps Software        Closed Won   
4         158  006EY000002ojDcYAI    TallyStack Systems       Closed Lost   
5         157  006EY000002ojDcYAI    TallyStack Systems        Closed Won   
6          70  006EY0000033Rz3YAE    NimbusOps Software       Closed Lost   
7          69  006EY0000033Rz3YAE    NimbusOps Software        Closed Won   
8         138  006EY0000037UbQYAU  ServerSage Analytics       Closed Lost   
9         139  006EY0000037UbQYAU  ServerSage Analytics        Closed Won   

                 Data Category     Integration Model  Partner Status  \
0     Food Delivery Order Data  Aggregated Flat File  Signed Partner   
1          Travel Booking Data  Aggregated Flat File  Signed Partner   
2  Enterprise Cloud Spend Data   Raw Data Feed (API)  Signed Partner   
3  Enterprise Cloud Spend Data  Aggregated Flat File  Signed Partner   
4      Marketplace Seller Data  Aggregated Flat File  Signed Partner   
5  E-commerce Transaction Data  Aggregated Flat File  Signed Partner   
6  Enterprise Cloud Spend Data  Aggregated Flat File  Signed Partner   
7  Enterprise Cloud Spend Data   Raw Data Feed (API)  Signed Partner   
8     Food Delivery Order Data  Aggregated Flat File  Signed Partner   
9  Enterprise Cloud Spend Data  Aggregated Flat File  Signed Partner   

            Term Start             Term End  Evaluation End Date  \
0  2025-10-28 00:00:00                       2026-01-24 00:00:00   
1  2025-10-28 00:00:00  2026-04-29 00:00:00                        
2  2026-05-01 00:00:00  2027-04-30 00:00:00  2026-04-25 00:00:00   
3  2026-05-01 00:00:00  2026-04-30 00:00:00                        
4  2026-05-27 00:00:00                       2026-04-08 00:00:00   
5  2026-01-29 00:00:00  2027-01-28 00:00:00  2026-01-26 00:00:00   
6  2026-02-05 00:00:00                                             
7  2026-02-05 00:00:00  2026-04-30 00:00:00                        
8           2026-06-31  2026-09-24 00:00:00  2026-01-15 00:00:00   
9           2026-06-31  2026-09-24 00:00:00  2026-07-07 00:00:00   

                                 Loss Reason Opportunity Type  \
0                          Error / Duplicate  New Partnership   
1                                             New Partnership   
2  Bad Fit/Timing - Not a need/Deprioritized        Expansion   
3                                                   Expansion   
4  Bad Fit/Timing - Not a need/Deprioritized        Expansion   
5                                                   Expansion   
6                              Shutting down  New Partnership   
7                                             New Partnership   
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

**Saída 3 · In [5]**


````text
                                                    0  \
id                                 006EY000002fCDRYA2   
account                          FareHarbor Analytics   
same_category_across_stages                     False   
same_model_across_stages                         True   
won_categories                    Travel Booking Data   
lost_categories              Food Delivery Order Data   
won_models                       Aggregated Flat File   
lost_models                      Aggregated Flat File   
won_term_end_present                             True   
lost_term_end_present                           False   
won_loss_reason_present                         False   
lost_loss_reason_present                         True   
partner_statuses                       Signed Partner   

                                                       1  \
id                                    006EY000002l1FdYAI   
account                               NimbusOps Software   
same_category_across_stages                         True   
same_model_across_stages                           False   
won_categories               Enterprise Cloud Spend Data   
lost_categories              Enterprise Cloud Spend Data   
won_models                          Aggregated Flat File   
lost_models                          Raw Data Feed (API)   
won_term_end_present                                True   
lost_term_end_present                               True   
won_loss_reason_present                            False   
lost_loss_reason_present                            True   
partner_statuses                          Signed Partner   

                                                       2  \
id                                    006EY000002ojDcYAI   
account                               TallyStack Systems   
same_category_across_stages                        False   
same_model_across_stages                            True   
won_categories               E-commerce Transaction Data   
lost_categories                  Marketplace Seller Data   
won_models                          Aggregated Flat File   
lost_models                         Aggregated Flat File   
won_term_end_present                                True   
lost_term_end_present                              False   
won_loss_reason_present                            False   
lost_loss_reason_present                            True   
partner_statuses                          Signed Partner   

                                                       3  \
id                                    006EY0000033Rz3YAE   
account                               NimbusOps Software   
same_category_across_stages                         True   
same_model_across_stages                           False   
won_categories               Enterprise Cloud Spend Data   
lost_categories              Enterprise Cloud Spend Data   
won_models                           Raw Data Feed (API)   
lost_models                         Aggregated Flat File   
won_term_end_present                                True   
lost_term_end_present                              False   
won_loss_reason_present                            False   
lost_loss_reason_present                            True   
partner_statuses                          Signed Partner   

                                                       4  
id                                    006EY0000037UbQYAU  
account                             ServerSage Analytics  
same_category_across_stages                        False  
same_model_across_stages                            True  
won_categories               Enterprise Cloud Spend Data  
lost_categories                 Food Delivery Order Data  
won_models                          Aggregated Flat File  
lost_models                         Aggregated Flat File  
won_term_end_present                                True  
lost_term_end_present                               True  
won_loss_reason_present                            False  
lost_loss_reason_present                            True  
partner_statuses                          Signed Partner
````

**Saída 4 · In [5]**


````text
CONFLICT_AUDIT_JSON [{"id":"006EY000002fCDRYA2","account":"FareHarbor Analytics","same_category_across_stages":false,"same_model_across_stages":true,"won_categories":"Travel Booking Data","lost_categories":"Food Delivery Order Data","won_models":"Aggregated Flat File","lost_models":"Aggregated Flat File","won_term_end_present":true,"lost_term_end_present":false,"won_loss_reason_present":false,"lost_loss_reason_present":true,"partner_statuses":"Signed Partner"},{"id":"006EY000002l1FdYAI","account":"NimbusOps Software","same_category_across_stages":true,"same_model_across_stages":false,"won_categories":"Enterprise Cloud Spend Data","lost_categories":"Enterprise Cloud Spend Data","won_models":"Aggregated Flat File","lost_models":"Raw Data Feed (API)","won_term_end_present":true,"lost_term_end_present":true,"won_loss_reason_present":false,"lost_loss_reason_present":true,"partner_statuses":"Signed Partner"},{"id":"006EY000002ojDcYAI","account":"TallyStack Systems","same_category_across_stages":false,"same_model_across_stages":true,"won_categories":"E-commerce Transaction Data","lost_categories":"Marketplace Seller Data","won_models":"Aggregated Flat File","lost_models":"Aggregated Flat File","won_term_end_present":true,"lost_term_end_present":false,"won_loss_reason_present":false,"lost_loss_reason_present":true,"partner_statuses":"Signed Partner"},{"id":"006EY0000033Rz3YAE","account":"NimbusOps Software","same_category_across_stages":true,"same_model_across_stages":false,"won_categories":"Enterprise Cloud Spend Data","lost_categories":"Enterprise Cloud Spend Data","won_models":"Raw Data Feed (API)","lost_models":"Aggregated Flat File","won_term_end_present":true,"lost_term_end_present":false,"won_loss_reason_present":false,"lost_loss_reason_present":true,"partner_statuses":"Signed Partner"},{"id":"006EY0000037UbQYAU","account":"ServerSage Analytics","same_category_across_stages":false,"same_model_across_stages":true,"won_categories":"Enterprise Cloud Spend Data","lost_categories":"Food Delivery Order Data","won_models":"Aggregated Flat File","lost_models":"Aggregated Flat File","won_term_end_present":true,"lost_term_end_present":true,"won_loss_reason_present":false,"lost_loss_reason_present":true,"partner_statuses":"Signed Partner"}]
````

**Saída 5 · In [5]**

**C — conflitos:** 5 IDs; 2 compartilham categoria entre Won/Lost, 3 compartilham modelo de integração entre Won/Lost. Won com Term End preenchido: 5; Lost com Term End preenchido: 2; Won com Loss Reason preenchido: 0; Lost com Loss Reason preenchido em todas as linhas: 5. São evidências de preenchimento, não prova de ordem temporal ou validade de datas.

## D. Teste de hipótese: divergência está associada ao grão de integração/categoria?
Medir quais IDs com mais de uma integração ou categoria também possuem conflito de estágio; verificar se há conflitos em uma mesma combinação tripla. Uma associação pode apoiar a hipótese de alternativas de entrega, mas não comprova que essa seja a causa. Comparar grupos e denominadores.

#### In [6] · Python


````python
cross=query("""
WITH a AS (
 SELECT "Opportunity ID" AS id,
 COUNT(DISTINCT "Opportunity Stage") AS n_stages,
 COUNT(DISTINCT "Data Category") AS n_categories,
 COUNT(DISTINCT "Integration Model") AS n_models
 FROM opportunities GROUP BY 1
)
SELECT n_categories>1 AS multi_category,n_models>1 AS multi_model,
 COUNT(*) AS ids, COUNT(*) FILTER(WHERE n_stages>1) AS conflict_ids
FROM a GROUP BY 1,2 ORDER BY 1,2
""")
triple_stage=query("""
SELECT "Opportunity ID","Data Category","Integration Model",
 COUNT(DISTINCT "Opportunity Stage") AS stages
FROM opportunities GROUP BY 1,2,3 HAVING COUNT(DISTINCT "Opportunity Stage")>1
""")
display(pd.crosstab(flags.multi_integration,flags.stage_conflict,margins=True))
print("CROSS_JSON",cross.to_json(orient="records"))
note(f"**D — hipótese de grão:** {len(triple_stage)} combinações triplas com estágios conflitantes. Os cruzamentos mostram a concentração dos conflitos por variedade de categorias/modelos. Mesmo que nenhuma tripla tenha conflito, isso não prova que o estágio pertence à integração; o enunciado define o estágio como atributo do deal.")
````

**Saída 1 · In [6]**


````text
SQL executado:
WITH a AS (
 SELECT "Opportunity ID" AS id,
 COUNT(DISTINCT "Opportunity Stage") AS n_stages,
 COUNT(DISTINCT "Data Category") AS n_categories,
 COUNT(DISTINCT "Integration Model") AS n_models
 FROM opportunities GROUP BY 1
)
SELECT n_categories>1 AS multi_category,n_models>1 AS multi_model,
 COUNT(*) AS ids, COUNT(*) FILTER(WHERE n_stages>1) AS conflict_ids
FROM a GROUP BY 1,2 ORDER BY 1,2

Resultado: 4 linha(s)
````

**Saída 2 · In [6]**


````text
   multi_category  multi_model  ids  conflict_ids
0           False        False  126             0
1           False         True    2             2
2            True        False   26             3
3            True         True    6             0
````

**Saída 3 · In [6]**


````text
SQL executado:
SELECT "Opportunity ID","Data Category","Integration Model",
 COUNT(DISTINCT "Opportunity Stage") AS stages
FROM opportunities GROUP BY 1,2,3 HAVING COUNT(DISTINCT "Opportunity Stage")>1

Resultado: 0 linha(s)
````

**Saída 4 · In [6]**


````text
Empty DataFrame
Columns: [Opportunity ID, Data Category, Integration Model, stages]
Index: []
````

**Saída 5 · In [6]**


````text
stage_conflict     False  True  All
multi_integration                  
False                149     3  152
True                   6     2    8
All                  155     5  160
````

**Saída 6 · In [6]**


````text
CROSS_JSON [{"multi_category":false,"multi_model":false,"ids":126,"conflict_ids":0},{"multi_category":false,"multi_model":true,"ids":2,"conflict_ids":2},{"multi_category":true,"multi_model":false,"ids":26,"conflict_ids":3},{"multi_category":true,"multi_model":true,"ids":6,"conflict_ids":0}]
````

**Saída 7 · In [6]**

**D — hipótese de grão:** 0 combinações triplas com estágios conflitantes. Os cruzamentos mostram a concentração dos conflitos por variedade de categorias/modelos. Mesmo que nenhuma tripla tenha conflito, isso não prova que o estágio pertence à integração; o enunciado define o estágio como atributo do deal.

## E. Quantificar a consequência da ambiguidade
Cenários exclusivamente diagnósticos para dimensionar o impacto. Contar um ID por oportunidade e usar um único valor anual consistente por ID. Comparar: sem classificar os conflitos; classificar todos como Won; classificar todos como Lost. Esses extremos não são recomendações nem estimativas probabilísticas. São análise de sensibilidade do conjunto conhecido; não são KPIs finais, não consideram outros problemas de qualidade e não significam receita.

#### In [7] · Python


````python
ids=query("""
SELECT "Opportunity ID" AS id,
 COUNT(DISTINCT "Opportunity Stage") AS stages,
 MIN("Opportunity Stage") AS stage_if_unique,
 COUNT(DISTINCT TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS n_values,
 COUNT(*) FILTER(WHERE TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6)) IS NULL) AS invalid_value_rows,
 MAX(TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS annual_value
FROM opportunities GROUP BY 1
""")
assert ids.n_values.eq(1).all() and ids.invalid_value_rows.eq(0).all()
ids["status"]=ids.stage_if_unique.where(ids.stages.eq(1),"Ambiguous")
summary=ids.groupby("status").agg(ids=("id","size"),annual_value=("annual_value","sum"))
display(summary)
assert summary.ids.sum()==len(ids)
scenarios=[]
for label,policy in [("Conflitos separados","Ambiguous"),("Todos os conflitos Won","Closed Won"),("Todos os conflitos Lost","Closed Lost")]:
    assigned=ids.status.replace({"Ambiguous":policy})
    won=assigned.eq("Closed Won")
    lost=assigned.eq("Closed Lost")
    scenarios.append({"scenario":label,"won_ids":int(won.sum()),"lost_ids":int(lost.sum()),"ambiguous_ids":int(assigned.eq("Ambiguous").sum()),"evaluation_ids":int(assigned.eq("Data Evaluation").sum()),"resolved_closed_ids":int((won|lost).sum()),"diagnostic_win_rate":float(won.sum()/(won|lost).sum()),"diagnostic_won_annual_value":float(ids.loc[won,"annual_value"].sum())})
sc=pd.DataFrame(scenarios)
display(sc)
print("SCENARIOS_JSON",sc.to_json(orient="records"))
print("STATUS_SUMMARY_JSON",summary.reset_index().to_json(orient="records"))
note(f"**E — impacto:** {int(summary.loc['Ambiguous','ids'])} IDs ambíguos, valor anual estimado associado {float(summary.loc['Ambiguous','annual_value']):,.2f}. Cenários extremos de win rate diagnóstico: {sc.diagnostic_win_rate.min():.2%} a {sc.diagnostic_win_rate.max():.2%}; dependem da premissa de um valor por ID e de não haver outros problemas. O cenário separado é cobertura parcial, não win rate global certificado.")
````

**Saída 1 · In [7]**


````text
SQL executado:
SELECT "Opportunity ID" AS id,
 COUNT(DISTINCT "Opportunity Stage") AS stages,
 MIN("Opportunity Stage") AS stage_if_unique,
 COUNT(DISTINCT TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS n_values,
 COUNT(*) FILTER(WHERE TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6)) IS NULL) AS invalid_value_rows,
 MAX(TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS annual_value
FROM opportunities GROUP BY 1

Resultado: 160 linha(s)
````

**Saída 2 · In [7]**


````text
                      id  stages  stage_if_unique  n_values  \
0     006EY000002e1uuYAA       1  Data Evaluation         1   
1     006EY000002fBZQYA2       1      Closed Lost         1   
2     006EY000002fjiLYAZ       1       Closed Won         1   
3     006EY000002pjTWYAY       1      Closed Lost         1   
4     006EY000002pjc9YAA       1      Closed Lost         1   
5     006EY0000037lUiYAZ       1      Closed Lost         1   
6     006EY0000039C53YAE       1       Closed Won         1   
7     006EY000002eVXLYA9       1      Closed Lost         1   
8     006EY000002Y9qCYAS       1      Closed Lost         1   
9     006EY000002wtpnYAA       1      Closed Lost         1   
10    006EY000002hzfmYAG       1      Closed Lost         1   
11    006EY000002qxVsYAT       1      Closed Lost         1   
12    006EY0000033Rz3YAE       2      Closed Lost         1   
13   9006EY000002qcKoYAI       1      Closed Lost         1   
14    006EY000002qwPOYAY       1       Closed Won         1   
15    006EY000002UZKXYAL       1      Closed Lost         1   
16    006EY000002ZCxOYAW       1       Closed Won         1   
17    006EY000002gBCfYAM       1       Closed Won         1   
18    006EY000002e3y7YAZ       1  Data Evaluation         1   
19    006EY000002YVSRYA4       1       Closed Won         1   
20    006EY000002e3y7YAA       1      Closed Lost         1   
21    006EY000002Zh2OYAS       1      Closed Lost         1   
22    006EY000002fjiLYAQ       1      Closed Lost         1   
23    006EY000002sjcuYAA       1      Closed Lost         1   
24    006EY000002eZt2YAG       1      Closed Lost         1   
25    006EY000002eQ34YAE       1      Closed Lost         1   
26    006EY000002XyoaYAC       1  Data Evaluation         1   
27    006EY000002ZhkeYAC       1      Closed Lost         1   
28    006EY000002do9DYAI       1      Closed Lost         1   
29    006EY000002gcRiYAI       1      Closed Lost         1   
30    006EY000002e8hgYAA       1       Closed Won         1   
31    006EY000002aRBVYA2       1       Closed Won         1   
32    006EY000002qNc9YAE       1       Closed Won         1   
33    006EY000002f3bEYAQ       1  Data Evaluation         1   
34    006EY000002bnFZYAG       1       Closed Won         1   
35    006EY000002sPqXYAU       1      Closed Lost         1   
36    006EY000002pPYXYA2       1      Closed Lost         1   
37    006EY00000331XhYAI       1      Closed Lost         1   
38    006EY000002g3TfYAI       1      Closed Lost         1   
39    006EY000002fni4YAO       1      Closed Lost         1   
40    006EY000002y5hzYAA       1      Closed Lost         1   
41    006EY000002xEDOYA2       1      Closed Lost         1   
42    006EY000002uKG6YAM       1  Data Evaluation         1   
43    006EY000002e5cOYAQ       1       Closed Won         1   
44    006EY000002uCcsYAE       1      Closed Lost         1   
45    006EY000002yE1mYAE       1       Closed Won         1   
46    006EY000002plEpYAI       1      Closed Lost         1   
47    006EY000002Y9qCYAP       1      Closed Lost         1   
48    006EY000002gcRiYAG       1       Closed Won         1   
49    006EY000002eVhwYAE       1  Data Evaluation         1   
50    006EY000002qxVsYAI       1      Closed Lost         1   
51    006EY0000033RiQYAU       1      Closed Lost         1   
52    006EY00000383BzYAI       1  Data Evaluation         1   
53    006EY000002rYLFYA2       1      Closed Lost         1   
54    006EY000002rtOcYAI       1      Closed Lost         1   
55    006EY00000326RGYAY       1      Closed Lost         1   
56    006EY000002gBhVYAU       1       Closed Won         1   
57    006EY000002e8hgYAU       1       Closed Won         1   
58    006EY000002sOiPYAU       1      Closed Lost         1   
59    006EY000002sO8ZYAU       1       Closed Won         1   
60    006EY0000037lUiYAI       1       Closed Won         1   
61    006EY000002e3fwYAT       1       Closed Won         1   
62    006EY000002ZhomYAC       1      Closed Lost         1   
63    006EY000002dMpiYAT       1      Closed Lost         1   
64    006EY000002zRtZYAY       1      Closed Lost         1   
65    006EY000002Y9qCYAG       1      Closed Lost         1   
66    006EY000002gaQQYAY       1  Data Evaluation         1   
67    006EY000002gUNhYAM       1      Closed Lost         1   
68    006EY000002siU9YAI       1       Closed Won         1   
69    006EY000002mldoYAA       1       Closed Won         1   
70    006EY000002q16nYAA       1      Closed Lost         1   
71    006EY000002qSjDYAU       1  Data Evaluation         1   
72    006EY000002ifk0YAA       1       Closed Won         1   
73    006EY000002b95bYAA       1      Closed Lost         1   
74    006PL000005Kid7YAC       1      Closed Lost         1   
75    006EY000002agGOYAY       1      Closed Lost         1   
76    006EY000002qu5LYAQ       1      Closed Lost         1   
77    006EY000002lLd2YAE       1  Data Evaluation         1   
78    006EY000002ra1GYAQ       1      Closed Lost         1   
79    006EY000002hR5AYAU       1      Closed Lost         1   
80    006EY000002XybjYAC       1       Closed Won         1   
81    006EY000002sqWgYAI       1      Closed Lost         1   
82    006EY000002ZeV2YAZ       1      Closed Lost         1   
83    006EY000002YoB4YAK       1      Closed Lost         1   
84    006EY000002v528YAA       1      Closed Lost         1   
85    006EY000002qtXuYAI       1      Closed Lost         1   
86    006EY0000031CGQYA2       1      Closed Lost         1   
87    006EY000002agGOYA9       1      Closed Lost         1   
88    006EY000002zRtZYAU       1      Closed Lost         1   
89    006EY000002mmUQYAY       1  Data Evaluation         1   
90    006EY000002eqLkYAI       1      Closed Lost         1   
91    006EY000002ZCxOYAT       1       Closed Won         1   
92    006EY000002Yy5bYAC       1  Data Evaluation         1   
93    006EY000002u2iwYAA       1       Closed Won         1   
94    006EY000002j59qYAT       1      Closed Lost         1   
95    006EY000002ecLVYQW       1  Data Evaluation         1   
96    006EY000003DhdoYAC       1  Data Evaluation         1   
97    006EY000002eZt2YAE       1      Closed Lost         1   
98    006EY000002bFzkYAE       1      Closed Lost         1   
99    006EY000002ecLVYAY       1  Data Evaluation         1   
100   006EY000002pjcxYAA       1  Data Evaluation         1   
101   006EY000002jicNYAQ       1      Closed Lost         1   
102   006EY000002b95bYAZ       1      Closed Lost         1   
103   006EY000002Yng7YA9       1       Closed Won         1   
104   006EY000002gUNhYAG       1      Closed Lost         1   
105   006EY000003FuwBYAS       1       Closed Won         1   
106   006EY000002Z2O1YAK       1       Closed Won         1   
107   006EY000002YrqXYAS       1      Closed Lost         1   
108   006EY000002eUMOYA2       1       Closed Won         1   
109   006EY000002ZeV2YAK       1       Closed Won         1   
110   006EY000002qcKoYAI       1      Closed Lost         1   
111   006EY000002y6HvYAI       1      Closed Lost         1   
112   006EY000002qNA4YAM       1      Closed Lost         1   
113   006EY000002xuhsYAA       1      Closed Lost         1   
114   006EY000002eqKxYAI       1      Closed Lost         1   
115   006EY000002eqLkYA9       1      Closed Lost         1   
116   006EY000002qW2pYAE       1       Closed Won         1   
117   006EY000002do9DYAQ       1      Closed Lost         1   
118   006EY000002qJn5YAE       1      Closed Lost         1   
119   006EY000002oUEKYA2       1      Closed Lost         1   
120   006EY000002eqKxYAZ       1      Closed Lost         1   
121   006EY000002j59qYAA       1      Closed Lost         1   
122   006EY000002fCDRYA2       2      Closed Lost         1   
123   006EY000002nomaYAA       1      Closed Lost         1   
124   006EY000002UZKXYA4       1      Closed Lost         1   
125   006EY000002epKuYAI       1  Data Evaluation         1   
126   006EY000002wy1qYAA       1  Data Evaluation         1   
127   006EY000002hzfmYAA       1       Closed Won         1   
128   006EY000002l1FdYAI       2      Closed Lost         1   
129   006EY000002g2FyYAI       1      Closed Lost         1   
130   006EY000002fni4YAA       1      Closed Lost         1   
131   006EY000002eQ34YAP       1      Closed Lost         1   
132   006EY000002psDYYAY       1       Closed Won         1   
133   006EY000002fO9mYAE       1      Closed Lost         1   
134   006EY000002fO9mYAT       1      Closed Lost         1   
135   006EY0000030KWeYAM       1      Closed Lost         1   
136   006EY000002te8LYAQ       1      Closed Lost         1   
137   006EY000002e3fwYAA       1      Closed Lost         1   
138   006EY000002ZBQ2YAI       1      Closed Lost         1   
139   006EY000002g2EbYAI       1      Closed Lost         1   
140   006EY000002e2i8YAA       1       Closed Won         1   
141   006EY000002eVXLYA2       1      Closed Lost         1   
142   006EY0000037UbQYAU       2      Closed Lost         1   
143   006EY000002bnFZYAY       1      Closed Lost         1   
144   006EY000002ojDcYAI       2      Closed Lost         1   
145   006EY000002qNZAYA2       1      Closed Lost         1   
146   006EY000002qOCVYA2       1       Closed Won         1   
147   006EY000002eTdLYA9       1      Closed Lost         1   
148   006EY000002hj0MYAQ       1       Closed Won         1   
149   006EY000002fNvqYAE       1      Closed Lost         1   
150   006EY000002dMpiYAE       1       Closed Won         1   
151   006EY000002j4eXYAQ       1      Closed Lost         1   
152   006EY000002Yng7YAC       1      Closed Lost         1   
153   006EY000002qbJEYAY       1      Closed Lost         1   
154   006EY000002gTitYAE       1      Closed Lost         1   
155   006EY000002edFCYAY       1      Closed Lost         1   
156   006EY000002ZBQ2YAO       1      Closed Lost         1   
157   006EY000002i74oYAA       1      Closed Lost         1   
158   006EY000002oN8HYAU       1      Closed Lost         1   
159   006EY000002eTdLYAU       1      Closed Lost         1   

     invalid_value_rows  annual_value  
0                     0       25000.0  
1                     0       26167.0  
2                     0      253500.0  
3                     0      426000.0  
4                     0      850000.0  
5                     0      290004.0  
6                     0       30000.0  
7                     0      690000.0  
8                     0      775000.0  
9                     0      775000.0  
10                    0      145200.0  
11                    0      145200.0  
12                    0       65000.0  
13                    0      195000.0  
14                    0     1045000.0  
15                    0     1045000.0  
16                    0      781000.0  
17                    0      781000.0  
18                    0      150000.0  
19                    0     1188900.0  
20                    0       46000.0  
21                    0      144000.0  
22                    0      620000.0  
23                    0      620000.0  
24                    0       25000.0  
25                    0      455000.0  
26                    0       50000.0  
27                    0      396667.0  
28                    0       60000.0  
29                    0      650000.0  
30                    0      155000.0  
31                    0      380000.0  
32                    0      680004.0  
33                    0       60000.0  
34                    0      415008.0  
35                    0      230000.0  
36                    0      734545.0  
37                    0      574601.0  
38                    0      217000.0  
39                    0      150000.0  
40                    0       26167.0  
41                    0       80000.0  
42                    0       60000.0  
43                    0      850000.0  
44                    0      200000.0  
45                    0      190000.0  
46                    0      713000.0  
47                    0      775000.0  
48                    0      510000.0  
49                    0       15000.0  
50                    0       65000.0  
51                    0       65000.0  
52                    0       85000.0  
53                    0      132171.0  
54                    0      485000.0  
55                    0      200000.0  
56                    0     1188900.0  
57                    0      592000.0  
58                    0      620000.0  
59                    0       73500.0  
60                    0      340216.0  
61                    0      340216.0  
62                    0      396667.0  
63                    0      650000.0  
64                    0      600000.0  
65                    0      345600.0  
66                    0       25000.0  
67                    0      512000.0  
68                    0      680004.0  
69                    0      321481.0  
70                    0      321481.0  
71                    0       15000.0  
72                    0       35000.0  
73                    0      230000.0  
74                    0      734545.0  
75                    0      574601.0  
76                    0      100000.0  
77                    0       56512.0  
78                    0       80000.0  
79                    0      426000.0  
80                    0      850000.0  
81                    0      171000.0  
82                    0      200000.0  
83                    0      713000.0  
84                    0      713000.0  
85                    0      775000.0  
86                    0      145200.0  
87                    0      446004.0  
88                    0      120000.0  
89                    0       60000.0  
90                    0      195000.0  
91                    0      781000.0  
92                    0       24996.0  
93                    0      340216.0  
94                    0      455000.0  
95                    0       60000.0  
96                    0       80000.0  
97                    0      600000.0  
98                    0      600000.0  
99                    0       20000.0  
100                   0      100000.0  
101                   0      345000.0  
102                   0      512000.0  
103                   0      102000.0  
104                   0      321481.0  
105                   0      262500.0  
106                   0      415008.0  
107                   0      574601.0  
108                   0      217000.0  
109                   0       63000.0  
110                   0      100000.0  
111                   0      100000.0  
112                   0      698000.0  
113                   0      698000.0  
114                   0      854000.0  
115                   0      508000.0  
116                   0      305000.0  
117                   0      426000.0  
118                   0      426000.0  
119                   0      850000.0  
120                   0      107000.0  
121                   0      713000.0  
122                   0      293000.0  
123                   0      293000.0  
124                   0      690000.0  
125                   0       30000.0  
126                   0       60000.0  
127                   0      145200.0  
128                   0       65000.0  
129                   0      120000.0  
130                   0      132171.0  
131                   0      200000.0  
132                   0      781000.0  
133                   0      485000.0  
134                   0     1188900.0  
135                   0       83548.0  
136                   0       46000.0  
137                   0       75000.0  
138                   0       75000.0  
139                   0       30000.0  
140                   0      116000.0  
141                   0      396667.0  
142                   0      396667.0  
143                   0       60000.0  
144                   0      155000.0  
145                   0      155000.0  
146                   0      141000.0  
147                   0      141000.0  
148                   0      225000.0  
149                   0      250000.0  
150                   0      415008.0  
151                   0       35000.0  
152                   0      734545.0  
153                   0      574601.0  
154                   0       65000.0  
155                   0      100000.0  
156                   0      698000.0  
157                   0      854000.0  
158                   0      508000.0  
159                   0      508000.0
````

**Saída 3 · In [7]**


````text
                 ids  annual_value
status                            
Ambiguous          5      974667.0
Closed Lost      101    39482334.0
Closed Won        36    15989661.0
Data Evaluation   18      976508.0
````

**Saída 4 · In [7]**


````text
                  scenario  won_ids  lost_ids  ambiguous_ids  evaluation_ids  \
0      Conflitos separados       36       101              5              18   
1   Todos os conflitos Won       41       101              0              18   
2  Todos os conflitos Lost       36       106              0              18   

   resolved_closed_ids  diagnostic_win_rate  diagnostic_won_annual_value  
0                  137             0.262774                   15989661.0  
1                  142             0.288732                   16964328.0  
2                  142             0.253521                   15989661.0
````

**Saída 5 · In [7]**


````text
SCENARIOS_JSON [{"scenario":"Conflitos separados","won_ids":36,"lost_ids":101,"ambiguous_ids":5,"evaluation_ids":18,"resolved_closed_ids":137,"diagnostic_win_rate":0.2627737226,"diagnostic_won_annual_value":15989661.0},{"scenario":"Todos os conflitos Won","won_ids":41,"lost_ids":101,"ambiguous_ids":0,"evaluation_ids":18,"resolved_closed_ids":142,"diagnostic_win_rate":0.2887323944,"diagnostic_won_annual_value":16964328.0},{"scenario":"Todos os conflitos Lost","won_ids":36,"lost_ids":106,"ambiguous_ids":0,"evaluation_ids":18,"resolved_closed_ids":142,"diagnostic_win_rate":0.2535211268,"diagnostic_won_annual_value":15989661.0}]
STATUS_SUMMARY_JSON [{"status":"Ambiguous","ids":5,"annual_value":974667.0},{"status":"Closed Lost","ids":101,"annual_value":39482334.0},{"status":"Closed Won","ids":36,"annual_value":15989661.0},{"status":"Data Evaluation","ids":18,"annual_value":976508.0}]
````

**Saída 6 · In [7]**

**E — impacto:** 5 IDs ambíguos, valor anual estimado associado 974,667.00. Cenários extremos de win rate diagnóstico: 25.35% a 28.87%; dependem da premissa de um valor por ID e de não haver outros problemas. O cenário separado é cobertura parcial, não win rate global certificado.

## F. Disposição candidata, não tratamento
Preservar a linha original; representar associações no grão observado, se único, com dimensão de categoria e integração ou associação própria. Agregar valor no grão ID apenas mediante premissa explicitada de valor contratual por oportunidade. Preservar todos os estados observados; não promover Won nem Lost por conveniência. Candidato conservador: status analítico Ambiguous para os IDs conflitantes, manter flag e valores, expor cobertura e cenários. Para a planilha final, se necessário escolher regra operacional, documentar evidência, hipótese e risco residual. A confirmação do estágio real exige CRM/histórico ou esclarecimento do responsável. Não declarar gate final.

#### In [8] · Python


````python
note("**Disposição candidata:** manter Bronze intacta; chave tripla como grão técnico candidato se o teste passar, sem declarar semântica confirmada. Preservar as associações e diferenças de atributos. Separar os IDs conflitantes para a classificação de estágio; reportar impacto e alternativas. Não descartar valores nem atribuir estágio com base em datas não equivalentes a histórico. Próxima investigação: Call Data. Regras finais e Silver somente após completar Data Quality.")
con.close()
assert all(hashlib.sha256((BRONZE/name).read_bytes()).hexdigest()==h for name,h in hashes.items())
assert hashlib.sha256(source.read_bytes()).hexdigest()==source_hash
note("Fonte e Bronze preservadas. Nenhuma correção aplicada.")
(OUT/"DQ_FORENSIC_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
sc.to_csv(OUT/"DQ_FORENSIC_SCENARIOS.csv",index=False)
print("FORENSIC QUALITY TESTS COMPLETE")
````

**Saída 1 · In [8]**

**Disposição candidata:** manter Bronze intacta; chave tripla como grão técnico candidato se o teste passar, sem declarar semântica confirmada. Preservar as associações e diferenças de atributos. Separar os IDs conflitantes para a classificação de estágio; reportar impacto e alternativas. Não descartar valores nem atribuir estágio com base em datas não equivalentes a histórico. Próxima investigação: Call Data. Regras finais e Silver somente após completar Data Quality.

**Saída 2 · In [8]**

Fonte e Bronze preservadas. Nenhuma correção aplicada.

**Saída 3 · In [8]**


````text
FORENSIC QUALITY TESTS COMPLETE
````

