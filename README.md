# Projekt Inżynieria Danych: baza klientów

Pipeline Neon (PostgreSQL) -> GitHub Actions -> BigQuery (landing) -> dbt Cloud (SCD1, SCD2, SCD2 z datami).

## Zawartość repozytorium

| Ścieżka | Do czego służy | Punkt projektu |
|---|---|---|
| `sql/01_create_and_seed.sql` | Utworzenie bazy źródłowej i danych początkowych w Neon | 3 |
| `sql/02_trigger_updated_at.sql` | Trigger aktualizujący `updated_at` | (*) |
| `sql/03_cdc_test_scenarios.sql` | Polecenia do testów dodania i zmiany rekordu | 4 |
| `extract_load.py` | Ładowanie Neon -> BigQuery, tryby `incremental` i `full_refresh`, tabele po kolei wg PK-FK | 4, 5 |
| `.github/workflows/load.yml` | Workflow GitHub Actions uruchamiający skrypt | 4, 5 |
| `dbt_project.yml`, `models/staging/_sources.yml` | Projekt dbt i źródło danych (landing) | 6 |
| `models/transform/trf_*_scd1.sql` | SCD1: ostatnia wersja rekordu (widok) | 6 |
| `models/transform/trf_*_scd2.sql` | SCD2: wersje z `valid_from`, `valid_to`, `is_active` (tabela) | 7 |
| `models/transform/trf_*_scd2_uf.sql` | SCD2 rozszerzony o zakres dat (widok) | 8 |
| `models/transform/_schema.yml` | Testy dbt: unique, not_null, relationships, accepted_values | 11 |

Kolejność ładowania: `customer_segments` -> `customers` -> `addresses` i `orders`.

## Uruchomienie krok po kroku

1. **Neon:** w SQL Editorze uruchom po kolei `sql/01_create_and_seed.sql` i `sql/02_trigger_updated_at.sql`.
2. **Sekrety na GitHubie** (Settings -> Secrets and variables -> Actions -> New repository secret):
   - `GCP_SA_KEY` - cała zawartość pliku JSON z kluczem konta usługi (role: BigQuery Data Editor, BigQuery Job User),
   - `NEON_CONNECTION_STRING` - connection string z Neon (z `?sslmode=require` na końcu).
3. **Pełne odświeżenie:** zakładka Actions -> "Load data from Neon to BigQuery" -> Run workflow -> `full_refresh`.
   Dane pojawią się w BigQuery w datasecie `landing` (workflow sam go utworzy w lokalizacji `EU`).
4. **Test dodania i zmiany rekordu:** wykonaj polecenia z `sql/03_cdc_test_scenarios.sql` w Neon,
   potem Run workflow -> `incremental`. W logach mają być tylko nowe lub zmienione wiersze.
5. **dbt Cloud:** podłącz BigQuery i to repozytorium (patrz instrukcja prowadzącego), w Develop uruchom `dbt run`, potem `dbt test`.

## Uwagi

- Lokalizacja (`BQ_LOCATION: EU` w `load.yml`) musi być taka sama jak lokalizacja w połączeniu dbt.
- Jeśli dataset nazwiesz inaczej niż `landing`, zmień `BQ_DATASET` w `load.yml` oraz `schema` w `models/staging/_sources.yml`.
- Znaczniki `_loaded_at` i `_load_mode` w tabelach landing mówią, kiedy i jak załadowano wiersz.
- Pełne odświeżenie czyści historię wersji w landing. Zachowuje ją tylko ładowanie inkrementacyjne.
- Jeśli dbt zgłosi ostrzeżenia o składni testów, argumenty testów (`values`, `to`, `field`) można ująć pod kluczem `arguments:`.
- Klucza JSON i connection stringa nigdy nie zapisuj w repozytorium.
