"""Print a compiled analysis's results from the local DuckDB file, every column at full width.

    python scripts/show_analysis.py target/compiled/dbtrope/analyses/score_listing.sql

`make score`, `make levels` and `make audition` compile an analysis with dbt,
then call this, because `dbt show` prints at most six columns and cuts each
value to 20 characters. It opens the database read-only, so it can't run
while a build is writing to it, and it can't show TARGET=ci results, whose
database lives only as long as the dbt command.
"""

import os
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent
# as profiles.yml sets it for the dev target
DATABASE_PATH = Path(os.environ.get("DBTROPE_DUCKDB_PATH", ROOT / "dbtrope.duckdb"))
MAX_ROWS = 1000


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__.strip(), file=sys.stderr)
        return 1
    if not DATABASE_PATH.is_file():
        print(f"{DATABASE_PATH} doesn't exist yet: run make build first", file=sys.stderr)
        return 1

    query = Path(argv[1]).read_text()
    with duckdb.connect(str(DATABASE_PATH), read_only=True) as connection:
        result = connection.sql(query)
        [(row_count,)] = result.count("*").fetchall()
        if row_count == 0:
            print("no rows: build the piece first, or check the PIECE name")
            return 0
        result.show(max_width=100_000, max_rows=MAX_ROWS, max_col_width=100_000)
        if row_count > MAX_ROWS:
            print(f"showing {MAX_ROWS} of {row_count} rows")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
