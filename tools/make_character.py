#!/usr/bin/env python3
"""Makes the human model and its palettes from Quaternius's Universal Animation Library (CC0).

    uv run --python 3.12 --with pygltflib==1.16.5 --with numpy==2.5.5 --with pillow==13.0.0 \
        python3 tools/make_character.py <AnimationLibrary_Godot_Standard.glb>
    uv run --python 3.12 --with pygltflib==1.16.5 --with numpy==2.5.5 --with pillow==13.0.0 \
        python3 tools/make_character.py --palettes-only

The versions are pinned because the output is compared byte for byte: another pygltflib can write
the JSON differently and another Pillow or zlib can compress the PNGs differently.

The library's mannequin is a fully animated human with no clothes. This tool dresses it with
colour alone: every triangle is given one body region, and its texture coordinates point at that
region's square in a 16 x 1 palette image. A character's look is then a palette,
`assets/characters/human/palette-<name>.png`. The last eight squares colour the faces that
`tools/blender/heads.py` makes (eyes, brows, lips, beard, the shadowed skin); the body uses only the
first eight.

The mannequin is built of rigid pieces: segments (head and chest, upper arm, forearm, thigh, shin,
foot...) and small joint pieces between them (neck, elbow, wrist, waist, hip, knee, ankle). Region
borders are put on the borders between pieces wherever possible, because a border drawn through a
piece follows its triangles and comes out ragged. A segment's vertices take the region of the bone
that moves them; a joint piece takes one region as a whole.

The mannequin's own head is taken off: every segment triangle the head bone moves is dropped, and
the neck joint piece stays, so nothing of the model is above `NECK_TOP`. Each character wears a
head of its own instead (`tools/blender/heads.py`), which closes over the neck joint.

The body every garment covers is taken off too: the chest, the abdomen and the upper arms, every
piece that only `CLOTHED` bones move. Each dress wears garments there instead (`tools/blender/gear.py`),
which are the figure's surface: the neck joint, the pelvis, the elbows and the forearms stay.

The model keeps only the clips in CLIPS, renamed; `stagger` is made here from `Hit_Head`, `feed`
from `PickUp_Table` (the library has no feeding clip: the figure bows its head and leans in, as over
someone's neck, swaying a little, its feet still) and `kneel` from the kneeling middle of
`Fixing_Kneeling`. Clips
that loop are written with a `_loop` ending, which Godot's importer reads as looping and removes,
so the game sees exactly the names in CLIPS. The mesh is turned to face -Z, Godot's forward, and
the binary buffer is rebuilt to hold only what the model uses. The output is byte-identical from
one run to the next.
"""
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets/characters/human"
DEFAULT_PALETTE = "alvar"  # the one the model's own material shows

REGION_NAMES = ["skin", "hair", "tunic", "sleeves", "skirt", "hose", "boots", "trim",
                "eye_white", "iris", "brow", "lips", "beard", "socket", "shade", "stubble"]
(SKIN, HAIR, TUNIC, SLEEVES, SKIRT, HOSE, BOOTS, TRIM,
 EYE_WHITE, IRIS, BROW, LIPS, BEARD, SOCKET, SHADE, STUBBLE) = range(len(REGION_NAMES))

# Heights in metres on the 1.83 m mannequin, in its own frame (y up, facing +z before the turn).
NECK_TOP = 1.666       # the top of the neck joint piece: nothing of the model is above it
HEAD_BONE = "DEF-head"  # the bone whose segment triangles are taken off
SEGMENTS, JOINTS = "M_Main", "M_Joints"  # the library's materials for the two kinds of piece
BELT = (0.99, 1.12)    # segment pieces wholly inside this band (the rim above the hips) are belt
BELT_PIECES = 1        # the pelvis's upper rim (the abdomen's lower rim went with the abdomen)
# The bones whose body every garment covers (`tools/blender/gear.py`): the chest and the abdomen, the
# collarbones and the upper arms. A piece goes when all its vertices follow these (or the neck, whose
# lowest vertices belong to the chest's piece) and some follow these.
CLOTHED = {"DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-shoulder.L", "DEF-shoulder.R",
           "DEF-upper_arm.L", "DEF-upper_arm.R"}
# Twelve pieces: three on each upper arm, and six of the chest and the abdomen, the joint between them
# among them.
# The waist joint stays (the hips move it too): it fills the waist from inside, under the garments.
CLOTHED_PIECES = 12
CLOTHED_TRIANGLES = 1342

PALETTES = {
    # skin, hair, tunic, sleeves, skirt, hose, boots, trim,
    # eye_white, iris, brow, lips, beard, socket, shade, stubble
    # Brother Alvar: the white habit of a knight-friar, its scapular a shade darker (the hose square,
    # which the long skirt hides), a rope belt; brown hair, no beard.
    "alvar": ["#d8aa88", "#4a3324", "#ece8de", "#e2ddd0", "#dcd6c8", "#cfc7b4", "#5e3d22", "#a48c5c",
              "#e6dccb", "#3c2a1c", "#3a281a", "#a8685a", "#4a3324", "#b48464", "#a87a5a", "#c49c7e"],
    # Zahra: a deep teal robe with fitted sleeves, a pale sash, dark hair; dark, strong brows. Her hose
    # is the skirt's colour, as the long skirt's front and back panels take the hose square.
    "zahra": ["#b78462", "#1a1412", "#17625e", "#1d6b66", "#145651", "#145651", "#4a3020", "#e0d2b0",
              "#e2d6c2", "#2a1a10", "#120e0c", "#8a4a40", "#1a1412", "#8e5e42", "#8a5c40", "#a8785a"],
    # Gonzalo: grey wool, a brown leather apron, bare forearms, iron-grey hair, a grey beard.
    "gonzalo": ["#cf9e7a", "#8e8e8c", "#7a7c7c", "#cf9e7a", "#7a4a26", "#5c5e5e", "#3a2a1e", "#3c2616",
                "#e0d6c6", "#3a3a40", "#5a5856", "#a0645a", "#b2b0aa", "#a87a5c", "#a27656", "#b8927a"],
    # Crusaders: dark mail sleeves and grey hose under a dark red surcoat, a leather belt.
    "crusader": ["#d6a684", "#4e3826", "#7c1616", "#6c7378", "#761414", "#8c9296", "#2e2620", "#3c2c1e",
                 "#e4dac8", "#4a3424", "#3a2a1c", "#a46658", "#4e3826", "#b08262", "#a87c5e", "#b89478"],
    # Sergeants: the same, with a bronze surcoat and a darker trim; an older man, a greying moustache.
    "sergeant": ["#d2a07c", "#3a2a1e", "#9a7230", "#6c7378", "#8e6a2c", "#8c9296", "#2e2620", "#2a1e14",
                 "#ddd2c0", "#3e3020", "#2e241a", "#9a5e50", "#7a7068", "#a67858", "#9e7254", "#b08c72"],
    # Malakor: the darkest figure, a cold charcoal, with a crimson sash; pale, the eyes dark-ringed.
    # His hose is the skirt's colour, like Zahra's.
    "malakor": ["#e8ddd2", "#141214", "#363b44", "#30353e", "#2c3038", "#2c3038", "#16171b", "#c8102e",
                "#efe8de", "#481818", "#141214", "#9c7e80", "#141214", "#5e4a58", "#c8bab2", "#d2c6bc"],
    # Inigo the smith: brown, a soot-dark apron, bare forearms; short dark hair, light stubble.
    "smith": ["#c69270", "#2e2018", "#6e4a2a", "#c69270", "#2a2624", "#4e3824", "#2c2018", "#1a1614",
              "#ded2bc", "#2e2014", "#22180e", "#985c4c", "#2e2018", "#9e6e50", "#9a6a4e", "#b2876a"],
    # The captive: a torn, dirty undershirt, bare forearms, lower legs and feet; matted hair, a beard.
    "captive": ["#c9a084", "#3a2e24", "#b4ae9e", "#c9a084", "#968e7c", "#c29a7e", "#ad866a", "#6e624e",
                "#d6cab6", "#3a2c1e", "#2c2218", "#946454", "#3a2e24", "#9a7462", "#9c7860", "#a08470"],
    # Elena: a deep plum wool gown, the white linen toca round head and neck (the trim square), a
    # light brown leather satchel and belt (the boots' square); skin a little lighter than Zahra's,
    # dark brows. Her hose is the skirt's colour, as the long skirt's panels take it.
    "elena": ["#c99e7e", "#2a1c16", "#4b2443", "#46213e", "#42203b", "#42203b", "#8a5c34", "#e6dfd0",
              "#e8decd", "#3a2416", "#1e140e", "#8e5048", "#2a1c16", "#a07458", "#9a6e52", "#b88e72"],
    # The Blood-Forged: blackened mail under a brown-black surcoat with no device, girt with a thin red
    # belt (the trim square); a dark hood (the hose square, as their hose); dark hair, dark stubble.
    "blood_forged": ["#c89878", "#1c1612", "#1f1915", "#2b2d32", "#1d1713", "#2a2420", "#1c1814", "#8a1a1c",
                     "#dcd0be", "#2a1c14", "#1a1410", "#8a5446", "#1c1612", "#9a6c50", "#94684c", "#5e4c40"],
    # The boy: a crusader's surcoat of undyed, dirty linen (darker than Alvar's white habit) with a
    # red cross (the trim square, which also girds it) over a greyer linen shirt (the sleeves'
    # square, which also colours his forearms), brown hose; fair hair, a fresh face.
    "boy": ["#e2b696", "#c4a064", "#bcae8c", "#a39a82", "#b6a886", "#5c4a3a", "#4a3426", "#a01c1c",
            "#eee4d4", "#3e5a72", "#a07c48", "#b8705e", "#c4a064", "#c49274", "#bc8c6c", "#d6ac8c"],
    # The man-at-arms of the city: a quilted tunic in its colours, dull green and buff, buff sleeves,
    # a green skirt; greying hair, a short grey beard; the eye white's linen also binds his head.
    "man_at_arms": ["#c89676", "#5e544a", "#4c5a38", "#b9a476", "#4a5636", "#6a6250", "#3a2a1e", "#3a2a1c",
                    "#dcd2c0", "#3a3020", "#4a4038", "#965a4e", "#7a7268", "#a07256", "#9a6c50", "#76706a"],
    # The crossbowman: a padded jack in woad blue, the one blue of the cast (the reds are the men-at-
    # arms', the bronze the sergeants'), jack sleeves to the wrist and the jack's skirts the same; brown
    # hose, a leather belt and quiver (the trim square); the bolts' pale fletching is the eye white's.
    "crossbowman": ["#cc9a78", "#5a3a22", "#4f75a8", "#4a6e9e", "#46699a", "#6a5e4c", "#3a2a1e", "#5a3a1e",
                    "#e2d8c6", "#3a2a1c", "#3a2818", "#a4645a", "#5a3a22", "#a87a5a", "#a27454", "#8a6a52"],
    # The sergeant, wounded: the sergeant's colours, his face drained (skin and shade paler), his
    # cropped grey-brown hair bare, the eye white's square a clean pale linen for his bandage.
    "sergeant_wounded": ["#c4a088", "#4e4238", "#9a7230", "#6c7378", "#8e6a2c", "#8c9296", "#2e2620", "#2a1e14",
                         "#ece6d8", "#3e3020", "#3e342a", "#8e5e54", "#7a7068", "#a07c64", "#9a7a62", "#a88c78"],
    # The captain: the sergeant's bronze surcoat and steel, and a violet cloak of rank (the trim square,
    # which also belts him); a dark beard.
    "captain": ["#d0a07e", "#2e2218", "#9a7230", "#6c7378", "#8e6a2c", "#8c9296", "#2e2620", "#6a3488",
                "#ddd2c0", "#2e2014", "#2a1e14", "#9a5e50", "#2e2620", "#a67858", "#9e7254", "#7a6050"],
    # Doña Sancha: the Blood-Forged's near-black, a surcoat over blackened mail, their thin red belt;
    # iron-grey hair, bound back, cooler and darker than her pale skin so her head reads as hair from
    # above; an older, pale face. Her mantle's lining is a pale cold silver-grey, which no one else
    # wears: the stubble square, which a woman's head never paints, holds it.
    "sancha": ["#d6b29a", "#7c8087", "#1c191b", "#2b2d32", "#1b1719", "#262224", "#1c1814", "#8a1a1c",
               "#e8e0d2", "#4a3424", "#5e5448", "#9a524c", "#7c8087", "#a07a66", "#a4846e", "#b8c2d0"],
    # The wardens: no flesh. A warm umber stone, saturated enough to stay warm in the hall's cold light
    # and still darker than any cloth of the party (the tunic and skirt squares, the skirt's front and
    # back panels darker still), and bronze: the face, hands and
    # neck (skin), the forearms (sleeves), the crown under the helm (hair), the bands (trim), the feet;
    # the brow line in the darkest bronze. Helm, collar, cuffs and mace are the gear palette's bronze.
    "warden": ["#a47a36", "#6e5226", "#745a3a", "#8c6a30", "#6a5236", "#58442e", "#5a4424", "#b8903e",
               "#8a6a30", "#3a2a14", "#3e2c14", "#7a5a28", "#7a5a28", "#5a4420", "#6a5024", "#7a5a29"],
}

# Game name: (library clip, loops). `stagger` and `feed` are made by PINGPONG below.
CLIPS = {
    "idle": ("Idle_Loop", True),
    "walk": ("Walk_Loop", True),
    "run": ("Jog_Fwd_Loop", True),
    "attack": ("Sword_Attack", False),
    "hit": ("Hit_Chest", False),
    "death": ("Death01", False),
    "cast": ("Spell_Simple_Shoot", False),
    "interact": ("Interact", False),
    "stagger": ("Hit_Head", True),
    "talk": ("Idle_Talking_Loop", True),
    "sit": ("Sitting_Idle_Loop", True),
    "sit_talk": ("Sitting_Talking_Loop", True),
    "feed": ("PickUp_Table", True),
    "kneel": ("Fixing_Kneeling", True),
    "brace": ("Push_Loop", True),
}
# Loops made from a stretch of a library clip: game name: (first key, last key, slowed by[, every]).
# The keys are played forward then back, so the ends meet; with `every`, only every so many keys are
# kept, for a long stretch whose motion is slow enough to need fewer. `stagger` reels on the blow of Hit_Head; `feed`
# holds PickUp_Table's deepest bow, head down and leaning in, as a slow sway; `kneel` is the stretch of
# Fixing_Kneeling down on one knee, working with both hands at something on the ground before it (the
# clip's kneeling down and getting up again are left out), so a figure held in it kneels at its task.
PINGPONG = {
    "stagger": (2, 10, 1.5),
    "feed": (5, 8, 4.0),
    "kneel": (28, 118, 1.0, 3),
}

WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
FLOAT, UBYTE, USHORT = 5126, 5121, 5123
ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER = 34962, 34963
NEAREST, CLAMP_TO_EDGE = 9728, 33071


def segment_region(bone: str) -> int | None:
    """The region of a segment vertex moved most by `bone`."""
    if "neck" in bone or "hand" in bone or "f_" in bone or "thumb" in bone:
        return SKIN
    if "forearm" in bone:
        return SLEEVES
    if "upper_arm" in bone or "shoulder" in bone or "spine" in bone:
        return TUNIC
    if "hips" in bone or "thigh" in bone:
        return SKIRT
    if "shin" in bone:
        return HOSE
    if "foot" in bone or "toe" in bone:
        return BOOTS
    return None


def joint_region(bones: set[str]) -> int | None:
    """The region of a whole joint piece whose vertices are moved most by `bones`."""
    def has(*parts: str) -> bool:
        return any(part in bone for bone in bones for part in parts)
    if has("head", "neck", "hand", "f_", "thumb"):
        return SKIN  # the neck, the wrists and the knuckles
    if has("forearm", "upper_arm"):
        return SLEEVES  # the elbow
    if has("spine.001"):
        return TRIM  # the waist: the belt, with the rims either side of it
    if has("spine", "shoulder"):
        return TUNIC  # the chest
    if has("foot", "toe"):
        return BOOTS  # the ankle
    if has("thigh", "hips"):
        return SKIRT  # the hip and the knee: the skirt's hem falls below the knee
    return None


def main(source: str) -> None:
    import numpy as np
    from pygltflib import (GLTF2, Accessor, BufferView, Image as GltfImage, Material,
                           PbrMetallicRoughness, Primitive, Sampler, Texture, TextureInfo)

    dtypes = {FLOAT: np.float32, USHORT: np.uint16, UBYTE: np.uint8, 5125: np.uint32}
    gltf = GLTF2().load(source)
    old_blob = gltf.binary_blob()
    old_accessors = gltf.accessors
    old_views = gltf.bufferViews

    def read(index: int) -> np.ndarray:
        accessor = old_accessors[index]
        view = old_views[accessor.bufferView]
        dtype = np.dtype(dtypes[accessor.componentType])
        width = WIDTH[accessor.type]
        assert not view.byteStride or view.byteStride == dtype.itemsize * width, f"accessor {index} is interleaved"
        assert accessor.sparse is None, f"accessor {index} is sparse"
        offset = (view.byteOffset or 0) + (accessor.byteOffset or 0)
        return np.frombuffer(old_blob, dtype=dtype, count=accessor.count * width, offset=offset).reshape(
            accessor.count, width)

    # A fresh buffer holding only what the model uses, in a fixed order, every view 4-byte aligned.
    blob = bytearray()
    accessors: list = []
    views: list = []

    def add(data: np.ndarray, kind: str, component: int, target=None, bounds: bool = False) -> int:
        raw = np.ascontiguousarray(data.astype(dtypes[component])).tobytes()
        views.append(BufferView(buffer=0, byteOffset=len(blob), byteLength=len(raw), target=target))
        blob.extend(raw)
        while len(blob) % 4:
            blob.append(0)
        accessor = Accessor(bufferView=len(views) - 1, componentType=component, count=len(data), type=kind)
        if bounds:
            accessor.min = data.min(axis=0).astype(float).tolist()
            accessor.max = data.max(axis=0).astype(float).tolist()
        accessors.append(accessor)
        return len(accessors) - 1

    copied: dict[int, int] = {}

    def copy(index: int, bounds: bool = False) -> int:
        if index not in copied:
            old = old_accessors[index]
            copied[index] = add(read(index), old.type, old.componentType, bounds=bounds)
        return copied[index]

    # The mesh: both of the library's primitives joined into one, one region per triangle.
    assert len(gltf.meshes) == 1 and len(gltf.skins) == 1, "expected the library's one mesh and one skin"
    bones = [gltf.nodes[j].name for j in gltf.skins[0].joints]
    parts = {"position": [], "normal": [], "joints": [], "weights": [], "triangles": [], "joint_piece": []}
    base = 0
    kinds = [gltf.materials[p.material].name for p in gltf.meshes[0].primitives]
    assert sorted(kinds) == sorted([SEGMENTS, JOINTS]), f"expected one {SEGMENTS} and one {JOINTS} part, got {kinds}"
    for primitive, kind in zip(gltf.meshes[0].primitives, kinds):
        position = read(primitive.attributes.POSITION)
        parts["joint_piece"].append(np.full(len(position), kind == JOINTS))
        parts["position"].append(position)
        parts["normal"].append(read(primitive.attributes.NORMAL))
        assert old_accessors[primitive.attributes.WEIGHTS_0].componentType == FLOAT, "weights are not floats"
        joint_index = read(primitive.attributes.JOINTS_0)
        assert joint_index.max() < 256, "a joint index does not fit in a byte"
        parts["joints"].append(joint_index)
        parts["weights"].append(read(primitive.attributes.WEIGHTS_0))
        parts["triangles"].append(read(primitive.indices).reshape(-1, 3).astype(np.int64) + base)
        base += len(position)
    position, normal, joints, weights, triangles, joint_piece = (np.concatenate(parts[k]) for k in (
        "position", "normal", "joints", "weights", "triangles", "joint_piece"))
    lead = joints[np.arange(len(joints)), weights.argmax(axis=1)]
    # The head comes off: every segment triangle with a corner the head bone moves. The neck joint
    # piece stays, and the head each character wears closes over it.
    head = np.array([bones[b] == HEAD_BONE for b in lead])
    off = ~joint_piece[triangles[:, 0]] & head[triangles].any(axis=1)
    assert off.any(), f"no segment triangle follows {HEAD_BONE}"
    triangles = triangles[~off]
    # The body under the garments comes off: every piece, segment or joint, that only the clothed
    # bones (and the neck) move. Each garment is the body's surface there.
    clothed = np.array([bones[b] in CLOTHED for b in lead])
    neck_or_clothed = clothed | np.array([bones[b] == "DEF-neck" for b in lead])
    hidden = np.zeros(len(position), dtype=bool)
    hidden_pieces = 0
    for kind in (~joint_piece[triangles[:, 0]], joint_piece[triangles[:, 0]]):
        for piece in pieces(triangles[kind], len(position)):
            if neck_or_clothed[piece].all() and clothed[piece].any():
                hidden[piece] = True
                hidden_pieces += 1
    gone = hidden[triangles].all(axis=1)
    assert hidden_pieces == CLOTHED_PIECES, f"expected {CLOTHED_PIECES} clothed pieces, found {hidden_pieces}"
    assert gone.sum() == CLOTHED_TRIANGLES, f"expected {CLOTHED_TRIANGLES} clothed triangles, found {gone.sum()}"
    triangles = triangles[~gone]
    used = np.zeros(len(position), dtype=bool)
    used[triangles.reshape(-1)] = True
    highest = position[used, 1].max()
    assert highest <= NECK_TOP, f"the model reaches {highest:.3f} m, above NECK_TOP"
    assert highest > NECK_TOP - 0.002, f"the model's top, {highest:.3f} m, is below NECK_TOP"
    of_vertex = np.full(len(position), -1)
    unmapped = set()
    for i in np.flatnonzero(~joint_piece & used):
        region = segment_region(bones[lead[i]])
        if region is None:
            unmapped.add(bones[lead[i]])
        else:
            of_vertex[i] = region
    # The rims of the abdomen and the pelvis on either side of the waist joint widen the belt.
    belt = 0
    for piece in pieces(triangles[~joint_piece[triangles[:, 0]]], len(position)):
        heights = position[piece, 1]
        if BELT[0] <= heights.min() and heights.max() <= BELT[1] and abs(position[piece, 0]).max() < 0.2:
            of_vertex[piece] = TRIM
            belt += 1
    assert belt == BELT_PIECES, f"expected {BELT_PIECES} belt pieces round the waist, found {belt}"
    for piece in pieces(triangles[joint_piece[triangles[:, 0]]], len(position)):
        piece_bones = {bones[lead[i]] for i in piece}
        region = joint_region(piece_bones)
        if region is None:
            unmapped.add(" + ".join(sorted(piece_bones)))
        else:
            of_vertex[piece] = region
    if unmapped:
        sys.exit(f"make_character: no region for the bones {', '.join(sorted(unmapped))}")
    # A triangle takes the commonest region among its corners (the lowest on a tie), and a vertex
    # is copied once for each region that uses it, so no triangle spans two palette squares.
    remap: dict[tuple[int, int], int] = {}
    order: list[tuple[int, int]] = []
    faces = []
    for tri in triangles:
        region = int(np.bincount(of_vertex[tri]).argmax())
        for v in tri:
            key = (int(v), region)
            if key not in remap:
                remap[key] = len(order)
                order.append(key)
            faces.append(remap[key])
    source_index = np.array([k[0] for k in order])
    regions = np.array([k[1] for k in order])
    uv = np.stack([(regions + 0.5) / len(REGION_NAMES), np.full(len(order), 0.5)], axis=1)
    assert len(order) < 65536, "too many vertices for 16-bit indices"
    mesh_primitive = Primitive(material=0, mode=4)
    mesh_primitive.attributes.POSITION = add(position[source_index], "VEC3", FLOAT, ARRAY_BUFFER, bounds=True)
    mesh_primitive.attributes.NORMAL = add(normal[source_index], "VEC3", FLOAT, ARRAY_BUFFER)
    mesh_primitive.attributes.TEXCOORD_0 = add(uv, "VEC2", FLOAT, ARRAY_BUFFER)
    mesh_primitive.attributes.JOINTS_0 = add(joints[source_index], "VEC4", UBYTE, ARRAY_BUFFER)
    mesh_primitive.attributes.WEIGHTS_0 = add(weights[source_index], "VEC4", FLOAT, ARRAY_BUFFER)
    mesh_primitive.indices = add(np.array(faces), "SCALAR", USHORT, ELEMENT_ARRAY_BUFFER)
    gltf.meshes[0].primitives = [mesh_primitive]
    gltf.skins[0].inverseBindMatrices = copy(gltf.skins[0].inverseBindMatrices)

    # One material, showing the default palette through nearest sampling.
    gltf.images = [GltfImage(uri=f"palette-{DEFAULT_PALETTE}.png")]
    gltf.samplers = [Sampler(magFilter=NEAREST, minFilter=NEAREST, wrapS=CLAMP_TO_EDGE, wrapT=CLAMP_TO_EDGE)]
    gltf.textures = [Texture(sampler=0, source=0)]
    gltf.materials = [Material(name="palette", doubleSided=False, pbrMetallicRoughness=PbrMetallicRoughness(
        baseColorFactor=[1.0, 1.0, 1.0, 1.0], baseColorTexture=TextureInfo(index=0),
        metallicFactor=0.0, roughnessFactor=1.0))]

    # Turn the rig to face -Z: the library's figure faces +Z.
    rig = [n for n in gltf.nodes if n.name == "Rig"]
    assert len(rig) == 1 and rig[0].rotation is None and rig[0].matrix is None, "no plain Rig node"
    rig[0].rotation = [0.0, 1.0, 0.0, 0.0]

    # The clips.
    by_name = {a.name: a for a in gltf.animations}
    missing = sorted(source for source, _ in CLIPS.values() if source not in by_name)
    if missing:
        sys.exit(f"make_character: the library has no clip {', '.join(missing)}")
    animations = []
    for name, (source_name, loops) in CLIPS.items():
        animation = by_name[source_name]
        if name in PINGPONG:
            make_pingpong(animation, source_name, PINGPONG[name], read, add)
        else:
            for sampler in animation.samplers:
                sampler.input = copy(sampler.input, bounds=True)
                sampler.output = copy(sampler.output)
        animation.name = f"{name}_loop" if loops else name
        animations.append(animation)
    gltf.animations = animations

    gltf.accessors = accessors
    gltf.bufferViews = views
    gltf.buffers[0].byteLength = len(blob)
    gltf.set_binary_blob(bytes(blob))
    gltf.asset.generator = "tools/make_character.py"
    OUT.mkdir(parents=True, exist_ok=True)
    gltf.save_binary(str(OUT / "human.glb"))
    print("wrote human.glb:", len(faces) // 3, "triangles,", len(order), "vertices,",
          round(len(blob) / 1e6, 2), "MB of data")
    write_palettes()


def pieces(triangles, count: int) -> list[list[int]]:
    """The connected pieces of a mesh, as lists of vertex indices, in order of their first vertex."""
    parent = list(range(count))

    def root(v: int) -> int:
        while parent[v] != v:
            parent[v] = parent[parent[v]]
            v = parent[v]
        return v

    for a, b, c in triangles:
        parent[root(int(b))] = root(int(a))
        parent[root(int(c))] = root(int(a))
    used = sorted({int(v) for v in triangles.reshape(-1)})
    groups: dict[int, list[int]] = {}
    for v in used:
        groups.setdefault(root(v), []).append(v)
    return sorted(groups.values(), key=lambda group: group[0])


def make_pingpong(animation, source_name: str, stretch: tuple, read, add) -> None:
    """Turns a clip into a loop: its keys `stretch[0]` to `stretch[1]` forward, then back to where
    they began, `stretch[2]` times slower; with a fourth number, only every that many keys."""
    import numpy as np

    inputs = {s.input for s in animation.samplers}
    assert len(inputs) == 1, f"{source_name}'s channels have different key times"
    times = read(next(iter(inputs)))[:, 0]
    first, last, slow = stretch[:3]
    every = stretch[3] if len(stretch) > 3 else 1
    assert last < len(times), f"{source_name} has fewer keys than its stretch needs"
    assert (last - first) % every == 0, f"{source_name}'s stretch does not end on a kept key"
    forward = list(range(first, last + 1, every))
    keys = forward + forward[-2::-1]  # first .. last .. first
    step = np.diff(times[forward])
    gaps = np.concatenate([step, step[::-1]]) * slow
    new_times = np.concatenate([[0.0], np.cumsum(gaps)]).reshape(-1, 1)
    new_input = add(new_times, "SCALAR", FLOAT, bounds=True)
    for sampler in animation.samplers:
        assert sampler.interpolation in (None, "LINEAR"), f"{source_name} has {sampler.interpolation} keys"
        values = read(sampler.output)
        kind = {width: name for name, width in WIDTH.items()}[values.shape[1]]
        sampler.input = new_input
        sampler.output = add(values[keys], kind, FLOAT)


def write_palettes() -> None:
    """Every character's palette, 16 x 1 pixels in REGION_NAMES order. Needs no model."""
    # Imported here, so the Blender tools (whose Python has no Pillow) can import this module's tables.
    from PIL import Image

    OUT.mkdir(parents=True, exist_ok=True)
    for name, colours in PALETTES.items():
        assert len(colours) == len(REGION_NAMES), f"palette {name} needs {len(REGION_NAMES)} colours"
        image = Image.new("RGB", (len(REGION_NAMES), 1))
        for x, colour in enumerate(colours):
            image.putpixel((x, 0), tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5)))
        image.save(OUT / f"palette-{name}.png", optimize=False)
        print("wrote", f"palette-{name}.png")


if __name__ == "__main__":
    if sys.argv[1:] == ["--palettes-only"]:
        write_palettes()
    elif len(sys.argv) == 2:
        main(sys.argv[1])
    else:
        sys.exit(__doc__)
