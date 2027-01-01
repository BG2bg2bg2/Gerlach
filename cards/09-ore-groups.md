TASK: Write a Godot 4.7 typed GDScript file that groups neighbouring grid points. Pure code, no nodes.
FILE TO WRITE: core/ore_groups.gd

RULES:
- First lines: `class_name OreGroups` then `extends RefCounted`
- static func group(points: Dictionary) -> Array
  points maps Vector3i -> String (ore name). Return an Array of Dictionaries {"ore": String, "points": Array}, one per group. "points" holds Vector3i.
  Two points are in the same group when they have the same ore name and touch, including diagonally (each of x, y, z differs by at most 1), directly or through other points of that group.
  Use an explicit stack (no recursion) and a Dictionary of points already visited.
- static func center_point(points: Array) -> Vector3i
  The point of the group that is closest to the average of all its points.
- Never change the dictionary passed in.
- Use explicit types. Never use := on a value read from a Dictionary or Array.

MUST NOT: print, load files, use nodes or signals.
OUTPUT: the full file only.
