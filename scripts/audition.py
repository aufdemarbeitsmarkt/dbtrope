"""Write a test piece that plays music/templates/audition.yml on one instrument, for `make audition`.

    python scripts/audition.py INSTRUMENT [EFFECTS]

INSTRUMENT is a stored instrument's name, such as pluck, or a path to an
instrument .yml file that isn't stored yet. EFFECTS is optional and
comma-separated, each one of:

    none            turn off the instrument's own effects
    hall            a stored effect in music/effects/
    path/to/x.yml   an effect file that isn't stored yet
    reverb          an effect by its own name, with its default settings

An effect of a kind the instrument already has replaces it, so
`none,hall` and `hall` differ only for an instrument with a delay as well.

The piece is written to target/auditions/audition_<instrument>[_<effect>…].yml,
and its path printed for make to build. The script only fills in the
template's instrument; what the instrument and effects do is worked out in
SQL like any other piece's.
"""

import re
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "music" / "templates" / "audition.yml"
INSTRUMENTS_DIR = ROOT / "music" / "instruments"
EFFECTS_DIR = ROOT / "music" / "effects"
AUDITIONS_DIR = ROOT / "target" / "auditions"
# the instrument the template's voices play
INSTRUMENT_NAME = "sound"


class AuditionError(Exception):
    pass


def read_yaml(path: Path) -> dict:
    if not path.is_file():
        raise AuditionError(f"{path} doesn't exist")
    data = yaml.safe_load(path.read_text()) or {}
    if not isinstance(data, dict):
        raise AuditionError(f"{path}: expected keys such as partials or reverb, not a {type(data).__name__}")
    data.pop("description", None)
    return data


def is_file_argument(argument: str) -> bool:
    return argument.endswith((".yml", ".yaml"))


def stored_names(directory: Path) -> str:
    return ", ".join(sorted(path.stem for path in directory.glob("*.yml")))


def instrument_declaration(argument: str) -> tuple[str, dict, bool]:
    """The instrument as the piece declares it, the name it's known by, and whether it's stored."""
    if is_file_argument(argument):
        path = Path(argument).expanduser()
        return path.stem, read_yaml(path), False
    if not (INSTRUMENTS_DIR / f"{argument}.yml").is_file():
        raise AuditionError(
            f"no stored instrument {argument!r} (stored: {stored_names(INSTRUMENTS_DIR)}); "
            "or give a path to an instrument .yml file"
        )
    return argument, {"use": argument}, True


def effect_settings(argument: str) -> tuple[str, dict]:
    """One effect as an instrument lists it: its kind (delay, reverb) and settings."""
    if is_file_argument(argument):
        effect = read_yaml(Path(argument).expanduser())
        if len(effect) != 1:
            raise AuditionError(f"{argument}: an effect file holds one effect, such as reverb: {{seconds: 1.5}}")
        [(kind, settings)] = effect.items()
        return kind, settings or {}
    stored_path = EFFECTS_DIR / f"{argument}.yml"
    if stored_path.is_file():
        kinds = list(read_yaml(stored_path))
        if len(kinds) != 1:
            raise AuditionError(f"{stored_path}: a stored effect holds one effect, such as reverb: {{seconds: 1.5}}")
        return kinds[0], {"use": argument}
    # otherwise an effect's own name, such as reverb; the build fails if no effect has it
    return argument, {}


def audition_piece(instrument_argument: str, effect_arguments: list[str]) -> tuple[str, dict]:
    instrument_name, declaration, is_stored = instrument_declaration(instrument_argument)
    effects = dict(declaration.get("effects") or {})
    for argument in effect_arguments:
        if argument == "none":
            if is_stored:
                # a piece turns off a stored instrument's effect by setting it to null
                own_effects = read_yaml(INSTRUMENTS_DIR / f"{instrument_name}.yml").get("effects") or {}
                effects = {kind: None for kind in own_effects}
            else:
                effects = {}
        else:
            kind, settings = effect_settings(argument)
            effects[kind] = settings
    if effects:
        declaration["effects"] = effects
    else:
        declaration.pop("effects", None)

    name_parts = [instrument_name] + [Path(argument).stem for argument in effect_arguments]
    name = re.sub(r"[^a-z0-9_]+", "_", "_".join(["audition"] + name_parts).lower())

    piece = yaml.safe_load(TEMPLATE.read_text())
    piece["description"] = f"The audition phrase on {' with '.join(name_parts)}."
    piece["instruments"] = {INSTRUMENT_NAME: declaration}
    return name, piece


def main(argv: list[str]) -> int:
    if len(argv) not in (2, 3) or not argv[1]:
        print(__doc__.strip(), file=sys.stderr)
        return 1
    effect_arguments = [argument.strip() for argument in (argv[2] if len(argv) == 3 else "").split(",") if argument.strip()]
    try:
        name, piece = audition_piece(argv[1], effect_arguments)
    except AuditionError as error:
        print(error, file=sys.stderr)
        return 1

    AUDITIONS_DIR.mkdir(parents=True, exist_ok=True)
    path = AUDITIONS_DIR / f"{name}.yml"
    path.write_text(yaml.safe_dump(piece, sort_keys=False))
    print(path.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
