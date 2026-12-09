#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$PROJECT_ROOT/datasets"
cd "$PROJECT_ROOT/datasets"

echo "Downloading Yandex Metrica sample dataset (visits_v1.tsv.xz)..."
curl -L -o visits_v1.tsv.xz https://datasets.clickhouse.com/visits/tsv/visits_v1.tsv.xz

echo "Extracting visits_v1.tsv..."
xz -d -f visits_v1.tsv.xz

echo "Done! File saved to $PROJECT_ROOT/datasets/visits_v1.tsv"
