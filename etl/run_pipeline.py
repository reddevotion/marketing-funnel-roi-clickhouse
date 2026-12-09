import time
from pathlib import Path
import requests
from load_ad_spend import build_and_load_ad_spend, ch_query

PROJECT_ROOT = Path(__file__).resolve().parent.parent
SQL_DIR = PROJECT_ROOT / "sql"
EXPORT_PATH = PROJECT_ROOT / "data_marts" / "mart_marketing_roi.csv"


def execute_sql_file(filepath: Path) -> None:
    print(f"--> Running {filepath.name}...")
    sql_text = filepath.read_text(encoding="utf-8")
    # Split the file into individual SQL statements at semicolons.
    statements = [stmt.strip() for stmt in sql_text.split(";") if stmt.strip()]
    for stmt in statements:
        ch_query(stmt)


def run_pipeline() -> None:
    start_time = time.time()
    print("=== Starting Automated Marketing ETL Pipeline ===")

    # Steps 1 and 2: RAW -> DDS.
    execute_sql_file(SQL_DIR / "01_raw_visits.sql")
    execute_sql_file(SQL_DIR / "02_dds_visits.sql")

    # Step 3: Generate and load ad spend with Python (pandas + requests).
    build_and_load_ad_spend()

    # Step 4: Build the final DM data mart.
    execute_sql_file(SQL_DIR / "03_dm_marketing_roi.sql")

    # Step 5: Export the latest data mart to CSV for DataLens.
    print(f"--> Exporting final mart to {EXPORT_PATH}...")
    EXPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    csv_data = ch_query(
        "SELECT * FROM mart_marketing_roi ORDER BY report_date, channel, utm_source FORMAT CSVWithNames"
    )
    EXPORT_PATH.write_text(csv_data, encoding="utf-8")

    elapsed = round(time.time() - start_time, 2)
    print(f"=== Pipeline finished successfully in {elapsed}s ===")


if __name__ == "__main__":
    run_pipeline()
