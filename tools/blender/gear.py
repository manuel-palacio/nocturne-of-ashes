"""Makes the gear and cloth pieces worn on the human model, one `.glb` per piece in `assets/gear/`.

    blender -b --factory-startup -P tools/blender/gear.py

Written for Blender 5.3, and it refuses to run with any other version: another version's glTF
exporter may write different bytes.

Each piece is modelled in the model's own frame (`assets/characters/human/human.glb`): metres, y up,
the figure facing -z, in its rest pose (a T-pose, palms down). A piece's origin is the rest-pose
head of the bone it hangs from (`BONES`), so a piece needs no per-character offset: `UnitVisual`
hangs it from that bone with a `BoneAttachment3D` and undoes the bone's rest rotation, so at rest
it sits where it is modelled here, and it moves with the bone from there. Taller or shorter
characters scale the whole model, gear and all.

| piece | bone | colour |
|---|---|---|
| sword, hammer, staff | DEF-hand.R | own (steel, wood, leather) |
| shield, shield_large | DEF-hand.L | own |
| helmet, mail_coif, kettle_hat | DEF-head | own |
| crossbow | DEF-forearm.L | own (shown only to aim and span) |
| crossbow_slung | DEF-spine.002 | own (hidden while in hand) |
| warden_bar | DEF-forearm.R | own (bronze) |
| warden_helm | DEF-head | own (bronze) |
| warden_cuff_l, _r | DEF-forearm.L, .R | own (bronze) |
| splint | DEF-shin.L | own (wood, linen) |
| casket | DEF-hand.L | own (lead) |
| veil, toca | DEF-head | the wearer's palette (`trim`) |
| hood | DEF-head | the wearer's palette (`hose`) |
| skirt_long | DEF-hips | the wearer's palette, its own squares (`skirt`; `hose` front and back) |
| skirt_short, apron | DEF-hips | the wearer's palette (`skirt`) |
| mantle | DEF-spine.003 | the wearer's palette (`tunic`) |
| mantle_lined | DEF-spine.003 | the wearer's palette, its own squares (`tunic`; the lining `stubble`) |
| circlet | DEF-head | own (linen-pale, steel inside) |

`resources/gear/<piece>.tres` holds that table for the game.

Pieces with their own colours (steel, wood, leather) take them from one shared 8 x 1 palette,
`assets/gear/palette-gear.png`, which this tool also writes: each face's texture coordinates point
at its colour's square. Cloth pieces carry no colour: every texture coordinate points at the first
square of a character's 16 x 1 palette (`tools/make_character.py`), and the wearer's material
shifts it to the square of a region, so the same file is white on one figure and teal on another. Either way a piece is drawn
with the same kind of material as the body, so it adds no shader to compile. For the same reason
cloth, and the mail coif, are made two-sided in their geometry (a second, inward-facing copy of
each face) rather than by their material.

Cloth pieces are rigid, but have shape keys (`fore`, `aft`, `left`, `right`) that stand the cloth
out that way as over a knee, to at most 1.4 times the hem's reach, and skirts `<way>_up` keys that
lift the hem over a leg it cannot hold: the game sets them from the legs each frame, so a striding
leg stays inside the skirt and a running figure's mantle swings back. Skirts and the apron also have a `flat` key that lays
the hem flat round the legs for a figure lying on the floor, and skirts a `seat` key that lays the
front over a seated figure's lap. The mantle has a `hang` key that lays it against the back when
its wearer leans over or lies down.

The output is byte-identical from one run to the next: the mesh is built in a fixed order, and the
exporter's generator string (which names the Blender version) is replaced by this tool's name.
Every piece stays under 600 triangles.

The mesh machinery (`Piece`, the export) is shared with `heads.py` in `wearable.py`.

For each cloth piece with shape keys it also writes `assets/gear/<piece>_cloth.tres`, a `ClothShape`:
per key and per ring of the mesh, how far the piece reaches that way at rest and how much further the
key takes it. The game fits the cloth from these tables and never reads the mesh back.
"""
import math
import struct
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(1, str(Path(__file__).resolve().parents[1]))
from make_character import HOSE, REGION_NAMES, SKIRT, STUBBLE, TUNIC  # noqa: E402
from wearable import KEY_DIRECTIONS, Piece, add, cross, dot, export, mul, require_blender, sub, unit  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "assets/gear"
MAX_TRIANGLES = 600

# Rest-pose bone heads of the human model, in its frame (read from human.glb's skeleton).
BONES = {
    "DEF-hips": (0.0, 0.917, 0.05),
    "DEF-spine.001": (0.0, 1.0505, 0.0156),
    "DEF-spine.002": (0.0, 1.1736, 0.0004),
    "DEF-spine.003": (0.0, 1.315, 0.005),
    "DEF-head": (0.0, 1.569, -0.005),
    "DEF-hand.R": (0.739, 1.441, 0.065),
    "DEF-hand.L": (-0.739, 1.441, 0.065),
    "DEF-upper_arm.R": (0.1919, 1.4408, 0.0654),
    "DEF-upper_arm.L": (-0.1919, 1.4408, 0.0654),
    "DEF-forearm.R": (0.4663, 1.4408, 0.0701),
    "DEF-forearm.L": (-0.4663, 1.4408, 0.0701),
    "DEF-shin.L": (-0.089, 0.5318, 0.0014),
}
# The middle of the right fist, from the wrist (the hand's bone head) at rest: the fingers curl
# down, under the hand, and the grip runs front to back (along z), the index finger in front.
FIST_R = (0.09, -0.03, 0.0)
# The shield sits on the back of the left hand and forearm: the hand points along -x at rest, and
# the back of the hand faces +y.
SHIELD_AT = (0.08, 0.075, 0.0)
# Where each thing held in the right fist points at rest. Straight along the grip (-z), a sword
# would point up across the chest in the idle pose, so each is turned in the hand towards how it
# should hang in `idle` (worked out from the right hand's turn between the rest pose and `idle`):
# the sword about level and forward (and still along its swing in `attack`), the hammer head down
# and forward, the staff upright.
SWORD_AXIS = (0.59, 0.14, -0.8)
HAMMER_AXIS = (0.86, 0.01, -0.51)
STAFF_AXIS = (-0.8, 0.16, -0.57)


# The squares of the gear palette, left to right.
GEAR_PALETTE = ["#b8c0c6", "#6e757c", "#8e959b", "#8a5e36", "#a8804e", "#5a3c26", "#ece6d8", "#b48c40"]
STEEL, DARK_STEEL, MAIL, WOOD, PALE_WOOD, LEATHER, LINEN, BRONZE = range(8)
CLOTH_UV = (0.5 / len(REGION_NAMES), 0.5)  # the middle of a character palette's first square
# Cloth whose faces point at the true squares of the wearer's palette, as the garments' do
# (`garments.py`), so it can be two colours and is drawn with the body's own material.
OWN_SQUARES = {"skirt_long", "mantle_lined"}
# How far a stretching key takes cloth at most: this share of its hem's reach further out that way.
# The mantle hangs from the shoulders, so a crouch already swings it back: it gives less.
SPREAD, MANTLE_SPREAD = 0.4, 0.25
# How far a skirt's hem rides up, at most, where a leg it cannot hold pushes it out squarely.
LONG_LIFT, SHORT_LIFT = 0.45, 0.1

# The mantle laid against the back: how far behind the middle the back is, and what share of its
# width and of its depth behind that the cloth keeps.
MANTLE_BACK, MANTLE_HUG = 0.12, (0.8, 0.0)
# How far the apron's hem comes back to lie on the legs when its wearer lies down.
APRON_FLAT = 0.11

# ---- the pieces --------------------------------------------------------------------------------

def fist(offset) -> tuple:
    return add(add(BONES["DEF-hand.R"], FIST_R), offset)


def held(axis) -> tuple:
    """For a thing held along `axis`: that axis, the axis across it nearest the hand's length (+x),
    and the third."""
    along = unit(axis)
    across = unit(sub((1, 0, 0), mul(along, dot((1, 0, 0), along))))
    return along, across, cross(along, across)


def sword() -> Piece:
    p = Piece("sword", "DEF-hand.R", False)
    along, across, flat = held(SWORD_AXIS)
    axes = (across, flat, along)
    p.tube(fist(mul(along, -0.07)), fist(mul(along, 0.055)), 0.017, 6, LEATHER)  # grip
    p.box(fist(mul(along, -0.09)), (0.04, 0.04, 0.035), DARK_STEEL, axes)  # pommel
    p.box(fist(mul(along, 0.07)), (0.2, 0.03, 0.03), DARK_STEEL, axes)  # crossguard, across the grip
    p.box(fist(mul(along, 0.43)), (0.05, 0.012, 0.69), STEEL, axes)  # blade, its edges across
    base, tip = fist(mul(along, 0.775)), fist(mul(along, 0.86))
    corners = [p.vertex(add(base, add(mul(across, w), mul(flat, t))))
               for w, t in ((-0.025, -0.006), (0.025, -0.006), (0.025, 0.006), (-0.025, 0.006))]
    point = p.vertex(tip)
    for a, b in zip(corners, corners[1:] + corners[:1]):
        mid = mul(add(p.verts[a], p.verts[b]), 0.5)
        p.face([a, b, point], add(sub(mid, base), mul(along, 0.03)), STEEL)
    return p


def hammer() -> Piece:
    p = Piece("hammer", "DEF-hand.R", False)
    along, across, flat = held(HAMMER_AXIS)
    p.tube(fist(mul(along, -0.09)), fist(mul(along, 0.34)), 0.016, 6, PALE_WOOD)  # handle
    p.box(fist(mul(along, 0.33)), (0.07, 0.17, 0.07), DARK_STEEL, (across, flat, along))  # head, across the handle
    return p


def staff() -> Piece:
    p = Piece("staff", "DEF-hand.R", False)
    axis = unit(STAFF_AXIS)
    p.tube(fist(mul(axis, -1.1)), fist(mul(axis, 0.62)), 0.022, 6, WOOD)
    p.tube(fist(mul(axis, 0.62)), fist(mul(axis, 0.7)), 0.03, 6, PALE_WOOD, end_radius=0.012)  # the head
    return p


def kite(length: float, width: float) -> list[tuple]:
    """A kite shield's outline as (along, across) points, `along` running from the top (-) to the
    point (+), anticlockwise."""
    top = -0.33 * length
    shape = [(top, 0.0), (top + 0.01 * length, 0.3 * width), (top + 0.05 * length, 0.47 * width),
             (top + 0.2 * length, 0.5 * width), (top + 0.42 * length, 0.42 * width),
             (top + 0.7 * length, 0.22 * width), (top + length, 0.0)]
    return shape + [(a, -w) for a, w in reversed(shape[1:-1])]


def shield(name: str, length: float, width: float) -> Piece:
    p = Piece(name, "DEF-hand.L", False)
    centre = add(BONES["DEF-hand.L"], SHIELD_AT)
    along, across, face = (-1, 0, 0), (0, 0, 1), (0, 1, 0)
    thickness = 0.03
    outline = kite(length, width)

    def at(a: float, w: float, lift: float):
        # The face bows outward: its middle stands a little proud of its edges.
        bow = 0.06 * (1 - (2 * w / width) ** 2)
        return add(centre, add(add(mul(along, a), mul(across, w)), mul(face, lift + bow)))

    front = [p.vertex(at(a, w, 0.0)) for a, w in outline]
    back = [p.vertex(at(a, w, -thickness)) for a, w in outline]
    middle = (sum(a for a, _ in outline) / len(outline), 0.0)
    front_middle = p.vertex(at(*middle, 0.0))
    back_middle = p.vertex(at(*middle, -thickness))
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        p.face([front[i], front[j], front_middle], face, WOOD)
        p.face([back[i], back[j], back_middle], mul(face, -1), LEATHER)
        a, w = outline[i]
        b, v = outline[j]
        p.face([front[i], front[j], back[j], back[i]], add(mul(along, a + b), mul(across, w + v)), DARK_STEEL)
    p.box(at(middle[0] - 0.02, 0.0, 0.015), (0.09, 0.03, 0.09), STEEL, axes=(along, face, across))  # boss
    return p


def helmet() -> Piece:
    p = Piece("helmet", "DEF-head", False)
    p.lathe([(1.93, 0.012, 0.014, -0.005, 0), (1.895, 0.068, 0.083, -0.005, 0), (1.845, 0.103, 0.127, -0.005, 0),
             (1.775, 0.118, 0.146, -0.005, 0), (1.735, 0.121, 0.15, -0.005, 0)], 12, STEEL, cap=True)
    p.lathe([(1.735, 0.123, 0.152, -0.005, 0), (1.705, 0.123, 0.152, -0.005, 0)], 12, DARK_STEEL)  # the brow band
    p.box((0.0, 1.66, -0.163), (0.022, 0.12, 0.014), DARK_STEEL)  # the nasal
    return p


def mail_coif() -> Piece:
    p = Piece("mail_coif", "DEF-head", False)
    p.lathe([(1.865, 0.05, 0.06, -0.005, 178), (1.805, 0.1, 0.128, -0.005, 165), (1.72, 0.108, 0.138, -0.005, 150),
             (1.63, 0.113, 0.138, 0.0, 150), (1.55, 0.13, 0.135, 0.01, 150), (1.49, 0.21, 0.175, 0.02, 160),
             (1.43, 0.27, 0.21, 0.02, 170)], 14, MAIL, closed=False, cap=True)
    p.two_sided()
    return p


def veil() -> Piece:
    p = Piece("veil", "DEF-head", True)
    p.lathe([(1.875, 0.03, 0.035, -0.005, 178), (1.85, 0.072, 0.088, -0.005, 172), (1.80, 0.1, 0.128, -0.005, 150),
             (1.72, 0.107, 0.137, -0.005, 140), (1.63, 0.112, 0.137, 0.0, 135), (1.55, 0.125, 0.133, 0.01, 135),
             (1.48, 0.185, 0.165, 0.02, 140)], 14, closed=False, cap=True)
    p.two_sided()
    return p


# A wrap's rings, top to bottom, as `Piece.lathe` takes them. Rings whose half-arc is 180 degrees go
# all the way round: over the crown and the forehead, and round under the chin and the neck.
TOCA_RINGS = [(1.858, 0.03, 0.035, -0.005, 180), (1.838, 0.068, 0.084, -0.005, 180),
              (1.802, 0.083, 0.108, -0.005, 180), (1.785, 0.086, 0.114, -0.005, 150),
              (1.72, 0.087, 0.118, -0.005, 140), (1.65, 0.086, 0.117, -0.002, 140), (1.6, 0.083, 0.114, 0.0, 150),
              (1.572, 0.076, 0.113, 0.0, 180), (1.53, 0.07, 0.078, 0.01, 180), (1.5, 0.1, 0.068, 0.0, 180)]
# A fighter's hood: the same cut, fuller, for broader heads.
HOOD_RINGS = [(1.868, 0.03, 0.035, -0.005, 180), (1.845, 0.074, 0.09, -0.005, 180),
              (1.805, 0.092, 0.118, -0.005, 180), (1.785, 0.094, 0.122, -0.005, 150),
              (1.72, 0.094, 0.127, -0.005, 140), (1.65, 0.093, 0.126, -0.002, 140), (1.6, 0.088, 0.12, 0.0, 150),
              (1.572, 0.078, 0.116, 0.0, 180), (1.53, 0.072, 0.08, 0.01, 180), (1.5, 0.11, 0.07, 0.0, 180)]


def wrap(name: str, rings) -> Piece:
    """Cloth close round the head and the neck, the face left open from the brow to the chin and
    closed round under it, its lower edge tucked into the garment's neck: Elena's linen toca, and the
    Blood-Forged's dark hood."""
    p = Piece(name, "DEF-head", True)
    p.lathe(rings, 14, closed=False, cap=True)
    p.two_sided()
    return p


# Where the casket is held: gripped by its upper end in the left fist, hanging on past the fingers.
# At rest the left hand points along -x, its palm down (-y); in `idle` its fingers point down beside
# the thigh and the rest pose's front (-z) turns forward, so the casket's long side runs forward.
FIST_L = (-0.09, -0.03, 0.0)
CASKET = (0.14, 0.11, 0.21)  # along the fingers, through the palm, across the hand


def casket() -> Piece:
    """The small lead casket Elena never puts down: plain grey, a darker lid band at the hand's end
    and a band round its middle."""
    p = Piece("casket", "DEF-hand.L", False)
    fist = add(BONES["DEF-hand.L"], FIST_L)
    along, through, across = CASKET
    centre = add(fist, (-along / 2 + 0.005, 0.0, 0.0))
    p.box(centre, CASKET, MAIL)
    p.box(add(fist, (-0.012, 0.0, 0.0)), (0.03, through + 0.014, across + 0.014), DARK_STEEL)  # the lid
    p.box(add(centre, (-0.03, 0.0, 0.0)), (0.02, through + 0.008, across + 0.008), DARK_STEEL)  # a band
    return p


SKIRT_TOP = [(1.03, 0.175, 0.135, 0.0, 0), (0.92, 0.205, 0.165, 0.0, 0)]


def skirt_long() -> Piece:
    p = Piece("skirt_long", "DEF-hips", True)
    rings = SKIRT_TOP + [(0.75, 0.245, 0.205, 0.0, 0), (0.5, 0.28, 0.24, 0.0, 0), (0.3, 0.305, 0.265, 0.0, 0),
                         (0.1, 0.33, 0.29, 0.0, 0)]
    p.lathe(rings, 16, SKIRT, keys={name: (SPREAD, LONG_LIFT, 0.95, 0.65) for name in KEY_DIRECTIONS}, flat=(0.95, 0.1),
            seat=(0.95, 0.42, -0.05))
    # Alvar's scapular hangs on down the front and back: those faces take the hose square, which
    # the other long skirts' palettes colour as the skirt.
    for i, face in enumerate(p.faces):
        x, _, z = (sum(p.verts[v][k] for v in face) / len(face) for k in range(3))
        if abs(x) < 0.4 * abs(z):
            p.colours[i] = HOSE
    p.two_sided()
    return p


def skirt_short() -> Piece:
    p = Piece("skirt_short", "DEF-hips", True)
    rings = SKIRT_TOP + [(0.75, 0.245, 0.205, 0.0, 0), (0.5, 0.285, 0.245, 0.0, 0)]
    p.lathe(rings, 16, keys={name: (SPREAD, SHORT_LIFT, 0.95, 0.65) for name in KEY_DIRECTIONS}, flat=(0.95, 0.5),
            seat=(0.95, 0.42, -0.05))
    p.two_sided()
    return p


def apron() -> Piece:
    p = Piece("apron", "DEF-hips", True)
    p.keys["fore"] = []
    p.keys["flat"] = []
    rows = [(1.32, 0.3, -0.15), (1.1, 0.32, -0.15), (0.95, 0.34, -0.15), (0.75, 0.37, -0.16), (0.5, 0.4, -0.17)]
    columns = 6
    grid = []
    for y, width, z in rows:
        row = []
        for i in range(columns + 1):
            x = width * (i / columns - 0.5)
            index = p.vertex((x, y, z + 0.03 * (2 * x / width) ** 2))
            depth = min(max((0.95 - y) / (0.95 - 0.5), 0.0), 1.0)
            p.keys["fore"][index] = (0.0, 0.0, -0.4 * depth)
            # Laid flat: the hanging part back against the legs of a figure lying on its back.
            p.keys["flat"][index] = (0.0, 0.0, APRON_FLAT * depth)
            row.append(index)
        grid.append(row)
    for upper, lower in zip(grid, grid[1:]):
        for i in range(columns):
            p.face([upper[i], upper[i + 1], lower[i + 1], lower[i]], (0, 0, -1))
    # Its ties round the waist, so it shows from behind too.
    p.lathe([(1.06, 0.172, 0.135, 0.0, 0), (1.0, 0.172, 0.135, 0.0, 0)], 12)
    p.two_sided()
    return p


def mantle() -> Piece:
    p = Piece("mantle", "DEF-spine.003", True)
    arc = 100
    rings = [(1.5, 0.19, 0.14, 0.02, arc), (1.44, 0.27, 0.19, 0.02, arc), (1.25, 0.34, 0.24, 0.03, arc),
             (0.95, 0.4, 0.29, 0.03, arc), (0.65, 0.42, 0.33, 0.03, arc), (0.38, 0.44, 0.36, 0.03, arc)]
    p.lathe(rings, 14, closed=False, keys={"aft": (MANTLE_SPREAD, 0.0, 1.25, 0.38)})
    # Hanging: when its wearer leans over, or lies on it, the cloth lies against the back instead of
    # standing off it as hung from the shoulders.
    p.keys["hang"] = []
    for x, y, z in p.verts:
        share = min(max((rings[1][0] - y) / (rings[1][0] - rings[-1][0]), 0.0), 1.0)
        p.keys["hang"].append((-x * (1 - MANTLE_HUG[0]) * share, 0.0,
                               -max(z - MANTLE_BACK, 0.0) * (1 - MANTLE_HUG[1]) * share))
    p.two_sided()
    return p


# Sancha's long mantle: the mantle's cut, to her ankles, its lining (the stubble square, which no
# woman's head paints) turned out over her shoulders as a broad collar down to `LINING_TURNED`, so it
# shows from above, and inside all the way down, so it shows where the mantle parts. Outside, a broad
# band of it runs down the middle of the back (`LINING_BAND` degrees either side) and it edges the hem
# (the lowest stretch, from `LINING_HEM` down), so she is told from her men from behind and above too.
LINING_TURNED = 1.3
LINING_BAND = 24.0
LINING_HEM = 0.38


def mantle_lined() -> Piece:
    p = Piece("mantle_lined", "DEF-spine.003", True)
    arc, collar = 104, 150  # the collar comes round over the shoulders to the front
    rings = [(1.52, 0.2, 0.15, 0.02, collar), (1.45, 0.28, 0.2, 0.02, collar), (1.3, 0.34, 0.245, 0.03, 124),
             (1.25, 0.35, 0.25, 0.03, arc), (0.95, 0.4, 0.29, 0.03, arc), (0.65, 0.42, 0.33, 0.03, arc),
             (0.38, 0.44, 0.36, 0.03, arc), (0.16, 0.45, 0.37, 0.03, arc)]
    p.lathe(rings, 14, closed=False, keys={"aft": (MANTLE_SPREAD, 0.0, 1.25, 0.38)})
    p.keys["hang"] = []
    for x, y, z in p.verts:
        share = min(max((rings[1][0] - y) / (rings[1][0] - rings[-1][0]), 0.0), 1.0)
        p.keys["hang"].append((-x * (1 - MANTLE_HUG[0]) * share, 0.0,
                               -max(z - MANTLE_BACK, 0.0) * (1 - MANTLE_HUG[1]) * share))
    for i, face in enumerate(p.faces):
        top = max(p.verts[v][1] for v in face)
        # How far round from the middle of the back the face lies, in degrees.
        x = sum(p.verts[v][0] for v in face) / len(face)
        z = sum(p.verts[v][2] for v in face) / len(face)
        round_from_back = abs(math.degrees(math.atan2(x, z)))
        banded = round_from_back < LINING_BAND or top <= LINING_HEM
        p.colours[i] = STUBBLE if top > LINING_TURNED or banded else TUNIC
    outside = len(p.faces)
    p.two_sided()
    for i in range(outside, len(p.faces)):
        p.colours[i] = STUBBLE  # the lining, inside
    return p


def circlet() -> Piece:
    """A bright circlet round the head over the hair, above the brow: a band with its top and its
    inside, so it catches the light from above; its outside and top polished pale (the gear palette's
    palest square), so it reads from the game's camera on her dark hair."""
    p = Piece("circlet", "DEF-head", False)
    sides, low, high = 16, 1.772, 1.797
    outer, inner = (0.08, 0.108), (0.073, 0.101)
    cz = -0.003
    rings = {}
    for name, (y, (rx, rz)) in (("out_low", (low, outer)), ("out_high", (high, outer)), ("in_high", (high, inner)),
                                ("in_low", (low, inner))):
        rings[name] = [p.vertex((rx * math.sin(2 * math.pi * i / sides), y, cz + rz * math.cos(2 * math.pi * i / sides)))
                       for i in range(sides)]
    for i in range(sides):
        j = (i + 1) % sides
        a = 2 * math.pi * (i + 0.5) / sides
        out = (math.sin(a), 0.0, math.cos(a))
        p.face([rings["out_low"][i], rings["out_low"][j], rings["out_high"][j], rings["out_high"][i]], out, LINEN)
        p.face([rings["out_high"][i], rings["out_high"][j], rings["in_high"][j], rings["in_high"][i]], (0, 1, 0), LINEN)
        p.face([rings["in_high"][i], rings["in_high"][j], rings["in_low"][j], rings["in_low"][i]], mul(out, -1), STEEL)
    # A small square boss at the brow.
    p.box((0.0, (low + high) / 2, cz - outer[1] - 0.004), (0.026, 0.03, 0.01), LINEN)
    return p


def kettle_hat() -> Piece:
    """The crossbowman's kettle hat: a round steel crown and a wide brim sloping down all round, the
    hat's shape from above."""
    p = Piece("kettle_hat", "DEF-head", False)
    p.lathe([(1.925, 0.012, 0.014, -0.005, 0), (1.895, 0.072, 0.086, -0.005, 0), (1.85, 0.106, 0.128, -0.005, 0),
             (1.79, 0.118, 0.144, -0.005, 0), (1.75, 0.121, 0.149, -0.005, 0)], 12, STEEL, cap=True)
    # The brim: a sloping ring, its top and underside faces each turned their own way, and its edge.
    inner, outer, sides = (1.75, 0.121, 0.149), (1.715, 0.225, 0.25), 16
    lip = 0.012
    rings = {}
    for name, (y, rx, rz) in (("in_top", inner), ("out_top", outer), ("out_low", (outer[0] - lip,) + outer[1:]),
                              ("in_low", (inner[0] - lip,) + inner[1:])):
        rings[name] = [p.vertex((rx * math.sin(2 * math.pi * i / sides), y,
                                 -0.005 + rz * math.cos(2 * math.pi * i / sides))) for i in range(sides)]
    for i in range(sides):
        j = (i + 1) % sides
        a = 2 * math.pi * (i + 0.5) / sides
        out = (math.sin(a), 0.0, math.cos(a))
        p.face([rings["in_top"][i], rings["in_top"][j], rings["out_top"][j], rings["out_top"][i]], add(out, (0, 3, 0)), DARK_STEEL)
        p.face([rings["in_low"][i], rings["in_low"][j], rings["out_low"][j], rings["out_low"][i]], (0, -1, 0), DARK_STEEL)
        p.face([rings["out_top"][i], rings["out_top"][j], rings["out_low"][j], rings["out_low"][i]], out, STEEL)
    return p


# The crossbow, held by its stock in the left fist and lying along the forearm, from whose bone it
# hangs: at rest the arm points along -x, so the bow is forward of the fist where the forearm points
# (level out in front in `cast`, the aim, whatever the wrist does; down along the leg in `idle`).
# Lengths along the arm from the fist, in metres.
CROSSBOW_BUTT, CROSSBOW_NOSE, CROSSBOW_SPAN = 0.16, 0.46, 0.64
# The rest pose's directions that are up and level across in the aim (`cast`), measured from the
# forearm's turn there: rest +y goes to (-0.45, 0.89, 0.03), rest +z to (-0.9, -0.45, -0.01).
CROSSBOW_LEVEL = ((0.0, 0.89, -0.45), (0.0, 0.45, 0.89))


def crossbow() -> Piece:
    """A crossbow: a wooden stock, a steel bow across its nose bent back at the tips, a pale string from
    the tips to the nut behind the fist, a stirrup at the nose."""
    p = Piece("crossbow", "DEF-forearm.L", False)
    fist = add(BONES["DEF-hand.L"], FIST_L)
    # The forearm rolls between rest and the aim (`CROSSBOW_LEVEL`): the stock's top and the bow's span
    # are turned so that in `cast` the top faces up and the bow lies level.
    along, up, across = (-1.0, 0.0, 0.0), CROSSBOW_LEVEL[0], CROSSBOW_LEVEL[1]

    def at(t: float, lift: float = 0.0, side: float = 0.0):
        return add(fist, add(mul(along, t), add(mul(up, lift), mul(across, side))))

    axes = (along, up, across)
    p.box(at((CROSSBOW_NOSE - CROSSBOW_BUTT) / 2), (CROSSBOW_NOSE + CROSSBOW_BUTT, 0.05, 0.045), WOOD, axes)  # the stock
    p.box(at(-CROSSBOW_BUTT + 0.05, -0.02), (0.1, 0.07, 0.05), WOOD, axes)  # the butt, deeper
    nose = CROSSBOW_NOSE - 0.04
    half = CROSSBOW_SPAN / 2
    # The bow, in four lengths, its tips swept back towards the shooter.
    points = [at(nose - 0.08 * (abs(k) / 2) ** 2, 0.03, half * k / 2) for k in (-2, -1, 0, 1, 2)]
    for a, b in zip(points, points[1:]):
        p.tube(a, b, 0.014, 5, DARK_STEEL)
    # The string, from each tip back to the nut.
    nut = at(0.02, 0.035)
    for tip in (points[0], points[-1]):
        p.tube(tip, nut, 0.005, 3, LINEN)
    # The stirrup, a loop of iron before the nose.
    p.tube(at(CROSSBOW_NOSE, 0.0, -0.05), at(CROSSBOW_NOSE + 0.09, 0.0, 0.0), 0.008, 4, STEEL)
    p.tube(at(CROSSBOW_NOSE + 0.09, 0.0, 0.0), at(CROSSBOW_NOSE, 0.0, 0.05), 0.008, 4, STEEL)  # in the bow's plane
    return p


# The crossbow slung across the back: its bow lying level across the shoulders behind the neck, wider
# than them and than the kettle hat's brim, so it shows from above; its stock down the back. (height,
# depth behind the middle) of the bow, the stock's foot, and the half-span.
SLUNG_BOW, SLUNG_FOOT, SLUNG_HALF = (1.54, 0.25), (1.0, 0.2), 0.38


def crossbow_slung() -> Piece:
    """The crossbow carried slung, as the crossbowman walks and stands: the same parts as in the hand."""
    # Hung from the spine below the chest's bone, which the chest garment alone hangs from.
    p = Piece("crossbow_slung", "DEF-spine.002", False)
    top = (0.0, SLUNG_BOW[0], SLUNG_BOW[1])
    foot = (0.04, SLUNG_FOOT[0], SLUNG_FOOT[1])
    down = unit(sub(foot, top))
    across = (1.0, 0.0, 0.0)
    back = unit(cross(across, down))
    p.box(mul(add(top, foot), 0.5), (0.08, 0.06, 0.6), WOOD, (across, back, down))  # the stock, broad
    # Its tips swept well back, so it reads as a bow and not as the hat's round brim.
    points = [add(top, (SLUNG_HALF * k / 2, 0.0, 0.14 * (abs(k) / 2) ** 2)) for k in (-2, -1, 0, 1, 2)]
    for a, b in zip(points, points[1:]):
        p.tube(a, b, 0.036, 5, STEEL)  # thick and pale enough to show from above at night, a limb not a brim
    nut = add(top, mul(down, 0.2))
    for tip in (points[0], points[-1]):
        p.tube(tip, nut, 0.006, 3, LINEN)
    return p


# Where the warden's mace runs from the fist at rest: near the forearm's line, turned so that in `idle`
# it hangs plumb from the fist (the forearm in idle takes rest +x to (0.24, -0.94, -0.26), +y to
# (0.97, 0.23, 0.04), +z to (0.02, -0.26, 0.97)).
MACE_AXIS = (0.932, -0.236, 0.259)


def warden_bar() -> Piece:
    """The warden's mace, cast all of a piece with the arm that holds it: hung from the forearm's bone
    and running on from the fist near the forearm's line, so in idle it hangs plumb from the hand; a plain bronze bar, a knob above the fist, a heavy head of four flanges round a band."""
    p = Piece("warden_bar", "DEF-forearm.R", False)
    along, across, flat = held(MACE_AXIS)
    p.tube(fist(mul(along, -0.05)), fist(mul(along, 0.6)), 0.028, 6, BRONZE)
    p.tube(fist(mul(along, -0.08)), fist(mul(along, -0.04)), 0.04, 6, BRONZE)  # the knob above the fist
    p.tube(fist(mul(along, 0.46)), fist(mul(along, 0.7)), 0.05, 6, BRONZE)  # the head's band
    for axis in (across, flat):
        p.box(fist(mul(along, 0.58)), (0.21, 0.025, 0.2), BRONZE, (axis, cross(along, axis), along))  # flanges
    return p


def warden_helm() -> Piece:
    """The warden's helm: a broad bronze cap over the crown down to the brow and the nape, a flared rim,
    and a crest ridge from the brow to the nape, its shape from above."""
    p = Piece("warden_helm", "DEF-head", False)
    p.lathe([(1.885, 0.02, 0.022, 0.004, 0), (1.86, 0.076, 0.094, 0.0, 0), (1.81, 0.104, 0.13, 0.0, 0),
             (1.75, 0.11, 0.138, 0.0, 0), (1.715, 0.114, 0.142, 0.0, 0)], 12, BRONZE, cap=True)
    p.lathe([(1.715, 0.114, 0.142, 0.0, 0), (1.705, 0.128, 0.156, 0.0, 0)], 12, BRONZE)  # the rim
    p.box((0.0, 1.895, 0.0), (0.035, 0.07, 0.27), BRONZE)  # the crest
    p.box((0.0, 1.86, -0.13), (0.035, 0.09, 0.04), BRONZE)  # its front, down to the brow
    return p


def warden_cuff(side: int) -> Piece:
    """A broad bronze cuff round the wrist."""
    bone = "DEF-forearm.R" if side > 0 else "DEF-forearm.L"
    p = Piece("warden_cuff_" + ("r" if side > 0 else "l"), bone, False)
    start = BONES[bone]
    p.tube(add(start, (side * 0.15, 0.0, 0.0)), add(start, (side * 0.25, 0.0, 0.0)), 0.056, 8, BRONZE)
    return p


def splint() -> Piece:
    """The wounded sergeant's splint: two laths along the shin, outside and in front, bound with three
    broad bands of linen, wide enough to read from above."""
    p = Piece("splint", "DEF-shin.L", False)
    top = BONES["DEF-shin.L"]
    for offset in ((-0.065, 0.0), (0.0, -0.065)):  # outside (-x on the left leg), in front (-z)
        p.box(add(top, (offset[0], -0.2, offset[1])), (0.022 if offset[0] else 0.05, 0.4, 0.05 if offset[0] else 0.022),
              PALE_WOOD)
    for depth in (0.07, 0.2, 0.33):
        p.box(add(top, (-0.005, -depth, -0.005)), (0.17, 0.08, 0.17), LINEN)
    return p


PIECES = [sword, hammer, staff, lambda: shield("shield", 0.85, 0.5), lambda: shield("shield_large", 1.05, 0.58),
          helmet, mail_coif, veil, skirt_long, skirt_short, apron, mantle, lambda: wrap("toca", TOCA_RINGS),
          lambda: wrap("hood", HOOD_RINGS), casket, kettle_hat, crossbow, crossbow_slung, warden_bar, warden_helm,
          lambda: warden_cuff(-1), lambda: warden_cuff(1), splint, mantle_lined, circlet]


# ---- writing them ------------------------------------------------------------------------------

def build(piece: Piece) -> None:
    def uv_of(colour):
        if piece.name in OWN_SQUARES:
            return ((colour + 0.5) / len(REGION_NAMES), 0.5)
        return CLOTH_UV if piece.cloth else ((colour + 0.5) / len(GEAR_PALETTE), 0.5)

    export(piece, BONES[piece.bone], OUT / f"{piece.name}.glb", uv_of, piece.cloth, "tools/blender/gear.py")


def write_shape(piece: Piece) -> None:
    """The piece's `ClothShape`: for each stretching key and each ring height (to the millimetre),
    the reach of the ring's furthest vertex that way at rest and that vertex's extra reach under the
    key, in the piece's frame."""
    origin = BONES[piece.bone]
    names = [name for name in KEY_DIRECTIONS if name in piece.keys]
    tables = []
    for name in names:
        way = KEY_DIRECTIONS[name]
        by_height: dict[int, tuple[float, float]] = {}
        for v, offset in zip(piece.verts, piece.keys[name]):
            local = sub(v, origin)
            height = round(local[1] * 1000)
            reach, extra = dot(local, way), dot(offset, way)
            if height not in by_height or reach > by_height[height][0]:
                by_height[height] = (reach, extra)
        rows = ", ".join("%.5f, %.5f, %.5f" % (h / 1000, r, e) for h, (r, e) in sorted(by_height.items()))
        tables.append(f"PackedVector3Array({rows})")
    text = "\n".join([
        '[gd_resource type="Resource" script_class="ClothShape" load_steps=2 format=3]', "",
        '[ext_resource type="Script" path="res://src/units/cloth_shape.gd" id="1_shape"]', "",
        "[resource]", 'script = ExtResource("1_shape")',
        "keys = PackedStringArray(%s)" % ", ".join(f'"{n}"' for n in names),
        "rings = Array[PackedVector3Array]([%s])" % ", ".join(tables),
        "flattens = %s" % ("true" if "flat" in piece.keys else "false"),
        "lifts = %s" % ("true" if any(n.endswith("_up") for n in piece.keys) else "false"),
        "seats = %s" % ("true" if "seat" in piece.keys else "false"),
        "hangs = %s" % ("true" if "hang" in piece.keys else "false"), ""])
    (OUT / f"{piece.name}_cloth.tres").write_text(text)
    print(f"wrote {piece.name}_cloth.tres")


def write_palette() -> None:
    """The gear palette as an 8 x 1 RGB PNG, written byte by byte so it never changes."""
    row = b"\x00" + b"".join(bytes(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in GEAR_PALETTE)

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", len(GEAR_PALETTE), 1, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(row, 9)) + chunk(b"IEND", b"")
    (OUT / "palette-gear.png").write_bytes(png)
    print("wrote palette-gear.png")


def main() -> None:
    require_blender("gear")
    OUT.mkdir(parents=True, exist_ok=True)
    write_palette()
    for make in PIECES:
        piece = make()
        triangles = piece.triangles()
        if triangles >= MAX_TRIANGLES:
            sys.exit(f"gear: {piece.name} has {triangles} triangles, at most {MAX_TRIANGLES - 1} allowed")
        build(piece)
        if piece.cloth and piece.keys:
            write_shape(piece)
        print(f"wrote {piece.name}.glb: {triangles} triangles")


if __name__ == "__main__":
    main()
