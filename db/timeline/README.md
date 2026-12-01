# Codex timeline content

The Codex timeline (Encarta-style, in the Codex window's "Historical Events") is authored here in
YAML and loaded into the `timeline_eras` / `timeline_entries` tables.

- `eras.yml`: the coloured bands (one list).
- `entries/*.yml`: the events, one file per century (`2500s.yml` holds SC 2500-2599).
- Years are Star Citizen years: real year + 930 (real 2026 = SC 2956). No "AD"/"SC" prefix is shown.

Load or update it (safe to run again; rows are matched by `slug`):

```
bin/rails codex:timeline:import            # create/update eras and entries
PRUNE=1 bin/rails codex:timeline:import    # also delete entries removed from the YAML
```

The import runs in one transaction. An unknown era, an unknown key, a duplicate slug or a missing
icon file stops it with a message and changes nothing.

## Icons

Each entry may name an icon, and each era may name a fallback icon for its entries:

```yaml
- slug: 2546-ivar-messer-imperator
  title: Ivar Messer becomes Imperator
  year: 2546
  era: messer-era
  icon: ivar-messer.png
```

- Put the image in `app/assets/images/codex/timeline/` and commit it with the YAML, so it ships
  with the code through the asset pipeline. The import refuses names whose file is missing.
- Use a plain file name (no `..` or leading `/`); allowed types are png, gif, jpg/jpeg, svg, webp.
- Icons show at 56x56 px with a thin dark border; square art about 112x112 px looks sharp on
  high-DPI screens.
- What is shown, in order: the entry's own icon, its era's icon, then `placeholder.png`
  (an open codex under a star; source `placeholder.svg`, with `placeholder@2x.png`).
- A minor entry (`importance: 0` or omitted) with no icon of its own or from its era is drawn as a
  small red tick instead of the placeholder.
