# Items in hand and crafting (any engine)

- Everyone has a hotbar of 8 slots. A slot remembers an item name; it only counts as **held** while the player owns at least one.
- **Digging** uses the held tool (`data/tools.json`). Holding anything else, or nothing, digs with `hands`.
- **Filling** uses the held material (sand, dirt or stone). Holding something else uses whichever of the three the player has most of.
- **Attacking** uses the held weapon (`data/weapons.json`), or `hands`.
- **Recipes:** `data/recipes.json`. The server checks and takes the ingredients, then gives `makes` of the item.
- Crafting is refused as `unknown`, `missing` (not enough ingredients) or `full` (the stack limit would be passed), checked in that order.

Test cases: `crafting_cases.json`
