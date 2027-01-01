# Ground rules (any engine)

Ground types: `data/ground.json`. Tools: `data/tools.json`.

- **Allowed:** a tool can dig a ground type if the tool's `level` is at least the ground's `level`.
- **Time per dig** in seconds: 1.92 * ground `hardness` / tool `speed` * the larger of 0.35 and (radius / 1.5) squared.
- **Amount per dig:** 3 * (radius / 1.5) squared, rounded to a whole number, at least 1.
- **Sharing out:** a dig is checked at `total` points. `counts` says how many of them were each ground type; the rest were air. Each type gives amount * count / total, rounded, and types that round to 0 are left out. If everything rounds to 0 but something solid was hit, give 1 of the type with the highest count.
- **Filling** costs the same amount of the matching item (sand, dirt or stone) and leaves that type of ground.

Test cases: `ground_cases.json`

## Where ground types are
Beaches and sea floor are sand for 5 m. Elsewhere there is soil on top, dirt down to 5 m, then stone, with ore deposits in it (`nature.md`).
