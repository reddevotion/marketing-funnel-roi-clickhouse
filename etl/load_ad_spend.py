import io
import json
import hashlib
import pandas as pd
import requests

CLICKHOUSE_URL = "http://localhost:8123/"
DB_NAME = "marketing_analytics"


def ch_query(sql: str, data: str | None = None, timeout: int = 300) -> str:
    params = {"database": DB_NAME, "query": sql}
    resp = requests.post(
        CLICKHOUSE_URL,
        params=params,
        data=data.encode("utf-8") if data else None,
        timeout=timeout,
    )
    resp.raise_for_status()
    return resp.text


def deterministic_factor(key: str, mod: int) -> int:
    digest = hashlib.md5(key.encode("utf-8")).hexdigest()
    return int(digest[:8], 16) % mod


def build_and_load_ad_spend():
    print("1. Fetching paid traffic daily stats from ClickHouse via HTTP API...")
    tsv_data = ch_query("""
        SELECT visit_date, utm_source, SUM(visits) AS visits, SUM(macro_conversions) AS conversions
        FROM visits_dds
        WHERE channel = 'Paid Traffic'
        GROUP BY visit_date, utm_source
        ORDER BY visit_date, utm_source
        FORMAT TSVWithNames
    """)
    df = pd.read_csv(io.StringIO(tsv_data), sep="\t")

    print(f"2. Generating ad platform metrics (impressions, clicks, spend) for {len(df)} campaign-days...")
    rows = []
    for row in df.itertuples(index=False):
        seed_day = f"{row.utm_source}_{row.visit_date}"
        seed_src = str(row.utm_source)

        # Generate a deterministic CTR between 2.5% and 7.5%.
        ctr = 0.025 + (deterministic_factor(seed_day, 50) / 1000.0)
        clicks = max(int(round(row.visits * 1.08)), 1)
        impressions = max(int(round(clicks / ctr)), clicks)

        # Generate a deterministic CPC between 12 and 48 RUB by source.
        cpc = 12.0 + deterministic_factor(seed_src, 37) + (deterministic_factor(seed_day, 7) - 3)
        ad_spend = round(clicks * max(cpc, 5.0), 2)

        rows.append({
            "spend_date": str(row.visit_date),
            "utm_source": seed_src,
            "impressions": impressions,
            "clicks": clicks,
            "ad_spend": ad_spend,
        })

    spend_df = pd.DataFrame(rows)

    print("3. Creating marketing_analytics.ad_spend table and loading via JSONEachRow...")
    ch_query("DROP TABLE IF EXISTS ad_spend")
    ch_query("""
        CREATE TABLE ad_spend
        (
            spend_date Date,
            utm_source String,
            impressions UInt64,
            clicks UInt64,
            ad_spend Float64
        )
        ENGINE = MergeTree()
        ORDER BY (spend_date, utm_source)
    """)

    payload = "\n".join(json.dumps(rec) for rec in spend_df.to_dict(orient="records"))
    ch_query("INSERT INTO ad_spend FORMAT JSONEachRow", data=payload)
    print(f"Done! Loaded {len(spend_df)} rows into {DB_NAME}.ad_spend (Total Spend: {spend_df['ad_spend'].sum():,.2f} RUB).")


if __name__ == "__main__":
    build_and_load_ad_spend()
