TASK: Write a Godot 4.7 typed GDScript file with crafting rules. Pure rules, no nodes.
FILE TO WRITE: core/craft_rules.gd

CONTEXT:
own is a Dictionary item name -> count, for example {"wood": 3, "stone": 2}.
recipes: {"spear": {"makes": 1, "needs": {"wood": 3, "stone": 2}}}
items: {"spear": {"name": "Stone spear", "stack": 1}}
Numbers may be int or float.

CODE RULES:
- First lines: `class_name CraftRules` then `extends RefCounted`
- static func check(own: Dictionary, recipe: String, recipes: Dictionary, items: Dictionary) -> String
  Return "unknown" if recipes has no such recipe. Then "missing" if any ingredient count is too low. Then "full" if own count of the made item plus makes is more than its stack. Otherwise "ok".
- static func craft(own: Dictionary, recipe: String, recipes: Dictionary) -> Dictionary
  Return a changed copy (own.duplicate()). Take the ingredients, erase items that reach 0, add makes of the recipe's item. Counts are int. Never change the dictionary passed in. The caller has already used check().
- Read every Dictionary value as `var x: int = int(d["key"])` or int(d.get("key", 0)). Never use := on a value read from a Dictionary.

MUST NOT: print, load files, use nodes or signals.
OUTPUT: the full file only.
