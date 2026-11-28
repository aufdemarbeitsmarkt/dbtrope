PYTHON ?= python3
VENV   ?= .venv
BIN    := $(VENV)/bin
DBT    := $(BIN)/dbt
TARGET ?= dev
# where render_wav writes, as the output_dir var in dbt_project.yml sets it
OUTPUT_DIR := output

.PHONY: install parse check build test docs score levels audition require-instrument clean new-piece new-instrument new-effect

# uv, when installed, builds .venv on the Python in .python-version, downloading it if needed.
# Without uv, PYTHON must be 3.10 or newer: make install PYTHON=python3.12
UV := $(shell command -v uv 2>/dev/null)

install: $(VENV)/.installed

$(VENV)/.installed: pyproject.toml .python-version
ifdef UV
	$(UV) venv --clear $(VENV)
	$(UV) pip install --python $(BIN)/python -e .
else
	@$(PYTHON) -c 'import sys; sys.exit(sys.version_info < (3, 10) and "$(PYTHON) is Python " + sys.version.split()[0] + "; dbtrope needs 3.10 or newer. Install uv, or run make install PYTHON=python3.12")'
	$(PYTHON) -m venv $(VENV)
	$(BIN)/pip install --upgrade pip
	$(BIN)/pip install -e .
endif
	touch $@

# make build PIECE=nocturne (or PIECE=path/to/piece.yml) renders one piece, PIECE=all every piece in music/pieces/.
# dbt build stops without PIECE, so nothing renders every piece by accident (macros/require_piece.sql).
PIECE_VARS := $(if $(PIECE),--vars '{piece: $(PIECE)}')

parse: install
	$(DBT) parse --target $(TARGET)

check: parse
	$(BIN)/python scripts/check_layers.py target/manifest.json

build: check
	$(DBT) build --target $(TARGET) $(PIECE_VARS)

test: install
	$(DBT) test --target $(TARGET) $(PIECE_VARS)

# Browse every model and the piece and instrument tables, with lineage, at http://localhost:8080. Run make build first.
docs: install
	$(DBT) docs generate --target $(TARGET)
	$(DBT) docs serve --target $(TARGET)

# Compile an analysis, then print its results with every column at full width; dbt show cuts them to six columns
# of 20 characters. Reads the dev database, so not with TARGET=ci, whose database lasts only as long as one dbt command.
define show_analysis
	$(DBT) --quiet compile --select $(1) --target $(TARGET) $(2) > /dev/null
	$(BIN)/python scripts/show_analysis.py target/compiled/dbtrope/analyses/$(1).sql
endef

# make score PIECE=nocturne lists a built piece's notes by bar and beat; PIECE=all or no PIECE for every built piece.
score: install
	$(call show_analysis,score_listing,$(PIECE_VARS))

# make levels PIECE=nocturne shows each instrument's level before effects, the mix's after, and their shapes over time.
levels: install
	$(call show_analysis,sound_levels,$(PIECE_VARS))

# make audition INSTRUMENT=pluck EFFECT=hall plays the phrase in music/templates/audition.yml on one instrument,
# writes output/audition_pluck_hall.wav and shows its levels. INSTRUMENT and EFFECT can also be paths to .yml files
# that aren't stored yet; EFFECT=none turns off the instrument's own effects, and EFFECT=none,hall swaps them for hall.
audition: require-instrument check
	@piece=$$($(BIN)/python scripts/audition.py '$(INSTRUMENT)' '$(EFFECT)') && \
		$(DBT) --log-level warn build --target $(TARGET) --vars "{piece: $$piece}" && \
		$(DBT) --quiet compile --select sound_levels --target $(TARGET) --vars "{piece: $$piece}" > /dev/null && \
		$(BIN)/python scripts/show_analysis.py target/compiled/dbtrope/analyses/sound_levels.sql && \
		echo "Listen to $(OUTPUT_DIR)/$$(basename $$piece .yml).wav"

require-instrument:
	@test -n "$(INSTRUMENT)" || { echo 'Set INSTRUMENT, as in: make audition INSTRUMENT=pluck EFFECT=hall' >&2; exit 1; }

# make new-piece NAME=my_piece, make new-instrument NAME=my_instrument, make new-effect NAME=my_effect
new-piece: install
	$(BIN)/python scripts/new_from_template.py piece $(NAME)

new-instrument: install
	$(BIN)/python scripts/new_from_template.py instrument $(NAME)

new-effect: install
	$(BIN)/python scripts/new_from_template.py effect $(NAME)

clean:
	$(DBT) clean
	rm -f *.duckdb *.duckdb.wal output/*.wav output/*.mid
