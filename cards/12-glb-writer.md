TASK: Write a Python 3 module that saves one skinned, textured mesh as a binary glTF 2.0 file (.glb), using only numpy, json, struct and the standard library.
FILE TO WRITE: tools/characters/glb.py

RULES:
- def write_glb(path, name, points, normals, tangents, uvs, faces, joints, weights, bones, images): returns None.
  points (N,3) float, normals (N,3) float, tangents (N,4) float, uvs (N,2) float, faces (M,3) int, joints (N,4) int, weights (N,4) float.
  bones: list of (bone_name, parent_index or -1, (x, y, z)) with the position in MODEL space. Parents always come before children. Exactly one bone has parent -1.
  images: dict with PNG bytes: "color", "orm", "normal" and optionally "glow".
- Everything goes in one binary buffer. Every bufferView starts at a multiple of 4 bytes. Little endian.
- Accessors: POSITION, NORMAL (VEC3 float32), TANGENT (VEC4 float32), TEXCOORD_0 (VEC2 float32), JOINTS_0 (VEC4 uint16, 5123), WEIGHTS_0 (VEC4 float32), indices (SCALAR uint32, 5125). POSITION must have "min" and "max" lists of plain floats. bufferView target 34962 for vertex data and 34963 for indices; no target for images and inverse bind matrices.
- Weights are normalised so that every row sums to 1.
- Nodes: first one node per bone, in the same order (node index = bone index), each with "name", "translation" = its position minus the position of its parent (its own position for the root bone), and "children" if it has any. No rotations. Then one node {"name": name, "mesh": 0, "skin": 0}. The scene has two root nodes: the root bone and the mesh node.
- Skin: "joints" = all bone indices, "skeleton" = root bone, "inverseBindMatrices" = accessor of MAT4 float32, column-major, each one a pure translation by minus the bone position in model space (so the last four floats of each matrix are -x, -y, -z, 1).
- Material: name = name, pbrMetallicRoughness with baseColorTexture (color), metallicRoughnessTexture (orm), metallicFactor 1.0, roughnessFactor 1.0; occlusionTexture (orm); normalTexture (normal); if "glow" is given, emissiveTexture (glow) and emissiveFactor [1,1,1]. doubleSided false.
- One sampler: magFilter 9729, minFilter 9987, wrapS 33071, wrapT 33071.
- File layout: 12-byte header (magic 0x46546C67, version 2, total length), JSON chunk (type 0x4E4F534A, padded with spaces to a multiple of 4), BIN chunk (type 0x004E4942, padded with zero bytes).
- No numpy types may reach json.dumps: convert to int and float.

MUST NOT: print, import anything except numpy, json, struct.
OUTPUT: the full file only.
