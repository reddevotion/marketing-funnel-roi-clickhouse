-- ============================================================================
-- LAYER 3 (DM): MARKETING FUNNEL & ROI DATA MART (CTR, CR, CPC, CAC, ROMI)
-- ============================================================================

DROP TABLE IF EXISTS marketing_analytics.mart_marketing_roi;
CREATE TABLE marketing_analytics.mart_marketing_roi
(
    report_date Date,
    channel String,
    utm_source String,
    impressions UInt64,
    clicks UInt64,
    visits Int64,
    unique_users UInt64,
    bounces Int64,
    micro_conversions Int64,
    macro_conversions Int64,
    ad_spend Float64,
    revenue Float64,
    ctr_pct Float64,
    micro_cr_pct Float64,
    macro_cr_pct Float64,
    bounce_rate_pct Float64,
    cpc Float64,
    cac Float64,
    romi_pct Float64,
    cum_spend Float64,
    cum_revenue Float64
)
ENGINE = MergeTree()
ORDER BY (report_date, channel, utm_source);

TRUNCATE TABLE marketing_analytics.mart_marketing_roi;

INSERT INTO marketing_analytics.mart_marketing_roi
WITH base AS (
    SELECT
        v.visit_date AS report_date,
        v.channel,
        v.utm_source,
        COALESCE(s.impressions, 0) AS impressions,
        COALESCE(s.clicks, 0) AS clicks,
        v.visits,
        v.unique_users,
        v.bounces,
        v.micro_conversions,
        v.macro_conversions,
        COALESCE(s.ad_spend, 0.0) AS ad_spend,
        round(v.macro_conversions * 500.0, 2) AS revenue
    FROM marketing_analytics.visits_dds v
    LEFT JOIN marketing_analytics.ad_spend s
        ON v.visit_date = s.spend_date
       AND v.utm_source = s.utm_source
       AND v.channel = 'Paid Traffic'
)
SELECT
    report_date,
    channel,
    utm_source,
    impressions,
    clicks,
    visits,
    unique_users,
    bounces,
    micro_conversions,
    macro_conversions,
    ad_spend,
    revenue,
    if(impressions > 0, round(clicks * 100.0 / impressions, 2), 0) AS ctr_pct,
    if(visits > 0, round(micro_conversions * 100.0 / visits, 2), 0) AS micro_cr_pct,
    if(visits > 0, round(macro_conversions * 100.0 / visits, 2), 0) AS macro_cr_pct,
    if(visits > 0, round(bounces * 100.0 / visits, 2), 0) AS bounce_rate_pct,
    if(clicks > 0, round(ad_spend / clicks, 2), 0) AS cpc,
    if(macro_conversions > 0, round(ad_spend / macro_conversions, 2), 0) AS cac,
    if(ad_spend > 0, round((revenue - ad_spend) * 100.0 / ad_spend, 2), 0) AS romi_pct,
    round(SUM(ad_spend) OVER (PARTITION BY utm_source ORDER BY report_date), 2) AS cum_spend,
    round(SUM(revenue) OVER (PARTITION BY utm_source ORDER BY report_date), 2) AS cum_revenue
FROM base
ORDER BY report_date, channel, utm_source;

