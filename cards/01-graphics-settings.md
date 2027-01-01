TASK: Write a Godot 4.7 typed GDScript file that loads graphics presets from JSON, checks them, and applies one.
FILE TO WRITE: settings/graphics_settings.gd

CONTEXT: the JSON file is a dictionary of preset name -> preset. Example preset:
{"render_scale": 0.75, "view_distance": 384, "lod_distance": 32.0, "shadows": false, "shadow_distance": 0.0, "msaa": 0, "fog": true}
JSON.parse_string returns every number as float.

RULES:
- First lines: `class_name GraphicsSettings` then `extends RefCounted`
- static func load_presets(path: String) -> Dictionary
  Use FileAccess.get_file_as_string and JSON.parse_string. If the result is not a Dictionary, call push_error and return {}.
- static func problems(preset: Dictionary) -> PackedStringArray
  Return one message per problem, empty if fine. Every one of the 7 keys must exist. render_scale must be 0.25 to 2.0. view_distance must be 64 to 4096. lod_distance must be 16 to 128. shadow_distance must be 0 to 1000. msaa must be 0, 2, 4 or 8. A missing key gives only the "missing" message for that key. Values may be int or float.
- static func apply(preset: Dictionary, viewport: Viewport, sun: DirectionalLight3D, env: Environment, terrain: Object) -> bool
  If problems() is not empty, push_error and return false without changing anything.
  viewport.scaling_3d_scale = render_scale
  viewport.msaa_3d = Viewport.MSAA_DISABLED / MSAA_2X / MSAA_4X / MSAA_8X for 0 / 2 / 4 / 8
  sun.shadow_enabled = shadows; when shadows is true also sun.directional_shadow_max_distance = shadow_distance
  env.fog_enabled = fog
  terrain.set("view_distance", int) and terrain.set("lod_distance", float)
  viewport, sun, env and terrain may each be null; skip the null ones.
  Return true.
- Use explicit types for every variable. Never use := on a value read from a Dictionary.

MUST NOT: print anything, use nodes, use autoloads, add other functions than small private helpers starting with _.
OUTPUT: the full file only.
