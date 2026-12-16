"""Rendu des modèles de l'ancien jeu Unity en images 3/4 sur fond transparent.

Lancé par assets-src/build_sprites.py :
    blender -b --python assets-src/blender/render_sprites.py -- demande.json

Adapté de render_boat.py (version Kotlin). Chaque pièce est placée comme dans le prefab Unity d'origine : la
position du jeu (niveau de la mer, centre du prefab) tombe donc toujours au centre de l'image.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix

# Rampe cartoon du shader Unity « Toony-Lighted » : 3 paliers d'éclairage.
TOON_STOPS = [(0.0, 0.55), (0.35, 0.8), (0.7, 1.0)]
# Fondu et bande d'écume à la ligne de flottaison, en unités de l'ancien jeu.
WATERLINE_SOFTNESS = 0.06
FOAM_BAND = 0.04
FOAM_COLOR = (0.85, 0.96, 1.0, 1.0)
FOAM_OPACITY = 0.85

# Coordonnées du fichier FBX (X, Y haut, Z) -> Unity (repère gauche) -> Blender (Z haut, proue vers +Y).
FILE_TO_UNITY = Matrix.Diagonal((-1, 1, 1, 1))
UNITY_TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
# Axes de l'import Blender (Z haut, mètres) -> coordonnées du fichier (Y haut, centimètres).
BLENDER_TO_FILE = Matrix(((100, 0, 0, 0), (0, 0, 100, 0), (0, -100, 0, 0), (0, 0, 0, 1)))


class Nodes:
    """Petite aide pour écrire un matériau à nœuds."""

    def __init__(self, material):
        self.tree = material.node_tree
        self.tree.nodes.clear()

    def add(self, kind, inputs=None, **attributes):
        node = self.tree.nodes.new(kind)
        for name, value in attributes.items():
            setattr(node, name, value)
        for name, value in (inputs or {}).items():
            if isinstance(value, bpy.types.NodeSocket):
                self.tree.links.new(value, node.inputs[name])
            else:
                node.inputs[name].default_value = value
        return node


def toon_material(part, texture, water):
    """Couleur × éclairage à paliers ; sous l'eau, la carène devient translucide et une écume marque la flottaison."""
    material = bpy.data.materials.new("toon")
    material.use_nodes = True
    material.use_backface_culling = not part.get("double_sided", False)
    n = Nodes(material)
    if texture:
        image = n.add("ShaderNodeTexImage", image=bpy.data.images.load(texture, check_existing=True))
        base = image.outputs["Color"]
    else:
        base = n.add("ShaderNodeRGB").outputs[0]
        base.default_value = (*part["color"], 1.0)
    if part.get("brightness", 1.0) != 1.0:
        gain = part["brightness"]
        base = n.add("ShaderNodeMix", {"Factor": 1.0, "A": base, "B": (gain, gain, gain, 1.0)},
                     data_type="RGBA", blend_type="MULTIPLY").outputs["Result"]
    light = n.add("ShaderNodeShaderToRGB", {"Shader": n.add("ShaderNodeBsdfDiffuse").outputs[0]})
    ramp = n.add("ShaderNodeValToRGB", {"Fac": light.outputs["Color"]})
    ramp.color_ramp.interpolation = "CONSTANT"
    while len(ramp.color_ramp.elements) < len(TOON_STOPS):
        ramp.color_ramp.elements.new(0.5)
    for element, (position, value) in zip(ramp.color_ramp.elements, TOON_STOPS):
        element.position = position
        element.color = (value, value, value, 1.0)
    color = n.add("ShaderNodeMix", {"Factor": 1.0, "A": base, "B": ramp.outputs["Color"]},
                  data_type="RGBA", blend_type="MULTIPLY").outputs["Result"]
    output = n.add("ShaderNodeOutputMaterial")
    if water is None:
        n.tree.links.new(n.add("ShaderNodeEmission", {"Color": color}).outputs[0], output.inputs["Surface"])
        return material
    level, alpha, depth = water
    position = n.add("ShaderNodeSeparateXYZ", {"Vector": n.add("ShaderNodeNewGeometry").outputs["Position"]})
    height = position.outputs["Z"]
    distance = n.add("ShaderNodeMath", {0: n.add("ShaderNodeMath", {0: height, 1: level}, operation="SUBTRACT").outputs[0]},
                     operation="ABSOLUTE")
    foam = n.add("ShaderNodeMapRange", {"Value": distance.outputs[0], "From Min": 0.0, "From Max": FOAM_BAND,
                                        "To Min": FOAM_OPACITY, "To Max": 0.0})
    color = n.add("ShaderNodeMix", {"Factor": foam.outputs["Result"], "A": color, "B": FOAM_COLOR},
                  data_type="RGBA").outputs["Result"]
    opacity = n.add("ShaderNodeMapRange", {"Value": height, "From Min": level - WATERLINE_SOFTNESS, "From Max": level,
                                           "To Min": alpha, "To Max": 1.0})
    opacity = opacity.outputs["Result"]
    if depth:
        # Le fond disparaît avec la profondeur : utile aux récifs, posés sur un socle carré.
        fade = n.add("ShaderNodeMapRange", {"Value": height, "From Min": level - depth, "From Max": level,
                                            "To Min": 0.0, "To Max": 1.0})
        opacity = n.add("ShaderNodeMath", {0: opacity, 1: fade.outputs["Result"]}, operation="MULTIPLY").outputs[0]
    mix = n.add("ShaderNodeMixShader", {0: opacity, 1: n.add("ShaderNodeBsdfTransparent").outputs[0],
                                        2: n.add("ShaderNodeEmission", {"Color": color}).outputs[0]})
    n.tree.links.new(mix.outputs[0], output.inputs["Surface"])
    # Transparence tramée, lissée par les échantillons : elle écrit la profondeur et cache les faces arrière.
    material.surface_render_method = "DITHERED"
    return material


def part_matrix(part):
    if "matrix" in part:
        unity = Matrix((*part["matrix"], (0, 0, 0, 1)))
    else:
        scale = part.get("scale", 1.0)
        unity = Matrix.Translation(part.get("offset", (0, 0, 0))) @ Matrix.Scale(scale, 4)
    return UNITY_TO_BLENDER @ unity @ Matrix.Scale(part["import_scale"], 4) @ FILE_TO_UNITY


def load_part(part, source, water, pivot):
    before = set(bpy.data.objects)
    bpy.ops.wm.fbx_import(filepath=os.path.join(source, part["file"]))
    bpy.context.view_layer.update()
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH" and part.get("mesh", o.name) == o.name]
    if not meshes:
        raise SystemExit(f"maillage introuvable : {part['file']} {part.get('mesh', '')}")
    textures = part.get("textures") or [None]
    depsgraph = bpy.context.evaluated_depsgraph_get()
    placement = part_matrix(part)
    for source_object in meshes:
        if part.get("posed", True) and source_object.modifiers:
            # Pose de repos de Unity : celle des articulations du fichier, pas celle de l'accrochage.
            evaluated = source_object.evaluated_get(depsgraph)
            mesh = bpy.data.meshes.new_from_object(evaluated)
            local = BLENDER_TO_FILE @ evaluated.matrix_world
        else:
            mesh = source_object.data.copy()
            local = Matrix.Identity(4)
        mesh.materials.clear()
        for texture in textures:
            mesh.materials.append(toon_material(part, texture and os.path.join(source, texture), water))
        placed = bpy.data.objects.new(source_object.name + "_rendu", mesh)
        bpy.context.scene.collection.objects.link(placed)
        placed.parent = pivot
        placed.matrix_local = placement @ local
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)


def setup_scene(samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    engines = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.film_transparent = True
    scene.eevee.taa_render_samples = samples
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("World")
    scene.world.color = (0.0, 0.0, 0.0)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(40), math.radians(15), math.radians(-30))
    scene.collection.objects.link(sun)
    return scene


def half_extent(points, angles, tilt, sea_level):
    """Plus grande distance à l'écran entre le centre et un point du modèle, toutes orientations confondues."""
    extent = 0.0
    for i in range(angles):
        a = 2 * math.pi * i / angles
        for p in points:
            x = p.x * math.cos(a) - p.y * math.sin(a)
            y = p.x * math.sin(a) + p.y * math.cos(a)
            extent = max(extent, abs(x), abs(y * math.cos(tilt) + (p.z - sea_level) * math.sin(tilt)))
    return extent


def render_item(item, request):
    scene = setup_scene(request["samples"])
    pivot = bpy.data.objects.new("Pivot", None)
    scene.collection.objects.link(pivot)
    sea_level = item.get("sea_level", request["sea_level"])
    water = None
    if item.get("floating", True):
        water = (sea_level, item.get("underwater_alpha", request["underwater_alpha"]), item.get("fade_depth", 0.0))
    for part in item["parts"]:
        load_part(part, request["source"], water, pivot)
    bpy.context.view_layer.update()
    points = [o.matrix_world @ v.co for o in scene.objects if o.type == "MESH" for v in o.data.vertices]
    tilt = math.radians(request["tilt_deg"])
    angles = item["angles"]
    density = request["px_per_unit"]
    # Marge de 4 px et taille multiple de 8.
    size = 8 * math.ceil((2 * half_extent(points, angles, tilt, sea_level) * density + 8) / 8)
    scene.render.resolution_x = scene.render.resolution_y = size
    camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = size / density
    scene.collection.objects.link(camera)
    scene.camera = camera
    distance = 10 * max(p.length for p in points) + 10
    camera.location = (0, -math.sin(tilt) * distance, sea_level + math.cos(tilt) * distance)
    camera.rotation_euler = (tilt, 0, 0)
    camera.data.clip_start = 0.1
    camera.data.clip_end = 2 * distance
    for i in range(angles):
        pivot.rotation_euler = (0, 0, 2 * math.pi * i / angles)
        scene.render.filepath = os.path.join(request["out"], f"{item['name']}_{i:02d}.png")
        bpy.ops.render.render(write_still=True)
    print("RENDU", item["name"], size, flush=True)


def main():
    with open(sys.argv[sys.argv.index("--") + 1], encoding="utf-8") as f:
        request = json.load(f)
    for item in request["items"]:
        render_item(item, request)


if __name__ == "__main__":
    main()
