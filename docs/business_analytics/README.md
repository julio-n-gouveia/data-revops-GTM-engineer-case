# 09 | Business Analytics - executed notebook

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/09_channel_decision.executed.ipynb)

# 09 | Business Analytics — channel investment decision
Teacher: compare observed acquisition channels, uncertainty and concentration. Source: validated Gold marts, Silver detail, channel-quarter activity. Decision: marginal capacity allocation, not irreversible channel termination. Hypotheses: warm paths show stronger observed economics; cold has broad reach but weaker quality; expert signal may be sample-sensitive; conference may be weaker but not necessarily unprofitable. Proposed decision rules (analyst, not official targets): controlled scale if classified win rate and value/meeting exceed portfolio and remain above it in ambiguity and remove-largest-win stress checks; small classified sample (<10) triggers heightened caution, not automatic rejection. Stop expanding current playbook if weakest on both observed rates and value/meeting with meaningful sample; preserve tests and existing pipeline. Other channels test/maintain. No causal claim, no ROI. Wilson intervals are descriptive model-based sensitivity assuming independent Bernoulli closed IDs, not calibrated population intervals for repeated accounts or selected historical data.

#### In [1] · Python


````python
from pathlib import Path
import hashlib,json,math,os
import pandas as pd
import duckdb
from IPython.display import display,Markdown
ROOT=next(p for p in [Path.cwd(),*Path.cwd().parents] if (p/"data/marts/marts_manifest.csv").is_file())
OUT=ROOT/"outputs"; OUT.mkdir(exist_ok=True)
con=duckdb.connect(":memory:")
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
before={}
for folder,manifest,prefix in [("marts","marts_manifest.csv","mart_"),("silver","silver_manifest.csv","silver_")]:
    d=ROOT/"data"/folder
    before[d/manifest]=sha(d/manifest)
    for r in pd.read_csv(d/manifest).itertuples():
        p=d/(r.table+".parquet"); before[p]=sha(p)
        assert sha(p)==r.parquet_sha256
        con.execute(f"CREATE VIEW {prefix}{r.table} AS SELECT * FROM read_parquet('"+str(p).replace("'","''")+"')")
        assert con.execute(f"SELECT COUNT(*) FROM {prefix}{r.table}").fetchone()[0]==r.rows
def query(sql):
    print("SQL executado:",sql.strip())
    d=con.execute(sql).df(); display(d); return d
channel=query("SELECT * FROM mart_channel_performance ORDER BY is_total DESC,source_channel")
total=channel[channel.is_total].iloc[0]
d=channel[~channel.is_total].copy()
assert len(d)==7 and int(d.opportunities.sum())==160
assert int(d.won_opportunities.sum())==36 and int(d.lost_opportunities.sum())==101
assert int(d.outreach_volume.sum())==3016 and int(d.meetings_held.sum())==310
print("Baseline",os.environ.get("GITHUB_SHA"),"source hashes verified")
````

**Saída 1 · In [1]**


````text
SQL executado: SELECT * FROM mart_channel_performance ORDER BY is_total DESC,source_channel
````

**Saída 2 · In [1]**


````text
   is_total                 source_channel  opportunities  won_opportunities  \
0      True                          Total            160                 36   
1     False                        Advisor             11                  3   
2     False                  Cold Outbound             60                  5   
3     False                     Conference             34                  5   
4     False                 Expert Network              7                  4   
5     False               Referral Partner             18                  4   
6     False          Warm Intro (Internal)             20                  8   
7     False  Warm Intro (Investor Network)             10                  7   

   lost_opportunities  live_evaluations  ambiguous_opportunities  \
0                 101                18                        5   
1                   7                 1                        0   
2                  49                 6                        0   
3                  23                 4                        2   
4                   2                 1                        0   
5                  11                 2                        1   
6                   7                 3                        2   
7                   2                 1                        0   

   annual_deal_value  won_deal_value  evaluation_pipeline  ambiguous_value  \
0         57423170.0      15989661.0             976508.0         974667.0   
1          4493883.0       1157216.0              50000.0              0.0   
2         19811537.0       2288400.0             430000.0              0.0   
3         12760700.0       2437220.0             130000.0         461667.0   
4          2258708.0       1008508.0              60000.0              0.0   
5          6448021.0       1802216.0              85000.0         155000.0   
6          6894709.0       3107001.0             164996.0         358000.0   
7          4755612.0       4189100.0              56512.0              0.0   

   outreach_volume  meetings_held  win_rate  win_rate_low  win_rate_high  \
0           3016.0          310.0  0.262774      0.253521       0.288732   
1             52.0           26.0  0.300000      0.300000       0.300000   
2           2410.0           92.0  0.092593      0.092593       0.092593   
3            305.0           71.0  0.178571      0.166667       0.233333   
4             26.0           14.0  0.666667      0.666667       0.666667   
5             64.0           39.0  0.266667      0.250000       0.312500   
6            118.0           46.0  0.533333      0.470588       0.588235   
7             41.0           22.0  0.777778      0.777778       0.777778   

   won_value_per_meeting  meetings_per_outreach  won_value_per_meeting_high  
0           51579.551613               0.102785                54723.638710  
1           44508.307692               0.500000                44508.307692  
2           24873.913043               0.038174                24873.913043  
3           34327.042254               0.232787                40829.394366  
4           72036.285714               0.538462                72036.285714  
5           46210.666667               0.609375                50185.025641  
6           67543.500000               0.389831                75326.108696  
7          190413.636364               0.536585               190413.636364
````

**Saída 3 · In [1]**


````text
Baseline d28e08212fb80d84e31a4c628a9c4cf5eaf5c362 source hashes verified
````

## A. Volume and observed productivity
Separate event flows from observed opportunity stock. Shares are descriptive; meetings/outreach reflects heterogeneous touch definitions; value/meeting is a cross-window ratio, not revenue or cohort yield. Won value per win decomposes value/meeting arithmetically, not causally.

#### In [2] · Python


````python
d["closed_n"]=d.won_opportunities+d.lost_opportunities
for name,col in [("outreach_share","outreach_volume"),("meeting_share","meetings_held"),("opportunity_share","opportunities"),("won_value_share","won_deal_value")]:
    d[name]=d[col]/total[col]
d["won_value_per_win"]=d.won_deal_value/d.won_opportunities.replace(0,float("nan"))
d["observed_wins_per_meeting"]=d.won_opportunities/d.meetings_held.replace(0,float("nan"))
display(d[["source_channel","outreach_volume","meetings_held","opportunities","closed_n","win_rate","won_deal_value","won_value_per_win","won_value_per_meeting","outreach_share","won_value_share"]].round(4))
assert abs(d.won_value_share.sum()-1)<1e-10
assert abs(d.outreach_share.sum()-1)<1e-10
print("VOLUME_JSON",d[["source_channel","outreach_share","meeting_share","opportunity_share","won_value_share","won_value_per_win"]].to_json(orient="records"))
````

**Saída 1 · In [2]**


````text
                  source_channel  outreach_volume  meetings_held  \
1                        Advisor             52.0           26.0   
2                  Cold Outbound           2410.0           92.0   
3                     Conference            305.0           71.0   
4                 Expert Network             26.0           14.0   
5               Referral Partner             64.0           39.0   
6          Warm Intro (Internal)            118.0           46.0   
7  Warm Intro (Investor Network)             41.0           22.0   

   opportunities  closed_n  win_rate  won_deal_value  won_value_per_win  \
1             11        10    0.3000       1157216.0        385738.6667   
2             60        54    0.0926       2288400.0        457680.0000   
3             34        28    0.1786       2437220.0        487444.0000   
4              7         6    0.6667       1008508.0        252127.0000   
5             18        15    0.2667       1802216.0        450554.0000   
6             20        15    0.5333       3107001.0        388375.1250   
7             10         9    0.7778       4189100.0        598442.8571   

   won_value_per_meeting  outreach_share  won_value_share  
1             44508.3077          0.0172           0.0724  
2             24873.9130          0.7991           0.1431  
3             34327.0423          0.1011           0.1524  
4             72036.2857          0.0086           0.0631  
5             46210.6667          0.0212           0.1127  
6             67543.5000          0.0391           0.1943  
7            190413.6364          0.0136           0.2620
````

**Saída 2 · In [2]**


````text
VOLUME_JSON [{"source_channel":"Advisor","outreach_share":0.0172413793,"meeting_share":0.0838709677,"opportunity_share":0.06875,"won_value_share":0.0723727664,"won_value_per_win":385738.6666666667},{"source_channel":"Cold Outbound","outreach_share":0.799071618,"meeting_share":0.2967741935,"opportunity_share":0.375,"won_value_share":0.1431174807,"won_value_per_win":457680.0},{"source_channel":"Conference","outreach_share":0.101127321,"meeting_share":0.2290322581,"opportunity_share":0.2125,"won_value_share":0.152424745,"won_value_per_win":487444.0},{"source_channel":"Expert Network","outreach_share":0.0086206897,"meeting_share":0.0451612903,"opportunity_share":0.04375,"won_value_share":0.0630725067,"won_value_per_win":252127.0},{"source_channel":"Referral Partner","outreach_share":0.0212201592,"meeting_share":0.1258064516,"opportunity_share":0.1125,"won_value_share":0.1127113327,"won_value_per_win":450554.0},{"source_channel":"Warm Intro (Internal)","outreach_share":0.0391246684,"meeting_share":0.1483870968,"opportunity_share":0.125,"won_value_share":0.1943131252,"won_value_per_win":388375.125},{"source_channel":"Warm Intro (Investor Network)","outreach_share":0.0135941645,"meeting_share":0.0709677419,"opportunity_share":0.0625,"won_value_share":0.2619880434,"won_value_per_win":598442.8571428572}]
````

## B. Sample size and uncertainty: Wilson score interval
A binomial proportion based on 7/9 has different uncertainty than 5/54. Use Wilson rather than Wald at small n. This is a working independence assumption: opportunities share accounts and are not random samples. Intervals show sampling sensitivity, not significance testing or causal ranking. Compare count of distinct accounts among classified closed IDs.

#### In [3] · Python


````python
def wilson(k,n,z=1.959963984540054):
    if n==0:return (None,None)
    p=k/n; den=1+z*z/n
    center=(p+z*z/(2*n))/den
    half=z*math.sqrt(p*(1-p)/n+z*z/(4*n*n))/den
    return (max(0,center-half),min(1,center+half))
intervals=[wilson(int(w),int(n)) for w,n in zip(d.won_opportunities,d.closed_n)]
d["wilson_low"]=[v[0] for v in intervals]
d["wilson_high"]=[v[1] for v in intervals]
assert all(d.wilson_low<=d.win_rate) and all(d.wilson_high>=d.win_rate)
accounts=query("""SELECT source_channel,COUNT(DISTINCT account) AS accounts,
COUNT(DISTINCT account) FILTER(WHERE status IN ('Closed Won','Closed Lost')) AS classified_closed_accounts
FROM mart_opportunity_detail GROUP BY 1 ORDER BY 1""")
d=d.merge(accounts,on="source_channel",validate="one_to_one")
display(d[["source_channel","closed_n","classified_closed_accounts","win_rate","wilson_low","wilson_high","win_rate_low","win_rate_high"]].round(4))
print("INTERVALS_JSON",d[["source_channel","closed_n","classified_closed_accounts","win_rate","wilson_low","wilson_high"]].to_json(orient="records"))
````

**Saída 1 · In [3]**


````text
SQL executado: SELECT source_channel,COUNT(DISTINCT account) AS accounts,
COUNT(DISTINCT account) FILTER(WHERE status IN ('Closed Won','Closed Lost')) AS classified_closed_accounts
FROM mart_opportunity_detail GROUP BY 1 ORDER BY 1
````

**Saída 2 · In [3]**


````text
                  source_channel  accounts  classified_closed_accounts
0                        Advisor        11                          10
1                  Cold Outbound        45                          39
2                     Conference        30                          26
3                 Expert Network         7                           6
4               Referral Partner        16                          14
5          Warm Intro (Internal)        19                          14
6  Warm Intro (Investor Network)         9                           8
````

**Saída 3 · In [3]**


````text
                  source_channel  closed_n  classified_closed_accounts  \
0                        Advisor        10                          10   
1                  Cold Outbound        54                          39   
2                     Conference        28                          26   
3                 Expert Network         6                           6   
4               Referral Partner        15                          14   
5          Warm Intro (Internal)        15                          14   
6  Warm Intro (Investor Network)         9                           8   

   win_rate  wilson_low  wilson_high  win_rate_low  win_rate_high  
0    0.3000      0.1078       0.6032        0.3000         0.3000  
1    0.0926      0.0402       0.1991        0.0926         0.0926  
2    0.1786      0.0788       0.3559        0.1667         0.2333  
3    0.6667      0.3000       0.9032        0.6667         0.6667  
4    0.2667      0.1090       0.5195        0.2500         0.3125  
5    0.5333      0.3012       0.7519        0.4706         0.5882  
6    0.7778      0.4526       0.9368        0.7778         0.7778
````

**Saída 4 · In [3]**


````text
INTERVALS_JSON [{"source_channel":"Advisor","closed_n":10,"classified_closed_accounts":10,"win_rate":0.3,"wilson_low":0.1077912674,"wilson_high":0.6032218525},{"source_channel":"Cold Outbound","closed_n":54,"classified_closed_accounts":39,"win_rate":0.0925925926,"wilson_low":0.0402011348,"wilson_high":0.1990988259},{"source_channel":"Conference","closed_n":28,"classified_closed_accounts":26,"win_rate":0.1785714286,"wilson_low":0.0787850195,"wilson_high":0.3559142479},{"source_channel":"Expert Network","closed_n":6,"classified_closed_accounts":6,"win_rate":0.6666666667,"wilson_low":0.2999933151,"wilson_high":0.9032285889},{"source_channel":"Referral Partner","closed_n":15,"classified_closed_accounts":14,"win_rate":0.2666666667,"wilson_low":0.1089745333,"wilson_high":0.5195043406},{"source_channel":"Warm Intro (Internal)","closed_n":15,"classified_closed_accounts":14,"win_rate":0.5333333333,"wilson_low":0.3011698003,"wilson_high":0.7519046463},{"source_channel":"Warm Intro (Investor Network)","closed_n":9,"classified_closed_accounts":8,"win_rate":0.7777777778,"wilson_low":0.4525889691,"wilson_high":0.9367748929}]
````

## C. Economic concentration and sensitivity
Remove largest classified Won from each channel's value numerator, hold observed meetings fixed. This is a stress test, not a forecast or a counterfactual; does not assume other deals replace the outlier. Compare with original portfolio value/meeting as a fixed descriptive benchmark. Account concentration aggregates Won values by account. Do not infer currency.

#### In [4] · Python


````python
concentration=query("""
WITH w AS (SELECT source_channel,opportunity_id,account,annual_deal_value FROM mart_opportunity_detail WHERE status='Closed Won'),
a AS (SELECT source_channel,account,SUM(annual_deal_value) v FROM w GROUP BY 1,2),
m AS (SELECT source_channel,MAX(v) largest_won_account_value FROM a GROUP BY 1)
SELECT w.source_channel,MAX(w.annual_deal_value) largest_won_value,COUNT(DISTINCT w.account) won_accounts,
MAX(m.largest_won_account_value) largest_won_account_value
FROM w JOIN m USING(source_channel) GROUP BY 1 ORDER BY 1
""")
d=d.merge(concentration,on="source_channel",validate="one_to_one")
d["top_win_share"]=d.largest_won_value/d.won_deal_value
d["top_won_account_share"]=d.largest_won_account_value/d.won_deal_value
d["value_per_meeting_without_top_win"]=(d.won_deal_value-d.largest_won_value)/d.meetings_held
d["value_per_meeting_without_top_account"]=(d.won_deal_value-d.largest_won_account_value)/d.meetings_held
display(d[["source_channel","won_accounts","top_win_share","top_won_account_share","won_value_per_meeting","value_per_meeting_without_top_win","value_per_meeting_without_top_account"]].round(4))
print("CONCENTRATION_JSON",d[["source_channel","won_accounts","top_win_share","top_won_account_share","value_per_meeting_without_top_win","value_per_meeting_without_top_account"]].to_json(orient="records"))
````

**Saída 1 · In [4]**


````text
SQL executado: WITH w AS (SELECT source_channel,opportunity_id,account,annual_deal_value FROM mart_opportunity_detail WHERE status='Closed Won'),
a AS (SELECT source_channel,account,SUM(annual_deal_value) v FROM w GROUP BY 1,2),
m AS (SELECT source_channel,MAX(v) largest_won_account_value FROM a GROUP BY 1)
SELECT w.source_channel,MAX(w.annual_deal_value) largest_won_value,COUNT(DISTINCT w.account) won_accounts,
MAX(m.largest_won_account_value) largest_won_account_value
FROM w JOIN m USING(source_channel) GROUP BY 1 ORDER BY 1
````

**Saída 2 · In [4]**


````text
                  source_channel  largest_won_value  won_accounts  \
0                        Advisor           592000.0             3   
1                  Cold Outbound          1188900.0             5   
2                     Conference          1045000.0             5   
3                 Expert Network           415008.0             4   
4               Referral Partner           850000.0             4   
5          Warm Intro (Internal)           781000.0             7   
6  Warm Intro (Investor Network)          1188900.0             6   

   largest_won_account_value  
0                   592000.0  
1                  1188900.0  
2                  1045000.0  
3                   415008.0  
4                   850000.0  
5                   830016.0  
6                  1562000.0
````

**Saída 3 · In [4]**


````text
                  source_channel  won_accounts  top_win_share  \
0                        Advisor             3         0.5116   
1                  Cold Outbound             5         0.5195   
2                     Conference             5         0.4288   
3                 Expert Network             4         0.4115   
4               Referral Partner             4         0.4716   
5          Warm Intro (Internal)             7         0.2514   
6  Warm Intro (Investor Network)             6         0.2838   

   top_won_account_share  won_value_per_meeting  \
0                 0.5116             44508.3077   
1                 0.5195             24873.9130   
2                 0.4288             34327.0423   
3                 0.4115             72036.2857   
4                 0.4716             46210.6667   
5                 0.2671             67543.5000   
6                 0.3729            190413.6364   

   value_per_meeting_without_top_win  value_per_meeting_without_top_account  
0                         21739.0769                             21739.0769  
1                         11951.0870                             11951.0870  
2                         19608.7324                             19608.7324  
3                         42392.8571                             42392.8571  
4                         24415.7949                             24415.7949  
5                         50565.2391                             49499.6739  
6                        136372.7273                            119413.6364
````

**Saída 4 · In [4]**


````text
CONCENTRATION_JSON [{"source_channel":"Advisor","won_accounts":3,"top_win_share":0.5115726018,"top_won_account_share":0.5115726018,"value_per_meeting_without_top_win":21739.0769230769,"value_per_meeting_without_top_account":21739.0769230769},{"source_channel":"Cold Outbound","won_accounts":5,"top_win_share":0.5195332984,"top_won_account_share":0.5195332984,"value_per_meeting_without_top_win":11951.0869565217,"value_per_meeting_without_top_account":11951.0869565217},{"source_channel":"Conference","won_accounts":5,"top_win_share":0.428767202,"top_won_account_share":0.428767202,"value_per_meeting_without_top_win":19608.7323943662,"value_per_meeting_without_top_account":19608.7323943662},{"source_channel":"Expert Network","won_accounts":4,"top_win_share":0.4115068993,"top_won_account_share":0.4115068993,"value_per_meeting_without_top_win":42392.8571428571,"value_per_meeting_without_top_account":42392.8571428571},{"source_channel":"Referral Partner","won_accounts":4,"top_win_share":0.471641579,"top_won_account_share":0.471641579,"value_per_meeting_without_top_win":24415.7948717949,"value_per_meeting_without_top_account":24415.7948717949},{"source_channel":"Warm Intro (Internal)","won_accounts":7,"top_win_share":0.2513677981,"top_won_account_share":0.2671437827,"value_per_meeting_without_top_win":50565.2391304348,"value_per_meeting_without_top_account":49499.6739130435},{"source_channel":"Warm Intro (Investor Network)","won_accounts":6,"top_win_share":0.2838079778,"top_won_account_share":0.3728724547,"value_per_meeting_without_top_win":136372.7272727273,"value_per_meeting_without_top_account":119413.6363636364}]
````

## D. Competing explanations and instrumentable next tests
Loss reason is multivalued by ID. Count distinct Lost IDs per channel/reason; don't sum reasons. Type mix can confound channel comparisons: inspect New Partnership vs Expansion separately, descriptive only. No controls for firmographics, selection, or cohort age. Quarterly activity is observed flow; cannot join it to closure dates.

#### In [5] · Python


````python
loss=query("""SELECT o.source_channel,d.loss_reason,COUNT(DISTINCT o.opportunity_id) AS lost_ids
FROM mart_opportunity_detail o JOIN silver_opportunity_detail d USING(opportunity_id)
WHERE o.status='Closed Lost' AND d.opportunity_stage='Closed Lost' AND d.loss_reason IS NOT NULL
GROUP BY 1,2 ORDER BY 1,3 DESC,2""")
mix=query("""SELECT source_channel,opportunity_type,COUNT(*) AS ids,
COUNT(*) FILTER(WHERE status='Closed Won') AS won,
COUNT(*) FILTER(WHERE status='Closed Lost') AS lost,
COUNT(*) FILTER(WHERE status='Closed Won')/NULLIF(COUNT(*) FILTER(WHERE status IN ('Closed Won','Closed Lost')),0) AS win_rate
FROM mart_opportunity_detail GROUP BY 1,2 ORDER BY 1,2""")
activity=query("SELECT source_channel,quarter,outreach_volume,meetings_held FROM silver_channel_activity ORDER BY source_channel,quarter")
loss.to_csv(OUT/"CHANNEL_LOSS_REASONS.csv",index=False)
mix.to_csv(OUT/"CHANNEL_TYPE_MIX.csv",index=False)
activity.to_csv(OUT/"CHANNEL_ACTIVITY_OBSERVED.csv",index=False)
print("COLD_LOSSES_JSON",loss[loss.source_channel.eq("Cold Outbound")].to_json(orient="records"))
print("MIX_JSON",mix.to_json(orient="records"))
````

**Saída 1 · In [5]**


````text
SQL executado: SELECT o.source_channel,d.loss_reason,COUNT(DISTINCT o.opportunity_id) AS lost_ids
FROM mart_opportunity_detail o JOIN silver_opportunity_detail d USING(opportunity_id)
WHERE o.status='Closed Lost' AND d.opportunity_stage='Closed Lost' AND d.loss_reason IS NOT NULL
GROUP BY 1,2 ORDER BY 1,3 DESC,2
````

**Saída 2 · In [5]**


````text
                   source_channel  \
0                         Advisor   
1                         Advisor   
2                         Advisor   
3                         Advisor   
4                         Advisor   
5                   Cold Outbound   
6                   Cold Outbound   
7                   Cold Outbound   
8                   Cold Outbound   
9                   Cold Outbound   
10                  Cold Outbound   
11                  Cold Outbound   
12                  Cold Outbound   
13                  Cold Outbound   
14                  Cold Outbound   
15                  Cold Outbound   
16                  Cold Outbound   
17                  Cold Outbound   
18                     Conference   
19                     Conference   
20                     Conference   
21                     Conference   
22                     Conference   
23                     Conference   
24                     Conference   
25                     Conference   
26                     Conference   
27                     Conference   
28                 Expert Network   
29                 Expert Network   
30               Referral Partner   
31               Referral Partner   
32               Referral Partner   
33               Referral Partner   
34               Referral Partner   
35               Referral Partner   
36               Referral Partner   
37          Warm Intro (Internal)   
38          Warm Intro (Internal)   
39          Warm Intro (Internal)   
40          Warm Intro (Internal)   
41          Warm Intro (Internal)   
42          Warm Intro (Internal)   
43          Warm Intro (Internal)   
44  Warm Intro (Investor Network)   
45  Warm Intro (Investor Network)   

                                      loss_reason  lost_ids  
0   Unresponsive - Stopped responding to outreach         3  
1       Bad Fit/Timing - Not a need/Deprioritized         2  
2      Bad Fit/Timing - Engagement model concerns         1  
3        Product - Doesn't answer key question(s)         1  
4                    Product - Short-term focused         1  
5       Bad Fit/Timing - Not a need/Deprioritized        13  
6                               Error / Duplicate         8  
7               Price/Budget - Budget constraints         8  
8       Bad Fit/Timing - Data not part of process         7  
9      Price/Budget - Insufficient value for cost         6  
10           Unresponsive - Meeting didn't happen         3  
11  Unresponsive - Stopped responding to outreach         3  
12       Product - Doesn't answer key question(s)         2  
13              Bad Fit/Timing - Compliance issue         1  
14     Bad Fit/Timing - Engagement model concerns         1  
15                 Product - Insufficient overlap         1  
16                   Product - Short-term focused         1  
17                                  Shutting down         1  
18      Bad Fit/Timing - Not a need/Deprioritized         9  
19                              Error / Duplicate         4  
20      Bad Fit/Timing - Data not part of process         2  
21              Price/Budget - Budget constraints         2  
22              Bad Fit/Timing - Compliance issue         1  
23     Bad Fit/Timing - Engagement model concerns         1  
24                             Product - Accuracy         1  
25                 Product - Insufficient overlap         1  
26           Unresponsive - Meeting didn't happen         1  
27  Unresponsive - Stopped responding to outreach         1  
28     Bad Fit/Timing - Engagement model concerns         1  
29                              Error / Duplicate         1  
30      Bad Fit/Timing - Not a need/Deprioritized         5  
31  Unresponsive - Stopped responding to outreach         3  
32              Price/Budget - Budget constraints         2  
33     Price/Budget - Insufficient value for cost         2  
34                     Product - Product Shutdown         1  
35                   Product - Short-term focused         1  
36           Unresponsive - Meeting didn't happen         1  
37     Price/Budget - Insufficient value for cost         2  
38      Bad Fit/Timing - Data not part of process         1  
39      Bad Fit/Timing - Not a need/Deprioritized         1  
40              Price/Budget - Budget constraints         1  
41                 Product - Insufficient overlap         1  
42           Unresponsive - Meeting didn't happen         1  
43  Unresponsive - Stopped responding to outreach         1  
44              Price/Budget - Budget constraints         1  
45  Unresponsive - Stopped responding to outreach         1
````

**Saída 3 · In [5]**


````text
SQL executado: SELECT source_channel,opportunity_type,COUNT(*) AS ids,
COUNT(*) FILTER(WHERE status='Closed Won') AS won,
COUNT(*) FILTER(WHERE status='Closed Lost') AS lost,
COUNT(*) FILTER(WHERE status='Closed Won')/NULLIF(COUNT(*) FILTER(WHERE status IN ('Closed Won','Closed Lost')),0) AS win_rate
FROM mart_opportunity_detail GROUP BY 1,2 ORDER BY 1,2
````

**Saída 4 · In [5]**


````text
                   source_channel opportunity_type  ids  won  lost  win_rate
0                         Advisor        Expansion    5    1     4  0.200000
1                         Advisor  New Partnership    6    2     3  0.400000
2                   Cold Outbound        Expansion   27    2    25  0.074074
3                   Cold Outbound  New Partnership   33    3    24  0.111111
4                      Conference        Expansion   18    2    13  0.133333
5                      Conference  New Partnership   16    3    10  0.230769
6                  Expert Network        Expansion    2    2     0  1.000000
7                  Expert Network  New Partnership    5    2     2  0.500000
8                Referral Partner        Expansion   11    1     8  0.111111
9                Referral Partner  New Partnership    7    3     3  0.500000
10          Warm Intro (Internal)        Expansion    9    3     3  0.500000
11          Warm Intro (Internal)  New Partnership   11    5     4  0.555556
12  Warm Intro (Investor Network)        Expansion    5    4     1  0.800000
13  Warm Intro (Investor Network)  New Partnership    5    3     1  0.750000
````

**Saída 5 · In [5]**


````text
SQL executado: SELECT source_channel,quarter,outreach_volume,meetings_held FROM silver_channel_activity ORDER BY source_channel,quarter
````

**Saída 6 · In [5]**


````text
                   source_channel  quarter  outreach_volume  meetings_held
0                         Advisor  2025 Q4                8              4
1                         Advisor  2026 Q1               10              5
2                         Advisor  2026 Q2               12              6
3                         Advisor  2026 Q3               11              6
4                         Advisor  2026 Q4               11              5
5                   Cold Outbound  2025 Q4              420             14
6                   Cold Outbound  2026 Q1              520             19
7                   Cold Outbound  2026 Q2              560             22
8                   Cold Outbound  2026 Q3              480             20
9                   Cold Outbound  2026 Q4              430             17
10                     Conference  2025 Q4               24              5
11                     Conference  2026 Q1               85             20
12                     Conference  2026 Q2               52             12
13                     Conference  2026 Q3               96             23
14                     Conference  2026 Q4               48             11
15                 Expert Network  2025 Q4                0              0
16                 Expert Network  2026 Q1                5              3
17                 Expert Network  2026 Q2                7              4
18                 Expert Network  2026 Q3                8              4
19                 Expert Network  2026 Q4                6              3
20               Referral Partner  2025 Q4                9              5
21               Referral Partner  2026 Q1               13              8
22               Referral Partner  2026 Q2               15              9
23               Referral Partner  2026 Q3               14              9
24               Referral Partner  2026 Q4               13              8
25          Warm Intro (Internal)  2025 Q4               18              7
26          Warm Intro (Internal)  2026 Q1               22              9
27          Warm Intro (Internal)  2026 Q2               26             10
28          Warm Intro (Internal)  2026 Q3               27             11
29          Warm Intro (Internal)  2026 Q4               25              9
30  Warm Intro (Investor Network)  2025 Q4                6              3
31  Warm Intro (Investor Network)  2026 Q1                8              4
32  Warm Intro (Investor Network)  2026 Q2                9              5
33  Warm Intro (Investor Network)  2026 Q3                9              5
34  Warm Intro (Investor Network)  2026 Q4                9              5
````

**Saída 7 · In [5]**


````text
COLD_LOSSES_JSON [{"source_channel":"Cold Outbound","loss_reason":"Bad Fit\/Timing - Not a need\/Deprioritized","lost_ids":13},{"source_channel":"Cold Outbound","loss_reason":"Error \/ Duplicate","lost_ids":8},{"source_channel":"Cold Outbound","loss_reason":"Price\/Budget - Budget constraints","lost_ids":8},{"source_channel":"Cold Outbound","loss_reason":"Bad Fit\/Timing - Data not part of process","lost_ids":7},{"source_channel":"Cold Outbound","loss_reason":"Price\/Budget - Insufficient value for cost","lost_ids":6},{"source_channel":"Cold Outbound","loss_reason":"Unresponsive - Meeting didn't happen","lost_ids":3},{"source_channel":"Cold Outbound","loss_reason":"Unresponsive - Stopped responding to outreach","lost_ids":3},{"source_channel":"Cold Outbound","loss_reason":"Product - Doesn't answer key question(s)","lost_ids":2},{"source_channel":"Cold Outbound","loss_reason":"Bad Fit\/Timing - Compliance issue","lost_ids":1},{"source_channel":"Cold Outbound","loss_reason":"Bad Fit\/Timing - Engagement model concerns","lost_ids":1},{"source_channel":"Cold Outbound","loss_reason":"Product - Insufficient overlap","lost_ids":1},{"source_channel":"Cold Outbound","loss_reason":"Product - Short-term focused","lost_ids":1},{"source_channel":"Cold Outbound","loss_reason":"Shutting down","lost_ids":1}]
MIX_JSON [{"source_channel":"Advisor","opportunity_type":"Expansion","ids":5,"won":1,"lost":4,"win_rate":0.2},{"source_channel":"Advisor","opportunity_type":"New Partnership","ids":6,"won":2,"lost":3,"win_rate":0.4},{"source_channel":"Cold Outbound","opportunity_type":"Expansion","ids":27,"won":2,"lost":25,"win_rate":0.0740740741},{"source_channel":"Cold Outbound","opportunity_type":"New Partnership","ids":33,"won":3,"lost":24,"win_rate":0.1111111111},{"source_channel":"Conference","opportunity_type":"Expansion","ids":18,"won":2,"lost":13,"win_rate":0.1333333333},{"source_channel":"Conference","opportunity_type":"New Partnership","ids":16,"won":3,"lost":10,"win_rate":0.2307692308},{"source_channel":"Expert Network","opportunity_type":"Expansion","ids":2,"won":2,"lost":0,"win_rate":1.0},{"source_channel":"Expert Network","opportunity_type":"New Partnership","ids":5,"won":2,"lost":2,"win_rate":0.5},{"source_channel":"Referral Partner","opportunity_type":"Expansion","ids":11,"won":1,"lost":8,"win_rate":0.1111111111},{"source_channel":"Referral Partner","opportunity_type":"New Partnership","ids":7,"won":3,"lost":3,"win_rate":0.5},{"source_channel":"Warm Intro (Internal)","opportunity_type":"Expansion","ids":9,"won":3,"lost":3,"win_rate":0.5},{"source_channel":"Warm Intro (Internal)","opportunity_type":"New Partnership","ids":11,"won":5,"lost":4,"win_rate":0.5555555556},{"source_channel":"Warm Intro (Investor Network)","opportunity_type":"Expansion","ids":5,"won":4,"lost":1,"win_rate":0.8},{"source_channel":"Warm Intro (Investor Network)","opportunity_type":"New Partnership","ids":5,"won":3,"lost":1,"win_rate":0.75}]
````

## E. Decision rubric and recommendation
Benchmark portfolio observed 26.28% and 51,580 value/meeting, not official targets. Controlled scale requires above benchmark under ambiguity low and value/meeting excluding biggest win; small sample still needs cap and review. If sensitivity fails, test, not automatically stop. Pause incremental capacity in current Cold Outbound playbook if last on both and classified n>=20. All other channels continue testing. No budget percentages without marginal cost and capacity. New trials: record target account, path, owner, touch effort, request date, meeting date, stage changes, disposition, expected agreement economics/cost. Evaluate cohort-aligned meeting and qualified-opportunity yield, downstream wins/value, cost/effort and capacity. Stop thresholds set in advance with leadership, not invented company targets.

#### In [6] · Python


````python
base_rate=float(total.win_rate); base_value=float(total.won_value_per_meeting)
d["decision"]="TEST / MAINTAIN"
d["decision_basis"]="Observed signal insufficient for expansion under proposed stress test"
scale=(d.win_rate_low>base_rate)&(d.value_per_meeting_without_top_win>base_value)
d.loc[scale,"decision"]="CONTROLLED SCALE"
d.loc[scale,"decision_basis"]="Above portfolio rate under ambiguity and value/meeting after largest-win stress; capacity cap and cohort review"
stop=(d.win_rate==d.win_rate.min())&(d.won_value_per_meeting==d.won_value_per_meeting.min())&(d.closed_n>=20)
d.loc[stop,"decision"]="PAUSE INCREMENTAL INVESTMENT"
d.loc[stop,"decision_basis"]="Lowest observed classified rate and value/meeting; meaningful closed-ID sample; redesign and test, not abandon active pipeline"
d["small_sample_warning"]=d.closed_n<10
display(d[["source_channel","closed_n","win_rate","win_rate_low","won_value_per_meeting","value_per_meeting_without_top_win","decision","small_sample_warning"]])
print("DECISIONS_JSON",d[["source_channel","decision","small_sample_warning"]].to_json(orient="records"))
d.to_csv(OUT/"CHANNEL_DECISION_EVIDENCE.csv",index=False)
assert all(sha(p)==h for p,h in before.items())
summary={"channels":len(d),"decisions":d.groupby("decision").size().to_dict(),"inputs_unchanged":True,"portfolio_win_rate":base_rate,"portfolio_value_per_meeting":base_value}
print("BUSINESS_ANALYTICS_JSON",json.dumps(summary))
(OUT/"CHANNEL_ANALYSIS_FINDINGS.md").write_text("# Channel decision evidence\n\nDescriptive observed results, not causal ROI. Proposed reversible decision rules; see notebook and CSVs.\n\n"+d[["source_channel","decision","decision_basis","small_sample_warning"]].to_csv(index=False)+"\n",encoding="utf-8")
con.close()
print("BUSINESS_ANALYTICS_COMPLETE")
````

**Saída 1 · In [6]**


````text
                  source_channel  closed_n  win_rate  win_rate_low  \
0                        Advisor        10  0.300000      0.300000   
1                  Cold Outbound        54  0.092593      0.092593   
2                     Conference        28  0.178571      0.166667   
3                 Expert Network         6  0.666667      0.666667   
4               Referral Partner        15  0.266667      0.250000   
5          Warm Intro (Internal)        15  0.533333      0.470588   
6  Warm Intro (Investor Network)         9  0.777778      0.777778   

   won_value_per_meeting  value_per_meeting_without_top_win  \
0           44508.307692                       21739.076923   
1           24873.913043                       11951.086957   
2           34327.042254                       19608.732394   
3           72036.285714                       42392.857143   
4           46210.666667                       24415.794872   
5           67543.500000                       50565.239130   
6          190413.636364                      136372.727273   

                       decision  small_sample_warning  
0               TEST / MAINTAIN                 False  
1  PAUSE INCREMENTAL INVESTMENT                 False  
2               TEST / MAINTAIN                 False  
3               TEST / MAINTAIN                  True  
4               TEST / MAINTAIN                 False  
5               TEST / MAINTAIN                 False  
6              CONTROLLED SCALE                  True
````

**Saída 2 · In [6]**


````text
DECISIONS_JSON [{"source_channel":"Advisor","decision":"TEST \/ MAINTAIN","small_sample_warning":false},{"source_channel":"Cold Outbound","decision":"PAUSE INCREMENTAL INVESTMENT","small_sample_warning":false},{"source_channel":"Conference","decision":"TEST \/ MAINTAIN","small_sample_warning":false},{"source_channel":"Expert Network","decision":"TEST \/ MAINTAIN","small_sample_warning":true},{"source_channel":"Referral Partner","decision":"TEST \/ MAINTAIN","small_sample_warning":false},{"source_channel":"Warm Intro (Internal)","decision":"TEST \/ MAINTAIN","small_sample_warning":false},{"source_channel":"Warm Intro (Investor Network)","decision":"CONTROLLED SCALE","small_sample_warning":true}]
BUSINESS_ANALYTICS_JSON {"channels": 7, "decisions": {"CONTROLLED SCALE": 1, "PAUSE INCREMENTAL INVESTMENT": 1, "TEST / MAINTAIN": 5}, "inputs_unchanged": true, "portfolio_win_rate": 0.26277372262773724, "portfolio_value_per_meeting": 51579.551612903226}
BUSINESS_ANALYTICS_COMPLETE
````

