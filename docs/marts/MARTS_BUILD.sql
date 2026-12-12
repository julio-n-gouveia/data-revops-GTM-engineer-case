-- Requires Gold and Silver views; mart schema.
CREATE SCHEMA IF NOT EXISTS mart;
CREATE OR REPLACE TABLE mart.opportunity_detail AS SELECT f.opportunity_id,f.account_key,a.account_name AS account,s.status_name AS status,
f.annual_deal_value,r.owner_label AS consolidated_owner,p.owner_label AS partnerships_owner,g.owner_label AS data_strategy_owner,
t.team_name,c.channel_name AS source_channel,ds.calendar_date AS term_start,de.calendar_date AS term_end,
f.opportunity_type,f.partner_status,f.loss_reason,f.observed_stages_json,f.categories_json,f.integration_models_json,f.loss_reasons_observed_json,
f.term_start_raw_values_json,f.term_end_raw_values_json,f.evaluation_end_raw_values_json,
f.dq_stage_conflict,f.dq_id_format_alert,f.dq_owner_missing,f.source_rows_json,f.source_sha256
FROM gold.fact_opportunity f
JOIN gold.dim_account a USING(account_key)
JOIN gold.dim_status s USING(status_key)
JOIN gold.dim_team t USING(team_key)
JOIN gold.dim_channel c USING(channel_key)
JOIN gold.dim_owner r ON f.reporting_owner_key=r.owner_key
JOIN gold.dim_owner p ON f.partnerships_owner_key=p.owner_key
JOIN gold.dim_owner g ON f.strategy_owner_key=g.owner_key
LEFT JOIN gold.dim_date ds ON f.contract_start_date_key=ds.date_key
LEFT JOIN gold.dim_date de ON f.contract_end_date_key=de.date_key;

CREATE OR REPLACE TABLE mart.account_tracker AS WITH o AS (SELECT account_key,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 string_agg(DISTINCT status,' | ' ORDER BY status) AS observed_analytic_statuses,
 string_agg(DISTINCT source_channel,' | ' ORDER BY source_channel) AS source_channels,
 string_agg(DISTINCT team_name,' | ' ORDER BY team_name) AS teams,
 string_agg(DISTINCT partnerships_owner,' | ' ORDER BY partnerships_owner) AS partnerships_owners_observed,
 string_agg(DISTINCT data_strategy_owner,' | ' ORDER BY data_strategy_owner) AS data_strategy_owners_observed,
 COUNT(*) FILTER(WHERE partnerships_owner IS NULL) AS missing_partnerships_owner_ids,
 COUNT(*) FILTER(WHERE data_strategy_owner IS NULL) AS missing_strategy_owner_ids,
 string_agg(DISTINCT opportunity_type,' | ' ORDER BY opportunity_type) AS opportunity_types,
 string_agg(DISTINCT CAST(term_start AS VARCHAR),' | ' ORDER BY CAST(term_start AS VARCHAR)) AS contract_starts_observed,
 string_agg(DISTINCT CAST(term_end AS VARCHAR),' | ' ORDER BY CAST(term_end AS VARCHAR)) AS contract_ends_observed
 FROM mart.opportunity_detail GROUP BY 1),
 cat AS (SELECT f.account_key,string_agg(DISTINCT d.category_name,' | ' ORDER BY d.category_name) AS data_categories FROM gold.fact_opportunity f JOIN gold.bridge_opportunity_category b USING(opportunity_id) JOIN gold.dim_category d USING(category_key) GROUP BY 1),
 loss AS (SELECT o.account_key,string_agg(DISTINCT d.loss_reason,' | ' ORDER BY d.loss_reason) AS loss_reasons_observed FROM mart.opportunity_detail o JOIN opportunity_detail d USING(opportunity_id) WHERE o.status='Closed Lost' AND d.opportunity_stage='Closed Lost' GROUP BY 1),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1)
SELECT a.account_key,a.account_name AS account,o.* EXCLUDE(account_key),cat.data_categories,loss.loss_reasons_observed,
 COALESCE(calls.calls_6m,0) AS calls_last_6_months,COALESCE(calls.calls_12m,0) AS calls_last_12_months,
 DATE '2026-11-30' AS call_window_cutoff
FROM gold.dim_account a JOIN o USING(account_key) LEFT JOIN cat USING(account_key) LEFT JOIN loss USING(account_key) LEFT JOIN calls USING(account_key);

CREATE OR REPLACE TABLE mart.channel_performance AS WITH o AS (SELECT source_channel,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM mart.opportunity_detail GROUP BY 1),
 c AS (SELECT d.channel_name AS source_channel,SUM(f.outreach_volume) AS outreach_volume,SUM(f.meetings_held) AS meetings_held FROM gold.fact_channel_activity f JOIN gold.dim_channel d USING(channel_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,c.outreach_volume,c.meetings_held FROM o JOIN c USING(source_channel)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,(SELECT SUM(outreach_volume) FROM gold.fact_channel_activity),(SELECT SUM(meetings_held) FROM gold.fact_channel_activity) FROM mart.opportunity_detail
 )
SELECT *,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high,
 won_deal_value/NULLIF(meetings_held,0) AS won_value_per_meeting,
 meetings_held/NULLIF(outreach_volume,0) AS meetings_per_outreach,
 (won_deal_value+ambiguous_value)/NULLIF(meetings_held,0) AS won_value_per_meeting_high
FROM rows;

CREATE OR REPLACE TABLE mart.team_performance AS WITH assoc AS (SELECT team_name AS segment, opportunity_id,account_key,status,annual_deal_value FROM mart.opportunity_detail), o AS (SELECT segment,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM assoc GROUP BY 1),
 ac AS (SELECT DISTINCT segment,account_key FROM assoc),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1),
 segcalls AS (SELECT segment,SUM(COALESCE(calls_6m,0)) AS calls_6m,SUM(COALESCE(calls_12m,0)) AS calls_12m FROM ac LEFT JOIN calls USING(account_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,segcalls.calls_6m AS calls_last_6_months,segcalls.calls_12m AS calls_last_12_months FROM o JOIN segcalls USING(segment)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 (SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months),(SELECT COUNT(*) FROM gold.fact_call WHERE in_last_12_months) FROM mart.opportunity_detail
 )
SELECT * EXCLUDE(segment),segment AS team_name,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high FROM rows;

CREATE OR REPLACE TABLE mart.category_performance AS WITH assoc AS (SELECT d.category_name AS segment,o.opportunity_id,o.account_key,o.status,o.annual_deal_value FROM mart.opportunity_detail o JOIN gold.bridge_opportunity_category b USING(opportunity_id) JOIN gold.dim_category d USING(category_key)), o AS (SELECT segment,COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value FROM assoc GROUP BY 1),
 ac AS (SELECT DISTINCT segment,account_key FROM assoc),
 calls AS (SELECT account_key,COUNT(*) FILTER(WHERE in_last_6_months) AS calls_6m,
 COUNT(*) FILTER(WHERE in_last_12_months) AS calls_12m FROM gold.fact_call GROUP BY 1),
 segcalls AS (SELECT segment,SUM(COALESCE(calls_6m,0)) AS calls_6m,SUM(COALESCE(calls_12m,0)) AS calls_12m FROM ac LEFT JOIN calls USING(account_key) GROUP BY 1),
 rows AS (
 SELECT FALSE AS is_total,o.*,segcalls.calls_6m AS calls_last_6_months,segcalls.calls_12m AS calls_last_12_months FROM o JOIN segcalls USING(segment)
 UNION ALL
 SELECT TRUE,'Total',COUNT(*) AS opportunities,
 COUNT(*) FILTER(WHERE status='Closed Won') AS won_opportunities,
 COUNT(*) FILTER(WHERE status='Closed Lost') AS lost_opportunities,
 COUNT(*) FILTER(WHERE status='Data Evaluation') AS live_evaluations,
 COUNT(*) FILTER(WHERE status='Ambiguous') AS ambiguous_opportunities,
 SUM(annual_deal_value) AS annual_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Closed Won'),0) AS won_deal_value,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Data Evaluation'),0) AS evaluation_pipeline,
 COALESCE(SUM(annual_deal_value) FILTER(WHERE status='Ambiguous'),0) AS ambiguous_value,
 (SELECT COUNT(*) FROM gold.fact_call WHERE in_last_6_months),(SELECT COUNT(*) FROM gold.fact_call WHERE in_last_12_months) FROM mart.opportunity_detail
 )
SELECT * EXCLUDE(segment),segment AS data_category,won_opportunities/NULLIF(won_opportunities+lost_opportunities,0) AS win_rate,
 won_opportunities/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_low,
 (won_opportunities+ambiguous_opportunities)/NULLIF(won_opportunities+lost_opportunities+ambiguous_opportunities,0) AS win_rate_high FROM rows;
