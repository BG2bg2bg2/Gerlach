# Throwing (any engine)

- An item with `throw` in `data/weapons.json` can be thrown. Hold the button to pull back; power goes from 0.4 to 1 in 0.6 s. Letting go within 0.15 s cancels.
- Speed is 30 m/s times power, and it falls at 9.8 m/s². The server flies it in steps of 1/60 s; other computers only show it.
- It stops at the first creature, tree or ground it touches. A creature takes `throw` damage times power.
- It then lies there as a dropped item that anyone can pick up. In water it floats. Dropped items are saved.
