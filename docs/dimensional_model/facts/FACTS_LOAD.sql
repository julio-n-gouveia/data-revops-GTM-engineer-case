-- Load once into empty facts; existing dimensions unchanged.
INSERT INTO gold.fact_opportunity
SELECT o.opportunity_id,a.account_key,c.channel_key,t.team_key,s.status_key,
 r.owner_key,p.owner_key,g.owner_key,ds.date_key,de.date_key,
 o.annual_deal_value,1,o.contract_duration_days,o.opportunity_type,o.partner_status,o.loss_reason,
 o.observed_stages_json,o.categories_json,o.integration_models_json,o.loss_reasons_observed_json,
 o.term_start_raw_values_json,o.term_end_raw_values_json,o.evaluation_end_raw_values_json,
 o.detail_rows,o.source_rows_json,o.source_sha256,o.dq_stage_conflict,o.dq_id_format_alert,o.dq_owner_missing
FROM opportunity o
LEFT JOIN gold.dim_account a ON o.account=a.account_name
LEFT JOIN gold.dim_channel c ON o.source_channel=c.channel_name
LEFT JOIN gold.dim_team t ON o.team_name=t.team_name
LEFT JOIN gold.dim_status s ON o.analytic_status=s.status_name
LEFT JOIN gold.dim_owner r ON (o.consolidated_owner=r.owner_label OR (o.consolidated_owner IS NULL AND r.is_unknown))
LEFT JOIN gold.dim_owner p ON (o.partnerships_owner=p.owner_label OR (o.partnerships_owner IS NULL AND p.is_unknown))
LEFT JOIN gold.dim_owner g ON (o.data_strategy_owner=g.owner_label OR (o.data_strategy_owner IS NULL AND g.is_unknown))
LEFT JOIN gold.dim_date ds ON o.contract_start=ds.calendar_date
LEFT JOIN gold.dim_date de ON o.contract_end=de.calendar_date;

INSERT INTO gold.fact_call
SELECT c.unique_id,a.account_key,o.owner_key,d.date_key,1,c.in_last_6_months,c.in_last_12_months,c.window_cutoff,c.source_row,c.source_sha256
FROM call_data c
LEFT JOIN gold.dim_account a ON c.account=a.account_name
LEFT JOIN gold.dim_owner o ON (c.owner=o.owner_label OR (c.owner IS NULL AND o.is_unknown))
LEFT JOIN gold.dim_date d ON c.call_date=d.calendar_date
WHERE c.eligible_account_call;

INSERT INTO gold.fact_channel_activity
SELECT d.channel_key,q.quarter_key,c.outreach_volume,c.meetings_held,c.outreach_denominator_positive,c.dq_channel_outreach_iqr_candidate,c.source_row,c.source_sha256
FROM channel_activity c
LEFT JOIN gold.dim_channel d ON c.source_channel=d.channel_name
LEFT JOIN gold.dim_quarter q ON c.quarter=q.quarter_label;

INSERT INTO gold.bridge_opportunity_category
SELECT b.opportunity_id,d.category_key,b.detail_rows,b.source_rows_json,b.source_sha256
FROM opportunity_category b LEFT JOIN gold.dim_category d ON b.data_category=d.category_name;
