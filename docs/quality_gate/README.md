# Data Quality 03.7 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/03_7_quality_gate.executed.ipynb)

# 03.7 | Quality Gate — contrato de entrada da Silver

Modo Teacher: consolidar evidências 03.1–03.6; definir políticas operacionais para o case e critérios de aceitação. Gate de entrada proposto: aprovado com restrições **para implementar Silver**, não certificação de acurácia, nem gate pós-tratamento. Sem alterar Bronze ou construir Silver. As decisões analíticas são premissas explícitas, sujeitas à revisão de Julio e à confirmação comercial quando possível.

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
calls=pd.read_csv(BRONZE/"call_data.csv",dtype=str,keep_default_na=False,skip_blank_lines=False)
calls.insert(0,"source_row",range(2,len(calls)+2))
channels=pd.read_csv(BRONZE/"channel_activity.csv",dtype=str,keep_default_na=False,skip_blank_lines=False)
channels.insert(0,"source_row",range(2,len(channels)+2))
con.register("calls",calls)
con.register("channels",channels)
assert con.execute('SELECT COUNT(*) FROM bronze.bronze.opportunity_data').fetchone()[0] == len(opp)+1
findings=["# Data Quality 03.7 | Quality Gate",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def query(sql):
    print("SQL executado:\n"+sql.strip()+"\n")
    r=con.execute(sql).df()
    print(f"Resultado: {len(r)} linha(s)")
    display(r)
    return r
def note(s):
    findings.append(s)
    display(Markdown(s))
print("DuckDB",duckdb.__version__,"| Linhas Opportunity Data",len(opp),"| SHA256",source_hash)
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | Linhas Opportunity Data 253 | SHA256 42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede
````

## A. Contrato do case e reconciliação das fontes
Ler templates originais da Bronze para não perder nenhum campo solicitado. As planilhas finais continuam formula-driven. Conferir que todos os sidecars publicados correspondem à fonte e ao grão correto; comparar resultados-chave com novas consultas. Não somar flags de grãos diferentes.

#### In [2] · Python


````python
for filename in ["tracker_template.csv","summary_template.csv"]:
    print(filename)
    display(pd.read_csv(BRONZE/filename,header=None,dtype=str,keep_default_na=False))
source_counts=query("""
SELECT 'Opportunity Data' AS source,COUNT(*) AS raw_rows FROM opportunities
UNION ALL SELECT 'Call Data',COUNT(*) FROM calls
UNION ALL SELECT 'Channel Activity',COUNT(*) FROM channels
""")
paths={"forensic":("quality_forensic/DQ_FORENSIC_FLAGS.csv",opp["Opportunity ID"].drop_duplicates(),"Opportunity ID"),
"calls":("quality_calls/DQ_CALL_FLAGS.csv",calls.source_row,"source_row"),
"temporal":("quality_temporal/DQ_TEMPORAL_FLAGS.csv",opp.source_row,"source_row"),
"channels":("quality_channels/DQ_CHANNEL_FLAGS.csv",channels.source_row,"source_row"),
"conditional":("quality_conditional/DQ_CONDITIONAL_FLAGS.csv",opp.source_row,"source_row")}
sidecars={}
checks=[]
for label,(path,expected,key) in paths.items():
    df=pd.read_csv(ROOT/"docs"/path)
    assert key in df.columns,(label,df.columns)
    assert df[key].is_unique and set(df[key].astype(str))==set(expected.astype(str)),label
    sidecars[label]=df
    checks.append({"evidence":label,"grain":key,"rows":len(df),"unique":True,"coverage_exact":True,"sha256":hashlib.sha256((ROOT/"docs"/path).read_bytes()).hexdigest()})
display(pd.DataFrame(checks))
print("SOURCE_COUNTS_JSON",source_counts.to_json(orient="records"))
note("**A:** cinco sidecars publicados reconciliados por chave, com cobertura exata e unicidade. O registro 03.1 é por regra e será incorporado abaixo. Hashes identificam os artefatos lidos; isto não certifica dados do CRM externo.")
````

**Saída 1 · In [2]**


````text
tracker_template.csv
````

**Saída 2 · In [2]**


````text
        0       1                       2                   3   \
0  Account  Status  Est. Annual Deal Value  Partnerships Owner   

                    4          5                 6               7   \
0  Data Strategy Owner  Team Name  Data Category(s)  Source Channel   

           8         9                 10                                  11  \
0  Term Start  Term End  Opportunity Type  Loss Reason (Only for Closed Lost)   

                    12                    13  
0  Calls Last 6 Months  Calls Last 12 Months
````

**Saída 3 · In [2]**


````text
summary_template.csv
````

**Saída 4 · In [2]**


````text
                    0                 1                    2  \
0   By Source Channel                                          
1                       Outreach Volume        Meetings Held   
2               Total                                          
3     Channel Example               120                   46   
4                                                              
5                                                              
6             By Team                                          
7                      Live Evaluations  Evaluation Pipeline   
8               Total                                          
9        Team Example                 1                10000   
10                                                             
11                                                             
12   By Data Category                                          
13                     Live Evaluations  Evaluation Pipeline   
14              Total                                          
15   Category Example                 1                10000   

                    3                   4                   5  \
0                                                               
1       Opportunities   Won Opportunities  Lost Opportunities   
2                                                               
3                  20                  10                   7   
4                                                               
5                                                               
6                                                               
7   Won Opportunities  Lost Opportunities            Win Rate   
8                                                               
9                   1                   1                 0.5   
10                                                              
11                                                              
12                                                              
13  Won Opportunities  Lost Opportunities            Win Rate   
14                                                              
15                  1                   1                 0.5   

                   6                    7                     8  \
0                                                                 
1   Live Evaluations             Win Rate        Won Deal Value   
2                                                                 
3                  3                 0.59               2150000   
4                                                                 
5                                                                 
6                                                                 
7     Won Deal Value  Calls Last 6 Months  Calls Last 12 Months   
8                                                                 
9              10000                    2                     4   
10                                                                
11                                                                
12                                                                
13    Won Deal Value  Calls Last 6 Months  Calls Last 12 Months   
14                                                                
15             10000                    2                     4   

                        9  
0                          
1   Won Value per Meeting  
2                          
3                   46739  
4                          
5                          
6                          
7                          
8                          
9                          
10                         
11                         
12                         
13                         
14                         
15
````

**Saída 5 · In [2]**


````text
SQL executado:
SELECT 'Opportunity Data' AS source,COUNT(*) AS raw_rows FROM opportunities
UNION ALL SELECT 'Call Data',COUNT(*) FROM calls
UNION ALL SELECT 'Channel Activity',COUNT(*) FROM channels

Resultado: 3 linha(s)
````

**Saída 6 · In [2]**


````text
             source  raw_rows
0  Opportunity Data       253
1         Call Data       867
2  Channel Activity        35
````

**Saída 7 · In [2]**


````text
      evidence           grain  rows  unique  coverage_exact  \
0     forensic  Opportunity ID   160    True            True   
1        calls      source_row   867    True            True   
2     temporal      source_row   253    True            True   
3     channels      source_row    35    True            True   
4  conditional      source_row   253    True            True   

                                                             sha256  
0  5a154b76b60136e1eaa49217f0e1b1e8d8345361c7b0d4a185183c877ab1c2be  
1  cb2dc9226473c9d182306271302a4a22d7c439ecd2ec69ae496ec7ce09febf7e  
2  b7a1503e6a1d962232c4a0ce2126663d50b106427063b8319bc78132d65a899c  
3  c17e8e533533e5e6c9f4763e4b94ec0f6a8eda79d9e99f91409e46ae6e13b754  
4  a0013c08ca4bdffcd125e0d8866791fb63c64f2edbf6578f5081eafc573183c0
````

**Saída 8 · In [2]**


````text
SOURCE_COUNTS_JSON [{"source":"Opportunity Data","raw_rows":253},{"source":"Call Data","raw_rows":867},{"source":"Channel Activity","raw_rows":35}]
````

**Saída 9 · In [2]**

**A:** cinco sidecars publicados reconciliados por chave, com cobertura exata e unicidade. O registro 03.1 é por regra e será incorporado abaixo. Hashes identificam os artefatos lidos; isto não certifica dados do CRM externo.

## B. Reconciliar identidade e status
Política operacional proposta: preservar ID textual, inclusive o ID de formato anômalo, pois a normalização colide com conta distinta. Uma oportunidade por ID; manter todas as combinações ID-categoria-integração como detalhe rastreável. Status único observado vira status analítico; os cinco casos com estados incompatíveis viram Ambiguous (não estágio oficial do CRM). Não escolher Won/Lost arbitrariamente. Estágio por ID governa métricas de negócio; detalhe preserva estágios brutos. Valor anual é medida do acordo, assumida uma vez por ID, não receita nem caixa. Moeda não confirmada.

#### In [3] · Python


````python
id_check=query("""
WITH g AS (
 SELECT "Opportunity ID" id, COUNT(DISTINCT "Account") AS n_accounts,
 COUNT(DISTINCT "Team Name") AS n_teams,COUNT(DISTINCT "Source Channel") AS n_channels,
 COUNT(DISTINCT "Consolidated Owner") AS n_owners,
 COUNT(DISTINCT "Opportunity Stage") AS n_stages,
 COUNT(DISTINCT TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS n_values
 FROM opportunities GROUP BY 1
)
SELECT COUNT(*) AS ids,COUNT(*) FILTER(WHERE n_accounts<>1) AS account_conflicts,
 COUNT(*) FILTER(WHERE n_teams<>1) AS team_conflicts,
 COUNT(*) FILTER(WHERE n_channels<>1) AS channel_conflicts,
 COUNT(*) FILTER(WHERE n_owners<>1) AS reporting_owner_conflicts,
 COUNT(*) FILTER(WHERE n_stages>1) AS ambiguous_ids,
 COUNT(*) FILTER(WHERE n_values<>1) AS value_conflicts FROM g
""")
grain=query("""
SELECT COUNT(*) AS raw_rows,
 COUNT(DISTINCT ("Opportunity ID","Data Category","Integration Model")) AS triples,
 COUNT(DISTINCT ("Opportunity ID","Data Category")) AS pairs
FROM opportunities
""")
ids=query("""
SELECT "Opportunity ID" AS id,MIN("Account") AS account,MIN("Team Name") AS team,
 MIN("Source Channel") AS channel,
 CASE WHEN COUNT(DISTINCT "Opportunity Stage")=1 THEN MIN("Opportunity Stage") ELSE 'Ambiguous' END AS analytic_status,
 MAX(TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS annual_value
FROM opportunities GROUP BY 1
""")
assert id_check.loc[0,["account_conflicts","team_conflicts","channel_conflicts","reporting_owner_conflicts","value_conflicts"]].eq(0).all()
assert int(grain.triples.iloc[0])==len(opp)
assert len(ids)==160 and ids.account.nunique()==83
status=ids.groupby("analytic_status").agg(ids=("id","size"),annual_value=("annual_value","sum")).reset_index()
display(status)
print("STATUS_JSON",status.to_json(orient="records"))
print("GRAIN_JSON",grain.to_json(orient="records"))
note("**B:** proposta de uma linha por ID preserva todas as categorias/integrações em detalhe. Status Ambiguous mantém o ID no total de oportunidades, mas fora do numerador e denominador do Win Rate entre fechados classificados. Reportar quantidade, valor e cobertura ambígua separadamente; mostrar sensibilidade quando material.")
````

**Saída 1 · In [3]**


````text
SQL executado:
WITH g AS (
 SELECT "Opportunity ID" id, COUNT(DISTINCT "Account") AS n_accounts,
 COUNT(DISTINCT "Team Name") AS n_teams,COUNT(DISTINCT "Source Channel") AS n_channels,
 COUNT(DISTINCT "Consolidated Owner") AS n_owners,
 COUNT(DISTINCT "Opportunity Stage") AS n_stages,
 COUNT(DISTINCT TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS n_values
 FROM opportunities GROUP BY 1
)
SELECT COUNT(*) AS ids,COUNT(*) FILTER(WHERE n_accounts<>1) AS account_conflicts,
 COUNT(*) FILTER(WHERE n_teams<>1) AS team_conflicts,
 COUNT(*) FILTER(WHERE n_channels<>1) AS channel_conflicts,
 COUNT(*) FILTER(WHERE n_owners<>1) AS reporting_owner_conflicts,
 COUNT(*) FILTER(WHERE n_stages>1) AS ambiguous_ids,
 COUNT(*) FILTER(WHERE n_values<>1) AS value_conflicts FROM g

Resultado: 1 linha(s)
````

**Saída 2 · In [3]**


````text
   ids  account_conflicts  team_conflicts  channel_conflicts  \
0  160                  0               0                  0   

   reporting_owner_conflicts  ambiguous_ids  value_conflicts  
0                          0              5                0
````

**Saída 3 · In [3]**


````text
SQL executado:
SELECT COUNT(*) AS raw_rows,
 COUNT(DISTINCT ("Opportunity ID","Data Category","Integration Model")) AS triples,
 COUNT(DISTINCT ("Opportunity ID","Data Category")) AS pairs
FROM opportunities

Resultado: 1 linha(s)
````

**Saída 4 · In [3]**


````text
   raw_rows  triples  pairs
0       253      253    246
````

**Saída 5 · In [3]**


````text
SQL executado:
SELECT "Opportunity ID" AS id,MIN("Account") AS account,MIN("Team Name") AS team,
 MIN("Source Channel") AS channel,
 CASE WHEN COUNT(DISTINCT "Opportunity Stage")=1 THEN MIN("Opportunity Stage") ELSE 'Ambiguous' END AS analytic_status,
 MAX(TRY_CAST("Est. Annual Deal Value" AS DECIMAL(38,6))) AS annual_value
FROM opportunities GROUP BY 1

Resultado: 160 linha(s)
````

**Saída 6 · In [3]**


````text
                      id                    account           team  \
0     006EY000002qW2pYAE   CloudLedger Technologies       The Mavs   
1     006EY000002do9DYAQ          Covalent Insights    Gold Golems   
2     006EY000002qJn5YAE          Covalent Insights    Gold Golems   
3     006EY000002oUEKYA2          DataHarvest Group    Gold Golems   
4     006EY000002eqKxYAZ        OptiCloud Analytics        Up Only   
5     006EY000002j59qYAA        SwipeWorks Payments    Gold Golems   
6     006EY000002fCDRYA2       FareHarbor Analytics        Up Only   
7     006EY000002nomaYAA       FareHarbor Analytics        Up Only   
8     006EY000002UZKXYA4         SplitPay Financial    Gold Golems   
9     006EY000002epKuYAI            StackMeter Labs    Gold Golems   
10    006EY000002wy1qYAA            Brightmesh Data    Gold Golems   
11    006EY000002hzfmYAA           TableTap Systems    Gold Golems   
12    006EY000002l1FdYAI         NimbusOps Software       The Mavs   
13    006EY000002g2FyYAI   PlateRunner Technologies    Gold Golems   
14    006EY000002fni4YAA        InstallMint Lending    Gold Golems   
15    006EY000002eQ34YAP         Datagrove Holdings    Gold Golems   
16    006EY000002psDYYAY     CoreSpend Technologies    Gold Golems   
17    006EY000002fO9mYAE        CourierDish Systems    Gold Golems   
18    006EY000002fO9mYAT        Panorama Data Group    Gold Golems   
19    006EY0000030KWeYAM         InfraTrack Systems       The Mavs   
20    006EY000002te8LYAQ         MealRoute Software    Gold Golems   
21    006EY000002e3fwYAA            Checkout Harbor    Gold Golems   
22    006EY000002ZBQ2YAI            Checkout Harbor    Gold Golems   
23    006EY000002g2EbYAI     OpsLedger Technologies    Gold Golems   
24    006EY000002e2i8YAA         Arclight Analytics    Gold Golems   
25    006EY000002eVXLYA2       ServerSage Analytics       The Mavs   
26    006EY0000037UbQYAU       ServerSage Analytics       The Mavs   
27    006EY000002bnFZYAY           Vectorpath Group    Gold Golems   
28    006EY000002ojDcYAI         TallyStack Systems    Gold Golems   
29    006EY000002qNZAYA2         TallyStack Systems    Gold Golems   
30    006EY000002qOCVYA2      Halcyon Commerce Tech    Gold Golems   
31    006EY000002eTdLYA9      Halcyon Commerce Tech    Gold Golems   
32    006EY000002hj0MYAQ         BillPrism Software       The Mavs   
33    006EY000002fNvqYAE             Signal Foundry    Gold Golems   
34    006EY000002dMpiYAE          VoyageIQ Software    Gold Golems   
35    006EY000002j4eXYAQ       CapacityHub Software       The Mavs   
36    006EY000002Yng7YAC            CloudTally Labs    Gold Golems   
37    006EY000002qbJEYAY         StaySignal Systems        Up Only   
38    006EY000002gTitYAE         Pinefield Software        Up Only   
39    006EY000002edFCYAY        ArtisanCart Systems    Gold Golems   
40    006EY000002ZBQ2YAO        StackAudit Software    Gold Golems   
41    006EY000002i74oYAA   RetailRiver Technologies    Gold Golems   
42    006EY000002oN8HYAU        Parcelmint Commerce  Market Makers   
43    006EY000002eTdLYAU        Parcelmint Commerce  Market Makers   
44    006EY000002e1uuYAA   CloudLedger Technologies       The Mavs   
45    006EY000002fBZQYA2         SpendGrid Software       The Mavs   
46    006EY000002fjiLYAZ            Signalwood Data    Gold Golems   
47    006EY000002pjTWYAY          Covalent Insights    Gold Golems   
48    006EY000002pjc9YAA          DataHarvest Group    Gold Golems   
49    006EY0000037lUiYAZ   MonsoonCart Technologies  Market Makers   
50    006EY0000039C53YAE       Lumenfield Analytics    Gold Golems   
51    006EY000002eVXLYA9         SplitPay Financial    Gold Golems   
52    006EY000002Y9qCYAS    ShopStream Technologies    Gold Golems   
53    006EY000002wtpnYAA    ShopStream Technologies    Gold Golems   
54    006EY000002hzfmYAG           TableTap Systems    Gold Golems   
55    006EY000002qxVsYAT           TableTap Systems    Gold Golems   
56    006EY0000033Rz3YAE         NimbusOps Software       The Mavs   
57   9006EY000002qcKoYAI          OrderLoop Systems    Gold Golems   
58    006EY000002qwPOYAY          Measurelane Group    Gold Golems   
59    006EY000002UZKXYAL          Measurelane Group    Gold Golems   
60    006EY000002ZCxOYAW     CoreSpend Technologies    Gold Golems   
61    006EY000002gBCfYAM     CoreSpend Technologies    Gold Golems   
62    006EY000002e3y7YAZ          TrueNorth Signals    Gold Golems   
63    006EY000002YVSRYA4        Panorama Data Group    Gold Golems   
64    006EY000002e3y7YAA         MealRoute Software    Gold Golems   
65    006EY000002Zh2OYAS      PacificBasket Systems  Market Makers   
66    006EY000002fjiLYAQ         BlueStack Software    Gold Golems   
67    006EY000002sjcuYAA         BlueStack Software    Gold Golems   
68    006EY000002eZt2YAG        MeterPoint Software    Gold Golems   
69    006EY000002eQ34YAE           DashKitchen Labs    Gold Golems   
70    006EY000002XyoaYAC   Keystone Data Collective    Gold Golems   
71    006EY000002ZhkeYAC       ServerSage Analytics       The Mavs   
72    006EY000002do9DYAI           Vectorpath Group    Gold Golems   
73    006EY000002gcRiYAI              PayLater Labs    Gold Golems   
74    006EY000002e8hgYAA         TallyStack Systems    Gold Golems   
75    006EY000002aRBVYA2        CloudQuanta Systems       The Mavs   
76    006EY000002qNc9YAE      RateCard Technologies    Gold Golems   
77    006EY000002f3bEYAQ             Signal Foundry    Gold Golems   
78    006EY000002bnFZYAG          VoyageIQ Software    Gold Golems   
79    006EY000002sPqXYAU  WorkloadWise Technologies        Up Only   
80    006EY000002pPYXYA2            CloudTally Labs    Gold Golems   
81    006EY00000331XhYAI         StaySignal Systems        Up Only   
82    006EY000002g3TfYAI       InfraSpend Analytics  Market Makers   
83    006EY000002fni4YAO     Redline Retail Systems        Up Only   
84    006EY000002ra1GYAQ     AndesCart Technologies    Gold Golems   
85    006EY000002hR5AYAU          Covalent Insights    Gold Golems   
86    006EY000002XybjYAC          DataHarvest Group    Gold Golems   
87    006EY000002sqWgYAI           ArchipelCommerce    Gold Golems   
88    006EY000002ZeV2YAZ         Cartwheel Commerce    Gold Golems   
89    006EY000002YoB4YAK        SwipeWorks Payments    Gold Golems   
90    006EY000002v528YAA        SwipeWorks Payments    Gold Golems   
91    006EY000002qtXuYAI    ShopStream Technologies    Gold Golems   
92    006EY0000031CGQYA2           TableTap Systems    Gold Golems   
93    006EY000002agGOYA9          BasketIQ Software    Gold Golems   
94    006EY000002zRtZYAU   PlateRunner Technologies    Gold Golems   
95    006EY000002mmUQYAY         Crosspoint Signals    Gold Golems   
96    006EY000002eqLkYAI          OrderLoop Systems    Gold Golems   
97    006EY000002ZCxOYAT     CoreSpend Technologies    Gold Golems   
98    006EY000002Yy5bYAC        MeterPoint Software    Gold Golems   
99    006EY000002u2iwYAA        StoreCraft Software  Market Makers   
100   006EY000002j59qYAT           DashKitchen Labs    Gold Golems   
101   006EY000002ecLVYQW              Seamline Data        Up Only   
102   006EY000003DhdoYAC           Vectorpath Group    Gold Golems   
103   006EY000002eZt2YAE         TripLedger Systems    Gold Golems   
104   006EY000002bFzkYAE         TripLedger Systems    Gold Golems   
105   006EY000002ecLVYAY       MerchantNest Systems        Up Only   
106   006EY000002pjcxYAA        Broadside Analytics        Up Only   
107   006EY000002jicNYAQ    OrderFleet Technologies       The Mavs   
108   006EY000002b95bYAZ         PlatformPulse Labs    Gold Golems   
109   006EY000002Yng7YA9           UsageIQ Software    Gold Golems   
110   006EY000002gUNhYAG    SpendScope Technologies    Gold Golems   
111   006EY000003FuwBYAS          NodeMeter Systems       The Mavs   
112   006EY000002Z2O1YAK          VoyageIQ Software    Gold Golems   
113   006EY000002YrqXYAS         StaySignal Systems        Up Only   
114   006EY000002eUMOYA2       InfraSpend Analytics  Market Makers   
115   006EY000002ZeV2YAK        MakerStall Commerce    Gold Golems   
116   006EY000002qcKoYAI        ArtisanCart Systems    Gold Golems   
117   006EY000002y6HvYAI        ArtisanCart Systems    Gold Golems   
118   006EY000002qNA4YAM        StackAudit Software    Gold Golems   
119   006EY000002xuhsYAA        StackAudit Software    Gold Golems   
120   006EY000002eqKxYAI   RetailRiver Technologies    Gold Golems   
121   006EY000002eqLkYA9        Parcelmint Commerce  Market Makers   
122   006EY000002y5hzYAA         SpendGrid Software       The Mavs   
123   006EY000002xEDOYA2     AndesCart Technologies    Gold Golems   
124   006EY000002uKG6YAM          Covalent Insights    Gold Golems   
125   006EY000002e5cOYAQ          DataHarvest Group    Gold Golems   
126   006EY000002uCcsYAE         Cartwheel Commerce    Gold Golems   
127   006EY000002yE1mYAE          Vantiv IT Systems        Up Only   
128   006EY000002plEpYAI        SwipeWorks Payments    Gold Golems   
129   006EY000002Y9qCYAP    ShopStream Technologies    Gold Golems   
130   006EY000002gcRiYAG             Quantale Group    Gold Golems   
131   006EY000002eVhwYAE  AisleWorks Retail Systems        Up Only   
132   006EY000002qxVsYAI         NimbusOps Software       The Mavs   
133   006EY0000033RiQYAU         NimbusOps Software       The Mavs   
134   006EY00000383BzYAI            Fathomline Data       The Mavs   
135   006EY000002rYLFYA2        InstallMint Lending    Gold Golems   
136   006EY000002rtOcYAI        CourierDish Systems    Gold Golems   
137   006EY00000326RGYAY         Insightly Commerce   Deal Dollars   
138   006EY000002gBhVYAU        Panorama Data Group    Gold Golems   
139   006EY000002e8hgYAU     Northgate Data Systems    Gold Golems   
140   006EY000002sOiPYAU         BlueStack Software    Gold Golems   
141   006EY000002sO8ZYAU        CloudHarbor Systems    Gold Golems   
142   006EY0000037lUiYAI        StoreCraft Software  Market Makers   
143   006EY000002e3fwYAT        StoreCraft Software  Market Makers   
144   006EY000002ZhomYAC       ServerSage Analytics       The Mavs   
145   006EY000002dMpiYAT              PayLater Labs    Gold Golems   
146   006EY000002zRtZYAY         TripLedger Systems    Gold Golems   
147   006EY000002Y9qCYAG     Claritas Commerce Data    Gold Golems   
148   006EY000002gaQQYAY             SurMarket Data    Gold Golems   
149   006EY000002gUNhYAM         PlatformPulse Labs    Gold Golems   
150   006EY000002siU9YAI      RateCard Technologies    Gold Golems   
151   006EY000002mldoYAA    SpendScope Technologies    Gold Golems   
152   006EY000002q16nYAA    SpendScope Technologies    Gold Golems   
153   006EY000002qSjDYAU      RoomRate Technologies    Gold Golems   
154   006EY000002ifk0YAA       CapacityHub Software       The Mavs   
155   006EY000002b95bYAA  WorkloadWise Technologies        Up Only   
156   006PL000005Kid7YAC            CloudTally Labs    Gold Golems   
157   006EY000002agGOYAY         StaySignal Systems        Up Only   
158   006EY000002qu5LYAQ        ArtisanCart Systems    Gold Golems   
159   006EY000002lLd2YAE    Harborview Technologies       The Mavs   

                           channel  analytic_status  annual_value  
0            Warm Intro (Internal)       Closed Won      305000.0  
1                          Advisor      Closed Lost      426000.0  
2                       Conference      Closed Lost      426000.0  
3                 Referral Partner      Closed Lost      850000.0  
4                       Conference      Closed Lost      107000.0  
5                    Cold Outbound      Closed Lost      713000.0  
6            Warm Intro (Internal)        Ambiguous      293000.0  
7                    Cold Outbound      Closed Lost      293000.0  
8                    Cold Outbound      Closed Lost      690000.0  
9                       Conference  Data Evaluation       30000.0  
10                  Expert Network  Data Evaluation       60000.0  
11   Warm Intro (Investor Network)       Closed Won      145200.0  
12                      Conference        Ambiguous       65000.0  
13           Warm Intro (Internal)      Closed Lost      120000.0  
14                   Cold Outbound      Closed Lost      132171.0  
15                   Cold Outbound      Closed Lost      200000.0  
16                   Cold Outbound       Closed Won      781000.0  
17   Warm Intro (Investor Network)      Closed Lost      485000.0  
18                   Cold Outbound      Closed Lost     1188900.0  
19                      Conference      Closed Lost       83548.0  
20                      Conference      Closed Lost       46000.0  
21                   Cold Outbound      Closed Lost       75000.0  
22                   Cold Outbound      Closed Lost       75000.0  
23                   Cold Outbound      Closed Lost       30000.0  
24           Warm Intro (Internal)       Closed Won      116000.0  
25                      Conference      Closed Lost      396667.0  
26                      Conference        Ambiguous      396667.0  
27                   Cold Outbound      Closed Lost       60000.0  
28                Referral Partner        Ambiguous      155000.0  
29                Referral Partner      Closed Lost      155000.0  
30                  Expert Network       Closed Won      141000.0  
31                   Cold Outbound      Closed Lost      141000.0  
32                         Advisor       Closed Won      225000.0  
33                   Cold Outbound      Closed Lost      250000.0  
34                  Expert Network       Closed Won      415008.0  
35                   Cold Outbound      Closed Lost       35000.0  
36                   Cold Outbound      Closed Lost      734545.0  
37                   Cold Outbound      Closed Lost      574601.0  
38                   Cold Outbound      Closed Lost       65000.0  
39                   Cold Outbound      Closed Lost      100000.0  
40                   Cold Outbound      Closed Lost      698000.0  
41                         Advisor      Closed Lost      854000.0  
42           Warm Intro (Internal)      Closed Lost      508000.0  
43                      Conference      Closed Lost      508000.0  
44                Referral Partner  Data Evaluation       25000.0  
45                   Cold Outbound      Closed Lost       26167.0  
46                   Cold Outbound       Closed Won      253500.0  
47                Referral Partner      Closed Lost      426000.0  
48           Warm Intro (Internal)      Closed Lost      850000.0  
49                   Cold Outbound      Closed Lost      290004.0  
50                   Cold Outbound       Closed Won       30000.0  
51                   Cold Outbound      Closed Lost      690000.0  
52                      Conference      Closed Lost      775000.0  
53                   Cold Outbound      Closed Lost      775000.0  
54                  Expert Network      Closed Lost      145200.0  
55                Referral Partner      Closed Lost      145200.0  
56           Warm Intro (Internal)        Ambiguous       65000.0  
57                         Advisor      Closed Lost      195000.0  
58                      Conference       Closed Won     1045000.0  
59                  Expert Network      Closed Lost     1045000.0  
60   Warm Intro (Investor Network)       Closed Won      781000.0  
61   Warm Intro (Investor Network)       Closed Won      781000.0  
62                   Cold Outbound  Data Evaluation      150000.0  
63                   Cold Outbound       Closed Won     1188900.0  
64                Referral Partner      Closed Lost       46000.0  
65                   Cold Outbound      Closed Lost      144000.0  
66                   Cold Outbound      Closed Lost      620000.0  
67                   Cold Outbound      Closed Lost      620000.0  
68   Warm Intro (Investor Network)      Closed Lost       25000.0  
69                   Cold Outbound      Closed Lost      455000.0  
70                         Advisor  Data Evaluation       50000.0  
71                   Cold Outbound      Closed Lost      396667.0  
72                   Cold Outbound      Closed Lost       60000.0  
73                   Cold Outbound      Closed Lost      650000.0  
74                      Conference       Closed Won      155000.0  
75   Warm Intro (Investor Network)       Closed Won      380000.0  
76                      Conference       Closed Won      680004.0  
77           Warm Intro (Internal)  Data Evaluation       60000.0  
78           Warm Intro (Internal)       Closed Won      415008.0  
79                Referral Partner      Closed Lost      230000.0  
80           Warm Intro (Internal)      Closed Lost      734545.0  
81                      Conference      Closed Lost      574601.0  
82                         Advisor      Closed Lost      217000.0  
83                   Cold Outbound      Closed Lost      150000.0  
84                   Cold Outbound      Closed Lost       80000.0  
85           Warm Intro (Internal)      Closed Lost      426000.0  
86   Warm Intro (Investor Network)       Closed Won      850000.0  
87                      Conference      Closed Lost      171000.0  
88                Referral Partner      Closed Lost      200000.0  
89                Referral Partner      Closed Lost      713000.0  
90                         Advisor      Closed Lost      713000.0  
91                      Conference      Closed Lost      775000.0  
92                      Conference      Closed Lost      145200.0  
93                Referral Partner      Closed Lost      446004.0  
94                   Cold Outbound      Closed Lost      120000.0  
95                   Cold Outbound  Data Evaluation       60000.0  
96                   Cold Outbound      Closed Lost      195000.0  
97           Warm Intro (Internal)       Closed Won      781000.0  
98           Warm Intro (Internal)  Data Evaluation       24996.0  
99                         Advisor       Closed Won      340216.0  
100                     Conference      Closed Lost      455000.0  
101               Referral Partner  Data Evaluation       60000.0  
102          Warm Intro (Internal)  Data Evaluation       80000.0  
103          Warm Intro (Internal)      Closed Lost      600000.0  
104                     Conference      Closed Lost      600000.0  
105                  Cold Outbound  Data Evaluation       20000.0  
106                  Cold Outbound  Data Evaluation      100000.0  
107                     Conference      Closed Lost      345000.0  
108                  Cold Outbound      Closed Lost      512000.0  
109               Referral Partner       Closed Won      102000.0  
110                  Cold Outbound      Closed Lost      321481.0  
111                 Expert Network       Closed Won      262500.0  
112          Warm Intro (Internal)       Closed Won      415008.0  
113                  Cold Outbound      Closed Lost      574601.0  
114                     Conference       Closed Won      217000.0  
115  Warm Intro (Investor Network)       Closed Won       63000.0  
116                  Cold Outbound      Closed Lost      100000.0  
117                  Cold Outbound      Closed Lost      100000.0  
118                  Cold Outbound      Closed Lost      698000.0  
119                     Conference      Closed Lost      698000.0  
120                     Conference      Closed Lost      854000.0  
121                     Conference      Closed Lost      508000.0  
122          Warm Intro (Internal)      Closed Lost       26167.0  
123                     Conference      Closed Lost       80000.0  
124                     Conference  Data Evaluation       60000.0  
125               Referral Partner       Closed Won      850000.0  
126                  Cold Outbound      Closed Lost      200000.0  
127                 Expert Network       Closed Won      190000.0  
128                  Cold Outbound      Closed Lost      713000.0  
129                  Cold Outbound      Closed Lost      775000.0  
130               Referral Partner       Closed Won      510000.0  
131                  Cold Outbound  Data Evaluation       15000.0  
132                  Cold Outbound      Closed Lost       65000.0  
133                  Cold Outbound      Closed Lost       65000.0  
134                  Cold Outbound  Data Evaluation       85000.0  
135                     Conference      Closed Lost      132171.0  
136                        Advisor      Closed Lost      485000.0  
137                  Cold Outbound      Closed Lost      200000.0  
138  Warm Intro (Investor Network)       Closed Won     1188900.0  
139                        Advisor       Closed Won      592000.0  
140               Referral Partner      Closed Lost      620000.0  
141          Warm Intro (Internal)       Closed Won       73500.0  
142                     Conference       Closed Won      340216.0  
143               Referral Partner       Closed Won      340216.0  
144                        Advisor      Closed Lost      396667.0  
145                     Conference      Closed Lost      650000.0  
146                  Cold Outbound      Closed Lost      600000.0  
147                     Conference      Closed Lost      345600.0  
148                     Conference  Data Evaluation       25000.0  
149                  Cold Outbound      Closed Lost      512000.0  
150          Warm Intro (Internal)       Closed Won      680004.0  
151          Warm Intro (Internal)       Closed Won      321481.0  
152                     Conference      Closed Lost      321481.0  
153                     Conference  Data Evaluation       15000.0  
154                  Cold Outbound       Closed Won       35000.0  
155                  Cold Outbound      Closed Lost      230000.0  
156                     Conference      Closed Lost      734545.0  
157               Referral Partner      Closed Lost      574601.0  
158                  Cold Outbound      Closed Lost      100000.0  
159  Warm Intro (Investor Network)  Data Evaluation       56512.0
````

**Saída 7 · In [3]**


````text
   analytic_status  ids  annual_value
0        Ambiguous    5      974667.0
1      Closed Lost  101    39482334.0
2       Closed Won   36    15989661.0
3  Data Evaluation   18      976508.0
````

**Saída 8 · In [3]**


````text
STATUS_JSON [{"analytic_status":"Ambiguous","ids":5,"annual_value":974667.0},{"analytic_status":"Closed Lost","ids":101,"annual_value":39482334.0},{"analytic_status":"Closed Won","ids":36,"annual_value":15989661.0},{"analytic_status":"Data Evaluation","ids":18,"annual_value":976508.0}]
GRAIN_JSON [{"raw_rows":253,"triples":253,"pairs":246}]
````

**Saída 9 · In [3]**

**B:** proposta de uma linha por ID preserva todas as categorias/integrações em detalhe. Status Ambiguous mantém o ID no total de oportunidades, mas fora do numerador e denominador do Win Rate entre fechados classificados. Reportar quantidade, valor e cobertura ambígua separadamente; mostrar sensibilidade quando material.

## C. Conta, time e categoria: risco de não aditividade
O tracker será agrupado por conta, com status dos negócios explicitamente visíveis. Não impor um único status à empresa com vários negócios: manter contagens/status por conta e detalhe por ID. Chamadas são fatos por conta, não por oportunidade/categoria; somar chamadas de contas distintas em cada segmento, sem atribuir a reunião a um negócio específico. Categoria: presença do ID no segmento; contagem distinta e valor integral por ID em cada categoria são **não aditivos entre categorias**; não ratear sem base comercial. Team e Channel são únicos por ID na fonte, mas uma conta pode pertencer a vários segmentos por suas oportunidades. Testar materialidade.

#### In [4] · Python


````python
account_status=ids.groupby("account").analytic_status.nunique()
team_count=ids.groupby("account").team.nunique()
channel_count=ids.groupby("account").channel.nunique()
bridge=opp[["Opportunity ID","Data Category"]].drop_duplicates()
category_count=bridge.groupby("Opportunity ID")["Data Category"].nunique()
category_accounts=opp[["Account","Data Category"]].drop_duplicates().groupby("Account").size()
metrics={"accounts":int(ids.account.nunique()),"accounts_multiple_statuses":int(account_status.gt(1).sum()),"accounts_multiple_teams":int(team_count.gt(1).sum()),"accounts_multiple_channels":int(channel_count.gt(1).sum()),"ids_multiple_categories":int(category_count.gt(1).sum()),"accounts_multiple_categories":int(category_accounts.gt(1).sum()),"distinct_id_category_associations":len(bridge)}
display(pd.DataFrame([metrics]))
print("ATTRIBUTION_JSON",json.dumps(metrics))
note("**C:** consolidação por conta não significa escolher um estágio único. Manter resumo de conta + detalhe de oportunidade. As métricas por categoria e as chamadas por segmentos de conta são não aditivas; total geral deve ser calculado diretamente do fato, nunca somando colunas de categorias/times com sobreposição de contas.")
````

**Saída 1 · In [4]**


````text
   accounts  accounts_multiple_statuses  accounts_multiple_teams  \
0        83                          17                        0   

   accounts_multiple_channels  ids_multiple_categories  \
0                          40                       32   

   accounts_multiple_categories  distinct_id_category_associations  
0                            39                                246
````

**Saída 2 · In [4]**


````text
ATTRIBUTION_JSON {"accounts": 83, "accounts_multiple_statuses": 17, "accounts_multiple_teams": 0, "accounts_multiple_channels": 40, "ids_multiple_categories": 32, "accounts_multiple_categories": 39, "distinct_id_category_associations": 246}
````

**Saída 3 · In [4]**

**C:** consolidação por conta não significa escolher um estágio único. Manter resumo de conta + detalhe de oportunidade. As métricas por categoria e as chamadas por segmentos de conta são não aditivas; total geral deve ser calculado diretamente do fato, nunca somando colunas de categorias/times com sobreposição de contas.

## D. Elegibilidade de chamadas, datas e canais
Reconciliar flags já calculadas por linha. Data de corte candidata para chamadas: 30/11/2026, janela por dias (corte − N meses, corte]. Não inferir identidade de registros que só contêm data. Preservar os registros não atribuíveis e inválidos como exceções. Para contratos, preservar raw e data interpretada; datas impossíveis viram nulo analítico, pares invertidos não elegíveis para duração. Outliers e zeros dos canais são mantidos; denominador zero retorna N/A.

#### In [5] · Python


````python
cf=sidecars["calls"]; tf=sidecars["temporal"]; ch=sidecars["channels"]; co=sidecars["conditional"]
def mask(df,col):
    assert col in df.columns,col
    return df[col].astype(str).str.lower().eq("true")
eligible=mask(cf,"eligible_account_call_candidate")
missing=mask(cf,"missing_id")|mask(cf,"missing_account")
invalid=mask(cf,"invalid_date")
hard_dates=pd.concat([mask(tf,x) for x in ["start_invalid","end_invalid","evaluation_invalid","end_before_start"]],axis=1).any(axis=1)
owners=mask(co,"partnerships_owner_missing")|mask(co,"strategy_owner_missing")
assert int(eligible.sum())==499 and int(missing.sum())==367
assert len(cf)==int(eligible.sum())+int((~eligible).sum())
assert int(hard_dates.sum())==6
assert len(ch)==35
windows=pd.read_csv(ROOT/"docs/quality_calls/DQ_CALL_WINDOWS.csv")
display(windows)
coverage=pd.DataFrame([{"scope":"Call Data","raw":len(cf),"eligible_candidate":int(eligible.sum()),"not_eligible":int((~eligible).sum())},{"scope":"Opportunity temporal","raw":len(tf),"eligible_candidate":int((~hard_dates).sum()),"not_eligible":int(hard_dates.sum())},{"scope":"Opportunity roles","raw":len(co),"eligible_candidate":int((~owners).sum()),"not_eligible":int(owners.sum())}])
display(coverage)
print("ELIGIBILITY_JSON",coverage.to_json(orient="records"))
note("**D:** as populações elegíveis dependem do uso. As 6 linhas temporais sinalizadas não são excluídas de contagem de oportunidades. O filtro estrito de chamadas deixa 368 linhas não elegíveis para atribuição temporal por conta. A cobertura não é garantia de completude do CRM.")
````

**Saída 1 · In [5]**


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

**Saída 2 · In [5]**


````text
                  scope  raw  eligible_candidate  not_eligible
0             Call Data  867                 499           368
1  Opportunity temporal  253                 247             6
2     Opportunity roles  253                 217            36
````

**Saída 3 · In [5]**


````text
ELIGIBILITY_JSON [{"scope":"Call Data","raw":867,"eligible_candidate":499,"not_eligible":368},{"scope":"Opportunity temporal","raw":253,"eligible_candidate":247,"not_eligible":6},{"scope":"Opportunity roles","raw":253,"eligible_candidate":217,"not_eligible":36}]
````

**Saída 4 · In [5]**

**D:** as populações elegíveis dependem do uso. As 6 linhas temporais sinalizadas não são excluídas de contagem de oportunidades. O filtro estrito de chamadas deixa 368 linhas não elegíveis para atribuição temporal por conta. A cobertura não é garantia de completude do CRM.

## E. Registro integrado de regras
Cada regra documenta classificação, grão, evidência e ação futura. Severidade corresponde ao uso afetado. Contagens sobrepostas não devem ser somadas. Fonte comum: XLSX SHA256 fixado no setup; referências de evidência apontam aos cadernos executados. Flags a implementar na Silver devem preservar campos raw, com true=ocorrência, false=teste negativo, null=não avaliável quando pertinente. Responsável técnico: analista; validação semântica: Partnerships/CRM owner. Nenhuma validação pós-tratamento foi realizada nesta etapa.

#### In [6] · Python


````python
rules_data=[
("DQ-OP-01","identidade","passou","ID","0 IDs multi-conta; 160 IDs","quality_identity","alta","Manter ID textual; 1 conta por ID","id_account_conflict","unicidade e uma conta por ID"),
("DQ-OP-02","grão","variação observada","linha","7 pares repetidos/14 linhas; 253 triplas únicas","quality_forensic","alta","Preservar detalhe triplo; bridge ID-categoria distinta","repeated_pair","253 linhas e 246 pares distintos"),
("DQ-OP-03","status","ambiguidade demonstrada","ID","5 IDs/10 linhas; 974667 valor associado","quality_forensic","alta","Ambiguous, manter status raw e excluir da classificação fechada; sensibilidade","stage_conflict","160 IDs reconciliados; 5 Ambiguous"),
("DQ-OP-04","atributos","variação/alerta","ID","18 IDs/68 linhas com união de 7 flags","quality_forensic","média","Preservar conjuntos de atributos; não selecionar primeira linha","attribute_conflict","flags e valores originais rastreáveis"),
("DQ-OP-05","valor","hipótese sustentada","ID","34 IDs multilinha com valor constante; 101525276 vs 57423170","quality_identity","alta","Um valor anual por ID sob premissa do acordo; Decimal, moeda não confirmada","value_conflict","reconciliar 57423170 sem fan-out"),
("DQ-OP-06","formato","alerta","ID","1 ID de 19 caracteres; normalização colide com outra conta","quality_conditional","alta","Manter ID original, não fundir; confirmar na origem","id_format_alert","160 IDs; zero colisões"),
("DQ-CALL-01","completude","falha demonstrada","linha","367 linhas sem ID/conta/owner; duplicatas 230 envolvidas, 132 excedentes","quality_calls","alta","Preservar exceções; não imputar nem deduplicar data isolada","missing_identity","867 linhas reconciliadas; 367 exceções de identidade"),
("DQ-CALL-02","data","erro demonstrado","linha","4 inválidas, 1 identificada e 3 sem ID","quality_calls","alta","Data analítica nula; excluir de janelas; manter original","invalid_date","499 chamadas elegíveis; 368 exceções sem dupla contagem"),
("DQ-CALL-03","janela","premissa","conta","corte 30/11/26; 242/499 chamadas elegíveis","quality_calls","média","Corte explícito, janela início exclusivo/fim inclusivo; agregar por conta","eligible_account_call","242 e 499 reconciliados; 6m <= 12m"),
("DQ-TIME-01","validade","erro demonstrado","linha","3 datas impossíveis; 2 start/1 evaluation","quality_temporal","alta","Preservar raw e nulo analítico","date_invalid","3 ocorrências, sem imputação"),
("DQ-TIME-02","ordem","erro demonstrado","linha","3 pares invertidos, 6 linhas/5 IDs união com datas inválidas","quality_temporal","alta","Bloquear duração, não inverter datas","end_before_start","3 pares não elegíveis; manter oportunidades"),
("DQ-TIME-03","semântica","alerta","linha","210 não Won com algum termo; 10 Evaluation anteriores ao corte","quality_temporal","média","Manter raw, termos contratuais analíticos só Won; alertas sem alterar status","nonwon_contract_fields","sem inferir vigência ou fechamento"),
("DQ-OWNER-01","completude","lacuna observada","ID","21 IDs/36 linhas com owner de função ausente, zero recuperáveis","quality_conditional","média","Preservar nulo; Consolidated Owner só para reporting","owner_missing","não preencher por outra função"),
("DQ-DOM-01","domínio","passou","linha","0 violações dos domínios candidatos; Loss Reason aplicável 192/192","quality_conditional","média","Preservar domínios, respeitar aplicabilidade; nulo não é zero","domain_violation","valores e ausências condicionais preservados"),
("DQ-CH-01","grão/domínio","passou","canal-trimestre","35 chaves, 0 falhas; 1 linha 0/0","quality_channels","alta","Manter grão, inteiros, zeros; N/A para denominador zero","channel_domain","35 chaves; reconciliar totais"),
("DQ-CH-02","distribuição","alerta","canal-trimestre","7 IQR candidatos: 5 Cold Outbound, 2 Conference","quality_channels","média","Preservar extremos; não winsorizar","outreach_iqr_candidate","7 flags, volumes preservados"),
("DQ-JOIN-01","integridade","risco demonstrado","fato","joins brutos: 1493 por conta; 1265 por canal","quality_identity/quality_channels","alta","Agregações independentes; validação de cardinalidade","join_fanout","sem multiplicar fatos e valores"),
("DQ-ATTR-01","atribuição","limitação","conta/ID/categoria","sobreposição de categorias, times e contas (seção C)","quality_forensic/quality_gate","alta","IDs distintos por categoria; valor integral não aditivo; chamadas de contas distintas por segmento","nonadditive_segment","totais gerais diretos; cobertura explícita"),
("DQ-PERIOD-01","comparabilidade","limitação","fonte","2026 Q4 sem certificação; sem datas aquisição/fechamento e custos","quality_channels","alta","Não chamar razão de conversão de coorte/ROI; nota de janela e ausência de custos","period_not_certified","indicadores bloqueados não publicados como zero")
]
rules=pd.DataFrame(rules_data,columns=["rule_id","dimension","classification","grain","evidence","evidence_path","severity","silver_policy","flag_or_control","acceptance_test"])
rules["source_sha256"]=source_hash
rules["technical_owner"]="Analytics Engineering"
rules["semantic_validation"]="Partnerships/CRM owner when needed"
rules["status"]="planned_for_silver"
assert rules.rule_id.is_unique and rules.silver_policy.str.len().gt(0).all()
display(rules[["rule_id","classification","evidence","silver_policy","acceptance_test"]])
rules.to_csv(OUT/"DQ_GATE_RULES.csv",index=False)
print("RULES",len(rules))
````

**Saída 1 · In [6]**


````text
         rule_id           classification  \
0       DQ-OP-01                   passou   
1       DQ-OP-02       variação observada   
2       DQ-OP-03  ambiguidade demonstrada   
3       DQ-OP-04          variação/alerta   
4       DQ-OP-05      hipótese sustentada   
5       DQ-OP-06                   alerta   
6     DQ-CALL-01        falha demonstrada   
7     DQ-CALL-02         erro demonstrado   
8     DQ-CALL-03                 premissa   
9     DQ-TIME-01         erro demonstrado   
10    DQ-TIME-02         erro demonstrado   
11    DQ-TIME-03                   alerta   
12   DQ-OWNER-01         lacuna observada   
13     DQ-DOM-01                   passou   
14      DQ-CH-01                   passou   
15      DQ-CH-02                   alerta   
16    DQ-JOIN-01        risco demonstrado   
17    DQ-ATTR-01                limitação   
18  DQ-PERIOD-01                limitação   

                                                                    evidence  \
0                                                 0 IDs multi-conta; 160 IDs   
1                            7 pares repetidos/14 linhas; 253 triplas únicas   
2                                    5 IDs/10 linhas; 974667 valor associado   
3                                      18 IDs/68 linhas com união de 7 flags   
4               34 IDs multilinha com valor constante; 101525276 vs 57423170   
5                 1 ID de 19 caracteres; normalização colide com outra conta   
6   367 linhas sem ID/conta/owner; duplicatas 230 envolvidas, 132 excedentes   
7                                     4 inválidas, 1 identificada e 3 sem ID   
8                                 corte 30/11/26; 242/499 chamadas elegíveis   
9                                  3 datas impossíveis; 2 start/1 evaluation   
10              3 pares invertidos, 6 linhas/5 IDs união com datas inválidas   
11            210 não Won com algum termo; 10 Evaluation anteriores ao corte   
12           21 IDs/36 linhas com owner de função ausente, zero recuperáveis   
13        0 violações dos domínios candidatos; Loss Reason aplicável 192/192   
14                                          35 chaves, 0 falhas; 1 linha 0/0   
15                           7 IQR candidatos: 5 Cold Outbound, 2 Conference   
16                              joins brutos: 1493 por conta; 1265 por canal   
17                      sobreposição de categorias, times e contas (seção C)   
18         2026 Q4 sem certificação; sem datas aquisição/fechamento e custos   

                                                                                         silver_policy  \
0                                                                    Manter ID textual; 1 conta por ID   
1                                               Preservar detalhe triplo; bridge ID-categoria distinta   
2                       Ambiguous, manter status raw e excluir da classificação fechada; sensibilidade   
3                                      Preservar conjuntos de atributos; não selecionar primeira linha   
4                          Um valor anual por ID sob premissa do acordo; Decimal, moeda não confirmada   
5                                                  Manter ID original, não fundir; confirmar na origem   
6                                          Preservar exceções; não imputar nem deduplicar data isolada   
7                                             Data analítica nula; excluir de janelas; manter original   
8                            Corte explícito, janela início exclusivo/fim inclusivo; agregar por conta   
9                                                                       Preservar raw e nulo analítico   
10                                                                Bloquear duração, não inverter datas   
11                        Manter raw, termos contratuais analíticos só Won; alertas sem alterar status   
12                                                Preservar nulo; Consolidated Owner só para reporting   
13                                       Preservar domínios, respeitar aplicabilidade; nulo não é zero   
14                                             Manter grão, inteiros, zeros; N/A para denominador zero   
15                                                                  Preservar extremos; não winsorizar   
16                                                Agregações independentes; validação de cardinalidade   
17  IDs distintos por categoria; valor integral não aditivo; chamadas de contas distintas por segmento   
18                    Não chamar razão de conversão de coorte/ROI; nota de janela e ausência de custos   

                                            acceptance_test  
0                              unicidade e uma conta por ID  
1                          253 linhas e 246 pares distintos  
2                        160 IDs reconciliados; 5 Ambiguous  
3                     flags e valores originais rastreáveis  
4                          reconciliar 57423170 sem fan-out  
5                                    160 IDs; zero colisões  
6      867 linhas reconciliadas; 367 exceções de identidade  
7   499 chamadas elegíveis; 368 exceções sem dupla contagem  
8                        242 e 499 reconciliados; 6m <= 12m  
9                              3 ocorrências, sem imputação  
10              3 pares não elegíveis; manter oportunidades  
11                       sem inferir vigência ou fechamento  
12                           não preencher por outra função  
13             valores e ausências condicionais preservados  
14                            35 chaves; reconciliar totais  
15                             7 flags, volumes preservados  
16                          sem multiplicar fatos e valores  
17               totais gerais diretos; cobertura explícita  
18          indicadores bloqueados não publicados como zero
````

**Saída 2 · In [6]**


````text
RULES 19
````

## F. Matriz de elegibilidade por KPI e contrato de publicação
Status ELIGIBLE: pode ser implementado com os controles técnicos planejados. CONDITIONAL: publicar apenas com premissas/limitações e cobertura explícitas, não certificação. BLOCKED: sem evidência para a interpretação requerida; N/A, não zero. Valores numéricos de cenários são diagnósticos, não resultados oficiais. Campos de tracker são entregáveis, mas esta etapa não cria a planilha. A matriz inclui tanto indicadores do template como análises que seriam indevidas.

#### In [7] · Python


````python
kpi_data=[
("Tracker por conta","Opportunity + Call","Account","snapshot fornecido; calls corte 30/11/26","contas distintas e detalhe por ID","—","resumo de 83 contas e detalhes; status múltiplos visíveis","CONDITIONAL","identidade externa não certificada; chamadas incompletas"),
("Outreach Volume","Channel Activity","canal-trimestre","2025 Q4–2026 Q4 observado","SUM outreach","—","agregar fatos próprios","ELIGIBLE","cobertura real Q4 não certificada"),
("Meetings Held","Channel Activity","canal-trimestre","2025 Q4–2026 Q4 observado","SUM meetings","—","agregar fatos próprios","ELIGIBLE","não é Call Data"),
("Opportunities","Opportunity","ID","snapshot fornecido","COUNT DISTINCT ID","—","incluir Ambiguous; ID original; por categoria não aditivo","CONDITIONAL","ID anômalo preservado"),
("Won Opportunities","Opportunity","ID","snapshot fornecido","IDs status Won sem conflito","—","Ambiguous separado; por categoria associação integral","CONDITIONAL","5 IDs ambíguos"),
("Lost Opportunities","Opportunity","ID","snapshot fornecido","IDs status Lost sem conflito","—","Ambiguous separado","CONDITIONAL","5 IDs ambíguos"),
("Live Evaluations","Opportunity","ID","snapshot fornecido","IDs status Data Evaluation","—","não inferir vigência pelo corte","CONDITIONAL","estado observado, não snapshot histórico comprovado"),
("Evaluation Pipeline","Opportunity","ID","snapshot fornecido","SUM annual value em Evaluation","—","um valor por ID; categoria não aditiva","CONDITIONAL","valor anual estimado, moeda não confirmada"),
("Win Rate","Opportunity","ID","snapshot fornecido","Won IDs","Won + Lost classificados","N/A se denom. zero; Ambiguous separado; cobertura e sensibilidade","CONDITIONAL","não é conversão temporal/coorte"),
("Won Deal Value","Opportunity","ID","snapshot fornecido","SUM annual value em Won sem conflito","—","um valor por ID; por categoria não aditivo","CONDITIONAL","974667 ambíguo; não receita"),
("Won Value per Meeting","Opportunity + Channel Activity","canal","janelas não conciliadas","Won Deal Value observado","Meetings Held agregado","agregar cada fato; N/A se zero; razão descritiva exigida pelo case","CONDITIONAL","não produtividade causal/ROI; janela de oportunidade desconhecida"),
("Calls Last 6 Months","Call Data","conta","(30/05/26,30/11/26]","IDs de calls elegíveis na janela","—","contas distintas por grupo; 242 observadas","CONDITIONAL","367 sem identidade; 1 data inválida identificada"),
("Calls Last 12 Months","Call Data","conta","(30/11/25,30/11/26]","IDs de calls elegíveis na janela","—","contas distintas por grupo; 499 observadas","CONDITIONAL","não somar entre categorias ou times"),
("Term Start / End","Opportunity detalhe","ID-categoria-integração","contrato observado","datas válidas em Won","—","preservar raw; não escolher arbitrariamente datas divergentes","CONDITIONAL","4 linhas Won não elegíveis para duração"),
("Loss Reason","Opportunity detalhe","ID-categoria-integração","snapshot fornecido","motivos de perda observados","—","somente Lost; listar valores distintos em vez de imputar","CONDITIONAL","múltiplos motivos por ID"),
("Owner/Team/Category/Source","Opportunity","ID/detalhe","snapshot fornecido","atributos observados","—","owners por função; categoria múltipla; time/canal único por ID","CONDITIONAL","owners ausentes, atribuição não aditiva"),
("Meetings / Outreach","Channel Activity","canal-trimestre","janela observada","SUM meetings","SUM outreach","razão das somas; N/A se zero","CONDITIONAL","touches heterogêneos, lag; não conversão por lead"),
("Sales Cycle / Stage Velocity","Opportunity","ID","histórico ausente","duração","—","não calcular com Term Start/End","BLOCKED","sem criação, fechamento ou histórico"),
("ROI / CAC","Channel Activity","canal","não disponível","receita/custo ou custo/aquisição","—","não estimar","BLOCKED","custos e receita indisponíveis"),
("Conversão por coorte","Opportunity + Channel Activity","coorte","não disponível","ganhos/reuniões da coorte","entradas da coorte","não inferir de totais","BLOCKED","sem ligação temporal e identificação de coorte"),
("Vigência atual / retenção","Opportunity","contrato","snapshot e renovação não confirmados","parcerias ativas","—","não inferir de término ou ausência","BLOCKED","sem estado contratual atualizado")
]
kpis=pd.DataFrame(kpi_data,columns=["kpi","source","grain","window","numerator","denominator","selection","status","limitation"])
display(kpis)
kpis.to_csv(OUT/"DQ_GATE_KPI_MATRIX.csv",index=False)
print("KPI_STATUS_JSON",kpis.status.value_counts().to_json())
note("**F:** todas as métricas solicitadas podem ser construídas de forma observacional ou condicional. As quatro interpretações que exigem fontes ausentes ficam bloqueadas. A matriz governa a entrega formula-driven, não substitui as fórmulas.")
````

**Saída 1 · In [7]**


````text
                             kpi                          source  \
0              Tracker por conta              Opportunity + Call   
1                Outreach Volume                Channel Activity   
2                  Meetings Held                Channel Activity   
3                  Opportunities                     Opportunity   
4              Won Opportunities                     Opportunity   
5             Lost Opportunities                     Opportunity   
6               Live Evaluations                     Opportunity   
7            Evaluation Pipeline                     Opportunity   
8                       Win Rate                     Opportunity   
9                 Won Deal Value                     Opportunity   
10         Won Value per Meeting  Opportunity + Channel Activity   
11           Calls Last 6 Months                       Call Data   
12          Calls Last 12 Months                       Call Data   
13              Term Start / End             Opportunity detalhe   
14                   Loss Reason             Opportunity detalhe   
15    Owner/Team/Category/Source                     Opportunity   
16           Meetings / Outreach                Channel Activity   
17  Sales Cycle / Stage Velocity                     Opportunity   
18                     ROI / CAC                Channel Activity   
19          Conversão por coorte  Opportunity + Channel Activity   
20     Vigência atual / retenção                     Opportunity   

                      grain                                    window  \
0                   Account  snapshot fornecido; calls corte 30/11/26   
1           canal-trimestre                 2025 Q4–2026 Q4 observado   
2           canal-trimestre                 2025 Q4–2026 Q4 observado   
3                        ID                        snapshot fornecido   
4                        ID                        snapshot fornecido   
5                        ID                        snapshot fornecido   
6                        ID                        snapshot fornecido   
7                        ID                        snapshot fornecido   
8                        ID                        snapshot fornecido   
9                        ID                        snapshot fornecido   
10                    canal                   janelas não conciliadas   
11                    conta                       (30/05/26,30/11/26]   
12                    conta                       (30/11/25,30/11/26]   
13  ID-categoria-integração                        contrato observado   
14  ID-categoria-integração                        snapshot fornecido   
15               ID/detalhe                        snapshot fornecido   
16          canal-trimestre                          janela observada   
17                       ID                         histórico ausente   
18                    canal                            não disponível   
19                   coorte                            não disponível   
20                 contrato      snapshot e renovação não confirmados   

                               numerator               denominator  \
0      contas distintas e detalhe por ID                         —   
1                           SUM outreach                         —   
2                           SUM meetings                         —   
3                      COUNT DISTINCT ID                         —   
4            IDs status Won sem conflito                         —   
5           IDs status Lost sem conflito                         —   
6             IDs status Data Evaluation                         —   
7         SUM annual value em Evaluation                         —   
8                                Won IDs  Won + Lost classificados   
9   SUM annual value em Won sem conflito                         —   
10              Won Deal Value observado    Meetings Held agregado   
11      IDs de calls elegíveis na janela                         —   
12      IDs de calls elegíveis na janela                         —   
13                  datas válidas em Won                         —   
14           motivos de perda observados                         —   
15                  atributos observados                         —   
16                          SUM meetings              SUM outreach   
17                               duração                         —   
18      receita/custo ou custo/aquisição                         —   
19             ganhos/reuniões da coorte        entradas da coorte   
20                      parcerias ativas                         —   

                                                             selection  \
0            resumo de 83 contas e detalhes; status múltiplos visíveis   
1                                               agregar fatos próprios   
2                                               agregar fatos próprios   
3            incluir Ambiguous; ID original; por categoria não aditivo   
4                Ambiguous separado; por categoria associação integral   
5                                                   Ambiguous separado   
6                                      não inferir vigência pelo corte   
7                               um valor por ID; categoria não aditiva   
8    N/A se denom. zero; Ambiguous separado; cobertura e sensibilidade   
9                           um valor por ID; por categoria não aditivo   
10  agregar cada fato; N/A se zero; razão descritiva exigida pelo case   
11                          contas distintas por grupo; 242 observadas   
12                          contas distintas por grupo; 499 observadas   
13       preservar raw; não escolher arbitrariamente datas divergentes   
14            somente Lost; listar valores distintos em vez de imputar   
15      owners por função; categoria múltipla; time/canal único por ID   
16                                        razão das somas; N/A se zero   
17                                     não calcular com Term Start/End   
18                                                         não estimar   
19                                               não inferir de totais   
20                                  não inferir de término ou ausência   

         status  \
0   CONDITIONAL   
1      ELIGIBLE   
2      ELIGIBLE   
3   CONDITIONAL   
4   CONDITIONAL   
5   CONDITIONAL   
6   CONDITIONAL   
7   CONDITIONAL   
8   CONDITIONAL   
9   CONDITIONAL   
10  CONDITIONAL   
11  CONDITIONAL   
12  CONDITIONAL   
13  CONDITIONAL   
14  CONDITIONAL   
15  CONDITIONAL   
16  CONDITIONAL   
17      BLOCKED   
18      BLOCKED   
19      BLOCKED   
20      BLOCKED   

                                                           limitation  
0            identidade externa não certificada; chamadas incompletas  
1                                   cobertura real Q4 não certificada  
2                                                     não é Call Data  
3                                               ID anômalo preservado  
4                                                      5 IDs ambíguos  
5                                                      5 IDs ambíguos  
6                 estado observado, não snapshot histórico comprovado  
7                          valor anual estimado, moeda não confirmada  
8                                     não é conversão temporal/coorte  
9                                         974667 ambíguo; não receita  
10  não produtividade causal/ROI; janela de oportunidade desconhecida  
11                   367 sem identidade; 1 data inválida identificada  
12                                não somar entre categorias ou times  
13                            4 linhas Won não elegíveis para duração  
14                                           múltiplos motivos por ID  
15                            owners ausentes, atribuição não aditiva  
16                  touches heterogêneos, lag; não conversão por lead  
17                               sem criação, fechamento ou histórico  
18                                     custos e receita indisponíveis  
19                     sem ligação temporal e identificação de coorte  
20                                   sem estado contratual atualizado
````

**Saída 2 · In [7]**


````text
KPI_STATUS_JSON {"CONDITIONAL":15,"BLOCKED":4,"ELIGIBLE":2}
````

**Saída 3 · In [7]**

**F:** todas as métricas solicitadas podem ser construídas de forma observacional ou condicional. As quatro interpretações que exigem fontes ausentes ficam bloqueadas. A matriz governa a entrega formula-driven, não substitui as fórmulas.

## G. Critérios de entrada e saída da Silver
Aprovação técnica de entrada: riscos críticos têm regra explícita ou uso bloqueado; reconciliação dos testes foi executada. Proposta sujeita à revisão do usuário. Silver deve preservar fontes, produzir tabelas tipadas no grão original, flags/linhagem e exceções, reconciliar contagens e valores, verificar joins e executar duas vezes para testar idempotência. Gate de saída ainda não executado. Acurácia comercial depende da origem; não publicar como certificada.

#### In [8] · Python


````python
assert rules.loc[rules.severity.eq("alta"),"silver_policy"].str.len().gt(0).all()
assert set(kpis.status)=={"ELIGIBLE","CONDITIONAL","BLOCKED"}
assert int(status.ids.sum())==160
assert float(status.annual_value.sum())==57423170
assert len(bridge)==246
con.close()
assert all(hashlib.sha256((BRONZE/name).read_bytes()).hexdigest()==h for name,h in hashes.items())
assert hashlib.sha256(source.read_bytes()).hexdigest()==source_hash
note("**G — gate de entrada:** APROVADO COM RESTRIÇÕES para implementar Silver conforme políticas documentadas, sujeito à revisão de Julio. Nenhum KPI final certificado; nenhuma transformação aplicada; validação pós-tratamento e idempotência pendentes. Bronze e XLSX intactos.")
(OUT/"DQ_GATE_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("QUALITY_GATE_ENTRY_APPROVED_WITH_RESTRICTIONS")
````

**Saída 1 · In [8]**

**G — gate de entrada:** APROVADO COM RESTRIÇÕES para implementar Silver conforme políticas documentadas, sujeito à revisão de Julio. Nenhum KPI final certificado; nenhuma transformação aplicada; validação pós-tratamento e idempotência pendentes. Bronze e XLSX intactos.

**Saída 2 · In [8]**


````text
QUALITY_GATE_ENTRY_APPROVED_WITH_RESTRICTIONS
````

