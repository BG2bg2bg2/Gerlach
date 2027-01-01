# Scenes (any engine)

Big moments are short scenes with a movie camera (James, 1 January 2027: always a movie camera, never through the player's eyes).

1. **Made in the game.** A scene shows the real place, the real players and the real animals as they are at that moment. Nothing is a recorded film.
2. **Short:** 5 to 15 seconds.
3. **For everybody there.** The server starts a scene for all living players within 250 m of its main actor. Whoever arrives later does not see it.
4. **Nobody can be hurt** within 250 m of the main actor while a scene plays: no player, no tame, and not the actor. Hunger, thirst, cold and water wait too. The actor does nothing else and stays where it is.
5. **While watching:** black bars at the top and bottom, no game display, and no controls except skipping and the menu. What a player was holding or pulling back is let go without being used.
6. **Skipping:** Space. Alone it ends at once. Together it takes the votes of more than half of those who watch: 2 of 2, 2 of 3, 3 of 4. Everybody has one vote and sees the count. When someone stops watching, their vote is gone and the number needed is worked out again.
7. **The end:** the camera glides from behind the player's shoulder into the player's own view, turned toward the main actor.
8. **Nobody gets stuck.** The server and each computer have their own time limit. A player stops watching at once who dies, goes far away, loses the connection or opens the menu; the others go on. The scene stops for everybody when the actor disappears, dies, falls asleep or gets an owner, or when nobody watches any more.
9. Scenes can be switched off for automatic tests. Everything then happens as if the scene had just ended.

## The boss wakes

7.7 seconds, the first time a boss wakes after it appeared. Not again when it falls asleep or goes back to its place.

| Seconds | What |
|---|---|
| 0 to 2.3 | Dark, still water, low over the surface. Something comes up: a back, then eyes and a snout |
| 2.3 to 4.4 | From the side: it rises out of the water |
| 4.4 to 6.8 | From the front, low: it calls |
| 6.8 to 7.7 | Back to the player |

Then the fight begins with its usual warning, see `boss.md`. In deep water the boss stands a little higher during the scene, so that more of it can be seen.

`tests/scene_test.gd` checks these rules, `tools/net_scene_test.sh` checks them between two computers.
