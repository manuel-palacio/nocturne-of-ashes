"""Makes the stone kit the rooms are built from, one `.glb` per piece in `assets/kit/`.

    blender -b --factory-startup -P tools/blender/kit.py

Written for Blender 5.3, and it refuses to run with any other version: another version's glTF
exporter may write different bytes.

Every piece is modelled in Godot's frame: metres, y up, its origin at floor level in the middle of
its footprint, and the side that faces the room toward +z. Pieces fit a 2 m grid. Wall-like pieces are
one-sided, drawn only from the room (the wall nearest the camera is not drawn at all), with a top face
for the camera to see from above; the vault is drawn only from below, so the camera sees through it.

| piece | footprint (x by z), height | what | blocks |
|---|---|---|---|
| floor_slab | 2 x 2, 0.1 below the floor | worn flagstones | world |
| wall, wall_brick | 2 x 0.5, 4 | coursed stone / Roman brick, one-sided, closed at its ends | walls |
| wall_corner | 0.5 x 0.5, 4 | the post that fills the corner where two walls meet | walls |
| pillar | 0.8 x 0.8, 4 | brick pier, stone plinth, capital at the impost (2 m), stone cap | world |
| arch_horseshoe | 2 x 0.8, 4 | a bay: horseshoe arch, alternating stone and brick voussoirs, alfiz | world (jambs) |
| arch_round | 4 x 0.8, 4 | a bay: Roman round arch in radial brick | world (jambs) |
| arch_segmental | 6 x 0.8, 4 | a wide bay: Roman segmental arch in radial brick, for an arcade on piers 6 m apart | world (jambs) |
| vault_barrel | 4 x 2, from 4 to 6 | a barrel vault segment in brick, seen from below only | nothing |
| door_frame | 2 x 0.5, 4 | a wall bay with a 1.4 x 2.4 doorway in dressed stone | walls |
| door_leaf | 1.4 x 0.1, 2.4 | planked door with iron straps, studs and a ring | nothing (the door scene's body does) |
| stair_down | 2 x 4, 2.4 below the floor | a flight going down toward -z under a lintel | walls (a low barrier round its mouth, sides and low end) |
| forge | 2.6 x 1.4, 4 | hearth with a fire pan, a plastered hood and flue | world (hearth) |
| embers | 1.5 x 0.7, from 0.72 to 0.81 | a bed of glowing coals that fills the forge's fire pan | nothing |
| anvil, rack, barrel, bench | props | | world |
| bars | 2 x 0.06, 2.4 | an iron grille | walls (blocks units, not clicks) |
| sconce | 0.16 x 0.4, from 1.9 to 2.6 | an iron torch bracket; its back is flat at z = -0.2 | nothing |
| lock_seal | 1.4 x 0.3, 2.4 | a stone slab barred by iron, a great padlock | nothing (the door scene's body does) |
| house_front | 4 x 0.5, 4 | a plastered house front on a stone plinth: a shut door, shuttered window above | walls |
| house_front_b | 4 x 0.5, 4 | brick below a beam, plaster above: a shut door, a barred window, an open window above | walls |
| window_glow | 0.9 x 0, from 2.75 to 3.5 | a fire's glow for the back of house_front_b's open window | nothing |
| street_floor, _b, _c | 2 x 2, 0.1 below the floor | setts, in four patches turned and shifted three ways | world |
| street_drain | 2 x 2, 0.1 below the floor | setts either side of a sunk drain running along x | world |
| eave | 2 x 1.65, from 3.85 to 4.95 | a roof's edge over a 4 m front or wall: fascia, tiles, round-tile ridges | nothing |
| well | 1.6 x 1.6, 2.2 | a round well-head, posts, windlass and bucket | world (the curb) |
| cart | 3.2 x 1.7, 1 | a two-wheeled cart, its bed of coals burning, the shafts down in front (+x) | world |
| school_door | 4 x 0.5, 4 | a stone front, a 1.4 x 2.4 doorway under a horseshoe arch in an alfiz, shut behind | walls |
| river_wall | 2 x 1.5, 6.8 | the city wall over the river: a sloping foot, merlons on its far side | walls |
| gate_arch | 4 x 1.5, 6.8 | the river wall pierced by a 2.6 m horseshoe arch; its passage is shut at the far end | walls |
| gate_leaf | 1.3 x 0.12, 3 | a gate leaf of thick planks and iron bands; its origin is its hinge, its edge at x = 0 | walls |
| cistern_pier | 1 x 1, from 0.6 below the floor to 4 | a Roman cistern's pier: a footing standing in the water, brick shaft, stone impost | world |
| cistern_arch | 4 x 0.7, from 2.45 to 4.4 | the arch between two cistern piers 4 m apart, in radial brick, spandrels in stone | nothing |
| collapsed_arch | 2.4 x 4, from 0.6 below the floor to 2.2 | a pier broken off, its arch fallen across the floor, rubble round it | world |
| water_surface | 4 x 4, at its origin | standing water: one flat face, dark and glossy (the water material) | nothing |
| water_steps | 2 x 1, from 0.55 below the floor | three steps down into the water from the floor's edge at +z, a pale kerb stone at the top | world (a ramp) |
| ledge | 2 x 0.3, from 0.6 below the floor | the edge of dry ground over water: a stone face, a pale coping on the floor at its top | nothing |
| lock_plinth | 0.9 x 0.9, 1 | the plinth a lock wheel turns on: a stepped base, a drum, a round seat | walls |
| wheel_goth, wheel_moor, wheel_castile | 1 x 1, from 0 to 0.4 | a lock wheel lying flat, its grip upright at +x: round with a cross; an eight-pointed star; round and crenellated with a castle | nothing |
| wheel_glow | 0.84 x 0.84, at 0.01 | a ring of glowing coals under a wheel, shown once it is turned | nothing |
| last_door | 6 x 0.9, 4.6 | the last door's frame of dressed stone round a 3 x 3.6 doorway in a deep reveal | walls |
| last_door_leaf, _east | 1.49 x 0.1, 3.6 | a leaf of the last door, iron-banded oak with the bars' staples; its origin its hinge, so it swings | walls |
| door_bar, _iron | 3.4 x 0.14, from -0.07 to 0.07 | a bar across the last door, set in its staples: brass-sheathed, or plain iron | nothing |
| hung_locks_west, _east | 1.5 x 0.2, from 0.4 to 3.4 | the locks of the kings hung on one leaf of the last door: many, of every size and age | nothing |
| niche | 2 x 1, 4 | a wall bay with a round-headed niche 1.3 wide, 2.6 high and 0.7 deep, for a figure standing in it | walls (its floor too) |
| inscribed_wall | 2 x 0.5, 4 | a wall bay with a little niche at hand height and, above it, three bands of carved marks in three scripts | walls |
| candle | 0.16 x 0.16, 0.12 | a candle burned to a stub on an iron dish, its wax run down | nothing |
| lamp | 0.24 x 0.13, 0.08 | a clay oil lamp, its spout to +x, a handle behind | nothing |
| hall_floor | 15.2 x 15.2, 0.1 below the floor | the round hall's floor: an octagon 14 m across its sides, in rings of flagstones round a roundel | world |
| doorway_block | 2 x 3, 3 | dressed masonry beside a deep doorway, its top seen from above | walls |
| vault_floor | 18 x 18, 0.1 below the floor | the first lock's round floor: sixteen sides 9 m from its middle, worn flags, a pale line round the seals' ring, the well's shaft open at its middle | world |
| vault_wall, vault_door | 3.58 x 0.5, 3 | a side of the round vault, undressed stone; the door's with a floored 2.2 x 2.4 doorway | walls |
| vault_pier | 0.9 x 0.9, 3.25 | the rough pier at each corner of the vault, its origin its middle | walls |
| vault_rib | 0.42 x 1.4, 1.4 | a rough rib springing from a pier, broken off; its origin its middle, so it can fall | nothing |
| vault_block | 0.64 x 0.44, 0.41 | a rough block of the vault's web, its origin its middle, so it can fall | nothing |
| rubble | 1.3 x 0.8, 0.18 | a low spill of broken stone | nothing |
| well_shaft | 1.7 x 1.7, 1.6 below the floor | the well's lined shaft, dark water far down | nothing |
| kerb_stone, kerb_stone_cracked | 1 x 0.4, 0.62 | one of the well's eight kerb stones, origin at the well's middle; cracked, in two | world |
| seal_stone, seal_stone_open | 0.72 x 0.72, 0.025 | a seal set in the floor: closed; or open, its face a little lower, its sign unlit | nothing |
| casket_open | 0.21 x 0.14, 0.11 (its lid to 0.24) | Elena's lead casket set down open, the ninth seal lying in it | nothing |
| seal_glow | 0.42 x 0.42, flat | a seal's sign, which glows (the seal material) | nothing |
| conduit_mouth | 3.58 x 0.5, 3 | a side of the vault pierced by the conduit's low arched mouth, its ring left for its stones | walls |
| arch_stone | 0.45 x 0.53, 0.35 | a pale voussoir of the conduit's arch; its origin its middle, so it can fall | nothing |
| passage, passage_end | 3.3 x 2, 3 | the sides of two metres of a 2.5 m passage of undressed stone; the end's closed at -z | walls |
| passage_floor | 2.5 x 2, 0.1 below the floor | two metres of a passage's floor | world |

The arch bays carry their own jambs (half a pier each side, with the pillar's plinth and impost), so a
row of bays is an arcade whose neighbouring jambs make the piers; the impost is at 2 m, as on the
pillar. A segmental arch is a third of a circle, so it rises 1.5 m over its 5.2 m opening and stays
under the bay's top. A horseshoe arch's curve continues a third of its radius below its centre line, so the opening
is narrower at the impost (1.2 m) than at its widest (1.27 m).

The street pieces stand on the same grid: a house front is two wall lengths, an eave sits on top of
any 4 m front or wall, and the river wall and its gate stand 1.5 m thick with their face at
z = 0.75. A house that burns is a house_front_b with a window_glow in its open window.

Materials: each face uses one of seven shared materials, by name: stone, brick, plaster, wood, iron,
ember (the glowing coals, which light themselves), seal (a seal's sign, which glows pale and low with the
ember's shader: only its colour and energy differ), and water (dark and glossy, with the same shader
as the rest: only its colour, metal and roughness differ).
The pieces carry no textures; `tools/kit_import.gd` (the pieces' import script) swaps each named
material for `resources/materials/<name>.tres`, whose textures are in `assets/textures/`. Texture
coordinates are set here, at world scale: flat faces are box-mapped (`SCALE` gives the metres per
repeat), so a texture runs on across neighbouring pieces on the 2 m grid, turned by any multiple of
90 degrees. Brick is stretched to 2 m by 1 m per repeat, which makes its bricks long and thin, as
Roman bricks are. Arch rings and vaults are mapped round their curve instead, so their bricks and
voussoirs radiate from the centre.

A tall body over a footprint wider than a unit is cut in two at 0.9 m (`stacked()`): the navmesh bakes
look only so high up, and a box whose top they do not see would leave the ground inside it walkable.

Collision: where a piece blocks movement it has boxes (or a prism) named `...-convcolonly`, which
Godot's importer turns into `StaticBody3D`s with convex shapes and no mesh. Each collider's name says
its layer: `<piece>_block<n>-walls-convcolonly` for layer 3 "walls", which units bump into but the
click ray passes through, and `<piece>_block<n>-convcolonly` for layer 1 "world", which stops both.
The import script reads the marker; the layer is written down only here, in the piece.

The output is byte-identical from one run to the next: the meshes are built in a fixed order, and the
exporter's generator string (which names the Blender version) is replaced by this tool's name. Every
piece stays under 2,000 triangles.
"""
import json
import math
import struct
import sys
from pathlib import Path

import bmesh
import bpy

BLENDER = (5, 3)  # the version the output is pinned to
OUT = Path(__file__).resolve().parents[2] / "assets/kit"
MAX_TRIANGLES = 2000

# The shared materials, and the metres per texture repeat along u and v.
SCALE = {"stone": (2.0, 2.0), "brick": (2.0, 1.0), "plaster": (2.0, 2.0), "wood": (1.0, 1.0), "iron": (1.0, 1.0),
         "ember": (0.5, 0.5), "water": (3.0, 3.0), "brass": (1.0, 1.0), "seal": (0.5, 0.5)}
MATERIALS = list(SCALE)
# The physics layers a collider can be on (see Collision above).
LAYERS = ("world", "walls")

IMPOST = 2.0  # height of the capitals that arches spring from
HEIGHT = 4.0  # walls, piers and arch bays
WALL_HALF = 0.25  # half a wall's thickness
BAY_HALF = 0.37  # half an arch bay's thickness, without what stands proud of it
PROUD = 0.03  # how far arch rings stand out from a bay's faces


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def mul(a, k):
    return tuple(x * k for x in a)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(a):
    return mul(a, 1.0 / math.sqrt(dot(a, a)))


def newell(points) -> tuple:
    normal = (0.0, 0.0, 0.0)
    for a, b in zip(points, points[1:] + points[:1]):
        normal = add(normal, ((a[1] - b[1]) * (a[2] + b[2]), (a[2] - b[2]) * (a[0] + b[0]),
                              (a[0] - b[0]) * (a[1] + b[1])))
    return normal


def box_mapping(normal, scale, turn=False):
    """World-scale texture coordinates for a flat face: projected along the axis the face looks down,
    upright on walls, and the same on every face that looks the same way. `turn` turns it 90 degrees."""
    su, sv = scale
    axis = max(range(3), key=lambda i: abs(normal[i]))
    sign = 1.0 if normal[axis] > 0 else -1.0
    if axis == 1:
        flat = lambda p: (p[0], -sign * p[2])
    elif axis == 2:
        flat = lambda p: (sign * p[0], p[1])
    else:
        flat = lambda p: (-sign * p[2], p[1])
    if turn:
        return lambda p: (flat(p)[1] / su, -flat(p)[0] / sv)
    return lambda p: (flat(p)[0] / su, flat(p)[1] / sv)


class Piece:
    """A piece's faces, each with its own corners, a material and texture coordinates, and the boxes
    (or prisms) that block movement."""

    def __init__(self, name: str):
        self.name = name
        self.faces: list[tuple[list, str, list]] = []
        self.colliders: list[tuple[str, list[tuple]]] = []  # (layer, convex point cloud)

    def face(self, points, out, material, uvs=None, scale=None, turn=False) -> None:
        """Adds a face wound to look along `out`. Without `uvs` it is box-mapped at the material's
        scale (or `scale`)."""
        points = [tuple(float(c) for c in p) for p in points]
        if uvs is not None:
            uvs = [tuple(float(c) for c in uv) for uv in uvs]
        if dot(newell(points), out) < 0:
            points.reverse()
            if uvs is not None:
                uvs.reverse()
        if uvs is None:
            mapping = box_mapping(newell(points), scale or SCALE[material], turn)
            uvs = [mapping(p) for p in points]
        self.faces.append((points, material, uvs))

    def triangles(self) -> int:
        return sum(len(points) - 2 for points, _, _ in self.faces)

    def box(self, lo, hi, material, skip=(), scale=None, turn=False) -> None:
        """An axis-aligned box from corner `lo` to corner `hi`, without the faces named in `skip`
        (`-x`, `+x`, `-y`, `+y`, `-z`, `+z`)."""
        for axis, name in enumerate("xyz"):
            for sign, side in ((-1, "-"), (1, "+")):
                if side + name in skip:
                    continue
                level = hi[axis] if sign > 0 else lo[axis]
                u, v = [a for a in range(3) if a != axis]
                corners = []
                for cu, cv in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    p = [0.0, 0.0, 0.0]
                    p[axis] = level
                    p[u] = hi[u] if cu else lo[u]
                    p[v] = hi[v] if cv else lo[v]
                    corners.append(tuple(p))
                out = [0, 0, 0]
                out[axis] = sign
                self.face(corners, out, material, scale=scale, turn=turn)

    def beam(self, start, end, width, depth, material, up=(0, 1, 0), caps=True) -> None:
        """A box of `width` by `depth` from `start` to `end`, its width across `up`."""
        along = unit(sub(end, start))
        across = unit(cross(along, up)) if abs(dot(along, unit(up))) < 0.99 else (1.0, 0.0, 0.0)
        other = cross(across, along)
        ring = []
        for cw, cd in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            ring.append(add(mul(across, cw * width / 2), mul(other, cd * depth / 2)))
        for i in range(4):
            j = (i + 1) % 4
            mid = mul(add(ring[i], ring[j]), 0.5)
            self.face([add(start, ring[i]), add(start, ring[j]), add(end, ring[j]), add(end, ring[i])], mid, material)
        if caps:
            self.face([add(start, c) for c in ring], mul(along, -1), material)
            self.face([add(end, c) for c in ring], along, material)

    def lathe(self, rings, sides, material, centre=(0.0, 0.0), turn=0.0, inward=False, top=False,
              repeats=None) -> None:
        """A surface of revolution about the vertical through `centre` (x, z): `rings` of `(y, r)` from
        the bottom up, `sides` around, the first corner `turn` degrees from +x. Faces look out (or in,
        with `inward`); `top` closes the last ring. Mapped round the curve, a whole number of
        `repeats` round the circumference, so the seam does not show."""
        su, sv = SCALE[material]
        if repeats is None:
            repeats = max(1, round(2 * math.pi * max(r for _, r in rings) / su))
        grid = []
        for y, r in rings:
            ring = []
            for i in range(sides + 1):
                a = math.radians(turn) + 2 * math.pi * i / sides
                ring.append(((centre[0] + r * math.cos(a), y, centre[1] + r * math.sin(a)), (repeats * i / sides, y / sv)))
            grid.append(ring)
        for lower, upper in zip(grid, grid[1:]):
            for i in range(sides):
                a = math.radians(turn) + 2 * math.pi * (i + 0.5) / sides
                out = (math.cos(a), 0.0, math.sin(a))
                if inward:
                    out = mul(out, -1)
                quad = [lower[i], lower[i + 1], upper[i + 1], upper[i]]
                self.face([p for p, _ in quad], out, material, uvs=[uv for _, uv in quad])
        if top:
            self.face([p for p, _ in grid[-1][:-1]], (0, 1, 0), material)

    def collider(self, lo, hi, layer: str = "world") -> None:
        """A box that blocks movement, on the "world" layer or the "walls" layer; any other name is an
        error, which would otherwise quietly mean "world"."""
        if layer not in LAYERS:
            raise ValueError(f"{self.name}: collider layer {layer!r} is not one of {', '.join(LAYERS)}")
        self.colliders.append((layer, [(x, y, z) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]))


# ---- walls and floors ----------------------------------------------------------------------------

def floor_slab() -> Piece:
    p = Piece("floor_slab")
    p.box((-1, -0.1, -1), (1, 0, 1), "stone", skip=("-y",))
    p.collider((-1, -0.1, -1), (1, 0, 1))
    return p


def wall(name: str, material: str) -> Piece:
    p = Piece(name)
    p.face([(-1, 0, WALL_HALF), (1, 0, WALL_HALF), (1, HEIGHT, WALL_HALF), (-1, HEIGHT, WALL_HALF)], (0, 0, 1), material)
    p.face([(-1, HEIGHT, -WALL_HALF), (1, HEIGHT, -WALL_HALF), (1, HEIGHT, WALL_HALF), (-1, HEIGHT, WALL_HALF)],
           (0, 1, 0), material)
    for sign in (-1, 1):  # its ends, for a run of wall that stops short of anything
        x = sign * 1.0
        p.face([(x, 0, -WALL_HALF), (x, 0, WALL_HALF), (x, HEIGHT, WALL_HALF), (x, HEIGHT, -WALL_HALF)], (sign, 0, 0), material)
    p.collider((-1, 0, -WALL_HALF), (1, HEIGHT, WALL_HALF), "walls")
    return p


def wall_corner() -> Piece:
    """The square where two walls meet at a room's corner, which neither wall covers: seen from above
    it would be a hole. Stone, as the walls are; brick rooms' corners read the same from above."""
    p = Piece("wall_corner")
    p.box((-WALL_HALF, 0, -WALL_HALF), (WALL_HALF, HEIGHT, WALL_HALF), "stone", skip=("-y",))
    p.collider((-WALL_HALF, 0, -WALL_HALF), (WALL_HALF, HEIGHT, WALL_HALF), "walls")
    return p


def pillar() -> Piece:
    p = Piece("pillar")
    stone = 0.4
    shaft = 0.35
    p.box((-stone, 0, -stone), (stone, 0.3, stone), "stone", skip=("-y",))  # plinth
    p.box((-shaft, 0.3, -shaft), (shaft, IMPOST - 0.2, shaft), "brick", skip=("-y", "+y"))
    p.box((-stone, IMPOST - 0.2, -stone), (stone, IMPOST, stone), "stone", skip=("-y",))  # capital
    p.box((-shaft, IMPOST, -shaft), (shaft, HEIGHT - 0.2, shaft), "brick", skip=("-y", "+y"))
    p.box((-stone, HEIGHT - 0.2, -stone), (stone, HEIGHT, stone), "stone", skip=("-y",))  # cap
    p.collider((-stone, 0, -stone), (stone, HEIGHT, stone))
    return p


# ---- arches --------------------------------------------------------------------------------------

def arch_bay(name: str, half: float, opening: float, below: float, ring: float, voussoirs: int,
             ring_materials: list, wall_material: str, alfiz: bool, chamfer: float, impost: float = IMPOST,
             height: float = HEIGHT, bay_half: float = BAY_HALF, layer: str = "world") -> Piece:
    """A bay `2 * half` wide, `height` tall and `2 * bay_half` thick, open below an arch whose curve
    meets the jambs `opening` either side of the middle at the `impost`. The curve continues `below`
    (a fraction of its radius) under its centre line: 0 for a round arch, a third for a horseshoe; a
    negative fraction starts it above, for a segmental arch.
    The ring of `voussoirs`, `ring` deep, stands `PROUD` of both faces, cycling through
    `ring_materials`; with `alfiz`, a brick frame round it encloses a plastered field. Its jambs block
    movement on `layer`."""
    IMPOST, HEIGHT, BAY_HALF = impost, height, bay_half  # the module's measures, as this bay has them
    p = Piece(name)
    start = math.asin(below)  # how far below the centre line the curve begins
    r = opening / math.cos(start)
    cy = IMPOST + r * below
    outer = r + ring
    sub_steps = 2 if voussoirs < 16 else 1
    steps = voussoirs * sub_steps
    angles = [-start + (math.pi + 2 * start) * k / steps for k in range(steps + 1)]

    def at(radius, a):
        return (radius * math.cos(a), cy + radius * math.sin(a))

    depth = BAY_HALF + PROUD
    arc = [at(outer, a) for a in reversed(angles)]  # the extrados, left to right
    # The alfiz: a rectangular frame round the arch from the impost to over the crown, its field
    # plastered, so both kinds of voussoir stand out from it.
    gap, band, raised = 0.03, 0.06, 0.025
    x_in, top = outer + gap, cy + outer + gap
    x_out, top_out = x_in + band, top + band
    for side in (1, -1):  # the room side (+z), then the other
        z = side * BAY_HALF
        if alfiz:
            outline = [(-half, 0), (-opening, 0), (-opening, IMPOST), (-x_out, IMPOST), (-x_out, top_out), (x_out, top_out),
                       (x_out, IMPOST), (opening, IMPOST), (opening, 0), (half, 0), (half, HEIGHT), (-half, HEIGHT)]
            field = [(-x_in, IMPOST)] + arc + [(x_in, IMPOST), (x_in, top), (-x_in, top)]
            p.face([(x, y, z) for x, y in field], (0, 0, side), "plaster")
        else:
            outline = [(-half, 0), (-opening, 0), (-opening, IMPOST)] + arc
            outline += [(opening, IMPOST), (opening, 0), (half, 0), (half, HEIGHT), (-half, HEIGHT)]
        p.face([(x, y, z) for x, y in outline], (0, 0, side), wall_material)
    # The jambs' inner faces, the bay's ends and its top.
    for sign in (-1, 1):
        x = sign * opening
        p.face([(x, 0, -BAY_HALF), (x, 0, BAY_HALF), (x, IMPOST, BAY_HALF), (x, IMPOST, -BAY_HALF)], (-sign, 0, 0), wall_material)
        x = sign * half
        p.face([(x, 0, -BAY_HALF), (x, 0, BAY_HALF), (x, HEIGHT, BAY_HALF), (x, HEIGHT, -BAY_HALF)], (sign, 0, 0), wall_material)
    p.face([(-half, HEIGHT, -BAY_HALF), (half, HEIGHT, -BAY_HALF), (half, HEIGHT, BAY_HALF), (-half, HEIGHT, BAY_HALF)],
           (0, 1, 0), wall_material)
    # The ring: each voussoir's faces mapped round the curve (u across the ring, v along it), so the
    # joints of its stones and bricks radiate from the centre. With a `chamfer`, each voussoir's face
    # is bevelled all round, so every joint and the ring's edges catch the light.
    middle = (r + outer) / 2
    edge = depth - chamfer  # where a voussoir's face meets its bevel, or the face itself
    last = voussoirs - 1
    for v in range(voussoirs):
        angs = angles[v * sub_steps:(v + 1) * sub_steps + 1]
        material = ring_materials[v % len(ring_materials)]
        su, sv = SCALE[material]

        def polar(rho, phi, z):
            x, y = at(rho, phi)
            return (x, y, z), ((rho - r) / su, middle * phi / sv)

        def faces(points, out):
            p.face([pt for pt, _ in points], out, material, uvs=[uv for _, uv in points])

        rim = [(r, a) for a in angs] + [(outer, a) for a in reversed(angs)]
        inset = []
        for rho, phi in rim:
            rho_in = rho + chamfer if rho == r else rho - chamfer
            phi_in = phi + chamfer / rho_in if phi == angs[0] else phi - chamfer / rho_in if phi == angs[-1] else phi
            inset.append((rho_in, phi_in))
        centre = at(middle, (angs[0] + angs[-1]) / 2)
        for side in (1, -1):
            outline = [polar(rho, phi, side * edge) for rho, phi in rim]
            if chamfer:
                face = [polar(rho, phi, side * depth) for rho, phi in inset]
                faces(face, (0, 0, side))
                for i in range(len(rim)):
                    j = (i + 1) % len(rim)
                    mid_xy = mul(add(outline[i][0][:2], outline[j][0][:2]), 0.5)
                    away = unit(sub(mid_xy, centre))
                    faces([outline[i], outline[j], face[j], face[i]], (away[0], away[1], side))
            else:
                faces(outline, (0, 0, side))
            # Where the ring stands proud of the bay's face: its outer edge, and its ends at the imposts.
            zin = side * BAY_HALF
            for a, b in zip(angs, angs[1:]):
                mid = (a + b) / 2
                faces([polar(outer, a, zin), polar(outer, a, side * edge), polar(outer, b, side * edge), polar(outer, b, zin)],
                      (math.cos(mid), math.sin(mid), 0))
            for end, a, toward in ((0, angs[0], -1), (last, angs[-1], 1)):
                if v == end:
                    faces([polar(r, a, zin), polar(outer, a, zin), polar(outer, a, side * edge), polar(r, a, side * edge)],
                          (-toward * math.sin(a), toward * math.cos(a), 0))
        for a, b in zip(angs, angs[1:]):  # the soffit, through the bay
            mid = (a + b) / 2
            (xa, ya), (xb, yb) = at(r, a), at(r, b)
            p.face([(xa, ya, -edge), (xa, ya, edge), (xb, yb, edge), (xb, yb, -edge)], (-math.cos(mid), -math.sin(mid), 0),
                   material, uvs=[(-edge / su, r * a / sv), (edge / su, r * a / sv), (edge / su, r * b / sv), (-edge / su, r * b / sv)])
    # Plinths and imposts: the pillar's, halved, on each jamb, a little into the opening.
    for sign in (-1, 1):
        inner, outer_x = sign * (opening - 0.04), sign * half
        lo_x, hi_x = min(inner, outer_x), max(inner, outer_x)
        skip = ("-y", "+x" if sign > 0 else "-x")
        p.box((lo_x, 0, -BAY_HALF - 0.02), (hi_x, 0.3, BAY_HALF + 0.02), "stone", skip=skip)
        p.box((lo_x, IMPOST - 0.2, -BAY_HALF - 0.02), (hi_x, IMPOST, BAY_HALF + 0.02), "stone", skip=skip)
        p.collider((lo_x, 0, -BAY_HALF), (hi_x, IMPOST, BAY_HALF), layer)
    if alfiz:  # the frame itself, in brick, standing out of the face
        for side in (1, -1):
            z0, z1 = sorted((side * BAY_HALF, side * (BAY_HALF + raised)))
            for sign in (-1, 1):
                lo_x, hi_x = sorted((sign * x_in, sign * x_out))
                p.box((lo_x, IMPOST, z0), (hi_x, top, z1), "brick", skip=("-y", "+y", "-z" if side > 0 else "+z"))
            p.box((-x_out, top, z0), (x_out, top_out, z1), "brick", skip=("-z" if side > 0 else "+z",))
    return p


def arch_horseshoe() -> Piece:
    return arch_bay("arch_horseshoe", half=1.0, opening=0.6, below=1 / 3, ring=0.25, voussoirs=15,
                    ring_materials=["stone", "brick"], wall_material="stone", alfiz=True, chamfer=0.015)


def arch_round() -> Piece:
    return arch_bay("arch_round", half=2.0, opening=1.6, below=0.0, ring=0.35, voussoirs=16,
                    ring_materials=["brick"], wall_material="brick", alfiz=False, chamfer=0.0)


def arch_segmental() -> Piece:
    return arch_bay("arch_segmental", half=3.0, opening=2.6, below=-0.5, ring=0.3, voussoirs=18,
                    ring_materials=["brick"], wall_material="brick", alfiz=False, chamfer=0.0)


def vault_barrel() -> Piece:
    """Half a cylinder of radius 2 springing from the wall tops, its axis along z, drawn from below."""
    p = Piece("vault_barrel")
    radius, steps = 2.0, 16
    su, sv = SCALE["brick"]
    for k in range(steps):
        a, b = math.pi * k / steps, math.pi * (k + 1) / steps
        mid = (a + b) / 2
        corners = [(radius * math.cos(a), HEIGHT + radius * math.sin(a), -1), (radius * math.cos(a), HEIGHT + radius * math.sin(a), 1),
                   (radius * math.cos(b), HEIGHT + radius * math.sin(b), 1), (radius * math.cos(b), HEIGHT + radius * math.sin(b), -1)]
        # Brick courses run along the vault's axis, the bricks' length along it too.
        uvs = [(-1 / su, radius * a / sv), (1 / su, radius * a / sv), (1 / su, radius * b / sv), (-1 / su, radius * b / sv)]
        p.face(corners, (-math.cos(mid), -math.sin(mid), 0), "brick", uvs=uvs)
    return p


# ---- doors ---------------------------------------------------------------------------------------

def door_frame() -> Piece:
    p = Piece("door_frame")
    hw, h = 0.7, 2.4
    z = WALL_HALF
    p.face([(-1, 0, z), (-hw, 0, z), (-hw, h, z), (hw, h, z), (hw, 0, z), (1, 0, z), (1, HEIGHT, z), (-1, HEIGHT, z)], (0, 0, 1), "stone")
    p.face([(-1, HEIGHT, -z), (1, HEIGHT, -z), (1, HEIGHT, z), (-1, HEIGHT, z)], (0, 1, 0), "stone")
    proud = 0.05
    for sign in (-1, 1):  # the reveals, through the wall and the frame
        x = sign * hw
        p.face([(x, 0, -z), (x, 0, z + proud), (x, h, z + proud), (x, h, -z)], (-sign, 0, 0), "stone")
    p.face([(-hw, h, -z), (hw, h, -z), (hw, h, z + proud), (-hw, h, z + proud)], (0, -1, 0), "stone")
    # Dressed jamb stones, long and short in turn, and a lintel, standing out of the wall.
    joint = 0.012
    for sign in (-1, 1):
        y = 0.0
        for height, width in ((0.8, 0.3), (0.78, 0.22), (0.82 - joint, 0.3)):
            lo_x, hi_x = sorted((sign * hw, sign * (hw + width)))
            p.box((lo_x, y, z), (hi_x, y + height - joint, z + proud), "stone", skip=("-y", "-z"))
            y += height
    p.box((-0.98, h, z), (0.98, h + 0.45, z + proud), "stone", skip=("-y", "-z"))
    p.collider((-1, 0, -z), (-hw, HEIGHT, z), "walls")
    p.collider((hw, 0, -z), (1, HEIGHT, z), "walls")
    p.collider((-hw, h, -z), (hw, HEIGHT, z), "walls")
    return p


def stud(p: Piece, x: float, y: float, z: float, size: float = 0.022, height: float = 0.02) -> None:
    """A square-headed nail: a low pyramid on the face at depth `z`."""
    base = [(x - size, y - size, z), (x + size, y - size, z), (x + size, y + size, z), (x - size, y + size, z)]
    tip = (x, y, z + height)
    for a, b in zip(base, base[1:] + base[:1]):
        p.face([a, b, tip], sub(mul(add(a, b), 0.5), (x, y, z - 0.01)), "iron")


def door_leaf() -> Piece:
    p = Piece("door_leaf")
    hw, h, t = 0.7, 2.4, 0.05
    p.box((-hw, 0, -t), (hw, h, t), "wood", skip=("-y",), scale=(2.0, 2.0))
    strap = 0.015
    for y in (0.3, 1.2, 2.1):
        p.box((-hw + 0.04, y - 0.035, t), (hw - 0.04, y + 0.035, t + strap), "iron", skip=("-z",))
        for x in (-0.55, -0.275, 0.0, 0.275, 0.55):
            stud(p, x, y, t + strap)
    # A ring to pull it by, on a plate.
    p.box((0.4, 1.06, t), (0.5, 1.16, t + 0.01), "iron", skip=("-z",))
    centre, radius, tube = (0.45, 1.0), 0.075, 0.012
    sides = 8
    for i in range(sides):
        a, b = 2 * math.pi * i / sides, 2 * math.pi * (i + 1) / sides
        pa = (centre[0] + radius * math.sin(a), centre[1] + radius * math.cos(a), t + 0.025)
        pb = (centre[0] + radius * math.sin(b), centre[1] + radius * math.cos(b), t + 0.025)
        p.beam(pa, pb, tube, tube, "iron", up=(0, 0, 1), caps=False)
    return p


def lock_seal() -> Piece:
    p = Piece("lock_seal")
    hw, h = 0.7, 2.4
    p.box((-hw, 0, -0.15), (hw, h, -0.03), "stone", skip=("-y", "-z"))
    for y in (0.7, 1.75):  # iron bands across the slab
        p.box((-hw, y - 0.05, -0.03), (hw, y + 0.05, -0.01), "iron", skip=("-z",))
        for x in (-0.6, -0.3, 0.3, 0.6):
            stud(p, x, y, -0.01, size=0.025, height=0.02)
    p.box((-0.24, 0.95, -0.03), (0.24, 1.5, 0.0), "iron", skip=("-z",))  # the lock plate
    p.box((-0.05, 1.36, 0.0), (0.05, 1.48, 0.06), "iron", skip=("-z",))  # the staple
    p.box((-0.16, 0.92, 0.02), (0.16, 1.26, 0.15), "iron", skip=())  # the padlock's body
    for sign in (-1, 1):  # its shackle, through the staple
        p.box((sign * 0.1 - 0.018, 1.26, 0.065), (sign * 0.1 + 0.018, 1.46, 0.1), "iron", skip=("-y",))
    p.box((-0.118, 1.46, 0.065), (0.118, 1.5, 0.1), "iron")
    stud(p, 0.0, 1.06, 0.15, size=0.03, height=0.0)  # the keyhole's escutcheon, flat
    return p


# ---- set pieces ----------------------------------------------------------------------------------

def stair_down() -> Piece:
    """Twelve steps going down toward -z, 2.4 m in 4 m, between walls, the last third under a lintel."""
    p = Piece("stair_down")
    steps, drop, run = 12, 0.2, 4.0 / 12
    for i in range(steps):
        z0, z1 = 2 - i * run, 2 - (i + 1) * run
        y0, y1 = -i * drop, -(i + 1) * drop
        p.face([(-1, y0, z0), (1, y0, z0), (1, y1, z0), (-1, y1, z0)], (0, 0, 1), "stone")  # riser
        p.face([(-1, y1, z0), (1, y1, z0), (1, y1, z1), (-1, y1, z1)], (0, 1, 0), "stone")  # tread
    bottom = -steps * drop
    for sign in (-1, 1):
        x = sign * 1.0
        p.face([(x, 0, -2), (x, 0, 2), (x, bottom, 2), (x, bottom, -2)], (-sign, 0, 0), "stone")
    p.face([(-1, 0, -2), (1, 0, -2), (1, bottom, -2), (-1, bottom, -2)], (0, 0, 1), "stone")
    cover, lintel = -1.0, 0.35
    p.face([(-1, 0, -2), (1, 0, -2), (1, 0, cover), (-1, 0, cover)], (0, 1, 0), "stone")
    p.face([(-1, 0, cover), (1, 0, cover), (1, -lintel, cover), (-1, -lintel, cover)], (0, 0, 1), "stone")
    p.face([(-1, -lintel, -2), (1, -lintel, -2), (1, -lintel, cover), (-1, -lintel, cover)], (0, -1, 0), "stone")
    # A low barrier on the walls layer round its mouth, its sides and its low end: units cannot step
    # in from any side, and a click on the drawn steps passes through to the floor plane. Nothing
    # stands on the world layer.
    p.collider((-1, 0, 1.9), (1, 1.0, 2), "walls")
    p.collider((-1, 0, -2), (1, 1.0, -1.9), "walls")
    for sign in (-1, 1):
        lo_x, hi_x = sorted((sign * 1.0, sign * 0.9))
        p.collider((lo_x, 0, -2), (hi_x, 1.0, 1.9), "walls")
    return p


def forge() -> Piece:
    p = Piece("forge")
    # The hearth, a fire pan sunk in its top.
    hx, hz, hy = 1.1, 0.6, 0.8
    px, pz, pan = 0.75, 0.35, 0.1
    p.box((-hx, 0, -hz), (hx, hy, hz), "stone", skip=("-y", "+y"))
    for lo, hi in (((-hx, -hz), (hx, -pz)), ((-hx, pz), (hx, hz)), ((-hx, -pz), (-px, pz)), ((px, -pz), (hx, pz))):
        p.face([(lo[0], hy, lo[1]), (hi[0], hy, lo[1]), (hi[0], hy, hi[1]), (lo[0], hy, hi[1])], (0, 1, 0), "stone")
    for corners, out in (([(-px, hy, -pz), (px, hy, -pz), (px, hy - pan, -pz), (-px, hy - pan, -pz)], (0, 0, 1)),
                         ([(-px, hy, pz), (px, hy, pz), (px, hy - pan, pz), (-px, hy - pan, pz)], (0, 0, -1)),
                         ([(-px, hy, -pz), (-px, hy, pz), (-px, hy - pan, pz), (-px, hy - pan, -pz)], (1, 0, 0)),
                         ([(px, hy, -pz), (px, hy, pz), (px, hy - pan, pz), (px, hy - pan, -pz)], (-1, 0, 0)),
                         ([(-px, hy - pan, -pz), (px, hy - pan, -pz), (px, hy - pan, pz), (-px, hy - pan, pz)], (0, 1, 0))):
        p.face(corners, out, "iron")
    # The hood: a wooden frame just over head height, plaster sloping up to a flue against the wall behind.
    fx, fz, fy, beam = 1.3, 0.7, 2.05, 0.18
    p.box((-fx, fy, fz - 0.1), (fx, fy + beam, fz), "wood", skip=("-z",), scale=(2.0, 2.0), turn=True)
    for sign in (-1, 1):
        lo_x, hi_x = sorted((sign * fx, sign * (fx - 0.1)))
        p.box((lo_x, fy, -fz), (hi_x, fy + beam, fz - 0.1), "wood", skip=("-z",), scale=(2.0, 2.0), turn=True)
    top, tx, tz = 3.1, 0.45, -0.2
    hood_base = fy + beam
    slopes = [([(-fx, hood_base, fz), (fx, hood_base, fz), (tx, top, tz), (-tx, top, tz)], (0, 0.7, 1)),
              ([(-fx, hood_base, -fz), (-fx, hood_base, fz), (-tx, top, tz), (-tx, top, -fz)], (-1, 0.7, 0)),
              ([(fx, hood_base, -fz), (fx, hood_base, fz), (tx, top, tz), (tx, top, -fz)], (1, 0.7, 0))]
    for corners, out in slopes:
        p.face(corners, out, "plaster")
        p.face(corners, mul(out, -1), "plaster")  # the inside, seen from under the hood
    p.box((-tx, top, -fz), (tx, HEIGHT, tz), "plaster", skip=("-y", "-z"))  # the flue
    p.collider((-hx, 0, -hz), (hx, hy, hz))
    return p


def embers() -> Piece:
    """The coals in the forge's fire pan: placed where the forge is, they fill its pan, a bed with
    lumps of differing heights standing a little above the rim, so the glow shows from above."""
    p = Piece("embers")
    bed = 0.72
    p.face([(-0.75, bed, -0.35), (0.75, bed, -0.35), (0.75, bed, 0.35), (-0.75, bed, 0.35)], (0, 1, 0), "ember")
    half = 0.1
    for i in range(7):
        for j in range(3):
            x, z = -0.6 + 0.2 * i, -0.2 + 0.2 * j
            height = 0.04 + 0.05 * ((i * 7 + j * 3) % 5) / 4  # a fixed scatter, the same on every run
            lean = 0.03 * (((i + 2 * j) % 3) - 1)
            base = [(x - half, bed, z - half), (x + half, bed, z - half), (x + half, bed, z + half), (x - half, bed, z + half)]
            tip = (x + lean, bed + height, z - lean)
            for a, b in zip(base, base[1:] + base[:1]):
                p.face([a, b, tip], sub(mul(add(a, b), 0.5), (x, bed - 0.1, z)), "ember")
    return p


def anvil() -> Piece:
    p = Piece("anvil")
    p.lathe([(0.0, 0.24), (0.5, 0.24)], 8, "wood", turn=22.5, top=True)  # the stump
    p.box((-0.2, 0.5, -0.13), (0.2, 0.58, 0.13), "iron", skip=("-y",))  # foot
    p.box((-0.12, 0.58, -0.07), (0.12, 0.68, 0.07), "iron", skip=("-y", "+y"))  # waist
    p.box((-0.24, 0.68, -0.09), (0.3, 0.82, 0.09), "iron", skip=("-x",))  # body and face, the heel at +x
    base = [(-0.24, 0.68, -0.06), (-0.24, 0.68, 0.06), (-0.24, 0.82, 0.06), (-0.24, 0.82, -0.06)]
    tip = (-0.42, 0.8, 0.0)
    for a, b in zip(base, base[1:] + base[:1]):
        p.face([a, b, tip], sub(mul(add(a, b), 0.5), (-0.2, 0.75, 0.0)), "iron")  # the horn
    p.face([(-0.24, 0.68, -0.09), (-0.24, 0.68, 0.09), (-0.24, 0.82, 0.09), (-0.24, 0.82, -0.09)], (-1, 0, 0), "iron")
    p.collider((-0.42, 0, -0.24), (0.3, 0.82, 0.24))
    return p


def rack() -> Piece:
    p = Piece("rack")
    for sign in (-1, 1):
        x = sign * 0.9
        p.box((x - 0.04, 0, -0.04), (x + 0.04, 1.85, 0.04), "wood", skip=("-y",))  # upright
        p.box((x - 0.045, 0, -0.25), (x + 0.045, 0.08, 0.25), "wood", skip=("-y",))  # foot
    for y in (0.95, 1.62):  # rails
        p.box((-0.98, y, -0.035), (0.98, y + 0.07, 0.035), "wood", turn=True)
    # Swords, points on the floor in front, hilts against the lower rail.
    for x in (-0.6, -0.35, -0.1):
        foot, rest = (x, 0.02, 0.2), (x, 0.92, 0.045)
        p.beam(foot, rest, 0.045, 0.01, "iron", up=(0, 0, 1))  # blade
        along = unit(sub(rest, foot))
        guard = add(rest, mul(along, 0.01))
        p.beam(add(guard, (-0.09, 0, 0)), add(guard, (0.09, 0, 0)), 0.025, 0.025, "iron")
        p.beam(add(rest, mul(along, 0.02)), add(rest, mul(along, 0.17)), 0.03, 0.03, "wood")  # grip
    # Spears, butts on the floor, heads above the top rail.
    for x in (0.25, 0.5, 0.72):
        foot, top = (x, 0.0, 0.16), (x, 1.72, 0.045)
        p.beam(foot, top, 0.035, 0.035, "wood")
        along = unit(sub(top, foot))
        head = add(top, mul(along, 0.17))
        base = [add(top, (dx, 0, dz)) for dx, dz in ((-0.03, 0), (0, 0.012), (0.03, 0), (0, -0.012))]
        for a, b in zip(base, base[1:] + base[:1]):
            p.face([a, b, head], sub(mul(add(a, b), 0.5), top), "iron")
    p.collider((-1.0, 0, -0.25), (1.0, 1.85, 0.25))
    return p


def barrel() -> Piece:
    p = Piece("barrel")
    profile = [(0.0, 0.27), (0.15, 0.3), (0.45, 0.32), (0.75, 0.3), (0.9, 0.27)]
    p.lathe(profile, 12, "wood")
    p.lathe([(0.87, 0.255), (0.9, 0.255)], 12, "wood", inward=True)  # the chime, inside the rim
    p.lathe([(0.9, 0.27), (0.9, 0.255)], 12, "wood")
    p.lathe([(0.87, 0.255)], 12, "wood", top=True)  # the head, sunk in
    for y0, y1 in ((0.07, 0.13), (0.28, 0.34), (0.56, 0.62), (0.77, 0.83)):  # hoops
        def radius(y):
            for (ya, ra), (yb, rb) in zip(profile, profile[1:]):
                if ya <= y <= yb:
                    return ra + (rb - ra) * (y - ya) / (yb - ya) + 0.008
        p.lathe([(y0, radius(y0)), (y1, radius(y1))], 12, "iron")
    p.colliders.append(("world", [(0.32 * math.cos(math.pi * i / 4), y, 0.32 * math.sin(math.pi * i / 4))
                        for i in range(8) for y in (0.0, 0.9)]))
    return p


def bench() -> Piece:
    p = Piece("bench")
    p.box((-0.8, 0.44, -0.2), (0.8, 0.5, 0.2), "wood", turn=True)  # the seat, its planks along it
    for sign in (-1, 1):
        x = sign * 0.55
        p.box((x - 0.03, 0, -0.17), (x + 0.03, 0.44, 0.17), "wood", skip=("-y", "+y"))
    p.box((-0.52, 0.15, -0.03), (0.52, 0.21, 0.03), "wood", skip=("-x", "+x"), turn=True)  # stretcher
    p.collider((-0.8, 0, -0.2), (0.8, 0.5, 0.2))
    return p


def bars() -> Piece:
    p = Piece("bars")
    half = 0.0175
    for i in range(10):
        x = -0.9 + 0.2 * i
        p.box((x - half, 0, -half), (x + half, 2.4, half), "iron", skip=("-y",))
    for y in (0.12, 1.2, 2.25):
        p.box((-1.0, y - 0.03, -0.03), (1.0, y + 0.03, 0.03), "iron")
    p.collider((-1.0, 0, -0.05), (1.0, 2.4, 0.05), "walls")
    return p


def sconce() -> Piece:
    p = Piece("sconce")
    p.box((-0.05, 1.9, -0.2), (0.05, 2.2, -0.185), "iron", skip=("-z",))  # the plate on the wall
    cup_z = 0.12
    p.beam((0, 2.0, -0.185), (0, 2.19, cup_z), 0.03, 0.02, "iron", up=(1, 0, 0))  # the arm
    rings = [(2.18, 0.03), (2.34, 0.075)]
    p.lathe(rings, 6, "iron", centre=(0.0, cup_z), turn=90)  # the cup, open at the top
    p.lathe(rings, 6, "iron", centre=(0.0, cup_z), turn=90, inward=True)
    p.lathe([(2.12, 0.025), (2.45, 0.025)], 6, "wood", centre=(0.0, cup_z))  # the torch
    p.lathe([(2.45, 0.035), (2.6, 0.03)], 6, "wood", centre=(0.0, cup_z), top=True)  # its pitch-soaked head
    return p


# ---- the street ----------------------------------------------------------------------------------

def holed_face(p: Piece, x0: float, x1: float, y0: float, y1: float, z: float, holes, material: str) -> None:
    """The rectangle from (`x0`, `y0`) to (`x1`, `y1`) at depth `z`, looking toward +z, less the
    rectangular `holes` ((x0, x1, y0, y1) each): cut into columns at the holes' sides, each column a
    face for each run between holes."""
    xs = sorted({x0, x1} | {h[i] for h in holes for i in (0, 1)})
    ys = sorted({y0, y1} | {h[i] for h in holes for i in (2, 3)})
    for xa, xb in zip(xs, xs[1:]):
        start = None
        for ya, yb in zip(ys, ys[1:]):
            inside = any(h[0] <= xa and xb <= h[1] and h[2] <= ya and yb <= h[3] for h in holes)
            if not inside and start is None:
                start = ya
            if inside and start is not None:
                p.face([(xa, start, z), (xb, start, z), (xb, ya, z), (xa, ya, z)], (0, 0, 1), material)
                start = None
        if start is not None:
            p.face([(xa, start, z), (xb, start, z), (xb, y1, z), (xa, y1, z)], (0, 0, 1), material)


def recess(p: Piece, x0: float, x1: float, y0: float, y1: float, z: float, depth: float, material: str,
           back: str | None) -> None:
    """The reveals of an opening from (`x0`, `y0`) to (`x1`, `y1`) in a face at `z`, `depth` deep, and
    its back in `back` (none when the opening is left open)."""
    zb = z - depth
    p.face([(x0, y0, zb), (x0, y0, z), (x0, y1, z), (x0, y1, zb)], (1, 0, 0), material)
    p.face([(x1, y0, zb), (x1, y0, z), (x1, y1, z), (x1, y1, zb)], (-1, 0, 0), material)
    p.face([(x0, y1, zb), (x1, y1, zb), (x1, y1, z), (x0, y1, z)], (0, -1, 0), material)
    if y0 > 0:
        p.face([(x0, y0, zb), (x1, y0, zb), (x1, y0, z), (x0, y0, z)], (0, 1, 0), material)
    if back is not None:
        p.face([(x0, y0, zb), (x1, y0, zb), (x1, y1, zb), (x0, y1, zb)], (0, 0, 1), back)


def planked_door(p: Piece, x0: float, x1: float, y1: float, z: float) -> None:
    """A shut street door of planks from `x0` to `x1`, `y1` high, its face at `z`: planks with a dark
    joint between each, two iron straps with nails, and a ring."""
    planks = 4
    width = (x1 - x0) / planks
    for i in range(planks):
        a, b = x0 + i * width + 0.008, x0 + (i + 1) * width - 0.008
        p.face([(a, 0, z), (b, 0, z), (b, y1, z), (a, y1, z)], (0, 0, 1), "wood", scale=(2.0, 2.0))
    p.face([(x0, 0, z - 0.01), (x1, 0, z - 0.01), (x1, y1, z - 0.01), (x0, y1, z - 0.01)], (0, 0, 1), "iron")
    for y in (0.45, y1 - 0.5):
        p.box((x0 + 0.05, y - 0.03, z), (x1 - 0.05, y + 0.03, z + 0.012), "iron", skip=("-z",))
        for k in range(4):
            stud(p, x0 + 0.15 + k * (x1 - x0 - 0.3) / 3, y, z + 0.012, size=0.018, height=0.015)
    p.box((x1 - 0.22, 1.02, z), (x1 - 0.14, 1.1, z + 0.02), "iron", skip=("-z",))


def jamb_stones(p: Piece, x_in: float, side: int, top: float, z: float, proud: float) -> None:
    """Dressed stones, long and short in turn, up the side `side` (-1 left, 1 right) of an opening whose
    edge is at `x_in`, to `top`, standing `proud` of the face at `z`."""
    joint = 0.012
    y = 0.0
    k = 0
    while y < top - 0.05:
        height = min(0.55 if k % 2 == 0 else 0.5, top - y)
        width = 0.28 if k % 2 == 0 else 0.2
        lo_x, hi_x = sorted((x_in, x_in + side * width))
        p.box((lo_x, y, z), (hi_x, y + height - joint, z + proud), "stone", skip=("-y", "-z"))
        y += height
        k += 1


def house_ends_and_top(p: Piece, half: float, material: str) -> None:
    """The top of a front `2 * half` wide and its ends, for a run of fronts that stops short of anything."""
    z = WALL_HALF
    p.face([(-half, HEIGHT, -z), (half, HEIGHT, -z), (half, HEIGHT, z), (-half, HEIGHT, z)], (0, 1, 0), material)
    for sign in (-1, 1):
        x = sign * half
        p.face([(x, 0, -z), (x, 0, z), (x, HEIGHT, z), (x, HEIGHT, -z)], (sign, 0, 0), material)


def house_front() -> Piece:
    """A plastered house front, 4 m wide, on a stone plinth: a shut planked door in a dressed stone
    frame left of the middle, and above to the right a window with its shutters closed."""
    p = Piece("house_front")
    z = WALL_HALF
    door = (-1.3, -0.1, 0.0, 2.2)
    window = (0.4, 1.3, 2.45, 3.35)
    holed_face(p, -2, 2, 0.5, HEIGHT, z, [(door[0] - 0.3, door[1] + 0.3, 0, 2.5), window], "plaster")
    holed_face(p, -2, 2, 0, 0.5, z, [(door[0] - 0.3, door[1] + 0.3, 0, 2.5)], "stone")
    # The door's surround: jamb stones each side and a lintel, the wall's face behind them in stone.
    p.face([(door[0] - 0.3, 0, z), (door[0], 0, z), (door[0], 2.5, z), (door[0] - 0.3, 2.5, z)], (0, 0, 1), "stone")
    p.face([(door[1], 0, z), (door[1] + 0.3, 0, z), (door[1] + 0.3, 2.5, z), (door[1], 2.5, z)], (0, 0, 1), "stone")
    p.face([(door[0], door[3], z), (door[1], door[3], z), (door[1], 2.5, z), (door[0], 2.5, z)], (0, 0, 1), "stone")
    jamb_stones(p, door[0], -1, door[3], z, 0.05)
    jamb_stones(p, door[1], 1, door[3], z, 0.05)
    p.box((door[0] - 0.3, door[3], z), (door[1] + 0.3, 2.55, z + 0.05), "stone", skip=("-z",))
    recess(p, door[0], door[1], 0, door[3], z, 0.14, "stone", None)
    planked_door(p, door[0], door[1], door[3], z - 0.14)
    # The window: shut shutters in a shallow reveal, on a stone sill.
    recess(p, window[0], window[1], window[2], window[3], z, 0.12, "stone", "iron")
    mid = (window[0] + window[1]) / 2
    for lo_x, hi_x in ((window[0] + 0.01, mid - 0.012), (mid + 0.012, window[1] - 0.01)):
        p.box((lo_x, window[2] + 0.01, z - 0.1), (hi_x, window[3] - 0.01, z - 0.07), "wood", skip=("-z", "-y"),
              scale=(1.0, 1.0))
        for y in (window[2] + 0.18, window[3] - 0.18):
            p.box((lo_x + 0.03, y - 0.03, z - 0.07), (hi_x - 0.03, y + 0.03, z - 0.05), "wood", skip=("-z",), turn=True)
    p.box((window[0] - 0.1, window[2] - 0.08, z), (window[1] + 0.1, window[2], z + 0.08), "stone", skip=("-z",))
    house_ends_and_top(p, 2.0, "plaster")
    p.collider((-2, 0, -z), (2, HEIGHT, z), "walls")
    return p


def house_front_b() -> Piece:
    """A house front, 4 m wide, of brick below a timber beam and plaster above: a shut planked door
    right of the middle under a brick lintel, a barred window low on the left, and over it a window
    whose shutters stand open against the wall, its back plastered (where a fire inside shows, see
    `window_glow`)."""
    p = Piece("house_front_b")
    z = WALL_HALF
    beam = 2.6
    door = (0.3, 1.5, 0.0, 2.25)
    low = (-1.5, -0.7, 1.0, 1.8)
    high = UPPER_WINDOW
    holed_face(p, -2, 2, 0, beam, z, [door, low], "brick")
    holed_face(p, -2, 2, beam, HEIGHT, z, [high], "plaster")
    p.box((-2, beam - 0.08, z), (2, beam + 0.08, z + 0.06), "wood", skip=("-z",), turn=True)
    for sign in (-1, 1):  # timber posts up the upper storey's ends
        lo_x, hi_x = sorted((sign * 2.0, sign * 1.85))
        p.box((lo_x, beam + 0.08, z), (hi_x, HEIGHT, z + 0.04), "wood", skip=("-z", "+y"))
    p.box((door[0] - 0.12, door[3], z), (door[1] + 0.12, door[3] + 0.22, z + 0.04), "brick", skip=("-z",), turn=True)
    recess(p, door[0], door[1], 0, door[3], z, 0.16, "brick", None)
    planked_door(p, door[0], door[1], door[3], z - 0.16)
    # The low window: a grille of square bars in a reveal, dark behind.
    recess(p, low[0], low[1], low[2], low[3], z, 0.15, "brick", "iron")
    for k in range(4):
        x = low[0] + 0.1 + k * (low[1] - low[0] - 0.2) / 3
        p.box((x - 0.015, low[2], z - 0.06), (x + 0.015, low[3], z - 0.03), "iron", skip=("-y", "+y", "-z"))
    p.box((low[0], 1.38, z - 0.06), (low[1], 1.42, z - 0.03), "iron", skip=("-x", "+x", "-z"))
    p.box((low[0] - 0.08, low[2] - 0.07, z), (low[1] + 0.08, low[2], z + 0.06), "stone", skip=("-z",))
    # The high window, open: its reveal and plastered back, the two shutters folded back on the wall.
    recess(p, high[0], high[1], high[2], high[3], z, WINDOW_DEPTH, "plaster", "plaster")
    width = (high[1] - high[0]) / 2
    for lo_x, hi_x in ((high[0] - width - 0.02, high[0] - 0.02), (high[1] + 0.02, high[1] + width + 0.02)):
        p.box((lo_x, high[2], z), (hi_x, high[3], z + 0.04), "wood", skip=("-z",), scale=(1.0, 1.0))
        p.box((lo_x + 0.04, high[2] + 0.15, z + 0.04), (hi_x - 0.04, high[2] + 0.21, z + 0.06), "wood", skip=("-z",), turn=True)
    p.box((high[0] - 0.08, high[2] - 0.07, z), (high[1] + 0.08, high[2], z + 0.08), "stone", skip=("-z",))
    house_ends_and_top(p, 2.0, "plaster")
    p.collider((-2, 0, -z), (2, HEIGHT, z), "walls")
    return p


UPPER_WINDOW = (-1.45, -0.55, 2.75, 3.5)  # house_front_b's open window: x from, to, y from, to
WINDOW_DEPTH = 0.15  # how deep its reveal is


def window_glow() -> Piece:
    """The glow of a fire inside a house, for the back of `house_front_b`'s open window: placed at the
    house's origin, 1 m left of it and 0.14 m deep in the wall, it lies just in front of the
    window's plastered back."""
    p = Piece("window_glow")
    half = (UPPER_WINDOW[1] - UPPER_WINDOW[0]) / 2
    p.face([(-half, UPPER_WINDOW[2], 0), (half, UPPER_WINDOW[2], 0), (half, UPPER_WINDOW[3], 0), (-half, UPPER_WINDOW[3], 0)],
           (0, 0, 1), "ember")
    return p


SETT_SCALE = 1.6  # metres per repeat of the stone texture on the street: courses about 0.3 m, setts' size
# Each street floor variant's four 1 m patches: a quarter turn of the texture, and its phase (u, v).
SETT_PATCHES = {
    "street_floor": [(0, 0.0, 0.0), (1, 0.37, 0.11), (1, 0.71, 0.53), (0, 0.19, 0.82)],
    "street_floor_b": [(1, 0.53, 0.29), (0, 0.84, 0.66), (0, 0.08, 0.41), (1, 0.62, 0.95)],
    "street_floor_c": [(0, 0.45, 0.73), (1, 0.12, 0.38), (0, 0.91, 0.17), (1, 0.27, 0.58)],
}


def setts(p: Piece, variant: str, x0: float, x1: float, z0: float, z1: float, y: float = 0.0) -> None:
    """The top of a 2 m street square from (`x0`, `z0`) to (`x1`, `z1`), at `y`, laid in four patches
    of setts, each with the stone texture at `SETT_SCALE`, turned and shifted its own way, so that no
    course runs on from one patch to the next and the street reads as setts laid by hand, not as rows."""
    k = 0
    for i in range(2):
        for j in range(2):
            turn, du, dv = SETT_PATCHES[variant][k]
            k += 1
            ax, bx = x0 + (x1 - x0) * i / 2, x0 + (x1 - x0) * (i + 1) / 2
            az, bz = z0 + (z1 - z0) * j / 2, z0 + (z1 - z0) * (j + 1) / 2
            corners = [(ax, y, az), (bx, y, az), (bx, y, bz), (ax, y, bz)]
            uvs = []
            for cx, _, cz in corners:
                u, v = cx / SETT_SCALE, -cz / SETT_SCALE
                if turn:
                    u, v = v, -u
                uvs.append((u + du, v + dv))
            p.face(corners, (0, 1, 0), "stone", uvs=uvs)


def street_floor(name: str = "street_floor") -> Piece:
    """A 2 m square of the street, in setts; three variants (`SETT_PATCHES`), each placed turned by a
    quarter turn or not, so the floor does not repeat."""
    p = Piece(name)
    setts(p, name, -1, 1, -1, 1)
    p.box((-1, -0.1, -1), (1, 0, 1), "stone", skip=("-y", "+y"))
    p.collider((-1, -0.1, -1), (1, 0, 1))
    return p


def street_drain() -> Piece:
    """A 2 m square of the street with its drain down the middle along x: a shallow channel 0.4 m wide,
    sunk 4 cm and lined with long stones laid along it, setts either side."""
    p = Piece("street_drain")
    half, sink = 0.2, 0.04
    for z0, z1 in ((-1, -half), (half, 1)):
        p.face([(-1, 0, z0), (1, 0, z0), (1, 0, z1), (-1, 0, z1)], (0, 1, 0), "stone",
               uvs=[(x / SETT_SCALE + 0.3, -z / SETT_SCALE + 0.6) for x, _, z in [(-1, 0, z0), (1, 0, z0), (1, 0, z1), (-1, 0, z1)]])
    # The channel: its two sloping sides and its bed, the stones' courses running along it.
    p.face([(-1, -sink, -0.08), (1, -sink, -0.08), (1, -sink, 0.08), (-1, -sink, 0.08)], (0, 1, 0), "stone", scale=(0.9, 0.3))
    for sign in (-1, 1):
        a, b = sorted((sign * half, sign * 0.08))
        ya, yb = (0.0, -sink) if sign < 0 else (-sink, 0.0)
        p.face([(-1, ya, a), (1, ya, a), (1, yb, b), (-1, yb, b)], (0, 1, -sign * 0.2), "stone", scale=(0.9, 0.3))
    p.box((-1, -0.1, -1), (1, 0, 1), "stone", skip=("-y", "+y"))
    p.collider((-1, -0.1, -1), (1, 0, 1))
    return p


def eave(width: float = 2.0) -> Piece:
    """The edge of a roof over a 4 m wall or front, so the run ends against the night as eaves do: a
    timber fascia 0.4 m out over the street, and the roof rising behind at about thirty degrees, its
    tiles laid in rows with a ridge of round tiles down each joint."""
    p = Piece("eave")
    half = width / 2
    front, back = (0.65, 4.0), (-1.0, 4.9)  # (z, y) of the roof's lower and upper edges
    slope = math.dist(front, back)
    su, sv = 1.0, 0.5
    p.face([(-half, front[1], front[0]), (half, front[1], front[0]), (half, back[1], back[0]), (-half, back[1], back[0])],
           (0, 1, 0.5), "brick", uvs=[(-half / su, 0), (half / su, 0), (half / su, slope / sv), (-half / su, slope / sv)])
    # The fascia under the roof's front edge, and the gable ends of the roof.
    p.box((-half, 3.85, WALL_HALF), (half, 4.0, front[0]), "wood", skip=("-z", "+y"), turn=True)
    for sign in (-1, 1):
        x = sign * half
        p.face([(x, 4.0, front[0]), (x, 4.0, back[0]), (x, back[1], back[0])], (sign, 0, 0), "plaster")
    # Round tiles down the roof, each a ridge 0.05 m high over a joint.
    along = unit((0.0, back[1] - front[1], back[0] - front[0]))
    normal = unit((0.0, front[0] - back[0], back[1] - front[1]))
    lift = mul(normal, 0.05)
    count = round(width / 0.25)
    for k in range(count):
        x = -half + (k + 0.5) * width / count
        lo, hi = (x, front[1], front[0]), (x, back[1], back[0])
        for side in (-1, 1):
            edge_lo, edge_hi = add(lo, (side * 0.07, 0, 0)), add(hi, (side * 0.07, 0, 0))
            p.face([edge_lo, edge_hi, add(hi, lift), add(lo, lift)], add((side, 0, 0), normal), "brick",
                   uvs=[(0, 0), (slope / sv, 0), (slope / sv, 0.1), (0, 0.1)])
        p.face([add(lo, (-0.07, 0, 0)), add(lo, (0.07, 0, 0)), add(lo, lift)], mul(along, -1), "brick")
    return p


def well() -> Piece:
    """A round stone well-head with water dark inside it, two posts and a beam, a windlass and a
    bucket hanging on its rope."""
    p = Piece("well")
    sides, outer, inner, top = 12, 0.78, 0.56, 0.8
    p.lathe([(0.0, outer), (top, outer)], sides, "stone", turn=15)
    p.lathe([(0.35, inner), (top, inner)], sides, "stone", turn=15, inward=True)
    for i in range(sides):  # the curb's top, a ring
        a, b = math.radians(15) + 2 * math.pi * i / sides, math.radians(15) + 2 * math.pi * (i + 1) / sides
        p.face([(outer * math.cos(a), top, outer * math.sin(a)), (outer * math.cos(b), top, outer * math.sin(b)),
                (inner * math.cos(b), top, inner * math.sin(b)), (inner * math.cos(a), top, inner * math.sin(a))], (0, 1, 0), "stone")
    p.face([(inner * math.cos(math.radians(15) + 2 * math.pi * i / sides), 0.35, inner * math.sin(math.radians(15) + 2 * math.pi * i / sides))
            for i in range(sides)], (0, 1, 0), "iron")  # the water
    for sign in (-1, 1):
        x = sign * 0.66
        p.box((x - 0.06, top, -0.06), (x + 0.06, 2.05, 0.06), "wood", skip=("-y",))
    p.box((-0.78, 2.05, -0.07), (0.78, 2.2, 0.07), "wood", turn=True)
    p.beam((-0.6, 1.72, 0.0), (0.6, 1.72, 0.0), 0.12, 0.12, "wood")  # the windlass
    p.box((0.6, 1.69, -0.02), (0.75, 1.75, 0.02), "iron")  # its crank
    p.beam((0.1, 1.68, 0.0), (0.1, 1.22, 0.0), 0.02, 0.02, "wood", up=(0, 0, 1))  # the rope
    p.lathe([(0.98, 0.1), (1.22, 0.13)], 8, "wood", centre=(0.1, 0.0))  # the bucket
    p.lathe([(1.22, 0.13), (1.22, 0.11)], 8, "iron", centre=(0.1, 0.0))
    p.colliders.append(("world", [(0.8 * math.cos(math.pi * i / 4), y, 0.8 * math.sin(math.pi * i / 4))
                        for i in range(8) for y in (0.0, top)]))
    return p


def wheel(p: Piece, x: float, y: float, z: float, radius: float) -> None:
    """A spoked cart wheel in the plane x-y at `z`: a rim of twelve felloes, six spokes and a hub."""
    rim = 0.07
    points = [(x + radius * math.cos(2 * math.pi * i / 12), y + radius * math.sin(2 * math.pi * i / 12), z) for i in range(13)]
    for a, b in zip(points, points[1:]):
        p.beam(a, b, rim, 0.08, "wood", up=(0, 0, 1), caps=False)
    for i in range(6):
        a = 2 * math.pi * (i + 0.5) / 6
        p.beam((x, y, z), (x + (radius - rim / 2) * math.cos(a), y + (radius - rim / 2) * math.sin(a), z), 0.04, 0.04, "wood",
               up=(0, 0, 1), caps=False)
    side = 1 if z > 0 else -1
    p.box((x - 0.09, y - 0.09, min(z, z + side * 0.1)), (x + 0.09, y + 0.09, max(z, z + side * 0.1)), "wood")


def cart() -> Piece:
    """A two-wheeled cart, whole, burning: its bed full of glowing coals and charred boards, the
    shafts down on the cobbles in front (+x)."""
    p = Piece("cart")
    radius = 0.5
    bed = (-1.6, 0.2)  # x of its back and front
    p.box((bed[0], 0.55, -0.6), (bed[1], 0.65, 0.6), "wood", turn=True)  # the floor of the bed
    for sign in (-1, 1):  # its sides, and the boards at back and front
        lo_z, hi_z = sorted((sign * 0.6, sign * 0.54))
        p.box((bed[0], 0.65, lo_z), (bed[1], 0.95, hi_z), "wood", skip=("-y",), turn=True)
    for x0, x1 in ((bed[0], bed[0] + 0.06), (bed[1] - 0.06, bed[1])):
        p.box((x0, 0.65, -0.54), (x1, 0.9, 0.54), "wood", skip=("-y",))
    # The load, burning: a bed of coals with lumps standing up, and boards fallen across it.
    level = 0.75
    p.face([(bed[0] + 0.06, level, -0.54), (bed[1] - 0.06, level, -0.54), (bed[1] - 0.06, level, 0.54), (bed[0] + 0.06, level, 0.54)],
           (0, 1, 0), "ember")
    for i in range(7):
        for j in range(4):
            x, zz = bed[0] + 0.22 + 0.22 * i, -0.39 + 0.26 * j
            h = 0.05 + 0.07 * ((i * 5 + j * 3) % 4) / 3
            base = [(x - 0.1, level, zz - 0.1), (x + 0.1, level, zz - 0.1), (x + 0.1, level, zz + 0.1), (x - 0.1, level, zz + 0.1)]
            tip = (x + 0.02 * ((i + j) % 3 - 1), level + h, zz)
            for a, b in zip(base, base[1:] + base[:1]):
                p.face([a, b, tip], sub(mul(add(a, b), 0.5), (x, level - 0.1, zz)), "ember")
    for (x0, z0), (x1, z1) in (((-1.45, -0.4), (-0.3, 0.35)), ((-1.0, 0.45), (0.05, -0.2)), ((-1.5, 0.1), (-0.8, -0.5))):
        p.beam((x0, level + 0.06, z0), (x1, level + 0.12, z1), 0.12, 0.04, "wood")
    for sign in (-1, 1):
        wheel(p, -0.7, radius, sign * 0.71, radius - 0.035)
    p.beam((-0.7, radius, -0.7), (-0.7, radius, 0.7), 0.08, 0.08, "wood", up=(1, 0, 0))  # the axle
    for sign in (-1, 1):
        p.beam((bed[1] - 0.3, 0.6, sign * 0.42), (1.56, 0.06, sign * 0.36), 0.08, 0.08, "wood", up=(0, 0, 1))
    p.collider((bed[0], 0, -0.85), (bed[1], 1.0, 0.85))
    p.collider((bed[1], 0, -0.48), (1.6, 0.6, 0.48))
    return p


def school_door() -> Piece:
    """The side door of the School: a stone front 4 m wide, its doorway (1.4 by 2.4, for the door
    scene's leaf) in dressed stone under a horseshoe arch of stone and brick in an alfiz, a plastered
    field round the arch. A wall stands behind the doorway, so the door is the only way through."""
    p = Piece("school_door")
    z = WALL_HALF
    hw, h = 0.7, 2.4
    below = 1 / 3
    start = math.asin(below)
    r = hw / math.cos(start)
    cy = h + r * below
    ring, outer = 0.25, r + 0.25
    x_in, top = outer + 0.04, cy + outer + 0.04
    x_out, top_out = x_in + 0.08, top + 0.08
    holed_face(p, -2, 2, 0, HEIGHT, z, [(-x_out, x_out, h, top_out), (-hw - 0.28, hw + 0.28, 0, h)], "stone")
    # Behind the jamb stones and in the alfiz: the wall, the plastered field.
    for sign in (-1, 1):
        lo_x, hi_x = sorted((sign * hw, sign * (hw + 0.28)))
        p.face([(lo_x, 0, z), (hi_x, 0, z), (hi_x, h, z), (lo_x, h, z)], (0, 0, 1), "stone")
        lo_x, hi_x = sorted((sign * x_in, sign * x_out))
        p.box((lo_x, h, z), (hi_x, top, z + 0.025), "brick", skip=("-z", "-y", "+y"))
    p.box((-x_out, top, z), (x_out, top_out, z + 0.025), "brick", skip=("-z",), turn=True)
    p.face([(-x_in, h, z), (x_in, h, z), (x_in, top, z), (-x_in, top, z)], (0, 0, 1), "plaster")
    # The ring, alternating stone and brick, standing proud; within it, over the door, the tympanum.
    voussoirs = 13
    angles = [-start + (math.pi + 2 * start) * k / (2 * voussoirs) for k in range(2 * voussoirs + 1)]
    front = z + 0.04

    def at(radius, a, depth):
        return (radius * math.cos(a), cy + radius * math.sin(a), depth)

    p.face([(-hw, h, z + 0.005)] + [at(r, a, z + 0.005) for a in reversed(angles)][1:-1] + [(hw, h, z + 0.005)], (0, 0, 1), "plaster")
    for v in range(voussoirs):
        material = ("stone", "brick")[v % 2]
        angs = angles[2 * v:2 * v + 3]
        su, sv = SCALE[material]
        rim = [(r, a) for a in angs] + [(outer, a) for a in reversed(angs)]
        p.face([at(rho, a, front) for rho, a in rim], (0, 0, 1), material,
               uvs=[((rho - r) / su, (r + outer) / 2 * a / sv) for rho, a in rim])
        for rho, out in ((r, -1), (outer, 1)):
            for a, b in zip(angs, angs[1:]):
                mid = (a + b) / 2
                p.face([at(rho, a, z), at(rho, b, z), at(rho, b, front), at(rho, a, front)], (out * math.cos(mid), out * math.sin(mid), 0),
                       material)
    # Dressed stones up the jambs, the imposts the arch springs from, the doorway's reveals.
    for sign in (-1, 1):
        jamb_stones(p, sign * hw, sign, h - 0.12, z, 0.05)
        lo_x, hi_x = sorted((sign * (hw - 0.04), sign * (hw + 0.34)))
        p.box((lo_x, h - 0.12, z), (hi_x, h, z + 0.06), "stone", skip=("-z",))
    recess(p, -hw, hw, 0, h, z, 2 * WALL_HALF, "stone", None)
    house_ends_and_top(p, 2.0, "stone")
    p.collider((-2, 0, -z), (-hw, HEIGHT, z), "walls")
    p.collider((hw, 0, -z), (2, HEIGHT, z), "walls")
    p.collider((-hw, h, -z), (hw, HEIGHT, z), "walls")
    p.collider((-hw, 0, -z), (hw, h, -z + 0.1), "walls")
    return p


RIVER_HALF = 0.75  # half the river wall's thickness
RIVER_HEIGHT = 6.0  # to its wall-walk


def battlements(p: Piece, half: float) -> None:
    """Merlons along the river side (-z) of a wall-walk `2 * half` long, one to each metre."""
    for k in range(round(2 * half)):
        x = -half + k + 0.5
        p.box((x - 0.27, RIVER_HEIGHT, -RIVER_HALF), (x + 0.27, RIVER_HEIGHT + 0.8, -RIVER_HALF + 0.45), "stone", skip=("-y",))


def river_wall() -> Piece:
    """The city wall over the river, 2 m of it: big coursed stone on a sloping foot, 6 m to the
    wall-walk, merlons along its far side."""
    p = Piece("river_wall")
    z, foot, batter = RIVER_HALF, 1.2, 0.15
    big = (3.0, 1.5)
    p.face([(-1, foot, z), (1, foot, z), (1, RIVER_HEIGHT, z), (-1, RIVER_HEIGHT, z)], (0, 0, 1), "stone", scale=big)
    p.face([(-1, 0, z + batter), (1, 0, z + batter), (1, foot, z), (-1, foot, z)], (0, 0.12, 1), "stone", scale=big)
    p.face([(-1, RIVER_HEIGHT, -z), (1, RIVER_HEIGHT, -z), (1, RIVER_HEIGHT, z), (-1, RIVER_HEIGHT, z)], (0, 1, 0), "stone", scale=big)
    for sign in (-1, 1):
        x = sign * 1.0
        p.face([(x, 0, -z), (x, 0, z + batter), (x, foot, z), (x, RIVER_HEIGHT, z), (x, RIVER_HEIGHT, -z)], (sign, 0, 0), "stone",
               scale=big)
    battlements(p, 1.0)
    p.collider((-1, 0, -z), (1, RIVER_HEIGHT, z), "walls")
    p.collider((-1, 0, z), (1, foot, z + batter), "walls")
    return p


def gate_arch() -> Piece:
    """The Tagus gate: 4 m of the river wall pierced by a horseshoe arch 2.6 m wide, its voussoirs of
    stone and brick in an alfiz, merlons above. The passage under it runs through the wall's thickness
    to the dark beyond, where a barrier on the walls layer keeps units in (the river is not shown)."""
    p = arch_bay("gate_arch", half=2.0, opening=1.3, below=1 / 3, ring=0.4, voussoirs=17, ring_materials=["stone", "brick"],
                 wall_material="stone", alfiz=True, chamfer=0.015, impost=3.0, height=RIVER_HEIGHT, bay_half=RIVER_HALF,
                 layer="walls")
    battlements(p, 2.0)
    p.collider((-1.3, 0, -RIVER_HALF), (1.3, 3.0, -RIVER_HALF + 0.2), "walls")
    return p


def gate_leaf() -> Piece:
    """One leaf of the Tagus gate, 1.3 m wide and 3 m high, of thick planks with iron bands both sides:
    its origin is its hinge (its edge at x = 0), so it swings about it."""
    p = Piece("gate_leaf")
    t = 0.06
    p.box((0, 0, -t), (1.3, 3.0, t), "wood", skip=("-y",), scale=(2.0, 2.0))
    for y in (0.4, 1.5, 2.6):
        p.box((0.02, y - 0.05, -t - 0.015), (1.28, y + 0.05, t + 0.015), "iron", skip=("-x",))
    p.collider((0, 0, -t), (1.3, 3.0, t), "walls")
    return p


# ---- the Cave of Hercules -----------------------------------------------------------------------

BED = -0.55  # the cistern's floor under its water
WATER_FACE = -0.30  # the water's face, where a room lays its surface: two steps of each flight show over it
PIER_HALF = 0.4  # half a cistern pier's shaft
CISTERN_IMPOST = 2.45


def prism(p: Piece, outline, y0: float, y1: float, material: str, top=True, bottom=False) -> None:
    """An upright prism over the flat (x, z) `outline` (counter-clockwise seen from above), from `y0` to
    `y1`: its sides, its top unless `top` is false, its bottom if `bottom`."""
    n = len(outline)
    for i in range(n):
        (ax, az), (bx, bz) = outline[i], outline[(i + 1) % n]
        out = (bz - az, 0.0, -(bx - ax))
        mid = ((ax + bx) / 2, (az + bz) / 2)
        centre = (sum(x for x, _ in outline) / n, sum(z for _, z in outline) / n)
        if dot(out, (mid[0] - centre[0], 0.0, mid[1] - centre[1])) < 0:
            out = mul(out, -1)
        p.face([(ax, y0, az), (bx, y0, bz), (bx, y1, bz), (ax, y1, az)], out, material)
    if top:
        p.face([(x, y1, z) for x, z in outline], (0, 1, 0), material)
    if bottom:
        p.face([(x, y0, z) for x, z in outline], (0, -1, 0), material)


def cistern_pier() -> Piece:
    """A pier of the cistern, standing in its water: a stone footing from the bed up past the water to
    the floor's level, a brick shaft, a stone impost the arches spring from, and a stone cap."""
    p = Piece("cistern_pier")
    h = PIER_HALF
    p.box((-0.5, -0.6, -0.5), (0.5, 0.0, 0.5), "stone", skip=("-y",), scale=(1.0, 1.0))
    wet_band(p, 0.5, 0.5, 0.0)
    p.box((-h, 0.0, -h), (h, CISTERN_IMPOST - 0.25, h), "brick", skip=("-y", "+y"))
    p.box((-0.48, CISTERN_IMPOST - 0.25, -0.48), (0.48, CISTERN_IMPOST, 0.48), "stone", skip=())
    p.box((-h, CISTERN_IMPOST, -h), (h, 3.8, h), "brick", skip=("-y", "+y"))
    p.box((-0.5, 3.8, -0.5), (0.5, 4.0, 0.5), "stone", skip=("-y",))
    stacked(p, (-0.5, -0.6, -0.5), (0.5, 4.0, 0.5))
    return p


def wet_band(p: Piece, hx: float, hz: float, cz: float) -> None:
    """The dark wet band on a footing `2 * hx` by `2 * hz` (its middle at z = `cz`) standing in the
    water: from the water's face up a hand's breadth, a hair proud of the stone."""
    p.box((-hx - 0.005, WATER_FACE - 0.02, cz - hz - 0.005), (hx + 0.005, WATER_FACE + 0.16, cz + hz + 0.005), "iron",
          skip=("-y", "+y"), scale=(1.0, 1.0))


def stacked(p: Piece, lo, hi, layer: str = "world", cut: float = 0.9) -> None:
    """A tall blocking box from `lo` to `hi` as two, one over the other at height `cut`, so that a bake
    that looks no higher than a metre or two sees the lower one's top and takes it as solid."""
    p.collider(lo, (hi[0], cut, hi[2]), layer)
    p.collider((lo[0], cut, lo[2]), hi, layer)


def cistern_arch() -> Piece:
    """The arch between two cistern piers 4 m apart (their middles at x = -2 and 2): a half-round ring
    of radial brick springing from their imposts, nothing above it, so that from above it reads as an
    arch over the water and not as a deck. It is overhead: it blocks nothing."""
    p = Piece("cistern_arch")
    r, ring, t = 2.0 - PIER_HALF, 0.36, 0.35
    steps = 14
    angles = [math.pi * k / steps for k in range(steps + 1)]
    su, sv = SCALE["brick"]

    def at(radius, a, z):
        return (radius * math.cos(a), CISTERN_IMPOST + radius * math.sin(a), z)

    for k, (a, b) in enumerate(zip(angles, angles[1:])):
        joint = 0.012  # a dark joint between voussoirs: each one a little short of the next
        a, b = a + joint / r, b - joint / r
        mid = (a + b) / 2
        for side in (1, -1):
            quad = [(r, a), (r + ring, a), (r + ring, b), (r, b)]
            p.face([at(rho, ph, side * t) for rho, ph in quad], (0, 0, side), "brick",
                   uvs=[((rho - r) / su, (r + ring / 2) * ph / sv) for rho, ph in quad])
        p.face([at(r + ring, a, -t), at(r + ring, b, -t), at(r + ring, b, t), at(r + ring, a, t)],
               (math.cos(mid), math.sin(mid), 0), "brick" if k % 2 else "stone")  # the extrados, seen from above
        p.face([at(r, a, -t), at(r, a, t), at(r, b, t), at(r, b, -t)], (-math.cos(mid), -math.sin(mid), 0), "brick",
               uvs=[(-t / su, r * a / sv), (t / su, r * a / sv), (t / su, r * b / sv), (-t / su, r * b / sv)])
        for ph, toward in ((a, -1), (b, 1)):  # its joint faces
            p.face([at(r, ph, -t), at(r + ring, ph, -t), at(r + ring, ph, t), at(r, ph, t)],
                   (-toward * math.sin(ph), toward * math.cos(ph), 0), "brick")
    return p


def voussoir(p: Piece, centre, radius: float, a: float, b: float, depth: float, thick: float, tilt: float,
             material: str) -> None:
    """One wedge of an arch's ring, between angles `a` and `b` of a ring of `radius` (`depth` deep), `thick`
    through, its ring lying in a plane through `centre` tilted `tilt` radians from flat about x: fallen."""
    ct, st = math.cos(tilt), math.sin(tilt)

    def at(rho, ph, w):
        x, v = rho * math.cos(ph), rho * math.sin(ph)
        return add(centre, (x, v * st + w * ct, v * ct - w * st))

    corners = [(radius, a), (radius + depth, a), (radius + depth, b), (radius, b)]
    for w in (-thick / 2, thick / 2):
        p.face([at(rho, ph, w) for rho, ph in corners], (0, ct if w > 0 else -ct, -st if w > 0 else st), material)
    for (r0, p0), (r1, p1) in zip(corners, corners[1:] + corners[:1]):
        a0, a1, b0 = at(r0, p0, -thick / 2), at(r1, p1, -thick / 2), at(r0, p0, thick / 2)
        middle = mul(add(add(a0, a1), mul(at(r1, p1, thick / 2), 1)), 1 / 3)
        out = sub(middle, add(centre, (0.0, 0.0, 0.0)))
        p.face([a0, a1, at(r1, p1, thick / 2), b0], out, material)


def collapsed_arch() -> Piece:
    """Where a pier of the cistern gave way: its stump standing in the water at -z, a length of its arch's
    ring fallen across the floor toward +z and broken in two, and loose voussoirs and dressed blocks
    scattered round it. Its body is one tall box over the
    stump and the heap, so it blocks both units and bolts: cover."""
    p = Piece("collapsed_arch")
    # The stump: footing in the water, its wet band, the brick shaft broken off at two heights.
    p.box((-0.5, -0.6, -2.0), (0.5, 0.0, -1.0), "stone", skip=("-y",), scale=(1.0, 1.0))
    wet_band(p, 0.5, 0.5, -1.5)
    p.box((-0.4, 0.0, -1.9), (0.4, 1.4, -1.1), "brick", skip=("-y",))
    p.box((-0.4, 1.4, -1.9), (0.05, 2.0, -1.1), "brick", skip=("-y",))
    p.box((-0.48, 1.38, -1.98), (0.48, 1.46, -1.02), "stone")  # what is left of its impost
    # The fallen ring, broken in two where a voussoir is gone: three still in order by the stump, steeply
    # tilted, and four beyond the break, pitched over the other way and sunk to their middle in the floor,
    # so the whole reads as fallen stone and no length of it as a way across.
    for k in range(7):
        if k == 3:
            continue
        a = math.radians(25 + k * 19)
        material = ("brick", "stone")[k % 2]
        if k < 3:
            voussoir(p, (0.0, 0.3, 0.15), 1.05, a, a + math.radians(17), 0.36, 0.34, math.radians(48), material)
        else:
            voussoir(p, (0.3, -0.22, 0.55), 1.05, a, a + math.radians(17), 0.36, 0.34, math.radians(112), material)
    # Loose voussoirs and dressed blocks, at fixed places and turns, the same on every run.
    blocks = [((-0.75, 0.0, -0.6), 0.5, 0.3, 0.35, 15), ((0.7, 0.0, -0.5), 0.45, 0.25, 0.3, -30), ((-0.6, 0.0, 1.3), 0.4, 0.28, 0.3, 40),
              ((0.75, 0.0, 1.0), 0.35, 0.22, 0.32, -10), ((0.25, 0.25, -0.75), 0.4, 0.22, 0.3, 60), ((-0.2, 0.0, 1.65), 0.3, 0.2, 0.26, 5)]
    for k, ((x, y, z), w, h, d, turn) in enumerate(blocks):
        c, sn = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        corners = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
        outline = [(x + cx * c - cz * sn, z + cx * sn + cz * c) for cx, cz in corners]
        prism(p, outline, y, y + h, ("stone", "brick")[k % 2])
    stacked(p, (-1.0, -0.6, -2.0), (1.0, 2.2, 1.8))
    return p


def water_surface() -> Piece:
    """Four metres square of standing water, seen from above only."""
    p = Piece("water_surface")
    p.face([(-2, 0, -2), (2, 0, -2), (2, 0, 2), (-2, 0, 2)], (0, 1, 0), "water")
    return p


def water_steps() -> Piece:
    """Steps from dry ground down into the water, 2 m of them: the floor's edge at z = 0.5, falling toward
    -z to the bed (`BED`) at z = -0.5. The two top steps are pale kerb stones standing over the water's
    face (`WATER_FACE`), the edge as seen from above; two more go down under it. Its body is a ramp, so
    a unit walks down it as the navmesh does."""
    p = Piece("water_steps")
    treads = [(0.5, 0.25, -0.12, "plaster"), (0.25, 0.0, -0.24, "plaster"), (0.0, -0.25, -0.40, "stone"), (-0.25, -0.5, BED, "stone")]
    top = 0.0
    for z0, z1, y, material in treads:
        p.face([(-1, top, z0), (1, top, z0), (1, y, z0), (-1, y, z0)], (0, 0, 1), "stone")  # riser
        p.face([(-1, y, z0), (1, y, z0), (1, y, z1), (-1, y, z1)], (0, 1, 0), material, turn=True)  # tread
        top = y
    p.colliders.append(("world", [(x, y, z) for x in (-1.0, 1.0) for y, z in ((0.0, 0.5), (BED, -0.5), (BED - 0.1, 0.5), (BED - 0.1, -0.5))]))
    return p


def ledge() -> Piece:
    """The edge of dry ground over the water, 2 m of it: a stone face from the floor down past the
    water to the bed, looking toward +z (the water), and a pale coping on the floor along its top."""
    p = Piece("ledge")
    p.face([(-1, -0.6, 0), (1, -0.6, 0), (1, 0, 0), (-1, 0, 0)], (0, 0, 1), "stone")
    p.face([(-1, 0.005, -0.3), (1, 0.005, -0.3), (1, 0.005, 0), (-1, 0.005, 0)], (0, 1, 0), "plaster", turn=True)
    return p


def lock_plinth() -> Piece:
    """The plinth a lock wheel lies on: a stepped square base, an octagonal drum, a round seat for the
    wheel at 1 m."""
    p = Piece("lock_plinth")
    p.box((-0.45, 0, -0.45), (0.45, 0.15, 0.45), "stone", skip=("-y",))
    p.box((-0.36, 0.15, -0.36), (0.36, 0.3, 0.36), "stone", skip=("-y",))
    p.lathe([(0.3, 0.27), (0.85, 0.24)], 8, "stone", turn=22.5)
    p.lathe([(0.85, 0.34), (0.95, 0.36)], 12, "stone")
    annulus(p, 0.85, 0.2, 0.34, 12, "stone")
    p.lathe([(0.95, 0.36), (1.0, 0.36)], 12, "stone", top=True)
    p.collider((-0.4, 0, -0.4), (0.4, 1.0, 0.4), "walls")
    return p


def annulus(p: Piece, y: float, inner: float, outer: float, sides: int, material: str) -> None:
    """A flat ring at height `y` from `inner` to `outer` radius, looking up."""
    for i in range(sides):
        a, b = 2 * math.pi * i / sides, 2 * math.pi * (i + 1) / sides
        p.face([(inner * math.cos(a), y, inner * math.sin(a)), (outer * math.cos(a), y, outer * math.sin(a)),
                (outer * math.cos(b), y, outer * math.sin(b)), (inner * math.cos(b), y, inner * math.sin(b))], (0, 1, 0), material)


def flat_ring(p: Piece, points, width: float, height: float, material: str, y: float = 0.0) -> None:
    """A band `width` wide and `height` high along the closed flat (x, z) loop `points`, lying at `y`."""
    for a, b in zip(points, points[1:] + points[:1]):
        p.beam((a[0], y + height / 2, a[1]), (b[0], y + height / 2, b[1]), width, height, material, caps=False)


def grip(p: Piece, radius: float) -> None:
    """The wheel's grip: an iron peg standing up from its rim at +x, a wooden handle on it."""
    p.beam((radius, 0.0, 0.0), (radius, 0.22, 0.0), 0.05, 0.05, "iron")
    p.lathe([(0.2, 0.04), (0.36, 0.04)], 6, "wood", centre=(radius, 0.0), top=True)


def wheel_goth() -> Piece:
    """The Goth's wheel: a round iron rim, four spokes in a cross, and standing at its middle a pale
    cross with flared arms."""
    p = Piece("wheel_goth")
    r = 0.42
    rim = [(r * math.cos(2 * math.pi * i / 16), r * math.sin(2 * math.pi * i / 16)) for i in range(16)]
    flat_ring(p, rim, 0.07, 0.06, "iron")
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        p.beam((0, 0.03, 0), (r * math.cos(a), 0.03, r * math.sin(a)), 0.05, 0.05, "iron", caps=False)
    p.lathe([(0.0, 0.08), (0.08, 0.08)], 8, "iron", top=True)
    # The cross, upright: a shaft and an arm, each flared at its ends by a wider block.
    d = 0.03
    p.box((-0.035, 0.08, -d), (0.035, 0.36, d), "plaster", skip=("-y",))
    p.box((-0.1, 0.24, -d), (0.1, 0.31, d), "plaster", skip=())
    p.box((-0.065, 0.36, -d), (0.065, 0.42, d), "plaster", skip=())
    for sign in (-1, 1):
        x0, x1 = sorted((sign * 0.1, sign * 0.16))
        p.box((x0, 0.21, -d), (x1, 0.34, d), "plaster", skip=())
    grip(p, r)
    return p


def star(points: int, outer: float, inner: float, turn: float = 0.0):
    """The flat (x, z) outline of a star of `points` points, from `outer` to `inner` radius."""
    found = []
    for i in range(points * 2):
        a = turn + math.pi * i / points
        radius = outer if i % 2 == 0 else inner
        found.append((radius * math.cos(a), radius * math.sin(a)))
    return found


def wheel_moor() -> Piece:
    """The Moor's wheel: its rim an eight-pointed star in iron, and on its middle a pale eight-pointed
    star standing proud, joined to the rim by eight spokes."""
    p = Piece("wheel_moor")
    outline = star(8, 0.46, 0.36)
    flat_ring(p, outline, 0.06, 0.06, "iron")
    for i in range(8):
        a = math.pi * i / 4
        p.beam((0.15 * math.cos(a), 0.03, 0.15 * math.sin(a)), (0.44 * math.cos(a), 0.03, 0.44 * math.sin(a)), 0.04, 0.04,
               "iron", caps=False)
    plate = star(8, 0.2, 0.15, math.pi / 8)
    prism(p, list(reversed(plate)), 0.0, 0.12, "plaster")
    prism(p, list(reversed([(0.07 * math.cos(math.pi * i / 4), 0.07 * math.sin(math.pi * i / 4)) for i in range(8)])), 0.12, 0.17, "iron")
    grip(p, 0.4)
    return p


def wheel_castile() -> Piece:
    """The Castilian's wheel: a round iron rim crenellated like a wall, six spokes, and standing at its
    middle a pale castle of three towers."""
    p = Piece("wheel_castile")
    r = 0.42
    rim = [(r * math.cos(2 * math.pi * i / 24), r * math.sin(2 * math.pi * i / 24)) for i in range(24)]
    flat_ring(p, rim, 0.07, 0.06, "iron")
    for i in range(12):  # the merlons, on every other segment
        a = 2 * math.pi * (2 * i + 0.5) / 24
        x, z = r * math.cos(a), r * math.sin(a)
        p.box((x - 0.035, 0.06, z - 0.035), (x + 0.035, 0.12, z + 0.035), "iron", skip=("-y",))
    for i in range(6):
        a = math.pi / 6 + i * math.pi / 3
        p.beam((0, 0.03, 0), (r * math.cos(a), 0.03, r * math.sin(a)), 0.05, 0.05, "iron", caps=False)
    # The castle: a wall between two towers, a taller tower in the middle, each with merlons.
    p.box((-0.16, 0.0, -0.05), (0.16, 0.16, 0.05), "plaster", skip=("-y",))
    for x, h in ((-0.15, 0.26), (0.0, 0.34), (0.15, 0.26)):
        p.box((x - 0.05, 0.0, -0.06), (x + 0.05, h, 0.06), "plaster", skip=("-y",))
        for dx in (-0.033, 0.033):
            p.box((x + dx - 0.016, h, -0.06), (x + dx + 0.016, h + 0.04, 0.06), "plaster", skip=("-y",))
    grip(p, r)
    return p


def wheel_glow() -> Piece:
    """Coals glowing in the seat under a wheel: a flat ring, shown once the wheel is turned."""
    p = Piece("wheel_glow")
    annulus(p, 0.01, 0.2, 0.42, 16, "ember")
    return p


LAST_DOOR_BARS = (1.0, 1.8, 2.6)  # the heights of the last door's three bars
LAST_DOOR_FACE = 0.45  # how far the door's leaves stand in front of the wall's line, toward +z
LAST_DOOR_BAR_OUT = 0.16  # how far in front of the door's face its bars lie, at their middles


def last_door() -> Piece:
    """The last door's frame, 6 m of wall: dressed stone jambs a metre and a half wide and a lintel over a
    doorway 3 m wide and 3.6 m high, standing in a deep reveal. Its two leaves are pieces of their own
    (`last_door_leaf`, `last_door_leaf_east`), hung at the reveal's back by their hinges, so they swing;
    shut, they fill the doorway; open, the dark beyond it shows. A `Door` stands in front of it."""
    p = Piece("last_door")
    z = LAST_DOOR_FACE
    hw, h, top = 1.5, 3.6, 4.6
    big = (3.0, 1.5)
    p.face([(-3, 0, z), (-hw, 0, z), (-hw, h, z), (hw, h, z), (hw, 0, z), (3, 0, z), (3, top, z), (-3, top, z)], (0, 0, 1), "stone", scale=big)
    p.face([(-3, top, -0.45), (3, top, -0.45), (3, top, z), (-3, top, z)], (0, 1, 0), "stone", scale=big)
    for sign in (-1, 1):
        x = sign * 3.0
        p.face([(x, 0, -0.45), (x, 0, z), (x, top, z), (x, top, -0.45)], (sign, 0, 0), "stone", scale=big)
    # The lintel and jamb stones standing out of the face.
    p.box((-hw - 0.5, h, z), (hw + 0.5, h + 0.6, z + 0.08), "stone", skip=("-z", "-y"))
    for sign in (-1, 1):
        jamb_stones(p, sign * hw, sign, h, z, 0.08)
    # The reveal, 0.35 deep, open at its back where the leaves hang.
    recess(p, -hw, hw, 0, h, z, 0.35, "stone", None)
    p.collider((-3, 0, -0.45), (-hw, top, z), "walls")
    p.collider((hw, 0, -0.45), (3, top, z), "walls")
    p.collider((-hw, h, -0.45), (hw, top, z), "walls")
    return p


LAST_DOOR_LEAF = 0.08  # a leaf's thickness, behind the reveal's back


def last_door_leaf(name: str = "last_door_leaf", side: int = -1) -> Piece:
    """One leaf of the last door, 1.49 m wide and 3.6 m high, of dark oak, iron-banded and studded, with
    the iron staples for the bars (`LAST_DOOR_BARS`) at its edges: the west leaf (`side` -1) carries the
    staples at the leaves' meeting too. Its origin is its hinge, at the reveal's back (z = 0 is the
    leaf's face, the door's face `LAST_DOOR_FACE - 0.35` in front of the frame's); it reaches along +x
    (west) or -x (east), so it swings about its hinge (shut at 0, open toward -z at +-90 degrees). It
    blocks units while it stands."""
    p = Piece(name)
    h = 3.6
    width = 1.49
    x0, x1 = (0.0, width) if side < 0 else (-width, 0.0)
    p.box((x0, 0, -LAST_DOOR_LEAF), (x1, h, 0), "wood", skip=("-y",), scale=(2.0, 2.0))
    for y in (0.35, 1.4, 2.2, 3.2):
        p.box((x0 + 0.04, y - 0.05, 0), (x1 - 0.04, y + 0.05, 0.02), "iron", skip=("-z",))
        p.box((x0 + 0.04, y - 0.05, -LAST_DOOR_LEAF - 0.02), (x1 - 0.04, y + 0.05, -LAST_DOOR_LEAF), "iron", skip=("+z",))
        for k in range(4):
            stud(p, x0 + 0.17 + k * (x1 - x0 - 0.34) / 3, y, 0.02, size=0.025, height=0.02)
    # Staples for the bars, standing out of the leaf so the bars lie in front of the door's face.
    out = 0.35 + LAST_DOOR_BAR_OUT + 0.09
    staples = (0.25, 1.5) if side < 0 else (-0.25,)
    for y in LAST_DOOR_BARS:
        for x in staples:
            p.box((x - 0.06, y - 0.12, 0), (x + 0.06, y - 0.08, out), "iron", skip=("-z",))
            p.box((x - 0.06, y + 0.08, 0), (x + 0.06, y + 0.12, out), "iron", skip=("-z",))
            p.box((x - 0.06, y - 0.12, out - 0.04), (x + 0.06, y + 0.12, out), "iron", skip=("-z",))
    p.collider((x0, 0, -LAST_DOOR_LEAF), (x1, h, 0), "walls")
    return p


def door_bar(name: str = "door_bar", material: str = "brass") -> Piece:
    """A bar across the last door, its middle at the origin: placed in the door's staples, drawn back by
    sliding it along x. The two the wheels draw are sheathed in brass, bright against the dark leaves
    (`door_bar`); the third is plain iron (`door_bar_iron`)."""
    p = Piece(name)
    p.box((-1.7, -0.07, -0.07), (1.7, 0.07, 0.07), material, turn=True)
    for x in (-1.6, 1.6):  # its ends, thicker
        p.box((x - 0.06, -0.07, -0.07), (x + 0.06, 0.07, 0.07), material, skip=())
    return p


def padlock(p: Piece, x: float, y: float, z: float, size: float, kind: int, lean: float) -> None:
    """One padlock hanging from a ring at (`x`, `y`) on a face at `z`: `kind` 1 a square body, 2 a long
    box lock; `size` its body's width; `lean` how far it swings aside."""
    p.beam((x, y, z + 0.01), (x + lean * 0.3, y - size * 0.6, z + 0.03), 0.025, 0.025, "iron")  # shackle
    cx, cy = x + lean * 0.3, y - size * 0.6 - size * 0.5
    if kind == 1:
        front = z + size * 0.4
        p.box((cx - size * 0.5, cy - size * 0.5, z), (cx + size * 0.5, cy + size * 0.5, front), "iron", skip=("-z",))
    else:
        front = z + size * 0.3
        p.box((cx - size * 0.3, cy - size * 0.9, z), (cx + size * 0.3, cy + size * 0.5, front), "iron", skip=("-z",))
    # A bright keyhole plate, worn by hands.
    p.face([(cx - size * 0.08, cy - size * 0.1, front + 0.003), (cx + size * 0.08, cy - size * 0.1, front + 0.003),
            (cx + size * 0.08, cy + size * 0.1, front + 0.003), (cx - size * 0.08, cy + size * 0.1, front + 0.003)], (0, 0, 1), "plaster")


def hung_locks(name: str = "hung_locks", side: int = -1) -> Piece:
    """The locks of every king who held Toledo, hung on the last door across one leaf (`side` -1 the
    west's, 1 the east's; origin at the leaves' foot, in the middle of the door, on their face): twelve
    of them on each, large and small, square, long and long, some swung aside, on a chain at each of four
    heights. Hung on its leaf, it swings with it."""
    p = Piece(name)
    k = 0
    for row, y in enumerate((3.35, 2.45, 1.6, 0.75)):
        a, b = (-1.45, -0.02) if side < 0 else (0.02, 1.45)
        p.box((a, y - 0.02, 0.0), (b, y + 0.02, 0.03), "iron", skip=("-z",))  # the chain
        for i in range(6):
            x = -1.25 + 0.5 * i + 0.08 * ((row % 2) * 2 - 1)
            size = 0.12 + 0.05 * ((k * 7) % 4)
            kind = 1 + (k * 5 + row) % 2
            lean = 0.1 * (((k * 3) % 5) - 2)
            if (x < 0) == (side < 0):
                padlock(p, x, y, 0.03, size, kind, lean)
            k += 1
    return p


def niche() -> Piece:
    """A wall bay, a metre thick, with a niche in it for a figure: round-headed, 1.3 m wide, 2.6 m high
    to its crown, 0.7 m deep, floored for a figure to stand in. The face is at z = 0.25, as a wall's."""
    p = Piece("niche")
    z, back, hw = WALL_HALF, WALL_HALF - 0.7, 0.65
    spring = 2.6 - hw
    steps = 10
    arc = [(hw * math.cos(math.pi * k / steps), spring + hw * math.sin(math.pi * k / steps)) for k in range(steps + 1)]
    outline = [(-1, 0), (-hw, 0), (-hw, spring)] + list(reversed(arc))[1:-1] + [(hw, spring), (hw, 0), (1, 0), (1, HEIGHT), (-1, HEIGHT)]
    p.face([(x, y, z) for x, y in outline], (0, 0, 1), "stone")
    p.face([(-1, HEIGHT, -0.75), (1, HEIGHT, -0.75), (1, HEIGHT, z), (-1, HEIGHT, z)], (0, 1, 0), "stone")
    for sign in (-1, 1):
        x = sign * 1.0
        p.face([(x, 0, -0.75), (x, 0, z), (x, HEIGHT, z), (x, HEIGHT, -0.75)], (sign, 0, 0), "stone")
        x = sign * hw
        p.face([(x, 0, back), (x, 0, z), (x, spring, z), (x, spring, back)], (-sign, 0, 0), "plaster")
    p.face([(-hw, 0, back), (hw, 0, back), (hw, spring, back), (-hw, spring, back)], (0, 0, 1), "plaster")
    for (xa, ya), (xb, yb) in zip(arc, arc[1:]):  # the half dome's soffit, in strips
        p.face([(xa, ya, back), (xa, ya, z), (xb, yb, z), (xb, yb, back)], (-(xa + xb) / 2, -((ya + yb) / 2 - spring), 0), "plaster")
        p.face([(0, spring, back), (xa, ya, back), (xb, yb, back)], (0, 0, 1), "plaster")
    # The voussoirs round the niche's head, standing out a little.
    for (xa, ya), (xb, yb) in zip(arc, arc[1:]):
        ua, ub = unit((xa, ya - spring, 0)), unit((xb, yb - spring, 0))
        p.face([(xa, ya, z + 0.03), (xb, yb, z + 0.03), (xb + ub[0] * 0.2, yb + ub[1] * 0.2, z + 0.03),
                (xa + ua[0] * 0.2, ya + ua[1] * 0.2, z + 0.03)], (0, 0, 1), "stone")
    p.face([(-hw, 0.002, back), (hw, 0.002, back), (hw, 0.002, z), (-hw, 0.002, z)], (0, 1, 0), "stone")  # its floor
    p.collider((-hw, -0.1, back), (hw, 0.0, z), "walls")  # what a figure in it stands on
    p.collider((-1, 0, -0.75), (-hw, HEIGHT, z), "walls")
    p.collider((hw, 0, -0.75), (1, HEIGHT, z), "walls")
    p.collider((-hw, spring, -0.75), (hw, HEIGHT, z), "walls")
    p.collider((-hw, 0, -0.75), (hw, spring, back), "walls")
    return p


INSCRIPTION_BANDS = (2.0, 2.4, 2.8)  # the bottoms of the three bands, 0.28 m high each


def carve(p: Piece, x0: float, y0: float, x1: float, y1: float, z: float, width: float = 0.022) -> None:
    """One carved stroke from (`x0`, `y0`) to (`x1`, `y1`) on the face at `z`: dark, a hair proud."""
    along = unit((x1 - x0, y1 - y0, 0.0))
    side = (-along[1] * width / 2, along[0] * width / 2)
    p.face([(x0 + side[0], y0 + side[1], z), (x0 - side[0], y0 - side[1], z), (x1 - side[0], y1 - side[1], z),
            (x1 + side[0], y1 + side[1], z)], (0, 0, 1), "iron")


def inscribed_wall() -> Piece:
    """A wall bay with, at hand height left of the middle, a little round-headed niche for a candle, and
    above, across the bay, three bands of carved marks on smoothed panels, from the top down: square
    capitals (the Latin), a flowing line with upright strokes and dots over and under it (the Arabic),
    and square letters hanging from a top line (the Hebrew), as the wall's conversation reads them. They
    suggest the three scripts; they spell nothing."""
    p = wall("inscribed_wall", "stone")
    z = WALL_HALF
    p.faces.pop(0)  # the wall's face, drawn again below round the niche
    # The candle's niche: 0.5 wide, 0.6 high, 0.2 deep, its sill at 1.0.
    nx, sill, nw, nh, depth = -0.35, 1.0, 0.25, 0.6, 0.2
    spring = sill + nh - nw
    arc = [(nx + nw * math.cos(math.pi * k / 8), spring + nw * math.sin(math.pi * k / 8)) for k in range(9)]
    # The face, less the niche: left of it, right of it, below and above it.
    p.face([(-1, 0, z), (nx - nw, 0, z), (nx - nw, HEIGHT, z), (-1, HEIGHT, z)], (0, 0, 1), "stone")
    p.face([(nx + nw, 0, z), (1, 0, z), (1, HEIGHT, z), (nx + nw, HEIGHT, z)], (0, 0, 1), "stone")
    p.face([(nx - nw, 0, z), (nx + nw, 0, z), (nx + nw, sill, z), (nx - nw, sill, z)], (0, 0, 1), "stone")
    p.face([(nx - nw, HEIGHT, z), (nx - nw, spring, z)] + [(x, y, z) for x, y in reversed(arc)][1:-1] + [(nx + nw, spring, z), (nx + nw, HEIGHT, z)],
           (0, 0, 1), "stone")
    back = z - depth
    recess(p, nx - nw, nx + nw, sill, spring, z, depth, "plaster", "plaster")
    for (xa, ya), (xb, yb) in zip(arc, arc[1:]):
        p.face([(xa, ya, back), (xa, ya, z), (xb, yb, z), (xb, yb, back)], (nx - (xa + xb) / 2, spring - (ya + yb) / 2, 0), "plaster")
        p.face([(nx, spring, back), (xa, ya, back), (xb, yb, back)], (0, 0, 1), "plaster")
    # The panels and their marks.
    face = z + 0.004
    mark = z + 0.008
    x0, x1 = -0.92, 0.92
    for y in INSCRIPTION_BANDS:
        p.face([(x0, y, face), (x1, y, face), (x1, y + 0.28, face), (x0, y + 0.28, face)], (0, 0, 1), "plaster")
    lo, hi = INSCRIPTION_BANDS[2] + 0.05, INSCRIPTION_BANDS[2] + 0.23
    x = x0 + 0.05
    k = 0
    while x < x1 - 0.1:  # the capitals: a letter of two or three strokes, a gap between words
        shape = (k * 7) % 5
        w = 0.1
        mid = (lo + hi) / 2
        strokes = [
            [(x, lo, x, hi), (x, hi, x + w, hi), (x, mid, x + w * 0.8, mid)],
            [(x, lo, x + w / 2, hi), (x + w / 2, hi, x + w, lo)],
            [(x, lo, x, hi), (x + w, lo, x + w, hi), (x, hi, x + w, lo)],
            [(x + w / 2, lo, x + w / 2, hi), (x, hi, x + w, hi)],
            [(x, hi, x, lo), (x, lo, x + w, lo)],
        ][shape]
        for xa, ya, xb, yb in strokes:
            carve(p, xa, ya, xb, yb, mark)
        x += w + 0.05 + (0.08 if k % 4 == 3 else 0.0)
        k += 1
    y = INSCRIPTION_BANDS[1] + 0.09
    carve(p, x1 - 0.05, y, x0 + 0.05, y, mark)  # the flowing line, read from the right
    x, k = x1 - 0.08, 0
    while x > x0 + 0.08:
        tall = (k * 5) % 4
        if tall == 0:
            carve(p, x, y, x, y + 0.17, mark)
        elif tall == 1:
            carve(p, x, y, x + 0.03, y + 0.07, mark)
            carve(p, x + 0.03, y + 0.07, x + 0.06, y, mark)
        elif tall == 2:
            carve(p, x, y + 0.13, x + 0.025, y + 0.13, mark, 0.025)  # a dot over
        else:
            carve(p, x, y - 0.05, x + 0.025, y - 0.05, mark, 0.025)  # a dot under
        x -= 0.07 + 0.03 * ((k * 3) % 2)
        k += 1
    top = INSCRIPTION_BANDS[0] + 0.22
    x, k = x1 - 0.06, 0
    while x > x0 + 0.12:  # the square letters, hanging from a top line, read from the right
        w = 0.09
        shape = (k * 3) % 4
        carve(p, x - w, top, x, top, mark, 0.026)
        if shape in (0, 1):
            carve(p, x, top, x, top - 0.16, mark)
        if shape in (0, 2):
            carve(p, x - w, top - 0.16, x, top - 0.16, mark)
        if shape == 3:
            carve(p, x - w, top, x - w, top - 0.16, mark)
        if shape == 1:
            carve(p, x - w * 0.6, top, x - w * 0.6, top - 0.1, mark)
        x -= w + 0.045
        k += 1
    return p


def candle() -> Piece:
    """A candle burned down to a stub on an iron dish, its wax run down and pooled."""
    p = Piece("candle")
    p.lathe([(0.0, 0.08), (0.015, 0.08)], 10, "iron", top=True)
    p.lathe([(0.015, 0.06), (0.025, 0.055)], 10, "plaster", top=True)
    p.lathe([(0.025, 0.03), (0.1, 0.026)], 8, "plaster", top=True)
    p.beam((0.0, 0.1, 0.0), (0.0, 0.12, 0.0), 0.006, 0.006, "iron")
    return p


def lamp() -> Piece:
    """A clay oil lamp, the kind a soldier carries: a round, shut body with a filling hole, a spout to
    the front (+x) blackened where the wick burns, and a loop of a handle behind."""
    p = Piece("lamp")
    p.lathe([(0.0, 0.05), (0.025, 0.075), (0.05, 0.07), (0.062, 0.05)], 10, "brick", top=True)
    p.lathe([(0.062, 0.012), (0.066, 0.006)], 10, "iron", centre=(0.0, 0.0), top=True)
    p.beam((0.04, 0.045, 0.0), (0.13, 0.05, 0.0), 0.04, 0.032, "brick")
    p.beam((0.12, 0.05, 0.0), (0.135, 0.068, 0.0), 0.012, 0.012, "iron")
    p.beam((-0.055, 0.04, 0.0), (-0.09, 0.06, 0.0), 0.016, 0.018, "brick")
    p.beam((-0.09, 0.06, 0.0), (-0.06, 0.075, 0.0), 0.016, 0.018, "brick")
    return p


HALL_APOTHEM = 7.0  # the round hall's walls' faces stand this far from its middle


def hall_floor() -> Piece:
    """The round hall's floor: an octagon whose sides lie `HALL_APOTHEM` from the middle, in rings of
    stone round a roundel of pale stone with a ring of brick about it."""
    p = Piece("hall_floor")
    corner = HALL_APOTHEM / math.cos(math.pi / 8)
    rings = [(0.0, "plaster"), (1.2, "brick"), (1.6, "stone"), (4.0, "stone"), (corner, None)]
    angles = [math.pi / 8 + math.pi * i / 4 for i in range(8)]
    for (r0, material), (r1, _) in zip(rings, rings[1:]):
        for a, b in zip(angles, angles[1:] + angles[:1]):
            if r0 == 0.0:
                p.face([(0, 0, 0), (r1 * math.cos(a), 0, r1 * math.sin(a)), (r1 * math.cos(b), 0, r1 * math.sin(b))], (0, 1, 0), material)
            else:
                p.face([(r0 * math.cos(a), 0, r0 * math.sin(a)), (r1 * math.cos(a), 0, r1 * math.sin(a)),
                        (r1 * math.cos(b), 0, r1 * math.sin(b)), (r0 * math.cos(b), 0, r0 * math.sin(b))], (0, 1, 0), material)
    outline = [(corner * math.cos(a), corner * math.sin(a)) for a in angles]
    p.colliders.append(("world", [(x, y, z) for x, z in outline for y in (-0.1, 0.0)]))
    for (ax, az), (bx, bz) in zip(outline, outline[1:] + outline[:1]):
        p.face([(ax, -0.1, az), (bx, -0.1, bz), (bx, 0, bz), (ax, 0, az)], ((ax + bx) / 2, 0, (az + bz) / 2), "stone")
    return p


def fallen_block() -> Piece:
    """A dressed block fallen from the vault and pushed against a wall, low enough to sit on: where the
    wounded sergeant sits in his bay, his back to the wall. It blocks nothing: it stands in a corner
    he fills, and a body pushing out of it would move him off his seat."""
    p = Piece("fallen_block")
    p.box((-0.65, 0, -0.25), (0.65, 0.46, 0.25), "stone", skip=("-y",))
    p.box((-0.55, 0.46, -0.2), (0.3, 0.5, 0.17), "stone", skip=("-y",))  # a broken course still on it
    return p


def doorway_block() -> Piece:
    """Dressed masonry, 2 m wide and 3 m through, 3 m high: the side of a deep doorway, seen from above
    by its top. Big coursed stone, its edges in long and short quoins."""
    p = Piece("doorway_block")
    big = (3.0, 1.5)
    p.box((-1, 0, -1.5), (1, 3.0, 1.5), "stone", skip=("-y", "+y"), scale=big)
    p.face([(-1, 3.0, -1.5), (1, 3.0, -1.5), (1, 3.0, 1.5), (-1, 3.0, 1.5)], (0, 1, 0), "brick", turn=True)  # a dark tiled cap
    for sign in (-1, 1):
        for zs in (-1.5, 1.5):
            y = 0.0
            k = 0
            while y < 2.95:
                hgt = min(0.5, 3.0 - y)
                w = 0.35 if k % 2 == 0 else 0.22
                x0, x1 = sorted((sign * 1.0, sign * (1.0 - w)))
                za, zb = (zs, zs + 0.02) if zs > 0 else (zs - 0.02, zs)
                p.box((x0, y, za), (x1, y + hgt - 0.012, zb), "stone", skip=("-y", "-z" if zs > 0 else "+z"))
                y += hgt
                k += 1
    stacked(p, (-1, 0, -1.5), (1, 3.0, 1.5), "walls")
    return p


def stepping_stone() -> Piece:
    """A rounded stone standing a hand over the water's face (placed at the face), one of a line marking
    where the water is waded: its foot under the water, a dark wet band where the water laps it, a pale
    domed top. Set dressing: it blocks nothing, and the water is waded over it."""
    p = Piece("stepping_stone")
    p.lathe([(-0.12, 0.25), (0.0, 0.25), (0.035, 0.245)], 9, "iron")  # the foot and the wet band
    p.lathe([(0.035, 0.245), (0.075, 0.23), (0.1, 0.18), (0.115, 0.1)], 9, "plaster", top=True)
    return p


def flotsam() -> Piece:
    """What floats in the cistern: two dark planks and a crusader's shield, lying on the water's face
    (placed at the face). It blocks nothing."""
    p = Piece("flotsam")
    p.box((-0.9, -0.02, -0.12), (0.55, 0.03, 0.08), "wood", turn=True)
    p.beam((-0.2, 0.0, 0.35), (0.75, 0.0, 0.7), 0.18, 0.05, "wood")
    shield = [(-0.75, -0.75), (-0.35, -0.75), (-0.35, -0.4), (-0.55, -0.13), (-0.75, -0.4)]  # a heater shield
    prism(p, shield, -0.01, 0.04, "iron")
    cx, cz = -0.55, -0.52
    prism(p, [(cx + (x - cx) * 0.6, cz + (z - cz) * 0.6) for x, z in shield], 0.04, 0.05, "brick")  # its painted field
    return p


def water_ring() -> Piece:
    """A thin pale ring on the water's face round a footing 1 m square standing in it (placed at the
    face, round the footing): where the water laps the stone."""
    p = Piece("water_ring")
    inner, outer = 0.51, 0.6
    for x0, x1, z0, z1 in ((-outer, outer, -outer, -inner), (-outer, outer, inner, outer), (-outer, -inner, -inner, inner),
                           (inner, outer, -inner, inner)):
        p.face([(x0, 0.004, z0), (x1, 0.004, z0), (x1, 0.004, z1), (x0, 0.004, z1)], (0, 1, 0), "plaster")
    return p


def screen_wall() -> Piece:
    """A low screen of brick, 2 m long, 2.2 m high, half a metre thick, capped with dark tiles: it hides
    what is beyond from a man standing, and from above it reads as a wall, not as floor."""
    p = Piece("screen_wall")
    top = 2.2
    p.box((-1, 0, -WALL_HALF), (1, top, WALL_HALF), "brick", skip=("-y", "+y"))
    p.box((-1.04, top, -WALL_HALF - 0.04), (1.04, top + 0.08, WALL_HALF + 0.04), "iron", skip=("-y",), turn=True)
    p.collider((-1, 0, -WALL_HALF), (1, top, WALL_HALF))
    return p


# ---- the well of the first lock -------------------------------------------------------------------

VAULT_APOTHEM = 9.0  # the round vault's walls' faces stand this far from its middle
VAULT_SIDES = 16
VAULT_HALF = VAULT_APOTHEM * math.tan(math.pi / VAULT_SIDES)  # half a side of the vault's sixteen
VAULT_WALL = 3.0  # its walls' height, where its ribs spring
ROUGH = (3.0, 1.5)  # undressed stone: big, uneven courses
WELL_SHAFT = 0.85  # the well's shaft's radius, and the kerb's inner face
KERB_OUT = 1.25  # the kerb's outer face
KERB_HIGH = 0.62
SEAL_RADIUS = 0.36  # a seal-stone's rim
ARCH_SPRING = 1.25  # the conduit's arch springs here
ARCH_IN = 0.8  # its ring, from this radius (half its opening)
ARCH_OUT = 1.15  # to this
ARCH_STONES = 5
PASSAGE_HALF = 1.25  # half a passage's width, inside
PASSAGE_WALL = 0.4  # the thickness of its sides


def rough_blocks(p: Piece, x0: float, x1: float, y0: float, y1: float, z: float, seed: int) -> None:
    """Undressed stones standing a little proud of a face at `z` looking toward +z, from (`x0`, `y0`) to
    (`x1`, `y1`), in uneven courses: two in three stand out, the third is the face itself, read as the
    rubble fill between them."""
    y = y0
    row = 0
    while y < y1 - 0.12:
        h = min((0.38, 0.5, 0.44)[(row + seed) % 3], y1 - y)
        x = x0 + (0.0, 0.3, 0.15)[(row + seed) % 3]
        k = 0
        while x < x1 - 0.12:
            w = (0.7, 0.5, 0.9, 0.6)[(k + row + seed) % 4]
            xb = min(x + w, x1)
            if (k + 2 * row + seed) % 3 != 2:
                proud = (0.03, 0.05, 0.04)[(k * 2 + row) % 3]
                p.box((x + 0.025, y + 0.025, z), (xb - 0.025, y + h - 0.025, z + proud), "stone", skip=("-z",), scale=ROUGH)
            x = xb
            k += 1
        y += h
        row += 1


def vault_floor() -> Piece:
    """The first lock's floor: a sixteen-sided round, its sides `VAULT_APOTHEM` from the middle, of big
    worn flags, a pale line round it at 3.5 m where the seal-stones' ring ends, and the well's shaft open
    at its middle (`WELL_SHAFT`)."""
    p = Piece("vault_floor")
    corner = VAULT_APOTHEM / math.cos(math.pi / VAULT_SIDES)
    angles = [math.pi / VAULT_SIDES + 2 * math.pi * i / VAULT_SIDES for i in range(VAULT_SIDES)]
    rings = [(WELL_SHAFT, "stone"), (1.6, "stone"), (3.45, "plaster"), (3.55, "stone"), (6.0, "stone"), (corner, None)]
    for (r0, material), (r1, _) in zip(rings, rings[1:]):
        for a, b in zip(angles, angles[1:] + angles[:1]):
            p.face([(r0 * math.cos(a), 0, r0 * math.sin(a)), (r1 * math.cos(a), 0, r1 * math.sin(a)),
                    (r1 * math.cos(b), 0, r1 * math.sin(b)), (r0 * math.cos(b), 0, r0 * math.sin(b))], (0, 1, 0), material, scale=ROUGH)
    outline = [(corner * math.cos(a), corner * math.sin(a)) for a in angles]
    for (ax, az), (bx, bz) in zip(outline, outline[1:] + outline[:1]):
        p.face([(ax, -0.1, az), (bx, -0.1, bz), (bx, 0, bz), (ax, 0, az)], ((ax + bx) / 2, 0, (az + bz) / 2), "stone")
    p.colliders.append(("world", [(x, y, z) for x, z in outline for y in (-0.1, 0.0)]))
    return p


def vault_side(name: str, opening=None) -> Piece:
    """One side of the round vault's sixteen, of undressed stone, `VAULT_WALL` high and half a metre
    thick, its face at z = 0.25: whole, or with a doorway `opening` = (half width, height) through it,
    floored, its lintel a long rough stone."""
    p = Piece(name)
    hw, z, top = VAULT_HALF, WALL_HALF, VAULT_WALL
    if opening is None:
        p.face([(-hw, 0, z), (hw, 0, z), (hw, top, z), (-hw, top, z)], (0, 0, 1), "stone", scale=ROUGH)
        rough_blocks(p, -hw, hw, 0.0, top, z, 0)
        p.collider((-hw, 0, -z), (hw, top, z), "walls")
    else:
        ow, oh = opening
        holed_face(p, -hw, hw, 0, top, z, [(-ow, ow, 0, oh)], "stone")
        recess(p, -ow, ow, 0, oh, z, 2 * z, "stone", None)
        rough_blocks(p, -hw, -ow - 0.1, 0.0, top, z, 1)
        rough_blocks(p, ow + 0.1, hw, 0.0, top, z, 2)
        p.box((-ow - 0.25, oh, z), (ow + 0.25, oh + 0.35, z + 0.06), "stone", skip=("-z", "-y"), scale=ROUGH)  # the lintel
        p.box((-ow, -0.1, -z), (ow, 0.0, z), "stone", skip=("-y",), scale=ROUGH)  # the threshold
        p.collider((-ow, -0.1, -z), (ow, 0.0, z), "walls")
        p.collider((-hw, 0, -z), (-ow, top, z), "walls")
        p.collider((ow, 0, -z), (hw, top, z), "walls")
        p.collider((-ow, oh, -z), (ow, top, z), "walls")
    p.face([(-hw, top, -z), (hw, top, -z), (hw, top, z), (-hw, top, z)], (0, 1, 0), "stone", scale=ROUGH)
    for sign in (-1, 1):
        x = sign * hw
        p.face([(x, 0, -z), (x, 0, z), (x, top, z), (x, top, -z)], (sign, 0, 0), "stone", scale=ROUGH)
    return p


def vault_wall() -> Piece:
    return vault_side("vault_wall")


def vault_door() -> Piece:
    return vault_side("vault_door", (1.1, 2.4))


def vault_pier() -> Piece:
    """The rough pier at each corner of the vault's sixteen sides, 0.9 m square and a little taller than
    the walls, a projecting stone at 2.3 m where its rib springs; it covers the walls' meeting. Its origin
    is its middle; +z faces the room."""
    p = Piece("vault_pier")
    h = 0.45
    p.box((-h, 0, -h), (h, 2.2, h), "stone", skip=("-y",), scale=ROUGH)
    p.box((-h - 0.06, 2.2, -h - 0.06), (h + 0.06, 2.42, h + 0.08), "stone", skip=("-y",), scale=ROUGH)
    p.box((-h + 0.03, 2.42, -h + 0.03), (h - 0.03, VAULT_WALL + 0.25, h - 0.03), "stone", skip=("-y",), scale=ROUGH)
    stacked(p, (-h, 0, -h), (h, VAULT_WALL + 0.25, h), "walls")
    return p


def rib_points(steps: int = 4):
    """The curve a rib follows, from its foot at the pier (low, -z) to its head toward the vault's middle
    (high, +z), about its middle."""
    radius = 1.4
    return [(0.0, -0.7 + radius * math.sin(math.pi / 2 * k / steps), 0.8 - radius * math.cos(math.pi / 2 * k / steps)) for k in range(steps + 1)]


def vault_rib() -> Piece:
    """A rough rib of the vault springing from a pier toward the middle: four voussoirs on a quarter
    curve, broken off where the vault's web is gone, so the camera sees past it. Its origin is its middle
    (it can fall: `SceneRunner.drop()`). Overhead: it blocks nothing."""
    p = Piece("vault_rib")
    points = rib_points()
    for k, (a, b) in enumerate(zip(points, points[1:])):
        along = unit(sub(b, a))
        a2, b2 = add(a, mul(along, 0.02)), sub(b, mul(along, 0.02))
        p.beam(a2, b2, 0.42 - 0.03 * k, 0.36, "stone", up=(1, 0, 0))
    return p


def vault_block() -> Piece:
    """A rough block of the vault's web lying loose on a wall's top, its origin its middle: it can fall.
    It blocks nothing."""
    p = Piece("vault_block")
    p.box((-0.32, -0.17, -0.22), (0.32, 0.17, 0.22), "stone", scale=ROUGH)
    p.box((-0.12, 0.17, -0.15), (0.2, 0.24, 0.1), "stone", skip=("-y",), scale=ROUGH)  # a broken course on it
    return p


def rubble() -> Piece:
    """A low spill of broken stone on the floor, no higher than a hand: it blocks nothing."""
    p = Piece("rubble")
    stones = [((-0.4, 0.0, -0.1), 0.3, 0.12, 0.22, 20), ((0.05, 0.0, 0.15), 0.24, 0.1, 0.2, -35), ((0.35, 0.0, -0.18), 0.28, 0.14, 0.2, 60),
              ((-0.1, 0.0, -0.3), 0.18, 0.08, 0.14, 10), ((0.5, 0.0, 0.2), 0.16, 0.07, 0.14, -15), ((-0.55, 0.0, 0.25), 0.2, 0.09, 0.16, 45),
              ((0.1, 0.1, -0.05), 0.16, 0.08, 0.12, 75)]
    for (x, y, z), w, h, d, turn in stones:
        c, sn = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        corners = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
        prism(p, [(x + cx * c - cz * sn, z + cx * sn + cz * c) for cx, cz in corners], y, y + h, "stone")
    return p


def well_shaft() -> Piece:
    """The well's shaft under the floor's hole: its stone lining going down, and dark water far below.
    Inside the kerb: it blocks nothing."""
    p = Piece("well_shaft")
    turn = 180.0 / VAULT_SIDES
    p.lathe([(-1.6, WELL_SHAFT), (0.0, WELL_SHAFT)], VAULT_SIDES, "stone", turn=turn, inward=True)
    p.face([(WELL_SHAFT * math.cos(math.radians(turn) + 2 * math.pi * i / VAULT_SIDES), -1.3,
             WELL_SHAFT * math.sin(math.radians(turn) + 2 * math.pi * i / VAULT_SIDES)) for i in range(VAULT_SIDES)], (0, 1, 0), "water")
    return p


def kerb_sector(p: Piece, a0: float, a1: float, drop: float = 0.0, lean: float = 0.0, steps: int = 3) -> None:
    """A stone of the well's kerb between angles `a0` and `a1` (radians from +z toward +x), from the
    shaft to `KERB_OUT`, `KERB_HIGH` high; sunk `drop` and its top leaning out `lean` metres."""
    def at(r, a, y):
        out = lean * (y / KERB_HIGH)
        return ((r + out) * math.sin(a), y - drop * (y / KERB_HIGH) if y > 0 else y, (r + out) * math.cos(a))

    angles = [a0 + (a1 - a0) * k / steps for k in range(steps + 1)]
    for a, b in zip(angles, angles[1:]):
        mid = (a + b) / 2
        p.face([at(KERB_OUT, a, 0), at(KERB_OUT, b, 0), at(KERB_OUT, b, KERB_HIGH), at(KERB_OUT, a, KERB_HIGH)],
               (math.sin(mid), 0, math.cos(mid)), "stone", scale=ROUGH)
        p.face([at(WELL_SHAFT, a, 0), at(WELL_SHAFT, b, 0), at(WELL_SHAFT, b, KERB_HIGH), at(WELL_SHAFT, a, KERB_HIGH)],
               (-math.sin(mid), 0, -math.cos(mid)), "stone", scale=ROUGH)
        p.face([at(WELL_SHAFT, a, KERB_HIGH), at(KERB_OUT, a, KERB_HIGH), at(KERB_OUT, b, KERB_HIGH), at(WELL_SHAFT, b, KERB_HIGH)],
               (0, 1, 0), "plaster")
    for a, sign in ((a0, -1), (a1, 1)):
        p.face([at(WELL_SHAFT, a, 0), at(KERB_OUT, a, 0), at(KERB_OUT, a, KERB_HIGH), at(WELL_SHAFT, a, KERB_HIGH)],
               (sign * math.cos(a), 0, -sign * math.sin(a)), "stone")


KERB_STONES = 8
KERB_JOINT = 0.015  # radians left between two of its stones


def kerb_stone() -> Piece:
    """One of the eight stones of the well's kerb, its origin at the well's middle, centred on +z; its top
    worn pale. It stands inside the seals' ring, where no one walks."""
    p = Piece("kerb_stone")
    half = math.pi / KERB_STONES - KERB_JOINT
    kerb_sector(p, -half, half)
    p.colliders.append(("world", [(r * math.sin(a), y, r * math.cos(a)) for r in (WELL_SHAFT, KERB_OUT) for a in (-half, 0.0, half)
                                  for y in (0.0, KERB_HIGH)]))
    return p


def kerb_stone_cracked() -> Piece:
    """The same kerb stone cracked across as the seal closes: two halves with a gap between them, one sunk
    and leaning out, a chip fallen at its foot. Shown in the whole one's place; it blocks what it did."""
    p = Piece("kerb_stone_cracked")
    half = math.pi / KERB_STONES - KERB_JOINT
    kerb_sector(p, -half, -0.04, steps=2)
    kerb_sector(p, 0.02, half, drop=0.09, lean=0.07, steps=2)
    prism(p, [(0.15, 1.36), (0.32, 1.33), (0.3, 1.47), (0.18, 1.5)], 0.0, 0.08, "stone")
    prism(p, [(-0.1, 1.33), (0.02, 1.31), (0.0, 1.42)], 0.0, 0.05, "stone")
    p.colliders.append(("world", [(r * math.sin(a), y, r * math.cos(a)) for r in (WELL_SHAFT, KERB_OUT) for a in (-half, 0.0, half)
                                  for y in (0.0, KERB_HIGH)]))
    return p


def seal_rim(p: Piece) -> None:
    """A seal-stone's round rim of dressed stone, set in the floor and standing a finger above it."""
    p.lathe([(-0.04, SEAL_RADIUS), (0.025, SEAL_RADIUS)], 12, "plaster")
    annulus(p, 0.025, 0.27, SEAL_RADIUS, 12, "plaster")
    p.lathe([(0.01, 0.27), (0.025, 0.27)], 12, "stone", inward=True)


def seal_stone() -> Piece:
    """A closed seal: a round stone set in the floor, its rim pale, its face a little sunk, waiting for its
    sign (`seal_glow`, laid on it at 0.012). Flush with the floor: it blocks nothing."""
    p = Piece("seal_stone")
    seal_rim(p)
    p.face([(0.27 * math.cos(2 * math.pi * i / 12), 0.01, 0.27 * math.sin(2 * math.pi * i / 12)) for i in range(12)], (0, 1, 0), "stone")
    return p


def seal_stone_open() -> Piece:
    """The ninth seal, open: a seal-stone as the others are, its pale rim round a pale stone face sunk a
    little lower, its sign lying on it unlit (`seal_glow`, at 0.012), dark bronze, until the seal is
    closed: a seal not yet lit, not a hole. It blocks nothing."""
    p = Piece("seal_stone_open")
    seal_rim(p)
    p.face([(0.27 * math.cos(2 * math.pi * i / 12), 0.008, 0.27 * math.sin(2 * math.pi * i / 12)) for i in range(12)], (0, 1, 0), "stone")
    return p


def seal_glow() -> Piece:
    """A seal's sign, which glows (the seal material, the kit's emission): a ring and six strokes about a
    point, lying flat at its origin. A room drives the ninth's glow (`FightClockGlow`)."""
    p = Piece("seal_glow")
    annulus(p, 0.0, 0.17, 0.21, 12, "seal")
    for k in range(6):
        a = 2 * math.pi * k / 6
        c, sn = math.cos(a), math.sin(a)
        w = 0.016
        corners = [(0.05, -w), (0.15, -w), (0.15, w), (0.05, w)]
        p.face([(x * c - z * sn, 0.0, x * sn + z * c) for x, z in corners], (0, 1, 0), "seal")
    p.face([(0.03 * math.cos(2 * math.pi * i / 6), 0.0, 0.03 * math.sin(2 * math.pi * i / 6)) for i in range(6)], (0, 1, 0), "seal")
    return p


def conduit_mouth() -> Piece:
    """The side of the vault the old conduit leaves by: undressed stone, pierced by a low round-headed
    mouth 1.6 m wide, its arch springing at `ARCH_SPRING`; the arch's ring is left open for its stones
    (`arch_stone`, five, placed one by one so each can fall), and the seat they lie in shows once they are
    gone. Floored through, as a doorway is (its threshold on the walls' layer, so a click passes through it as
through the cut wall)."""
    p = Piece("conduit_mouth")
    hw, z, top = VAULT_HALF, WALL_HALF, VAULT_WALL
    steps = 10
    arc = [(ARCH_OUT * math.cos(math.pi * k / steps), ARCH_SPRING + ARCH_OUT * math.sin(math.pi * k / steps)) for k in range(steps + 1)]
    # The face: beside the opening, and above the ring, in strips that follow its curve.
    p.face([(-hw, 0, z), (-ARCH_OUT, 0, z), (-ARCH_OUT, top, z), (-hw, top, z)], (0, 0, 1), "stone", scale=ROUGH)
    p.face([(ARCH_OUT, 0, z), (hw, 0, z), (hw, top, z), (ARCH_OUT, top, z)], (0, 0, 1), "stone", scale=ROUGH)
    for (xa, ya), (xb, yb) in zip(arc, arc[1:]):
        p.face([(xb, yb, z), (xa, ya, z), (xa, top, z), (xb, top, z)], (0, 0, 1), "stone", scale=ROUGH)
    for sign in (-1, 1):  # the jambs' faces, below the ring's springing
        x0, x1 = sorted((sign * ARCH_IN, sign * ARCH_OUT))
        p.face([(x0, 0, z), (x1, 0, z), (x1, ARCH_SPRING, z), (x0, ARCH_SPRING, z)], (0, 0, 1), "stone", scale=ROUGH)
        x = sign * ARCH_IN
        p.face([(x, 0, -z), (x, 0, z), (x, ARCH_SPRING, z), (x, ARCH_SPRING, -z)], (-sign, 0, 0), "stone", scale=ROUGH)
        x0, x1 = sorted((sign * ARCH_IN, sign * ARCH_OUT))
        p.face([(x0, ARCH_SPRING, -z), (x1, ARCH_SPRING, -z), (x1, ARCH_SPRING, z), (x0, ARCH_SPRING, z)], (0, 1, 0), "stone")
    for (xa, ya), (xb, yb) in zip(arc, arc[1:]):  # the seat the ring lies in
        mid = ((xa + xb) / 2, (ya + yb) / 2 - ARCH_SPRING, 0)
        p.face([(xa, ya, -z), (xb, yb, -z), (xb, yb, z), (xa, ya, z)], mul(mid, -1), "iron")
    rough_blocks(p, -hw, -ARCH_OUT - 0.15, 0.0, top, z, 3)
    rough_blocks(p, ARCH_OUT + 0.15, hw, 0.0, top, z, 4)
    p.face([(-hw, top, -z), (hw, top, -z), (hw, top, z), (-hw, top, z)], (0, 1, 0), "stone", scale=ROUGH)
    for sign in (-1, 1):
        x = sign * hw
        p.face([(x, 0, -z), (x, 0, z), (x, top, z), (x, top, -z)], (sign, 0, 0), "stone", scale=ROUGH)
    p.box((-ARCH_IN, -0.1, -z), (ARCH_IN, 0.0, z), "stone", skip=("-y",), scale=ROUGH)  # the threshold
    p.collider((-ARCH_IN, -0.1, -z), (ARCH_IN, 0.0, z), "walls")
    p.collider((-hw, 0, -z), (-ARCH_IN, top, z), "walls")
    p.collider((ARCH_IN, 0, -z), (hw, top, z), "walls")
    p.collider((-ARCH_IN, ARCH_SPRING + ARCH_IN, -z), (ARCH_IN, top, z), "walls")
    return p


def arch_stone() -> Piece:
    """One of the five voussoirs of the conduit's arch, of pale dressed stone against the vault's rough,
    so the way out is found: a wedge of the ring (`ARCH_IN` to `ARCH_OUT`), standing a little proud of the
    wall's face. Its origin is its middle, its ring's radius along +y (it can fall). It blocks nothing."""
    p = Piece("arch_stone")
    span = math.pi / ARCH_STONES / 2 - 0.012
    mid_r = (ARCH_IN + ARCH_OUT) / 2
    z0, z1 = -WALL_HALF, WALL_HALF + 0.04

    def at(r, a, z):
        return (r * math.sin(a), r * math.cos(a) - mid_r, z)

    corners = [(ARCH_IN, -span), (ARCH_OUT, -span), (ARCH_OUT, span), (ARCH_IN, span)]
    for z, out in ((z1, (0, 0, 1)), (z0, (0, 0, -1))):
        p.face([at(r, a, z) for r, a in corners], out, "plaster")
    for (r0, a0), (r1, a1) in zip(corners, corners[1:] + corners[:1]):
        if r0 == r1:  # the extrados or the soffit
            a = (a0 + a1) / 2
            out = mul((math.sin(a), math.cos(a), 0), 1 if r0 == ARCH_OUT else -1)
        else:  # a joint face, looking round the ring
            out = mul((math.cos(a0), -math.sin(a0), 0), 1 if a0 > 0 else -1)
        p.face([at(r0, a0, z0), at(r1, a1, z0), at(r1, a1, z1), at(r0, a0, z1)], out, "plaster")
    return p


def passage(name: str = "passage", closed: bool = False) -> Piece:
    """Two metres of a narrow passage of undressed stone leading out of the vault along z (+z toward the
    vault): its rough sides, `VAULT_WALL` high, 2.5 m apart (two abreast, past the agents' margin); its
    floor is a piece of its own (`passage_floor`), so the sides are cut with their wall and the floor
    stays; `closed` ends it at -z with a rough wall (a recess)."""
    p = Piece(name)
    hw, t, top = PASSAGE_HALF, PASSAGE_WALL, VAULT_WALL
    for sign in (-1, 1):
        x_in, x_out = sign * hw, sign * (hw + t)
        p.face([(x_in, 0, -1), (x_in, 0, 1), (x_in, top, 1), (x_in, top, -1)], (-sign, 0, 0), "stone", scale=ROUGH)
        lo, hi = sorted((x_in, x_out))
        p.face([(lo, top, -1), (hi, top, -1), (hi, top, 1), (lo, top, 1)], (0, 1, 0), "stone", scale=ROUGH)
        p.collider((lo, 0, -1), (hi, top, 1), "walls")
    if closed:
        p.face([(-hw - t, 0, -1), (hw + t, 0, -1), (hw + t, top, -1), (-hw - t, top, -1)], (0, 0, 1), "stone", scale=ROUGH)
        rough_blocks(p, -hw, hw, 0.0, top, -1, 5)
        p.face([(-hw - t, top, -1 - t), (hw + t, top, -1 - t), (hw + t, top, -1), (-hw - t, top, -1)], (0, 1, 0), "stone", scale=ROUGH)
        p.collider((-hw - t, 0, -1 - t), (hw + t, top, -1), "walls")
    return p


def passage_floor() -> Piece:
    """Two metres of a passage's floor, as wide as it is between its sides, of the vault's worn flags."""
    p = Piece("passage_floor")
    hw = PASSAGE_HALF
    p.box((-hw, -0.1, -1), (hw, 0, 1), "stone", skip=("-y",), scale=ROUGH)
    p.collider((-hw, -0.1, -1), (hw, 0, 1))
    return p


# Elena's lead casket, as she carries it (`tools/blender/gear.py`'s `casket`: 0.21 across, 0.11 deep, 0.14
# long), set down open: its sides, the lid thrown back past upright on its hinge, and in it the ninth seal.
CASKET_SIZE = (0.21, 0.11, 0.14)  # across (x), high (y), front to back (z)
CASKET_WALL = 0.012
CASKET_LID_BACK = 20.0  # degrees past upright
CASKET_SEAL_TOP = 0.1  # the seal's face, just under the rim (0.11)


def casket_open() -> Piece:
    """The casket open where it is set down, its front toward +z: lead sides (iron), the lid thrown back
    from its hinge along the back edge, and in it the ninth seal, a round stone filling it nearly to the
    rim, of the seal material (the closed seals' pale gold and their low glow, so it reads from the
    game's camera in the dark of the kerb), with a ring and a point of iron on it, as the seals' signs
    are dark on their glow. It blocks nothing."""
    p = Piece("casket_open")
    hx, hy, hz = CASKET_SIZE[0] / 2, CASKET_SIZE[1], CASKET_SIZE[2] / 2
    w = CASKET_WALL
    p.box((-hx, 0.0, hz - w), (hx, hy, hz), "iron")
    p.box((-hx, 0.0, -hz), (hx, hy, -hz + w), "iron")
    for side in (-1, 1):
        x0, x1 = sorted((side * hx, side * (hx - w)))
        p.box((x0, 0.0, -hz + w), (x1, hy, hz - w), "iron")
    p.box((-hx + w, 0.0, -hz + w), (hx - w, 0.066, hz - w), "iron", skip=("-y",))
    p.lathe([(0.066, 0.054), (CASKET_SEAL_TOP, 0.054)], 12, "seal", top=True)
    annulus(p, CASKET_SEAL_TOP + 0.0005, 0.028, 0.038, 12, "iron")
    p.face([(0.01 * math.cos(2 * math.pi * i / 6), CASKET_SEAL_TOP + 0.0005, 0.01 * math.sin(2 * math.pi * i / 6))
            for i in range(6)], (0, 1, 0), "iron")
    a = math.radians(CASKET_LID_BACK)
    hinge = (0.0, hy, -hz)
    along = (0.0, math.cos(a), -math.sin(a))
    p.beam(hinge, add(hinge, mul(along, CASKET_SIZE[2])), CASKET_SIZE[0], 0.014, "iron", up=(0, 0, 1))
    return p


FIRST_LOCK_PIECES = [vault_floor, vault_wall, vault_door, vault_pier, vault_rib, vault_block, rubble, well_shaft, kerb_stone,
                     kerb_stone_cracked, seal_stone, seal_stone_open, seal_glow, conduit_mouth, arch_stone, passage,
                     lambda: passage("passage_end", True), passage_floor, casket_open]


CAVE_PIECES = [cistern_pier, cistern_arch, collapsed_arch, water_surface, water_steps, ledge, lock_plinth, wheel_goth, wheel_moor,
               wheel_castile, wheel_glow, last_door, last_door_leaf, lambda: last_door_leaf("last_door_leaf_east", 1), door_bar,
               lambda: door_bar("door_bar_iron", "iron"), lambda: hung_locks("hung_locks_west", -1), lambda: hung_locks("hung_locks_east", 1), niche, inscribed_wall, candle, lamp, hall_floor, doorway_block,
               fallen_block, stepping_stone, flotsam, water_ring, screen_wall]


PIECES = [floor_slab, lambda: wall("wall", "stone"), lambda: wall("wall_brick", "brick"), wall_corner, pillar, arch_horseshoe,
          arch_round, arch_segmental, vault_barrel, door_frame, door_leaf, stair_down, forge, embers, anvil, rack, barrel, bench, bars,
          sconce, lock_seal, house_front, house_front_b, window_glow, street_floor, lambda: street_floor("street_floor_b"),
          lambda: street_floor("street_floor_c"), street_drain, eave, well, cart, school_door, river_wall,
          gate_arch, gate_leaf] + CAVE_PIECES + FIRST_LOCK_PIECES


# ---- writing them --------------------------------------------------------------------------------

def blender_point(p) -> tuple:
    """A point of Godot's frame (y up) in Blender's (z up), which the exporter turns back: Blender
    (x, y, z) is glTF (x, z, -y)."""
    x, y, z = p
    return (x, -z, y)


def new_object(name: str, faces):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for points in faces:
        verts = [bm.verts.new(blender_point(p)) for p in points]
        bm.faces.new(verts)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def build(piece: Piece) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    used = [m for m in MATERIALS if any(material == m for _, material, _ in piece.faces)]
    obj = new_object(piece.name, [points for points, _, _ in piece.faces])
    mesh = obj.data
    for name in used:
        mesh.materials.append(bpy.data.materials.new(name))
    layer = mesh.uv_layers.new(name="UVMap")
    for polygon, (_, material, uvs) in zip(mesh.polygons, piece.faces):
        polygon.material_index = used.index(material)
        polygon.use_smooth = False
        for loop, uv in zip(polygon.loop_indices, uvs):
            layer.data[loop].uv = uv
    for i, (layer, points) in enumerate(piece.colliders):
        marker = "-walls" if layer == "walls" else ""
        new_object(f"{piece.name}_block{i + 1}{marker}-convcolonly", convex_faces(points))
    path = OUT / f"{piece.name}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_yup=True, export_apply=False,
        export_materials="EXPORT", export_vertex_color="NONE", export_texcoords=True, export_normals=True,
        export_tangents=False, export_extras=False, export_morph=False, export_animations=False,
        export_skins=False, export_cameras=False, export_lights=False)
    fix_generator(path)


def convex_faces(points) -> list:
    """The faces of the convex hull of `points` (a box's corners, or a prism's), wound outward."""
    bm = bmesh.new()
    verts = [bm.verts.new(p) for p in points]
    bmesh.ops.convex_hull(bm, input=verts)
    for v in [v for v in bm.verts if not v.link_faces]:
        bm.verts.remove(v)
    faces = [[tuple(v.co) for v in f.verts] for f in bm.faces]
    bm.free()
    return faces


def fix_generator(path: Path) -> None:
    """Replaces the exporter's generator string, which names its version, with this tool's name."""
    data = path.read_bytes()
    magic, version, _ = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67 and version == 2, f"{path.name} is not a glTF 2 binary"
    length, kind = struct.unpack_from("<II", data, 12)
    assert kind == 0x4E4F534A, f"{path.name} does not start with its JSON"
    document = json.loads(data[20:20 + length])
    document["asset"] = {"generator": "tools/blender/kit.py", "version": "2.0"}
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    rest = data[20 + length:]
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(text) + len(rest)) + struct.pack(
        "<II", len(text), 0x4E4F534A) + text + rest
    path.write_bytes(out)


def main() -> None:
    if tuple(bpy.app.version[:2]) != BLENDER:
        sys.exit("kit: written for Blender %d.%d, not %s; its exporter may write other bytes"
                 % (BLENDER + (bpy.app.version_string,)))
    OUT.mkdir(parents=True, exist_ok=True)
    for make in PIECES:
        piece = make()
        triangles = piece.triangles()
        if triangles >= MAX_TRIANGLES:
            sys.exit(f"kit: {piece.name} has {triangles} triangles, at most {MAX_TRIANGLES - 1} allowed")
        build(piece)
        print(f"wrote {piece.name}.glb: {triangles} triangles")


main()
