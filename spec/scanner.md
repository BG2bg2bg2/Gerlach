# Resource scanner (any engine)

- Every player has one from the start. It never goes into a bag: it is gone while dead, and given back on waking up. Items marked `kit` in `data/items.json` all work like this.
- **Choosing:** holding R with the scanner in hand opens a wheel with "All ore" and every ore in `data/ores.json`. Moving the mouse or scrolling picks one, letting go of R confirms. The camera does not turn meanwhile.
- **Scanning** looks at a ball of `scan` metres (200) around the player, on a grid of 4 m. Touching points (also diagonally) of the same ore are one deposit.
- For one ore it marks the 6 closest deposits and the 4 biggest others. For all ore it marks the 2 closest of each.
- A mark sits in the middle of a deposit, or on the closest side of a big one (150 grid points or more), and only where the ore really is still there. It shows the distance and how far up or down it is, for 60 s.
- A mark disappears when the ore at that spot is dug out. Only the player who scans sees the marks.
- The search must not slow the game down, so it runs beside it.
