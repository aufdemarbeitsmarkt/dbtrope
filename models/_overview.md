{% docs __overview__ %}
# dbtrope

A dbt project that composes music. Each piece is a YAML file in `music/pieces/`;
`dbt build` reads it, turns it into a score with SQL,
synthesises it sample by sample in DuckDB and writes `output/<piece>.wav`
and `output/<piece>.mid`.

## Browsing the scores

- **Pieces** are rows of `pieces`: one per file the build read, with its
  description, tempo, key and the whole file as JSON in `score`.
  `piece_files` shows which files were read; the build renders what the
  piece var names (`--vars '{piece: nocturne}'`, or `all`).
- **Instruments** are rows of `instrument_files`, one per file in
  `music/instruments/`. `piece_instruments` shows which instruments each piece
  uses and how each was resolved.
- **Stored effects** are rows of `effect_files`, one per file in `music/effects/`.
  `piece_instrument_effects` shows each instrument's effects, and which
  named effect each started from.
- **The score** is `score_notes`: one row per sounding note,
  with its section, instrument, pitch, velocity and timing. To read a
  piece by bar and beat, run `make score PIECE=<piece>`.
- **Sections** as the form plays them, with their start times, are in
  `sections`.
- **The rendered files** are listed by `render_wav` and `render_midi`, and
  by the `rendered_pieces` exposure.

## Layers

| Layer | Holds |
|---|---|
| `base/` | In `files/`, the piece, instrument and effect YAML files read into JSON; in `pieces/`, each piece flattened into tables with its instruments and effects resolved; in `lookups/`, theory tables from seeds and the list of effects |
| `intermediate/` | The steps that build the score (improvisation, pitch and sequencing), and in `effects/`, one model per effect's taps |
| `core/` | What render and analyses read: sections, the ensemble and the score |
| `render/` | Partials, per-instrument samples, effects, the mix, WAV and MIDI |

The lineage graph runs left to right through these layers, from
the models in `base/files/` to `render_wav` and `render_midi`.
{% enddocs %}
