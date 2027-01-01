"""Save one skinned, textured mesh as a binary glTF 2.0 file (.glb).

Only numpy, json and struct are used.  Everything (vertex data, indices,
embedded PNG images and inverse bind matrices) lives in a single binary
buffer whose every bufferView starts on a 4 byte boundary.
"""

import json
import struct

import numpy as np

# glTF component types
_COMPONENT_FLOAT = 5126
_COMPONENT_UNSIGNED_SHORT = 5123
_COMPONENT_UNSIGNED_INT = 5125

# glTF buffer view targets
_TARGET_ARRAY_BUFFER = 34962
_TARGET_ELEMENT_ARRAY_BUFFER = 34963

# glTF binary container constants
_GLB_MAGIC = 0x46546C67
_GLB_VERSION = 2
_CHUNK_JSON = 0x4E4F534A
_CHUNK_BIN = 0x004E4942

_IMAGE_KEYS = ("color", "orm", "normal", "glow", "feather")


class _BinaryBuffer(object):
    """Accumulates bytes and keeps every appended block 4 byte aligned."""

    def __init__(self):
        self._blocks = []
        self._length = 0

    def add(self, data):
        """Append ``data`` and return its byte offset inside the buffer."""
        padding = (-self._length) % 4
        if padding:
            self._blocks.append(b"\x00" * padding)
            self._length += padding
        offset = self._length
        self._blocks.append(data)
        self._length += len(data)
        return offset

    def finish(self):
        padding = (-self._length) % 4
        if padding:
            self._blocks.append(b"\x00" * padding)
            self._length += padding
        return b"".join(self._blocks)

    @property
    def length(self):
        return self._length


def _add_view(buffer, views, data, target=None):
    """Register ``data`` as a bufferView and return its index."""
    data = data if isinstance(data, bytes) else data.tobytes()
    offset = buffer.add(data)
    view = {
        "buffer": 0,
        "byteOffset": int(offset),
        "byteLength": int(len(data)),
    }
    if target is not None:
        view["target"] = int(target)
    views.append(view)
    return len(views) - 1


def _add_accessor(accessors, view_index, component_type, type_name, count,
                  minimum=None, maximum=None):
    """Register an accessor and return its index."""
    accessor = {
        "bufferView": int(view_index),
        "componentType": int(component_type),
        "count": int(count),
        "type": type_name,
    }
    if minimum is not None:
        accessor["min"] = minimum
    if maximum is not None:
        accessor["max"] = maximum
    accessors.append(accessor)
    return len(accessors) - 1


def _normalise_weights(weights):
    """Return a copy of ``weights`` whose rows each sum to exactly one."""
    weights = np.array(weights, dtype=np.float32).reshape(-1, 4)
    totals = weights.sum(axis=1)
    empty = totals == 0.0
    if np.any(empty):
        weights[empty] = 0.0
        weights[empty, 0] = 1.0
        totals = weights.sum(axis=1)
    return np.ascontiguousarray(weights / totals[:, None], dtype=np.float32)


def _inverse_bind_matrices(bones):
    """Column major MAT4 array of pure translations by minus bone position."""
    count = len(bones)
    matrices = np.zeros((count, 16), dtype=np.float32)
    for index in range(count):
        position = bones[index][2]
        matrices[index, 0] = 1.0
        matrices[index, 5] = 1.0
        matrices[index, 10] = 1.0
        matrices[index, 15] = 1.0
        matrices[index, 12] = -float(position[0])
        matrices[index, 13] = -float(position[1])
        matrices[index, 14] = -float(position[2])
    return np.ascontiguousarray(matrices, dtype=np.float32)


def write_glb(path, name, points, normals, tangents, uvs, faces, joints,
              weights, bones, images, feathers=None):
    """Write the skinned, textured mesh described by the arguments to ``path``."""
    points = np.ascontiguousarray(np.asarray(points, dtype=np.float32).reshape(-1, 3))
    normals = np.ascontiguousarray(np.asarray(normals, dtype=np.float32).reshape(-1, 3))
    tangents = np.ascontiguousarray(np.asarray(tangents, dtype=np.float32).reshape(-1, 4))
    uvs = np.ascontiguousarray(np.asarray(uvs, dtype=np.float32).reshape(-1, 2))
    faces = np.ascontiguousarray(np.asarray(faces, dtype=np.uint32).reshape(-1, 3))
    joints = np.ascontiguousarray(np.asarray(joints, dtype=np.uint16).reshape(-1, 4))
    weights = _normalise_weights(weights)

    vertex_count = int(points.shape[0])
    index_count = int(faces.size)
    bone_count = len(bones)

    buffer = _BinaryBuffer()
    views = []
    accessors = []

    # --- vertex attributes -------------------------------------------------
    position_view = _add_view(buffer, views, points, _TARGET_ARRAY_BUFFER)
    position_accessor = _add_accessor(
        accessors,
        position_view,
        _COMPONENT_FLOAT,
        "VEC3",
        vertex_count,
        [float(value) for value in points.min(axis=0)] if vertex_count else [0.0, 0.0, 0.0],
        [float(value) for value in points.max(axis=0)] if vertex_count else [0.0, 0.0, 0.0],
    )

    normal_view = _add_view(buffer, views, normals, _TARGET_ARRAY_BUFFER)
    normal_accessor = _add_accessor(
        accessors, normal_view, _COMPONENT_FLOAT, "VEC3", vertex_count)

    tangent_view = _add_view(buffer, views, tangents, _TARGET_ARRAY_BUFFER)
    tangent_accessor = _add_accessor(
        accessors, tangent_view, _COMPONENT_FLOAT, "VEC4", vertex_count)

    uv_view = _add_view(buffer, views, uvs, _TARGET_ARRAY_BUFFER)
    uv_accessor = _add_accessor(
        accessors, uv_view, _COMPONENT_FLOAT, "VEC2", vertex_count)

    joint_view = _add_view(buffer, views, joints, _TARGET_ARRAY_BUFFER)
    joint_accessor = _add_accessor(
        accessors, joint_view, _COMPONENT_UNSIGNED_SHORT, "VEC4", vertex_count)

    weight_view = _add_view(buffer, views, weights, _TARGET_ARRAY_BUFFER)
    weight_accessor = _add_accessor(
        accessors, weight_view, _COMPONENT_FLOAT, "VEC4", vertex_count)

    # --- indices -----------------------------------------------------------
    index_view = _add_view(buffer, views, faces.reshape(-1),
                           _TARGET_ELEMENT_ARRAY_BUFFER)
    index_accessor = _add_accessor(
        accessors, index_view, _COMPONENT_UNSIGNED_INT, "SCALAR", index_count)

    # --- feathers: a second surface with its own see-through picture ---------
    feather_attributes = None
    if feathers is not None:
        def put(data, component, kind, target=_TARGET_ARRAY_BUFFER, box=None):
            view = _add_view(buffer, views, np.ascontiguousarray(data), target)
            low, high = box if box else (None, None)
            return int(_add_accessor(accessors, view, component, kind, data.shape[0], low, high))
        fp = np.asarray(feathers["points"], np.float32)
        feather_attributes = {
            "POSITION": put(fp, _COMPONENT_FLOAT, "VEC3", box=(fp.min(0).tolist(), fp.max(0).tolist())),
            "NORMAL": put(np.asarray(feathers["normals"], np.float32), _COMPONENT_FLOAT, "VEC3"),
            "TEXCOORD_0": put(np.asarray(feathers["uvs"], np.float32), _COMPONENT_FLOAT, "VEC2"),
            "COLOR_0": put(np.asarray(feathers["colors"], np.float32), _COMPONENT_FLOAT, "VEC4"),
            "JOINTS_0": put(np.asarray(feathers["joints"], np.uint16), _COMPONENT_UNSIGNED_SHORT, "VEC4"),
            "WEIGHTS_0": put(_normalise_weights(feathers["weights"]), _COMPONENT_FLOAT, "VEC4"),
        }
        feather_index = put(np.asarray(feathers["faces"], np.uint32).reshape(-1), _COMPONENT_UNSIGNED_INT, "SCALAR", _TARGET_ELEMENT_ARRAY_BUFFER)
        images = dict(images, feather=feathers["image"])

    # --- embedded images ---------------------------------------------------
    texture_indices = {}
    for key in _IMAGE_KEYS:
        if key not in images:
            continue
        data = bytes(images[key])
        image_view = _add_view(buffer, views, data)
        image_index = len(views) - 1
        texture_index = len(texture_indices.get("_images", []))
        texture_indices[key] = texture_index
        images_entry = {
            "bufferView": int(image_view),
            "mimeType": "image/png",
            "name": str(key),
        }
        texture_indices.setdefault("_images", []).append((texture_index, images_entry))

    image_entries = []
    texture_entries = []
    for texture_index, entry in texture_indices.get("_images", []):
        image_entries.append(entry)
        texture_entries.append({"sampler": 0, "source": int(image_entries.index(entry))})

    # --- inverse bind matrices --------------------------------------------
    inverse_bind_accessor = None
    if bone_count:
        matrices = _inverse_bind_matrices(bones)
        matrix_view = _add_view(buffer, views, matrices)
        inverse_bind_accessor = _add_accessor(
            accessors, matrix_view, _COMPONENT_FLOAT, "MAT4", bone_count)

    # --- nodes -------------------------------------------------------------
    children = [[] for _ in range(bone_count)]
    root_bone = 0
    for index in range(bone_count):
        parent = int(bones[index][1])
        if parent < 0:
            root_bone = index
        elif 0 <= parent < bone_count:
            children[parent].append(index)

    nodes = []
    for index in range(bone_count):
        position = bones[index][2]
        own = [float(position[0]), float(position[1]), float(position[2])]
        parent = int(bones[index][1])
        if 0 <= parent < bone_count:
            parent_position = bones[parent][2]
            translation = [
                own[0] - float(parent_position[0]),
                own[1] - float(parent_position[1]),
                own[2] - float(parent_position[2]),
            ]
        else:
            translation = own
        node = {"name": str(bones[index][0]), "translation": translation}
        if children[index]:
            node["children"] = [int(child) for child in children[index]]
        nodes.append(node)

    mesh_node_index = len(nodes)
    nodes.append({"name": str(name), "mesh": 0, "skin": 0})

    # --- material ----------------------------------------------------------
    pbr = {
        "metallicFactor": 1.0,
        "roughnessFactor": 1.0,
    }
    if "color" in texture_indices:
        pbr["baseColorTexture"] = {"index": int(texture_indices["color"])}
    if "orm" in texture_indices:
        pbr["metallicRoughnessTexture"] = {"index": int(texture_indices["orm"])}

    material = {
        "name": str(name),
        "doubleSided": False,
        "pbrMetallicRoughness": pbr,
    }
    if "orm" in texture_indices:
        material["occlusionTexture"] = {"index": int(texture_indices["orm"])}
    if "normal" in texture_indices:
        material["normalTexture"] = {"index": int(texture_indices["normal"])}
    if "glow" in texture_indices:
        material["emissiveTexture"] = {"index": int(texture_indices["glow"])}
        material["emissiveFactor"] = [1.0, 1.0, 1.0]

    # --- mesh and skin -----------------------------------------------------
    primitive = {
        "attributes": {
            "POSITION": int(position_accessor),
            "NORMAL": int(normal_accessor),
            "TANGENT": int(tangent_accessor),
            "TEXCOORD_0": int(uv_accessor),
            "JOINTS_0": int(joint_accessor),
            "WEIGHTS_0": int(weight_accessor),
        },
        "indices": int(index_accessor),
        "material": 0,
        "mode": 4,
    }
    primitives, materials = [primitive], [material]
    if feather_attributes is not None:
        primitives.append({"attributes": feather_attributes, "indices": feather_index, "material": 1, "mode": 4})
        materials.append({
            "name": str(name) + "_feathers", "doubleSided": True, "alphaMode": "MASK", "alphaCutoff": 0.4,
            "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.62,
                                     "baseColorTexture": {"index": int(texture_indices["feather"])}}})
    meshes = [{"name": str(name), "primitives": primitives}]

    skins = []
    if bone_count and inverse_bind_accessor is not None:
        skins.append({
            "name": str(name),
            "joints": [int(index) for index in range(bone_count)],
            "skeleton": int(root_bone),
            "inverseBindMatrices": int(inverse_bind_accessor),
        })

    gltf = {
        "asset": {"version": "2.0", "generator": "tools/characters/glb.py"},
        "scene": 0,
        "scenes": [{"name": str(name), "nodes": [int(root_bone), int(mesh_node_index)]}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": int(buffer.length)}],
    }
    if skins:
        gltf["skins"] = skins
    if image_entries:
        gltf["images"] = image_entries
        gltf["textures"] = texture_entries
        gltf["samplers"] = [{
            "magFilter": 9729,
            "minFilter": 9987,
            "wrapS": 33071,
            "wrapT": 33071,
        }]

    # --- serialise ---------------------------------------------------------
    payload = buffer.finish()
    json_bytes = json.dumps(gltf).encode("utf-8")
    json_padding = (-len(json_bytes)) % 4
    json_bytes += b" " * json_padding
    bin_padding = (-len(payload)) % 4
    payload += b"\x00" * bin_padding

    total_length = 12 + 8 + len(json_bytes) + 8 + len(payload)
    with open(path, "wb") as handle:
        handle.write(struct.pack("<III", _GLB_MAGIC, _GLB_VERSION, total_length))
        handle.write(struct.pack("<II", len(json_bytes), _CHUNK_JSON))
        handle.write(json_bytes)
        handle.write(struct.pack("<II", len(payload), _CHUNK_BIN))
        handle.write(payload)
    return None
