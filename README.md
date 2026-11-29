# dbtrope

Compose music with a dbt project. A piece is a YAML file, transformed into a score with SQL, synthesized sample by sample in DuckDB, and written to WAV and MIDI files, all by `dbt build`.

> Status: all nine milestones of the build plan are done. Pieces are written in note names, scale degrees or chords, arranged in sections and a form, with motifs that can be repeated, reversed, inverted and stretched, voices that improvise from a seed, and played on stored or inline instruments with harmonics, ADSR envelopes, velocity, stereo pan, delay and reverb.

## Quick start

Requires Python 3.10+. With [uv](https://docs.astral.sh/uv/) installed, `make install` uses the version in `.python-version` (3.12, as CI does) and downloads it if needed. Without uv it uses `python3`; pick another with `make install PYTHON=python3.12`.

```sh
make install   # create .venv and install dbt-duckdb
make build PIECE=nocturne            # check layer rules, then build and render one piece
make build PIECE=~/sketches/idea.yml # a piece file from anywhere
make build PIECE=all                 # every piece in music/pieces/
```

`make build PIECE=…` runs `dbt build --vars '{piece: …}'`; the var takes a piece name, a path to a `.yml` file, or `all`. It's required: `dbt build` and `dbt run` stop straight away without it, so a project with a hundred pieces never renders them all by accident. Each piece is written to `output/<piece>.wav`, and its score to `output/<piece>.mid` for a DAW or notation program. The `render_wav` and `render_midi` tables list what was written.

## Tutorial: your first piece

This walks from an empty piece to one that uses most of dbtrope, building after each step. Every key it uses is described under [Writing a piece](#writing-a-piece).

**1. A melody.** A piece is one YAML file in `music/pieces/`, and its file name is its name. Create `music/pieces/first_tune.yml`:

```yaml
description: My first piece.
tempo: 100
voices:
  - name: melody
    notes: [E4, D4, C4, D4, E4, E4, E4, r]
    beats: [q, q, q, q, q, q, h, w]
```

Run `make build PIECE=first_tune`, then play `output/first_tune.wav`. `make score PIECE=first_tune` lists what you wrote by bar and beat.

**2. A key and a bass line.** Write in scale degrees and chords so the key does the work. Add a `key` and two voices under `voices`:

```yaml
key: {root: G, scale: major}
voices:
  - name: melody
    degrees: [3, 2, 1, 2, 3, 3, 3, r]
    beats: [q, q, q, q, q, q, h, w]
  - name: chords
    octave: 3
    chords: [I, V, I, I]
    beats: [w]
    velocity: 60
```

Change `root` to `Eb` or `scale` to `dorian` and build again: the same numbers make a different tune. Each step builds the same way, with `make build PIECE=first_tune`.

**3. Instruments.** Give each voice a sound: `instrument: pluck` on the melody and `instrument: soft_pad` on the chords. Then give the pad some space by declaring a variant of it in the piece:

```yaml
instruments:
  pad: {use: soft_pad, effects: {reverb: {seconds: 2, mix: 0.3}}, pan: -0.3}
```

and use `instrument: pad` instead.

**4. Sections and a form.** Move the voices under a section, add a second section that plays the melody backwards over different chords, and choose the order. The melody becomes a motif so both sections can share it:

```yaml
motifs:
  tune: {degrees: [3, 2, 1, 2, 3, 3, 3, r], beats: [q, q, q, q, q, q, h, w]}
sections:
  a:
    voices:
      - {name: melody, instrument: pluck, motif: tune}
      - {name: chords, instrument: pad, octave: 3, chords: [I, V, I, I], beats: [w], velocity: 60}
  b:
    voices:
      - {name: melody, instrument: pluck, motif: tune, retrograde: true, invert: true}
      - {name: chords, instrument: pad, octave: 3, chords: [IV, I, V, V], beats: [w], velocity: 60}
form: [a, b, a]
```

A piece has either `voices` or `sections`, so delete the old `voices` list.

**5. Improvise.** Add a third section whose melody wanders through the motif's notes, and put it in the form:

```yaml
  c:
    voices:
      - {name: melody, instrument: glass, motif: tune, improv: {method: markov, length: 8}}
      - {name: chords, instrument: pad, octave: 3, chords: [vi, IV, V, I], beats: [w], velocity: 60}
form: [a, b, c, a]
seed: 1
```

Each build gives the same notes. Change `seed` for another take.

**6. Look around.** `make docs` opens dbt docs in your browser, with every model from `piece_files` to `render_wav` and its lineage; `pieces` and `piece_instruments` show your piece as the build read it. Open `output/first_tune.mid` in a DAW to hear it on other instruments.

## Writing a piece

The quickest start is a template:

```sh
make new-piece NAME=my_piece            # music/pieces/my_piece.yml
make new-instrument NAME=my_instrument  # music/instruments/my_instrument.yml
make new-effect NAME=my_effect          # music/effects/my_effect.yml
make build PIECE=my_piece               # writes output/my_piece.wav and .mid
```

The new piece uses every feature below, with a comment on each key, and renders as-is. The templates are in `music/templates/`.

### Examples

| Piece | Shows |
|---|---|
| `ditty` | note names, beats and velocities on two voices |
| `lullaby` | scale degrees, Roman-numeral chords, a stored instrument overridden and an inline one |
| `round_in_f` | a three-voice round built from sections of motifs, with panned delays |
| `variations` | a theme played backwards, upside down, twice as fast and twice as slow |
| `nocturne` | a markov-improvised melody, an inverted and an augmented theme, delay and reverb |

Each is a `.yml` in `music/pieces/`; after `make build PIECE=<piece>` (or `PIECE=all`), listen to `output/<piece>.wav`.

A piece is a YAML file in `music/pieces/`. The file's name is the piece's name, so `music/pieces/ditty.yml` renders to `output/ditty.wav`.

```yaml
# music/pieces/ditty.yml
description: A short tune in C major for two voices.
tempo: 112          # quarter-note beats per minute
meter: 4/4
voices:
  - name: lead
    notes: [C4, E4, G4, C5, B4, G4, A4, F4, E4, D4, C4, r]
    beats: [e, e, e, e, q, q, dotted_q, e, q, q, h, h]
  - name: bass
    notes: [C3, G2, F2, G2, C3]
    beats: [2, 2, 2, 2, 4]
```

- **notes**: note names in scientific pitch notation (`C4` is middle C), with `#` or `b` for sharps and flats (`F#3`, `Bb4`). `r` is a rest.
- **beats**: one length per note, as a number of beats or a name from `seeds/seed_duration_aliases.csv` (`w`, `h`, `q`, `e`, `s`, `dotted_q`, `triplet_e`, …). A shorter list repeats from its start; leaving it out makes every note one beat.
- Voices play at the same time; each voice's notes follow one another.

### Keys, degrees and chords

A voice can be written in scale degrees or chords instead of note names, relative to the piece's `key`:

```yaml
# music/pieces/lullaby.yml (excerpt)
tempo: 96
meter: 3/4
key: {root: D, scale: dorian}
voices:
  - name: melody
    octave: 4
    degrees: [5, 4, 3, 2, 1, 2, 3, 4, 5, 6, 6, 5, 4, 3, 2, 1]
    beats: [h, q, q, q, q, h, q, dotted_h, h, q, q, q, q, h, q, dotted_h]
  - name: chords
    octave: 3
    chords: [i, i, v, IV, i, IV, v7, i]
    beats: [dotted_h]
```

- **key**: `root` is a pitch name and `scale` a name from `seeds/seed_scales.csv` (`major`, `minor`, the modes, `harmonic_minor`, `major_pentatonic`, `minor_pentatonic`, `whole_tone`, `chromatic`). Defaults to C major.
- **degrees**: `1` is the key's root in the voice's `octave`. Numbers past the scale continue upward (`8` is `1` an octave up in a seven-note scale); `0` and below continue downward. Put `#` or `b` in front to raise or lower by a semitone (`b7`, `#4`).
- **chords**: Roman numerals `i` to `vii`, stacked in thirds within the scale, so the key decides each chord's quality (in D dorian `IV` is G major). Case is for the reader. A trailing `7` adds the seventh. Each chord becomes one row per chord tone.
- **octave**: where degree `1` and chord roots sit. Defaults to 4 (middle C's octave).
- **transpose**: semitones added to every pitch in the voice, for any kind of list.

A voice uses exactly one of `notes`, `degrees` and `chords`.

### Sections, motifs and form

Longer pieces are built from sections. Each section has its own `voices`, and `form` sets the order the sections play in:

```yaml
# excerpt
motifs:
  hook:
    notes: [C4, D4, E4, G4, E4, D4, C4, r]
    beats: [e, e, e, e, q, q, h, h]
sections:
  verse:
    voices:
      - {name: melody, motif: hook, repeat: 2}
      - {name: chords, octave: 3, chords: [I, vi, IV, V7], beats: [w]}
  bridge:
    voices:
      - {name: melody, motif: hook, retrograde: true, invert: true, augment: 0.5, repeat: 2}
      - {name: chords, octave: 3, chords: [IV, V], beats: [w]}
form: [verse, bridge, verse]
```

- **sections**: named groups of voices. A section lasts as long as its longest voice, and the next one starts when it ends. The build warns if a section doesn't fill whole bars of the `meter`. Voices with the same name in different sections are one voice in the score.
- **form**: the order the sections play in, repeats allowed. Leave it out to play each section once, in the order written.
- **motifs**: named phrases. A voice plays one with `motif: <name>`; the motif can hold any voice keys, and the voice's own keys win, so `{motif: hook, octave: 5}` or `{motif: hook, beats: [q]}` change one thing.
- **repeat**: play the voice's events this many times in a row.
- **retrograde**: play them last to first, each keeping its own length.
- **invert**: mirror every pitch around the voice's first written pitch, within the scale for degrees and chords and by semitones for note names.
- **augment**: multiply every length: `2` doubles them, `0.5` halves them.

Each transform is a key of its own, so the order they are written in doesn't matter. A piece written with top-level `voices` and no `sections`, like `ditty` and `lullaby`, is one section.

### Improvisation

A voice can improvise on its written pitches:

```yaml
# excerpt
seed: 7
voices:
  - name: walker
    degrees: [1, 2, 3, 1, 3, 5, 3, 2, 1]
    beats: [q, q, h]
    improv: {method: markov, length: 16}
  - name: shuffled
    notes: [C4, E4, G4, B4]
    improv: {method: permutation}
```

- **markov**: starts on the first written pitch, then steps each time to a pitch that followed the current one somewhere in the written line. A pitch that follows more often is chosen more often. If the walk reaches a pitch nothing followed, it starts again from the first pitch. `length` is the number of events; it defaults to the number written.
- **permutation**: plays the written pitches, rests included, in a shuffled order.
- Either way the voice keeps its written rhythm and velocities event by event, repeating them if the walk is longer. Improvisation happens before `repeat`, `retrograde`, `invert` and `augment`, so a repeated voice repeats the same improvisation.
- **seed**: the piece's `seed` (default 0), or `improv: {seed: …}` for one voice. Choices come from DuckDB's `hash()` of the seed, the piece, section and voice names and the step, so a rebuild always gives the same notes, and two voices with the same seed still improvise differently. Change the seed for another take.

### Instruments

An instrument is a set of harmonics and an envelope. Store one as a YAML file in `music/instruments/` to use it from any piece; the file's name is the instrument's name:

```yaml
# music/instruments/soft_pad.yml
description: A warm pad with a slow attack and a long release, for chords.
partials:
  ratios:     [1, 2, 3]                      # multiples of the note's frequency
  amplitudes: [0.5, 0.25, 0.12]              # each one's level
adsr: {a: 0.2, d: 0.1, s: 0.7, r: 0.4}       # seconds, seconds, level, seconds
range: [C2, C6]                              # optional
pan: 0                                       # -1 left to 1 right
```

The library has `sine` (the default for voices without an instrument), `pluck`, `glass` (an inharmonic bell with a little reverb), `reed` (odd harmonics only, written as rules), `soft_pad` and `warm_bass`.

A voice names its instrument with `instrument:`. The name is looked up in this order:

1. **Declared in the piece** under `instruments:`. With `use:`, it starts from that stored instrument and replaces only the keys given, down to single `adsr` values. Without `use:`, it is an inline instrument for that piece only.
2. **Stored** in `music/instruments/`, used as-is.
3. **Neither**: the build fails a test on `piece_instruments` whose failing row names the piece and the missing instrument.

```yaml
# music/pieces/lullaby.yml (excerpt)
instruments:
  soft: {use: soft_pad, pan: -0.3, adsr: {r: 0.8}}   # stored, two settings changed
  bell:                                              # inline, this piece only
    partials: {ratios: [1, 2.76, 5.4], amplitudes: [0.6, 0.3, 0.1]}
    adsr: {a: 0.005, d: 0.4, s: 0, r: 0.8}
    pan: 0.3
voices:
  - {name: melody, instrument: bell, …}
  - {name: chords, instrument: soft, velocity: 70, …}
  - {name: bass, instrument: warm_bass, velocity: 85, …}   # stored, not declared
```

- **partials**: two lists of the same length, paired by position. `ratios` holds each harmonic's frequency as a multiple of the note's, and `amplitudes` its level relative to the others. Levels are rescaled to sum to 1, so instruments are equally loud however many partials they have. Partials at or above half the sample rate are dropped. Lists of different lengths fail a test on `piece_instrument_partials`, and the older `[[ratio, amplitude], …]` pairs fail one on `piece_instruments`; both name the instrument. A piece can change one list and keep the other: `{use: pluck, partials: {amplitudes: [1, 0.2, 0.1, 0.05]}}`.
- **partials as rules**: either list can be written as a rule instead, as `music/instruments/reed.yml` does:

  ```yaml
  partials:
    ratios:     range(1, 16, 2)   # 1, 3, 5 … 15
    amplitudes: rolloff(1.5)      # each 1 / ratio^1.5
  ```

  | Generator | Writes | Length |
  |---|---|---|
  | `range(start, stop, step)` | `start`, `start + step`, … up to but not including `stop`, as in Python and DuckDB; `step` defaults to 1 | from its numbers |
  | `fibonacci(n)` | 1, 1, 2, 3, 5, … | `n`, or the other list's with `fibonacci()` |
  | `rolloff(k)` | 1 / ratio<sup>k</sup> for each ratio; amplitudes only | the ratios' |

  A generator can be followed by transforms, each after a `|`, as with a Jinja filter or a Unix pipe. They run left to right, up to four of them:

  ```yaml
  partials:
    ratios:     range(1, 9)
    amplitudes: fibonacci() | reverse | normalize   # 21, 13, 8 … 1, 1, then divided by 21
  ```

  | Transform | Does |
  |---|---|
  | `reverse` | reverses the list |
  | `normalize` | divides by the largest value, so the list peaks at 1 |
  | `reciprocal` | 1 / each value |

  Amplitudes are rescaled to sum to 1 anyway, so `normalize` changes how the numbers read, not how the instrument sounds.

  The classic waveforms are rules: a sawtooth is `range(1, 17)` with `rolloff(1)`, a square `range(1, 16, 2)` with `rolloff(1)`, a triangle `range(1, 16, 2)` with `rolloff(2)`. An unknown generator or transform, the wrong arguments or a rule that writes nothing fails the same test as lists of different lengths. Inside `{…}` on one line, quote a rule (`{ratios: "range(1, 16, 2)"}`), since YAML splits it at the commas otherwise. Generators and transforms are in `macros/list_generators.sql`; adding one takes a line or two there.
- **adsr**: attack, decay and release in seconds, sustain as a level from 0 to 1. The release starts when the note's written length ends, so notes ring on for `r` seconds.
- **range**: a note outside it makes the build warn but still plays.
- **velocity** (voice): 0 to 127, default 100. `velocities: [110, 80, 90, 80]` sets it note by note, repeating like `beats`.

#### Effects

An instrument's effects go under `effects:`, by name, stored or set in the piece like any other key:

```yaml
instruments:
  lead: {use: pluck, effects: {delay: {seconds: 0.375, feedback: 0.35, repeats: 3}}}
  hall: {use: soft_pad, effects: {reverb: {seconds: 1.8, mix: 0.3}}}
```

- **delay**: `repeats` echoes, `seconds` apart, each `feedback` times the level of the one before. Defaults: 0.25 s, 0.4, 3.
- **reverb**: 24 reflections spread over `seconds` and alternating between the channels, fading by 60 dB by the end; `mix` is their level against the dry sound. Defaults: 1.5 s, 0.25. It's a multi-tap delay rather than a feedback reverb (SQL can't easily feed a sample back into later ones), so it suits pads and sustained sounds better than short percussive ones, where the reflections can be heard separately.
- Writing an effect's name, even as `delay: {}`, turns it on with its defaults. A piece overrides a stored instrument's effects one value at a time, like `adsr`, and `effects: {delay: null}` turns one off. An unknown effect name fails the build.
- To share an effect between instruments, name it under the piece's own `effects:` and point to it with `use:`. Settings written next to `use:` apply on top:

  ```yaml
  effects:
    hall: {reverb: {seconds: 2.5, mix: 0.3}}
  instruments:
    pad: {use: soft_pad, effects: {reverb: {use: hall}}}
    bell: {use: glass, effects: {reverb: {use: hall, mix: 0.15}}}
  ```

  When the piece writes `use:`, the stored instrument's own settings for that effect are dropped, so `bell` gets hall's 2.5 s rather than glass's 1.2 s. The build fails if `use:` names an effect the piece doesn't define, or one of another kind, such as a named reverb under `delay:`. `round_in_f` shares one echo between its two voices this way.
- Effects used across pieces are stored in `music/effects/`, one per file, like instruments. The file's name is the name `use:` gives; a piece's own named effect wins over a stored one of the same name:

  ```yaml
  # music/effects/hall.yml
  description: A large hall's long, soft tail, for pads and slow melodies.
  reverb: {seconds: 2.5, mix: 0.3}
  ```

  `hall`, `room` (a short reverb) and `slapback` (one quick echo) are stored now; `nocturne` uses `hall` with its mix raised. `make new-effect NAME=…` starts a new one. `piece_instrument_effects` shows where each instrument's effects came from.
- Effect names such as `delay` and `reverb` are reserved: a named or stored effect can't take one, so `use: delay` never reads as the effect itself. Each effect's model declares its name, and `effect_registry` lists them with their models and descriptions, so there's no list to keep up.
- The piece lasts until the last echo or reflection fades.

Every build reads the whole instrument and effect libraries, so after changing a stored instrument or effect, rebuild the pieces that use it. `piece_instruments` shows which pieces use which instruments.

### How files get into the build

Pieces, instruments and effects are plain YAML files, not dbt models: there's nothing to register after adding, renaming or removing one. Three Python models in `base/files/` read them with PyYAML (which dbt already installs), because DuckDB has no YAML reader: `piece_files` reads the piece the `piece` var names, or every `.yml` in the `pieces_dir` var for `piece: all`, and `instrument_files` and `effect_files` read every `.yml` in the `instruments_dir` and `effects_dir` vars. Everything after that is SQL. dbt doesn't watch the files, so state-based selection such as `state:modified` won't notice an edited piece; build it by name instead.

## How a note becomes sound

1. In `base/files/`, `piece_files`, `instrument_files` and `effect_files` read the piece, instrument and effect files into JSON. `base/pieces/` flattens each piece into `pieces`, `piece_motifs`, `piece_sections`, `piece_form`, `piece_voices` and `piece_voice_events`, and resolves its instruments into `piece_instruments`, `piece_instrument_partials` and `piece_instrument_effects`, starting any effect with `use:` from the piece's named effects in `piece_effects` or the stored ones in `effect_files`.
2. In `intermediate/`, `int_events__improvised` replaces an improvising voice's pitches with its permutation or markov walk. `int_notes__pitched` turns note names, degrees and chords into MIDI numbers and frequencies, using `base/lookups/note_names` and `base/lookups/scale_semitones` and inverting where asked. `int_events__sequenced` applies repeats, retrograde and augmentation and places each event within its section. Each effect has its own model in `intermediate/effects/`: `int_taps__delayed` and `int_taps__reverberated` turn an instrument's delay and reverb settings into taps, delayed and scaled copies of its sound.
3. `core/` holds what the rest of the project reads. `sections` lays the sections out along the form. `score_notes` places each event in its section and holds the score: one row per sounding tone, with its instrument, `frequency_hz`, `velocity`, `start_seconds` and `duration_seconds`. `ensemble`, `instrument_partials` and `instrument_effect_taps` hold each piece's instruments with their ranges, harmonics and effects.
4. `note_partials` joins each tone to its instrument's harmonics, envelope and pan.
5. `instrument_samples` expands each partial to one row per sample with `unnest(range(…))`, evaluates `sin(2π·f·t)` under its ADSR envelope, pans it with equal-power gains and sums it by instrument and `sample_index`.
6. `mixed_samples` adds each instrument's delayed copies from `instrument_effect_taps` (the dry sound, delay echoes and reverb reflections) by shifting `sample_index`, sums everything, fills gaps with silence and normalises each piece.
7. `render_wav`, a dbt Python model, writes the samples as 16-bit stereo PCM with the standard library's `wave` module.

`render_midi`, another Python model, writes `score_notes` as a Standard MIDI File without third-party libraries: a tempo and time-signature track, then one named track and channel per voice (channel 10 is skipped, since General MIDI keeps it for drums). MIDI holds pitches, velocities and written lengths, so instruments, releases and effects are left to whatever plays it.

## Browsing

- `make docs` generates and serves dbt docs: every model with its description, columns, tests and lineage. The overview page explains where to look.
- `make score PIECE=<piece>` prints a built piece's notes by section, bar and beat, with chords spelled out (`analyses/score_listing.sql`).
- `make levels PIECE=<piece>` shows how loud each instrument is before its effects, and the mix after them, with a rough shape of each over time (`analyses/sound_levels.sql`).
- `score_notes` is the score as a table, for any query you like.

Each build replaces the core and render tables, so `make score` and `make levels` show the pieces the last build rendered: one piece, or every piece after `PIECE=all`. Both print through `scripts/show_analysis.py`, which reads `dbtrope.duckdb` read-only, so run them after a build rather than during one.

## Trying out a sound

`make audition` plays a short test phrase on one instrument, so you can hear an instrument or effect without writing a piece:

```sh
make audition INSTRUMENT=pluck                     # a stored instrument, with its own effects
make audition INSTRUMENT=glass EFFECT=none         # with its own effects turned off
make audition INSTRUMENT=glass EFFECT=hall         # a stored effect, replacing glass's own reverb
make audition INSTRUMENT=pluck EFFECT=slapback,room
make audition INSTRUMENT=~/sketches/bell.yml EFFECT=~/sketches/cave.yml   # files not stored yet
```

The phrase is `music/templates/audition.yml`: a held note, short notes, the same note from soft to loud, a scale, a chord and one note across five octaves, each followed by a rest long enough to hear the release and any echoes fade. `scripts/audition.py` copies it to `target/auditions/`, declaring the instrument from `INSTRUMENT` and `EFFECT`, and the copy is built like any other piece. Each audition is written to `output/audition_<instrument>_<effect>.wav`, so two can be compared by ear. Then the audition's levels are printed:

```
│ piece_id                     │ signal │ peak_db │ rms_db │ crest_db │ shape                                                        │
│ audition_pluck_slapback_room │ sound  │     0.8 │  -20.9 │     21.7 │ ▇▅▅▅▅▅    ▇▇▇       ▆▇▇█▇▅    ▇▇▇▇▇▇    █▆▆▆▆▆    ▇▇▇▇▇▇▅    │
│ audition_pluck_slapback_room │ mix    │    -1.0 │  -22.5 │     21.5 │ ▇▅▅▅▅▅    ▇▇▇▃      ▆▇▇█▇▅    ██▇█▇▅    █▆▆▆▆▆    ▇▇▇▇▇▇▅    │
```

The `sound` row is the instrument before its effects and `mix` is the file as written, so the difference between them is what the effects did: here the slapback's echoes after the short notes. `shape` is each signal's loudest sample in 60 slices of the piece, in 6 dB steps below its own peak, so quiet tails still show. `crest_db` is peak over RMS: reverb and sustain bring it down. Edit `music/templates/audition.yml` to change what every audition plays. Notes outside the instrument's range warn but play.

## Layout

```
music/
  pieces/              one .yml per composition
  instruments/         one .yml per stored instrument
  effects/             one .yml per stored effect
  templates/           commented starting points for a piece, an instrument and an effect, and the audition phrase
seeds/                 seed_<name>.csv: music theory reference tables
models/
  base/
    files/             the Python models that read music/*.yml into JSON, one row per file
    pieces/            each piece flattened into one table per part, with its instruments and effects resolved
    lookups/           theory tables from seeds, and the list of effects
  intermediate/        int_{topic}__{transformation}: the steps that build the score
    effects/           one model per effect, each declaring its name and returning the same columns
  core/                what render/ and analyses read: sections, the ensemble, the score
  render/              partials, mixed samples, effects, WAV and MIDI output
  */_<directory>.yml   one file documenting and testing every model in the directory
analyses/score_listing.sql  a piece's notes by bar and beat, for make score
analyses/sound_levels.sql   each instrument's and the mix's level and shape, for make levels and make audition
scripts/check_layers.py  enforces which layers may read which, model naming and where models are documented
scripts/new_from_template.py creates a piece or instrument file from its template
scripts/audition.py    writes the audition phrase on one instrument, for make audition
scripts/show_analysis.py prints a compiled analysis's results at full width
docs/sql_style.md      how SQL is written here
```

## Configuration

| Setting | Where | Default |
|---|---|---|
| DuckDB file | `DBTROPE_DUCKDB_PATH` env var | `dbtrope.duckdb` |
| Sample rate | `sample_rate` var | `22050` (use `44100` for final renders) |
| Output folder | `output_dir` var | `output` |
| Piece to render | `piece` var: a name, a path to a `.yml` file, or `all` | none: required by `dbt build` and `dbt run` |
| Piece folder | `pieces_dir` var | `music/pieces` |
| Instrument folder | `instruments_dir` var | `music/instruments` |
| Effect folder | `effects_dir` var | `music/effects` |

The vars' defaults are in `vars.yml`, which dbt 1.12 and later read in place of a `vars:` block in `dbt_project.yml`. Override them per run: `dbt build --vars '{piece: nocturne, sample_rate: 44100}'`.
