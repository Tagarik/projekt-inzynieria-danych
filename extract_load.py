"""
Extract & Load: Neon (PostgreSQL) -> BigQuery (warstwa landing)

Symulacja CDC na bazie zrodlowej. Skrypt laduje cztery tabele po kolei,
w kolejnosci wynikajacej z kluczy obcych (rodzice przed dziecmi):
customer_segments -> customers -> addresses -> orders

Tryby (zmienna srodowiskowa LOAD_MODE):
  incremental  - tylko wiersze z updated_at nowszym niz MAX(updated_at) w BigQuery,
                 dopisywane (WRITE_APPEND), wiec landing trzyma kolejne wersje rekordow
  full_refresh - cala tabela od nowa (WRITE_TRUNCATE)

Pozostale zmienne: NEON_CONNECTION_STRING, BQ_DATASET,
opcjonalnie BQ_PROJECT_ID (domyslnie projekt z klucza konta uslugi)
i BQ_LOCATION (domyslnie EU, uzywana tylko przy tworzeniu datasetu).
"""

import os
import sys
from datetime import datetime, timezone

import pandas as pd
import psycopg2
from google.api_core.exceptions import NotFound
from google.cloud import bigquery

# ============================================================
# KONFIGURACJA
# ============================================================

# Kolejnosc ladowania wynika z relacji PK-FK. Nie zmieniaj jej.
SOURCE_TABLES = ["customer_segments", "customers", "addresses", "orders"]

# Kolumna z znacznikiem czasu ostatniej zmiany rekordu
INCREMENTAL_COLUMN = "updated_at"

PG_TO_BQ = {
    "integer": "INT64",
    "bigint": "INT64",
    "smallint": "INT64",
    "character varying": "STRING",
    "character": "STRING",
    "text": "STRING",
    "numeric": "NUMERIC",
    "date": "DATE",
    "timestamp with time zone": "TIMESTAMP",
    "timestamp without time zone": "DATETIME",
    "boolean": "BOOL",
    "double precision": "FLOAT64",
    "real": "FLOAT64",
}

# ============================================================
# LOGIKA
# ============================================================


def get_columns(conn, table):
    """Zwraca liste (nazwa, typ_postgres) kolumn tabeli zrodlowej."""
    with conn.cursor() as cur:
        cur.execute(
            """SELECT column_name, data_type
               FROM information_schema.columns
               WHERE table_schema = 'public' AND table_name = %s
               ORDER BY ordinal_position""",
            (table,),
        )
        cols = cur.fetchall()
    if not cols:
        raise RuntimeError(f"Tabela {table} nie istnieje w schemacie public")
    return cols


def build_schema(columns):
    """Schemat BigQuery zbudowany ze schematu Postgresa, plus metadane ladowania."""
    schema = []
    for name, pg_type in columns:
        if pg_type not in PG_TO_BQ:
            raise RuntimeError(f"Nieobslugiwany typ Postgresa: {pg_type} (kolumna {name})")
        schema.append(bigquery.SchemaField(name, PG_TO_BQ[pg_type]))
    schema.append(bigquery.SchemaField("_loaded_at", "TIMESTAMP"))
    schema.append(bigquery.SchemaField("_load_mode", "STRING"))
    return schema


def get_last_loaded_timestamp(bq_client, table_ref):
    """Maksymalny updated_at juz zaladowany do BigQuery (None = tabela nie istnieje lub jest pusta)."""
    try:
        rows = bq_client.query(
            f"SELECT MAX({INCREMENTAL_COLUMN}) AS max_ts FROM `{table_ref}`"
        ).result()
        return next(iter(rows)).max_ts
    except NotFound:
        return None


def extract_from_neon(conn, table, columns, mode, last_ts):
    names = [c[0] for c in columns]
    sql = f"SELECT {', '.join(names)} FROM {table}"
    params = None
    if mode == "incremental" and last_ts is not None:
        sql += f" WHERE {INCREMENTAL_COLUMN} > %s"
        params = (last_ts,)
    sql += f" ORDER BY {INCREMENTAL_COLUMN}"
    with conn.cursor() as cur:
        cur.execute(sql, params)
        rows = cur.fetchall()
    return pd.DataFrame(rows, columns=names)


def load_to_bigquery(bq_client, df, table_ref, mode, schema):
    df = df.copy()
    df["_loaded_at"] = datetime.now(timezone.utc)
    df["_load_mode"] = mode
    write_disposition = (
        bigquery.WriteDisposition.WRITE_TRUNCATE
        if mode == "full_refresh"
        else bigquery.WriteDisposition.WRITE_APPEND
    )
    job_config = bigquery.LoadJobConfig(schema=schema, write_disposition=write_disposition)
    job = bq_client.load_table_from_dataframe(df, table_ref, job_config=job_config)
    job.result()
    return job


def main():
    mode = os.environ.get("LOAD_MODE", "incremental")
    if mode not in ("incremental", "full_refresh"):
        sys.exit(f"Nieznany LOAD_MODE: {mode} (dozwolone: incremental, full_refresh)")

    dataset_name = os.environ["BQ_DATASET"]
    bq_client = bigquery.Client(project=os.environ.get("BQ_PROJECT_ID") or None)
    project = bq_client.project

    dataset = bigquery.Dataset(f"{project}.{dataset_name}")
    dataset.location = os.environ.get("BQ_LOCATION", "EU")
    bq_client.create_dataset(dataset, exists_ok=True)

    print(f"== CDC {mode.upper()} -> {project}.{dataset_name} ==")
    summary = []
    conn = psycopg2.connect(os.environ["NEON_CONNECTION_STRING"])
    try:
        # Blad w ktorejkolwiek tabeli przerywa cale ladowanie, wiec tabele
        # zalezne nigdy nie wyprzedzaja swoich rodzicow.
        for table in SOURCE_TABLES:
            table_ref = f"{project}.{dataset_name}.{table}"
            columns = get_columns(conn, table)

            last_ts = None
            if mode == "incremental":
                last_ts = get_last_loaded_timestamp(bq_client, table_ref)
                print(f"[{table}] ostatni zaladowany {INCREMENTAL_COLUMN} w BigQuery: {last_ts}")

            df = extract_from_neon(conn, table, columns, mode, last_ts)
            print(f"[{table}] wyciagnieto {len(df)} wierszy z Neon")

            if df.empty and mode == "incremental":
                print(f"[{table}] brak nowych danych, pomijam")
                summary.append((table, 0))
                continue

            job = load_to_bigquery(bq_client, df, table_ref, mode, build_schema(columns))
            print(f"[{table}] zaladowano {job.output_rows} wierszy do {table_ref} (tryb: {mode})")
            summary.append((table, job.output_rows))
    finally:
        conn.close()

    print("== PODSUMOWANIE ==")
    for table, n in summary:
        print(f"  {table:<18} {n}")


if __name__ == "__main__":
    main()
