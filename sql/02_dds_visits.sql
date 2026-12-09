-- ============================================================================
-- LAYER 2 (DDS): CLEAN VISITS FUNNEL & BOT FILTERING (MergeTree)
-- ============================================================================

DROP TABLE IF EXISTS marketing_analytics.visits_dds;
CREATE TABLE marketing_analytics.visits_dds
(
    visit_date Date,
    channel String,
    utm_source String,
    visits Int64,
    unique_users UInt64,
    bounces Int64,
    micro_conversions Int64,
    macro_conversions Int64
)
ENGINE = MergeTree()
ORDER BY (visit_date, channel, utm_source);

OPTIMIZE TABLE marketing_analytics.visits_raw FINAL;

INSERT INTO marketing_analytics.visits_dds
SELECT
    StartDate AS visit_date,
    CASE
        WHEN TraficSourceID = 3 OR UTMSource != '' THEN 'Paid Traffic'
        WHEN TraficSourceID = 2 THEN 'Organic Search'
        WHEN TraficSourceID = 0 THEN 'Direct'
        WHEN TraficSourceID = 1 THEN 'Referral'
        ELSE 'Other'
    END AS channel,
    CASE
        WHEN UTMSource != '' THEN lower(UTMSource)
        WHEN TraficSourceID = 3 THEN 'yandex_direct'
        WHEN TraficSourceID = 2 THEN 'organic_search'
        WHEN TraficSourceID = 0 THEN 'direct'
        WHEN TraficSourceID = 1 THEN 'referral'
        ELSE 'other'
    END AS utm_source,
    SUM(Sign) AS visits,
    uniqExactIf(UserID, Sign = 1) AS unique_users,
    SUM(IsBounce * Sign) AS bounces,
    SUM((PageViews >= 3) * Sign) AS micro_conversions,
    SUM((length(Goals.ID) > 0) * Sign) AS macro_conversions
FROM marketing_analytics.visits_raw
WHERE Robotness = 0
  AND UserID != 0
GROUP BY visit_date, channel, utm_source;
