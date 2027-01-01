TASK: Write a Godot 4.7 typed GDScript file with the digging rules below. Pure rules, no nodes.
FILE TO WRITE: core/ground_rules.gd

RULES TEXT:
- **Allowed:** a tool can dig a ground type if the tool's `level` is at least the ground's `level`.
- **Time per dig** in seconds: 1.92 * ground `hardness` / tool `speed` * the larger of 0.35 and (radius / 1.5) squared.
- **Amount per dig:** 3 * (radius / 1.5) squared, rounded to a whole number, at least 1.
- **Best tool:** out of the tools owned, plus `hands` (always owned), the allowed one with the shortest time. On a tie, the first one checked, and hands are checked first. If none is allowed, `hands`.
- **Sharing out:** a dig is checked at `total` points. `counts` says how many of them were each ground type; the rest were air. Each type gives amount * count / total, rounded, and types that round to 0 are left out. If everything rounds to 0 but something solid was hit, give 1 of the type with the highest count.

CONTEXT: a tool looks like {"level": 1, "speed": 1.8, "reach": 6.5, "max_radius": 2.0}. A ground looks like {"index": 3, "hardness": 2.5, "level": 0, "gives": "stone"}. Numbers may be int or float.

CODE RULES:
- First lines: `class_name GroundRules` then `extends RefCounted`
- static func allowed(tool: Dictionary, ground: Dictionary) -> bool
- static func dig_seconds(tool: Dictionary, ground: Dictionary, radius: float) -> float
- static func amount(radius: float) -> int      (use roundi)
- static func best_tool(owned: Array, tools: Dictionary, ground: Dictionary) -> String
  owned is an Array of tool names. Skip names that are not in tools. Compare times at radius 1.5. Replace the best only when the new time is strictly shorter.
- static func share_out(total_amount: int, counts: Dictionary, total: int) -> Dictionary
  counts is ground name -> int. Return ground name -> int. Divide as floats: float(total_amount) * float(count) / float(total). Empty counts or total <= 0 gives {}.
- Read every Dictionary value as `var x: float = float(d["key"])`. Never use := on a value read from a Dictionary.

MUST NOT: print, load files, use nodes or signals.
OUTPUT: the full file only.
