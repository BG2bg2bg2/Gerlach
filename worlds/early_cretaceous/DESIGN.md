# World 1: Time of Deinonychus

*Owner: James. Time: about 115-108 million years ago. The plan for the whole game is in `docs/DESIGN.md`; this file only says what is special here.*

Items marked **(proposed)** are Claude's suggestions. Everything else is James's decision.

## Where players begin

A beach, nearly naked, with a scanner and a drill. This is the first world anyone sees, so it teaches the game.

## Animals

- **Deinonychus** hunts players from the start. Health 160. Drops meat, hide and claws. Runs faster than you walk, slower than you run.
- 10 dinosaurs in total, James is choosing them: see `DINOSAURS.md`.

### What each tame can do

James chose one ability for each, 1 January 2027. Rules: `spec/abilities.md`.

| Animal | Ability |
|---|---|
| Deinonychus | Boss flanker: waits behind a boss and bites after each missed attack |
| Tenontosaurus | Taunt: everything attacks it first, it runs in circles and its tail wears them down |
| Suchomimus | Claw hold: pins an enemy for a few seconds, bosses are only slowed |
| Borealopelta | Reflect: half of the damage it takes goes back to the attacker |
| Sauroposeidon | Moving camp: rest beside it, and wake up there when you die |
| Ouranosaurus | Climate sail: nobody near it freezes or overheats |

## Vehicles

No tech tree for vehicles in this world. Every vehicle stays locked until the boss that gives it is defeated (James, 1 January 2027).

## The boss: Suchomimus

- Lives at the center of the Earth. Players find the cave, follow it down and fight it there.
- It fights on an island in an underground sea, because the real animal hunted in shallow water. It wades, players swim.
- Five attacks with a warning pose each, three stages, and a moment of weakness after a charge that misses: `spec/boss.md`.
- Black skin with glowing fissures, the "ember" design. James chose it from four.
- (proposed) It drops one huge thumb claw, which has no use yet.
- (proposed) It returns 20 minutes after it was beaten.
- Beating it opens the spaceship, which goes back to the first dinosaurs (world 2).

## Smaller bosses on the way

This world has three smaller bosses. James chose them on 1 January 2027 from five real animals of this time. They give what players need to survive the way down, and each one opens the way to the next. Science and sources: `DINOSAURS.md`.

| Order | Boss | Lair | Fight | Unlocks |
|---|---|---|---|---|
| 1st | **Borealopelta**, armored plant-eater | A burned forest growing back, near the coast | Stone tools bounce off its armor. It swings its big shoulder spines at players beside it; hit it from behind when it turns | Metal tools and stronger bases. It drops armor plates |
| 2nd | **Sarcosuchus**, giant crocodile relative | A wide muddy river with sandbars, at the crossing players need | It waits in the water and lunges at players who cross; they fight from the sandbars. No death roll | Engines and the first vehicle, a motor boat. The river is safe afterwards |
| 3rd | **Tropeognathus**, giant flying reptile (a pterosaur, not a dinosaur) | A storm-beaten sea cliff where lightning strikes | It dives after a warning screech; players dodge on narrow ledges and hit it when it lands | Electricity, caught from the lightning tower it nests on |

(proposed) The Borealopelta boss sends back half of the damage it takes, like a tamed one, so players learn to hit it from behind while it turns.

(proposed) The fight details follow `spec/boss.md`: a warning pose and sound for every attack, and an opening after a miss. Each lair may need its own arena rules, decided when we build it.

Not chosen, kept for later: Kronosaurus (sea giant) and Sauroposeidon (giant long-neck).

## Look

Style B, vivid sci-fi. James called the colors perfect in version 12: do not change them.
