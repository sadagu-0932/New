"""바깥 세상(열린 세계) 그림: 나무·바위 언덕·덤불·수풀·땅 장식 + 땅 종류 경계(이중 격자) 타일.

sprite_gen.py 가 마지막에 부른다 (팔레트·Canvas 는 sprite_gen 것을 그대로 쓴다). 다시 실행하면 같은 결과.

만드는 것
  nature.png/json      나무(수관·줄기·그림자)·덤불·수풀·그루터기·땅 장식 스프라이트 (이름 → 자리·기준점)
  terrain_*.png/json   이중 격자 경계 타일: 칸 모서리 네 곳의 땅 종류(있음/없음 16가지)마다 둥글고 굽은 경계.
                       물·흙길·쓰러진 나무 길·마을 흙·바위 언덕. 안쪽 칸(m15)은 무늬 여러 장
  tiles_forest 등      바깥 세상 칸 타일: 바닥은 큰 풀밭 무늬를 잘라 이어 붙인 조각(floor_s…), 벽·물은 보이지 않는
                       충돌 타일(그림은 위의 것들이 그린다)

이중 격자: 모서리 타일 하나가 칸 네 개의 1/4 씩을 덮는다 (칸 경계가 아니라 칸 모서리에 놓임).
  모서리 번호 = TL 1 · TR 2 · BL 4 · BR 8 (그 모서리의 칸이 그 땅이면 켬). 게임은 LevelTerrain 이 고른다.
"""
from __future__ import annotations

import math
import random

from PIL import Image

import sprite_gen as sg
from sprite_gen import Canvas, c

OUT = sg.OUT
T = 16


# ---------------------------------------------------------------------------
# 도우미
# ---------------------------------------------------------------------------
def tile_noise(seed: int, period: int, size: int) -> list[list[float]]:
    """감싸지는(이어 붙여도 이음매 없는) 부드러운 값 잡음 0~1, size x size. period 칸마다 격자."""
    rr = random.Random(seed)
    cells = size // period
    grid = [[rr.random() for _ in range(cells)] for _ in range(cells)]
    out = [[0.0] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            fx, fy = x / period, y / period
            x0, y0 = int(fx), int(fy)
            tx, ty = fx - x0, fy - y0
            tx = tx * tx * (3 - 2 * tx)
            ty = ty * ty * (3 - 2 * ty)
            a = grid[y0 % cells][x0 % cells]
            b = grid[y0 % cells][(x0 + 1) % cells]
            c_ = grid[(y0 + 1) % cells][x0 % cells]
            d = grid[(y0 + 1) % cells][(x0 + 1) % cells]
            out[y][x] = (a + (b - a) * tx) * (1 - ty) + (c_ + (d - c_) * tx) * ty
    return out


def paste(dst: Canvas, src: Canvas, ox: int, oy: int) -> None:
    for y in range(src.h):
        for x in range(src.w):
            v = src.px[y][x]
            if v is not None:
                dst.set(ox + x, oy + y, v)


def crop(src: Canvas, x0: int, y0: int, w: int, h: int) -> Canvas:
    out = Canvas(w, h)
    for y in range(h):
        for x in range(w):
            out.px[y][x] = src.px[(y0 + y) % src.h][(x0 + x) % src.w]
    return out


def trim(cv: Canvas) -> tuple[Canvas, int, int]:
    """투명한 둘레를 잘라낸다 → (잘린 그림, 잘린 왼쪽, 잘린 위쪽)."""
    x0, y0, x1, y1 = cv.bbox()
    return crop(cv, x0, y0, x1 - x0 + 1, y1 - y0 + 1), x0, y0


# ---------------------------------------------------------------------------
# 풀밭 바닥: 64x64 이음매 없는 풀잎 결 → 16x16 조각 16장 (두 벌). 칸 좌표로 이어 붙인다
# 바탕은 밝은 잎색, 풀잎 결은 한 단계 어둡게, 잎끝은 한 단계 밝게 (대비를 낮게 · 점이 지저분하지 않게)
# ---------------------------------------------------------------------------
GRASS_TEX = 64


def grass_texture(seed: int) -> Canvas:
    S = GRASS_TEX
    t = Canvas(S, S)
    t.fill(c("leaf"))
    lush = tile_noise(seed + 1, 16, S)      # 무성한 자리 (잎결이 촘촘)
    rr = random.Random(seed)
    for y in range(S):
        for x in range(S):
            dens = 0.05 + 0.13 * lush[y][x]
            if rr.random() < dens:
                length = rr.randint(1, 3)
                lean = rr.choice((-1, 0, 0, 0, 1))
                dark = "green" if rr.random() < 0.85 else "moss"
                for k in range(length):
                    xx = (x + (lean if k == length - 1 else 0)) % S
                    t.set(xx, (y - k) % S, c(dark))
                if rr.random() < 0.18:
                    t.set((x + lean) % S, (y - length) % S, c("green_light"))
    return t


def grass_slices() -> list[tuple[str, Canvas]]:
    out = []
    for v in range(2):
        tex = grass_texture(7100 + v * 13)
        for j in range(GRASS_TEX // T):
            for i in range(GRASS_TEX // T):
                out.append((f"floor_s{v}_{i}_{j}", crop(tex, i * T, j * T, T, T)))
    return out


# ---------------------------------------------------------------------------
# 나무: 수관(잎 뭉치 여러 개가 겹친 둥근 덩어리, 햇빛은 왼쪽 위) + 줄기 + 그림자
# 칸 아래쪽에 줄기 밑동이 서고 수관은 위로 솟는다 → 줄 순서대로 그리면 아래 나무 수관이 위 나무 줄기를 덮는다
# ---------------------------------------------------------------------------
LIGHT = (-0.55, -0.75, 0.65)


def _norm(v):
    l = math.sqrt(sum(a * a for a in v))
    return tuple(a / l for a in v)


LIGHT_N = _norm(LIGHT)


def foliage(w: int, h: int, blobs: list[tuple[float, float, float, float]], ramp: list[str],
            seed: int, outline_col: str, speck: float = 0.07) -> Canvas:
    """잎 뭉치(공) 여러 개를 높이로 겹쳐 그린다. blobs = (x, y, 반지름, 높이 보탬).
    ramp = 어두운 → 밝은 색 이름. 가장 높은 공이 그 픽셀을 차지하고, 공 사이 틈은 어둡게."""
    cv = Canvas(w, h)
    top = [[None] * w for _ in range(h)]     # (높이, 밝기, 공 번호)
    for i, (bx, by, br, bz) in enumerate(blobs):
        for y in range(h):
            for x in range(w):
                dx, dy = x + 0.5 - bx, y + 0.5 - by
                d2 = dx * dx + dy * dy
                if d2 > br * br:
                    continue
                hz = math.sqrt(br * br - d2)
                height = hz + bz
                if top[y][x] is not None and top[y][x][0] >= height:
                    continue
                n = _norm((dx / br, dy / br, hz / br))
                lit = n[0] * LIGHT_N[0] + n[1] * LIGHT_N[1] + n[2] * LIGHT_N[2]
                top[y][x] = (height, lit, i, math.sqrt(d2) / br)
    rr = random.Random(seed)
    k = len(ramp)
    for y in range(h):
        for x in range(w):
            cell = top[y][x]
            if cell is None:
                continue
            height, lit, idx, edge = cell
            # 덩어리 전체의 그늘: 아래·오른쪽이 어둡다
            lit = lit * 0.85 + 0.15 - 0.3 * max(0.0, (y / h) - 0.4)
            level = int(lit * (k - 1.6) + 0.9)
            level = max(1, min(k - 2, level))
            if lit > 0.93 and height > 3:
                level = k - 1
            # 공 가장자리가 다른 공 위에 걸친 자리 = 틈 (한 단계 어둡게)
            if edge > 0.82:
                for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + ox, y + oy
                    if 0 <= xx < w and 0 <= yy < h and top[yy][xx] is not None and top[yy][xx][2] != idx \
                            and top[yy][xx][0] < height and oy >= 0:
                        level = max(0, level - 1)
                        break
            # 잎 결: 드문 어두운 점 (중간 밝기에서만)
            if 1 < level < k - 1 and rr.random() < speck:
                level -= 1
            cv.set(x, y, c(ramp[level]))
    # 바깥 테두리: 아래·오른쪽은 가장 어두운 색, 위·왼쪽은 그대로 (빛 받는 쪽은 테두리 없이)
    edge_px = []
    for y in range(h):
        for x in range(w):
            if cv.px[y][x] is not None:
                continue
            nb = [(x + ox, y + oy) for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            inside = [(xx, yy) for xx, yy in nb if 0 <= xx < w and 0 <= yy < h and cv.px[yy][xx] is not None]
            if not inside:
                continue
            below_or_right = any(yy < y or xx < x for xx, yy in inside)
            if below_or_right:
                edge_px.append((x, y))
    for x, y in edge_px:
        cv.set(x, y, c(outline_col))
    return cv


# 수관 색 단계: 숲 가장자리(햇빛 받음) → 안쪽 → 깊은 안쪽 (숲 속일수록 어둡다)
CROWN_RAMPS = [
    ["canopy_deep", "green_dark", "green", "leaf", "green_light", "lime"],
    ["canopy_deep", "green_dark", "moss", "green", "leaf", "green_light"],
    ["canopy_deep", "canopy_deep", "green_dark", "moss", "green", "leaf"],
]
CROWN_SHAPES = 4


def crown(seed: int, radius: float, ramp: list[str], fruit: bool = False) -> Canvas:
    rr = random.Random(seed)
    size = int(radius * 2) + 4
    cx, cy = size / 2, size / 2 + 0.5
    blobs = []
    # 둘레 잎 뭉치 (덩어리 윤곽이 울퉁불퉁하게)
    ring = rr.randint(6, 8)
    a0 = rr.random() * math.tau
    for i in range(ring):
        a = a0 + i * math.tau / ring + rr.uniform(-0.25, 0.25)
        dist = radius - rr.uniform(3.6, 4.6)
        br = rr.uniform(3.6, 4.8)
        blobs.append((cx + math.cos(a) * dist, cy + math.sin(a) * dist * 0.92, br, 0.0))
    # 안쪽 잎 뭉치 (가운데일수록 높다 → 둥글게 부푼 덩어리)
    for _ in range(rr.randint(5, 7)):
        a = rr.random() * math.tau
        dist = rr.uniform(0, radius - 5.5)
        br = rr.uniform(4.0, 5.4)
        bz = (radius - dist) * 0.55
        blobs.append((cx + math.cos(a) * dist, cy + math.sin(a) * dist, br, bz))
    blobs.append((cx - 0.5, cy - 1, 4.6, radius * 0.7))
    cv = foliage(size, size, blobs, ramp, seed + 3, ramp[0])
    if fruit:
        for _ in range(4):
            for _try in range(20):
                x, y = rr.randrange(3, size - 3), rr.randrange(3, size - 3)
                if cv.px[y][x] is not None and cv.px[y][x] not in (c(ramp[0]),):
                    cv.set(x, y, c("red"))
                    cv.set(x + 1, y + 1, c("crimson"))
                    break
    return cv


def trunk(seed: int) -> Canvas:
    """줄기 + 뿌리 (8x12, 밑동이 아래 가운데). 왼쪽이 밝다."""
    rr = random.Random(seed)
    cv = Canvas(10, 12)
    for y in range(0, 10):
        for x in range(3, 7):
            col = "brown_dark"
            if x == 3:
                col = "brown"
            cv.set(x, y, c(col))
        cv.set(2, y, c("outline"))
        cv.set(7, y, c("outline"))
    # 껍질 결
    for _ in range(3):
        y = rr.randrange(2, 9)
        cv.set(rr.choice((4, 5)), y, c("plum"))
    cv.set(3, rr.randrange(3, 8), c("tan"))
    # 뿌리가 퍼진다
    for x in range(1, 9):
        cv.set(x, 10, c("brown_dark"))
    cv.set(1, 10, c("outline"))
    cv.set(8, 10, c("outline"))
    cv.set(2, 9, c("brown_dark"))
    cv.set(7, 9, c("brown_dark"))
    cv.set(2, 10, c("brown"))
    for x in range(0, 10):
        if x in (0, 9):
            continue
        cv.set(x, 11, c("outline"))
    return cv


def ellipse(w: int, h: int, col: str) -> Canvas:
    cv = Canvas(w, h)
    for y in range(h):
        for x in range(w):
            dx = (x + 0.5 - w / 2) / (w / 2)
            dy = (y + 0.5 - h / 2) / (h / 2)
            if dx * dx + dy * dy <= 1.0:
                cv.set(x, y, c(col))
    return cv


def bush_sprite(seed: int, berries: bool) -> Canvas:
    rr = random.Random(seed)
    w, h = 18, 15
    blobs = []
    for i in range(5):
        a = math.pi + i * math.pi / 4 + rr.uniform(-0.2, 0.2)
        blobs.append((9 + math.cos(a) * 5.0, 10 + math.sin(a) * 4.0, rr.uniform(3.4, 4.2), 0.0))
    blobs.append((9, 9.5, 5.0, 2.5))
    blobs.append((6, 11, 3.5, 0.5))
    blobs.append((12, 11, 3.5, 0.5))
    cv = foliage(w, h, blobs, ["canopy_deep", "green_dark", "moss", "green", "leaf", "green_light"], seed, "canopy_deep",
                 speck=0.1)
    if berries:
        for _ in range(4):
            for _try in range(30):
                x, y = rr.randrange(3, w - 3), rr.randrange(3, h - 3)
                if cv.px[y][x] is not None and cv.px[y][x] != c("canopy_deep"):
                    cv.set(x, y, c("red") if seed % 3 else c("pink"))
                    break
    return cv


def tall_grass_sprite(seed: int, short: bool = False) -> Canvas:
    """키 큰 풀 한 무더기 (칸보다 조금 넓게, 아래 가운데가 기준). 뒤쪽 잎부터 그린다."""
    rr = random.Random(seed)
    w, h = 20, 16 if not short else 7
    cv = Canvas(w, h)
    blades = []
    count = 22 if not short else 14
    for _ in range(count):
        x = rr.uniform(2, w - 2)
        base = h - 1 - rr.randint(0, 3 if not short else 1)
        length = rr.randint(7, 13) if not short else rr.randint(1, 3)
        lean = rr.uniform(-0.35, 0.35) + (x - w / 2) * 0.03
        blades.append((base, x, length, lean))
    blades.sort()
    for base, x, length, lean in blades:
        for k in range(length):
            xx = int(round(x + lean * k * (k / max(length, 1))))
            yy = base - k
            if short:
                col = "green" if k == 0 else "leaf"
            else:
                col = "green_dark" if k < 2 else ("green" if k < length * 0.55 else ("leaf" if k < length - 1 else "green_light"))
            cv.set(xx, yy, c(col))
    return cv


def stump_sprite() -> Canvas:
    cv = Canvas(10, 8)
    for y in range(3, 7):
        for x in range(2, 8):
            cv.set(x, y, c("brown_dark"))
        cv.set(1, y, c("outline"))
        cv.set(8, y, c("outline"))
    cv.set(2, 4, c("brown"))
    for x in range(2, 8):
        cv.set(x, 2, c("tan"))
        cv.set(x, 7, c("outline"))
    for x in range(3, 7):
        cv.set(x, 1, c("tan"))
    cv.set(4, 2, c("skin"))
    cv.set(5, 2, c("brown"))
    cv.set(1, 2, c("outline"))
    cv.set(8, 2, c("outline"))
    for x in range(2, 8):
        cv.set(x, 0, c("outline"))
    return cv


# ---------------------------------------------------------------------------
# 땅 장식 (밟고 지나가는 그림, 충돌 없음)
# ---------------------------------------------------------------------------
def decor_sprites() -> dict[str, Canvas]:
    d: dict[str, Canvas] = {}

    def rows(rs: list[str], cmap: dict[str, str | None]) -> Canvas:
        return Canvas.from_rows(rs, cmap)

    base = {".": None, "d": "green", "m": "moss", "l": "leaf", "L": "green_light", "y": "lime",
            "w": "white", "Y": "yellow", "p": "pink", "s": "sky", "o": "outline", "S": "stone", "a": "stone_light",
            "k": "stone_dark", "P": "pale", "b": "brown", "B": "brown_dark", "t": "tan", "r": "red", "c": "crimson",
            "g": "green_dark", "O": "orange", "n": "sand", "D": "dirt", "e": "canopy_deep", "u": "purple", "x": "shadow"}
    d["tuft_dark"] = rows(["..d...", ".dd.d.", "dmdmd.", "mdmdm."], base)
    d["tuft_dark2"] = rows([".d..d", "d.dd.", "dmdmd"], base)
    d["tuft_light"] = rows(["..L..", ".lL.L", "LlLl.", "lllll"], base)
    d["tuft_light2"] = rows(["L...L.", ".L.L..", "lLlLl.", ".llll."], base)
    d["clover"] = rows([".LL.L.", "LlLLlL", ".Ll.L.", "..d..."], base)
    d["flowers_white"] = rows(["w...w.", ".d.w.w", "w.d.d.", ".d.d.."], base)
    d["flowers_yellow"] = rows(["Y.Y...", "d.dY..", "..d.Y.", "...d.d"], base)
    d["flowers_pink"] = rows([".p..p", "pdp.d", ".d.pd", "..d.."], base)
    d["flowers_blue"] = rows(["s..s.", "d.sd.", ".d.d.", "....."], base)
    d["flower_big"] = rows([".w.", "wYw", ".w.", ".d.", "ld."], base)
    d["pebbles"] = rows([".aS..", "kSk.a", ".k.Sk"], base)
    d["pebble"] = rows(["aS", "Sk"], base)
    d["rock_small"] = rows(["..aaS..", ".aPaSk.", "aaSSSkk", "oSSkkko", ".ooooo."], base)
    d["rock_mossy"] = rows(["..Ll...", ".lLaSk.", "aaSSSkk", "oSSkkko", ".ooooo."], base)
    d["mushroom"] = rows([".rr.", "rwrr", "cccc", ".PP.", ".tP."], base)
    d["mushrooms"] = rows([".rr..O.", "rwrrOOO", "cccc.P.", ".PP..P.", ".tP...."], base)
    d["fern"] = rows(["..l.l..", ".l.L.l.", "l.lLl.l", ".lldll.", "..ddd.."], base)
    d["leaves"] = rows(["O..", ".bO", "..."], base)
    d["leaves2"] = rows([".t.", "O..", "..b"], base)
    d["twig"] = rows(["b....", ".bBb.", "....b"], base)
    d["reeds"] = rows(["l..L..", "l.lL.l", "dlld.l", "dddmdd", ".mmmm."], base)
    d["lily"] = rows([".LLL.", "LlLLl", "lll.l", ".lll."], base)
    d["lily_flower"] = rows([".LLp.", "LlpPp", "lllpl", ".lll."], base)
    d["dirt_pebbles"] = rows(["k.a..", ".S..k", "..k.S"], base)
    d["dirt_crack"] = rows(["B....", ".BB..", "...BB"], base)
    d["log"] = rows(["..oooooooo..", ".otbbbbbbbo.", "otBtBBBBbbbo", "obttbBBBBbbo", ".oBBBBBBBBo.", "..oooooooo.."], base)
    return d


# ---------------------------------------------------------------------------
# 이중 격자 경계 타일
# ---------------------------------------------------------------------------
QUAD = {1: (0, 0), 2: (1, 0), 4: (0, 1), 8: (1, 1)}


def dual_field(mask: int, seed: int, wiggle: float) -> list[list[float]]:
    """모서리 묶음 mask 의 땅 영역을 32x32 (둘레 8px 포함)에 그려 흐리게 한 값(0~1). 가운데 16x16 이 타일.
    경계는 칸 경계 그대로 지나가되 모서리가 둥글어지고, 타일 안쪽에서만 살짝 굽는다 (타일 가장자리는 굽지 않아 이웃과 이어진다)."""
    S = 32
    raw = [[0.0] * S for _ in range(S)]
    for bit, (qx, qy) in QUAD.items():
        if mask & bit:
            for y in range(qy * 16, qy * 16 + 16):
                for x in range(qx * 16, qx * 16 + 16):
                    raw[y][x] = 1.0
    # 상자 흐림 두 번 (반지름 4, 합쳐 8px = 반 칸까지만 닿는다 → 이웃 타일과 경계가 어긋나지 않는다)
    r = 4
    for _ in range(2):
        tmp = [[0.0] * S for _ in range(S)]
        for y in range(S):
            for x in range(S):
                acc, n = 0.0, 0
                for k in range(-r, r + 1):
                    xx = min(S - 1, max(0, x + k))
                    acc += raw[y][xx]
                    n += 1
                tmp[y][x] = acc / n
        raw2 = [[0.0] * S for _ in range(S)]
        for y in range(S):
            for x in range(S):
                acc, n = 0.0, 0
                for k in range(-r, r + 1):
                    yy = min(S - 1, max(0, y + k))
                    acc += tmp[yy][x]
                    n += 1
                raw2[y][x] = acc / n
        raw = raw2
    rr = random.Random(seed)
    nz = tile_noise(seed, 8, 32)
    for y in range(S):
        for x in range(S):
            tx, ty = x - 8, y - 8
            wgt = max(0.0, min(tx, 16 - tx, ty, 16 - ty)) / 8.0
            wgt = min(1.0, wgt) ** 0.7
            raw[y][x] += (nz[y][x] - 0.5) * wiggle * wgt
    return raw


def dual_inside(field: list[list[float]]) -> list[list[bool]]:
    return [[v > 0.5 for v in row] for row in field]


def _dist_out(inside: list[list[bool]], x: int, y: int, maxd: int) -> int:
    """(x,y) 안쪽 칸에서 가장 가까운 바깥 칸까지 (체비쇼프 아닌 마름모 거리), 없으면 maxd."""
    S = len(inside)
    for d in range(1, maxd):
        for k in range(-d, d + 1):
            for ox, oy in ((k, d - abs(k)), (k, -(d - abs(k)))):
                xx, yy = x + ox, y + oy
                if 0 <= xx < S and 0 <= yy < S and not inside[yy][xx]:
                    return d
    return maxd


def build_dual(name: str, painter, variants: int = 3, interior: int = 4, wiggle: float = 0.5,
               seed: int = 0, slices: int = 0) -> None:
    """painter(inside 32x32, x, y, rng, mask, v, tx, ty) → 색 이름 / None.
    x,y = 둘레 포함 좌표(타일은 8~23), tx,ty = 큰 무늬(64x64) 안의 자리.
    slices > 0 이면 타일마다 큰 무늬의 어느 자리인지(모서리 좌표 % slices)까지 나눠 만든다 → 무늬가 타일 너머로 이어진다
    (이름 m{모서리}_{변형}_{i}_{j}, 안쪽은 변형 없이 m15_0_{i}_{j}). 아니면 m{모서리}_{변형}."""
    tiles: list[tuple[str, Canvas]] = []
    for mask in range(1, 16):
        if slices:
            count = 1 if mask == 15 else variants
        else:
            count = interior if mask == 15 else variants
        for v in range(count):
            field = dual_field(mask, seed * 1000 + mask * 17 + v * 131, 0.0 if mask == 15 else wiggle)
            inside = dual_inside(field)
            for si in range(max(slices, 1)):
                for sj in range(max(slices, 1)):
                    rr = random.Random(seed * 7 + mask * 31 + v + si * 1009 + sj * 2003)
                    cv = Canvas(T, T)
                    for y in range(T):
                        for x in range(T):
                            tx = (si * T - 8 + x) % 64
                            ty = (sj * T - 8 + y) % 64
                            col = painter(inside, x + 8, y + 8, rr, mask, v, tx, ty)
                            if col is not None:
                                cv.set(x, y, c(col))
                    tiles.append((f"m{mask}_{v}_{si}_{sj}" if slices else f"m{mask}_{v}", cv))
    cols = 16
    sheet = Image.new("RGBA", (T * cols, T * ((len(tiles) + cols - 1) // cols)), (0, 0, 0, 0))
    meta = {"tile_size": T, "dual": True, "variants": variants, "interior": interior, "slices": slices, "tiles": {}}
    for i, (tname, cv) in enumerate(tiles):
        sheet.paste(cv.to_image(), ((i % cols) * T, (i // cols) * T))
        meta["tiles"][tname] = [i % cols, i // cols]
    sheet.save(OUT / f"{name}.png", optimize=False)
    sg.write_json(OUT / f"{name}.json", meta)


def _out_below(inside, x, y, d):
    """바로 아래 d 칸 안에 바깥이 있는지 (언덕 절벽 자리)."""
    S = len(inside)
    for k in range(1, d + 1):
        if y + k >= S:
            return 0          # 둘레 밖(다음 칸 너머)은 모른다 → 이어진다고 본다
        if not inside[y + k][x]:
            return k
    return 0


def _out_above(inside, x, y, d):
    for k in range(1, d + 1):
        if y - k < 0:
            return 0
        if not inside[y - k][x]:
            return k
    return 0


def water_texture(seed: int) -> list[list[str]]:
    """64x64 이어지는 물 무늬 (색 이름): 바탕 물색 + 깊은 자리의 짙은 점 + 가로로 짧은 잔물결."""
    S = 64
    rr = random.Random(seed)
    deep = tile_noise(seed + 1, 16, S)
    tex = [["blue"] * S for _ in range(S)]
    # 깊은 자리: 잔물결이 드물고 짧다 (점으로 칠하면 지저분해 보여서 물색은 한 가지로 둔다)
    for _ in range(60):
        x, y = rr.randrange(S), rr.randrange(S)
        if deep[y][x] < 0.35 and rr.random() < 0.6:
            continue
        length = rr.randint(2, 4)
        for k in range(length):
            tex[y][(x + k) % S] = "sky"
        if rr.random() < 0.3:
            tex[y][(x + length) % S] = "cyan"
        # 잔물결 아래 그늘 한 점
        tex[(y + 1) % S][(x + 1) % S] = "navy" if rr.random() < 0.5 else tex[(y + 1) % S][(x + 1) % S]
    return tex


def water_painter_factory():
    tex = water_texture(5150)

    def paint(inside, x, y, rr, mask, v, tx, ty):
        if not inside[y][x]:
            # 물가 바깥 1px: 젖은 풀 (어둡게, 둑 위쪽은 제외)
            for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if inside[y + oy][x + ox]:
                    return "green_dark" if oy != 1 else None
            return None
        above = _out_above(inside, x, y, 3)
        if above == 1:
            return "brown_dark"           # 둑 (땅이 물보다 높다)
        if above == 2:
            return "navy"                 # 둑 그림자
        d = _dist_out(inside, x, y, 4)
        if d == 1:
            return "cyan" if (tx + ty * 3) % 4 else "sky"     # 물가 거품
        if d == 2:
            return "sky" if (tx * 7 + ty) % 5 else "blue"
        if d == 3:
            return "blue"
        return tex[ty][tx]
    return paint


def dirt_painter(base: str, dark: str, light: str, speck: str, rim: str, grass_in: bool = True, seed: int = 0):
    """흙바닥: 넓게 어두운 자리(다져진 곳)·밝은 자리(마른 곳)가 부드럽게 섞이고 잔점은 드물게. 경계엔 풀이 번진다."""
    tone = tile_noise(seed + 50, 16, 64)

    def paint(inside, x, y, rr, mask, v, tx, ty):
        if not inside[y][x]:
            return None
        d = _dist_out(inside, x, y, 4)
        if d == 1:
            if grass_in and rr.random() < 0.35:
                return "green" if rr.random() < 0.6 else "leaf"
            return rim
        if d == 2 and grass_in and rr.random() < 0.12:
            return "green"
        n = tone[ty][tx]
        roll = rr.random()
        if n < 0.28:
            return dark if roll < 0.45 else base
        if n < 0.34:
            return dark if roll < 0.18 else base
        if n > 0.74:
            return light if roll < 0.35 else base
        if roll < 0.05:
            return dark
        if roll < 0.08:
            return light
        if roll < 0.095:
            return speck
        return base
    return paint


CLIFF = 8


def slab_texture(seed: int) -> list[list[int]]:
    """64x64 이어지는 돌 판 무늬: 판 번호(0..) / -1 = 금. 판은 16px 안팎의 불규칙한 다각형 (보로노이)."""
    rr = random.Random(seed)
    S = 64
    pts = [(rr.uniform(0, S), rr.uniform(0, S)) for _ in range(16)]
    out = [[0] * S for _ in range(S)]
    for y in range(S):
        for x in range(S):
            best = [(1e9, -1), (1e9, -1)]
            for i, (px, py) in enumerate(pts):
                dx = min(abs(x + 0.5 - px), S - abs(x + 0.5 - px))
                dy = min(abs(y + 0.5 - py), S - abs(y + 0.5 - py))
                d = math.sqrt(dx * dx + dy * dy * 1.3)
                if d < best[0][0]:
                    best = [(d, i), best[0]]
                elif d < best[1][0]:
                    best[1] = (d, i)
            out[y][x] = -1 if best[1][0] - best[0][0] < 1.1 else best[0][1]
    return out


def rock_painter_factory():
    """바위 언덕: 윗면은 금 간 돌 판(빛 받는 판 가장자리는 밝게, 그늘진 쪽은 어둡게, 금에 이끼) /
    아래쪽 8px 는 절벽(세로 결) / 둘레 테두리. 무늬는 타일 너머로 이어진다 (slices)."""
    slab = slab_texture(913)
    moss = tile_noise(911, 16, 64)
    S = 64

    def at(tx, ty):
        return slab[ty % S][tx % S]

    def paint(inside, x, y, rr, mask, v, tx, ty):
        if not inside[y][x]:
            # 절벽 밑동 그림자 (언덕 바로 아래 2px)
            if inside[y - 1][x] or inside[y - 2][x]:
                return "canopy_deep" if inside[y - 1][x] else "green_dark"
            return None
        below = _out_below(inside, x, y, CLIFF + 1)
        if below:
            # 절벽: 윗 모서리는 밝고 아래로 어두워진다, 세로 결 (결 자리는 큰 무늬 좌표로 → 이웃 타일과 이어짐)
            if below == 1:
                return "outline"
            if below == CLIFF + 1:
                return "pale"
            if below == CLIFF:
                return "stone_light"
            band = (tx * 7 + (tx // 3) * 3) % 5
            if band == 0:
                return "shadow"
            if below <= 3:
                return "stone_dark" if band != 1 else "shadow"
            return "stone" if band in (2, 3) else "stone_dark"
        d = _dist_out(inside, x, y, 4)
        if d == 1:
            return "stone_light" if _out_above(inside, x, y, 1) else "outline"
        if _out_above(inside, x, y, 2) == 2:
            return "pale"
        k = at(tx, ty)
        m = moss[ty][tx]
        if k < 0:
            # 금: 짙은 돌색 (그림자색은 너무 진해 산만했다), 이끼 낀 자리는 초록
            return "moss" if m > 0.62 else "stone_dark"
        # 판 가장자리 명암은 잔잔하게: 금 바로 아래 한 줄만 밝게 (빛은 위에서)
        if at(tx, ty - 1) < 0 and m < 0.7:
            return "stone_light"
        # 판마다 바탕이 조금씩 다르다: 대부분 돌 · 드물게 이끼 덮인 판 · 밝은 판
        tone = (k * 37) % 11
        if tone == 0:
            return "moss" if rr.random() < 0.8 else "green"
        if tone == 2:
            return "stone_light" if rr.random() < 0.25 else "stone"
        return "stone"
    return paint


def concrete_painter_factory():
    """연구소 마당: 큰 콘크리트 판(32px)과 이음매, 잔금·옅은 얼룩, 이음매에 돋은 풀.
    가장자리는 낮은 턱(빛 받는 위쪽은 밝게) + 풀이 군데군데 덮는다. 무늬는 타일 너머로 이어진다 (slices)."""
    S = 64
    stain = tile_noise(1201, 16, S)
    rr0 = random.Random(1203)
    cracks: set[tuple[int, int]] = set()
    for _ in range(6):
        x, y = rr0.randrange(S), rr0.randrange(S)
        if x % 32 in (0, 1, 31) or y % 32 in (0, 1, 31):
            continue
        for _k in range(rr0.randint(4, 9)):
            cracks.add((x % S, y % S))
            x += rr0.choice((1, 1, 0))
            y += rr0.choice((1, 0, 0, -1))
    weeds: set[tuple[int, int]] = set()
    for _ in range(7):
        k = rr0.randrange(S)
        line = rr0.choice((0, 32))
        horizontal = rr0.random() < 0.5
        for j in range(rr0.randint(1, 3)):
            weeds.add(((k + j) % S, line) if horizontal else (line, (k + j) % S))

    def paint(inside, x, y, rr, mask, v, tx, ty):
        if not inside[y][x]:
            return None
        d = _dist_out(inside, x, y, 4)
        if d == 1:
            if rr.random() < 0.3:
                return "green" if rr.random() < 0.6 else "leaf"
            return "pale" if _out_above(inside, x, y, 1) else "stone"
        if d == 2:
            if rr.random() < 0.1:
                return "leaf"
            if _out_below(inside, x, y, 1):
                return "stone"
        if tx % 32 == 0 or ty % 32 == 0:
            return "green" if (tx, ty) in weeds else "stone"
        if ty % 32 == 1 and rr.random() < 0.6:
            return "pale"
        if (tx, ty) in cracks:
            return "stone"
        roll = rr.random()
        if stain[ty][tx] < 0.24:
            return "stone" if roll < 0.3 else "stone_light"
        if roll < 0.02:
            return "stone"
        if roll < 0.03:
            return "pale"
        return "stone_light"
    return paint


def lush_painter_factory():
    """무성한 풀 자리: 풀밭 위에 짙은 풀잎 결이 둥근 덩어리로 (경계는 점점 성기게 흩어진다)."""
    tex = grass_texture(7300)
    dense = grass_texture(7301)

    def paint(inside, x, y, rr, mask, v, *_):
        if not inside[y][x]:
            return None
        d = _dist_out(inside, x, y, 4)
        if d < 3 and rr.random() < (0.75 if d == 1 else 0.4):
            return None
        tx, ty = (x + v * 16) % 64, (y + mask * 4) % 64
        col = dense.px[ty][tx]
        if col == c("leaf"):
            return "green" if rr.random() < 0.55 else None
        return None if col is None else ("moss" if col == c("green") else "leaf")
    return paint


# ---------------------------------------------------------------------------
# 시트 저장
# ---------------------------------------------------------------------------
def save_atlas(name: str, sprites: list[tuple[str, Canvas, int, int]], extra: dict | None = None) -> None:
    """스프라이트 여러 장을 한 장에 줄줄이 붙인다. sprites = (이름, 그림, 기준점 x, 기준점 y)."""
    W = max(256, max(cv.w for _, cv, _, _ in sprites) + 1)
    x = y = row_h = 0
    places = []
    for sname, cv, ax, ay in sprites:
        if x + cv.w > W:
            x = 0
            y += row_h + 1
            row_h = 0
        places.append((sname, cv, x, y, ax, ay))
        x += cv.w + 1
        row_h = max(row_h, cv.h)
    H = y + row_h
    sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    meta: dict = {"sprites": {}}
    if extra:
        meta.update(extra)
    for sname, cv, px, py, ax, ay in places:
        sheet.paste(cv.to_image(), (px, py))
        meta["sprites"][sname] = [px, py, cv.w, cv.h, ax, ay]
    sheet.save(OUT / f"{name}.png", optimize=False)
    sg.write_json(OUT / f"{name}.json", meta)


def build_nature() -> None:
    sprites: list[tuple[str, Canvas, int, int]] = []
    # 나무 수관: 기준점 = 수관 가운데
    # 같은 모양을 숲 깊이마다 다른 색으로 (crown_깊이_모양)
    for d, ramp in enumerate(CROWN_RAMPS):
        for i in range(CROWN_SHAPES):
            cv = crown(8800 + i, (10.8, 12.4, 11.4, 13.2)[i], ramp)
            sprites.append((f"crown_{d}_{i}", cv, cv.w // 2, cv.h // 2))
    # 줄기: 기준점 = 밑동 (아래 가운데)
    for i in range(2):
        cv = trunk(8700 + i)
        sprites.append((f"trunk_{i}", cv, 5, 11))
    sprites.append(("shadow_tree", ellipse(22, 8, "canopy_deep"), 11, 4))
    sprites.append(("shadow_bush", ellipse(16, 5, "canopy_deep"), 8, 2))
    sprites.append(("shadow_small", ellipse(8, 3, "canopy_deep"), 4, 1))
    # 캐릭터 발밑 그림자 (주인공·적·주민·골렘, 반투명으로 그린다)
    sprites.append(("shadow_char", ellipse(12, 4, "outline"), 6, 2))
    sprites.append(("shadow_big", ellipse(40, 10, "outline"), 20, 5))
    for i in range(3):
        cv = bush_sprite(8600 + i, berries=(i != 1))
        sprites.append((f"bush_{i}", cv, cv.w // 2, cv.h - 1))
    for i in range(3):
        cv = tall_grass_sprite(8500 + i)
        sprites.append((f"tallgrass_{i}", cv, cv.w // 2, cv.h - 1))
    for i in range(2):
        cv = tall_grass_sprite(8510 + i, short=True)
        sprites.append((f"tallgrass_cut_{i}", cv, cv.w // 2, cv.h - 1))
    sprites.append(("stump", stump_sprite(), 5, 6))
    # 마을 집 (한 채 = 스프라이트 하나)·부서진 집 조각 (tools/building_art.py)
    import building_art
    sprites += building_art.sprites()
    for dname, cv in decor_sprites().items():
        sprites.append((dname, cv, cv.w // 2, cv.h - 1))
    save_atlas("nature", sprites, {"decor_pools": DECOR_POOLS, "crown_depths": len(CROWN_RAMPS),
                                   "house_variants": building_art.HOUSE_VARIANTS, "house_cells": [7, 5],
                                   "crown_shapes": CROWN_SHAPES})


def _add_hidden_tile(name: str) -> None:
    """한 줄짜리 타일 시트 끝에 투명한 칸(wall_hidden)을 붙인다 (그림 없는 충돌 벽)."""
    import json
    png, js = OUT / f"{name}.png", OUT / f"{name}.json"
    meta = json.loads(js.read_text(encoding="utf-8"))
    if "wall_hidden" in meta["tiles"]:
        return
    img = Image.open(png).convert("RGBA")
    cols = img.width // T
    out = Image.new("RGBA", (img.width + T, img.height), (0, 0, 0, 0))
    out.paste(img, (0, 0))
    out.save(png, optimize=False)
    meta["tiles"]["wall_hidden"] = [cols, 0]
    sg.write_json(js, meta)


def _patch_json(name: str, extra: dict) -> None:
    import json
    path = OUT / f"{name}.json"
    meta = json.loads(path.read_text(encoding="utf-8"))
    meta.update(extra)
    sg.write_json(path, meta)


RAIL_DIRS = ("we", "ns", "ne", "nw", "se", "sw", "n", "s", "w", "e", "nwe", "swe", "nsw", "nse", "nswe")
EDGE_MID = {"n": (8.0, 0.0), "s": (8.0, 16.0), "w": (0.0, 8.0), "e": (16.0, 8.0)}


def rail_tile(dirs: str) -> Canvas:
    """철길 한 칸 (바탕 투명). 꺾이는 칸은 직각 대신 비스듬한 선 → 계단처럼 이어진 철길이 대각선으로 보인다.
    조각(선분)마다 (따라가는 거리 t, 가로지르는 거리 s) 로 자갈·침목·레일을 칠한다."""
    corner = len(dirs) == 2 and dirs not in ("we", "ns")
    segs = []
    if corner:
        segs.append((EDGE_MID[dirs[0]], EDGE_MID[dirs[1]]))
    else:
        for d in dirs:
            segs.append(((8.0, 8.0), EDGE_MID[d]))
    cv = Canvas(T, T)
    for y in range(T):
        for x in range(T):
            px, py = x + 0.5, y + 0.5
            best = None
            for (ax, ay), (bx, by) in segs:
                ux, uy = bx - ax, by - ay
                L = math.hypot(ux, uy)
                ux, uy = ux / L, uy / L
                t = (px - ax) * ux + (py - ay) * uy
                sgn = -((px - ax) * uy - (py - ay) * ux)
                tc = min(max(t, 0.0), L)
                dist = math.hypot(px - (ax + ux * tc), py - (ay + uy * tc))
                # 위·왼쪽이 레일의 "위" (그림자는 아래·오른쪽 아래로)
                if uy < -0.1 or (abs(uy) <= 0.1 and ux < 0):
                    sgn = -sgn
                if abs(ux) > 0.1 and abs(uy) > 0.1 and ux * uy < 0:
                    sgn = -sgn
                if best is None or dist < best[0]:
                    best = (dist, t, sgn, abs(ux) > 0.1 and abs(uy) > 0.1, (ax, ay))
            dist, t, sgn, diag, a = best
            if dist > 4.0:
                continue
            # 침목: 길 따라 4px 마다 (중심에서 재서 이웃 칸과 박자가 맞게)
            tt = t + (0.0 if diag else (8.0 if a == (8.0, 8.0) else 0.0))
            sleeper = (tt % (4.243 if diag else 4.0)) < (1.42 if diag else 1.0)
            rail_w = 0.72 if diag else 0.5
            col = "stone_dark" if (x * 7 + y * 3) % 5 else "stone"
            if sleeper and dist <= 3.6:
                col = "brown" if dist < 3.0 else "brown_dark"
            if abs(abs(sgn) - 1.5) < rail_w and dist <= 2.6:
                col = "pale"
            elif 1.5 + rail_w <= abs(sgn) < 2.0 + rail_w + 0.5 and dist <= 3.2 and not (sleeper and dist <= 3.6):
                col = "shadow" if sgn > 0 else col
            if dist > 3.55:
                col = "outline" if (x + y) % 3 else "stone_dark"
            cv.set(x, y, c(col))
    return cv


def rail_tiles() -> list[tuple[str, Canvas]]:
    out = [(f"rail_{d}", rail_tile(d)) for d in RAIL_DIRS]
    out.append(("rail", out[0][1]))
    return out


DECOR_POOLS = {
    "grass": ["tuft_dark", "tuft_dark2", "tuft_light", "tuft_light2", "clover", "tuft_dark", "tuft_light", "pebble"],
    "flowers": ["flowers_white", "flowers_yellow", "flowers_pink", "flowers_blue", "flower_big", "flowers_white"],
    "forest_edge": ["fern", "mushroom", "leaves", "leaves2", "fern", "twig", "mushrooms"],
    "path": ["dirt_pebbles", "pebble", "dirt_crack", "pebbles"],
    "trail": ["leaves", "leaves2", "twig", "dirt_crack", "log", "leaves", "twig"],
    "village": ["dirt_pebbles", "pebble", "dirt_crack", "tuft_light2"],
    "rock": ["rock_small", "rock_mossy", "pebbles", "tuft_dark2"],
    "shore": ["reeds", "reeds", "tuft_dark"],
    "water": ["lily", "lily_flower", "lily"],
}


def build_world_tilesets() -> None:
    """바깥 세상 칸 타일: 바닥은 풀밭 조각, 벽·물은 그림 없는 충돌 타일 (그림은 nature·terrain_* 가 그린다)."""
    empty = Canvas(T, T)
    floors = grass_slices()
    base = floors + [("floor", floors[0][1]), ("wall_hidden", empty), ("wall_top", empty), ("pit", empty)]
    common = {"floor_slices": [2, GRASS_TEX // T], "hidden_walls": True, "wall_over_floor": True}
    # art = 벽 칸을 무엇으로 그리는지 (tree 나무 · bush 덤불), floor_art = 바닥 칸 위에 그리는 것 (tallgrass 수풀)
    # decor = 바닥 장식 묶음 (nature.json 의 decor_pools), dual = 이중 격자 경계 타일, lush = 무성한 풀 자리를 깐다
    sg._save_tileset("tiles_forest", base, dict(common, art="tree", decor="grass", lush=True))
    sg._save_tileset("tiles_tallgrass", base, dict(common, art="tree", floor_art="tallgrass", decor="grass", lush=True))
    sg._save_tileset("tiles_bush", base, dict(common, art="bush", decor="grass", lush=True))
    sg._save_tileset("tiles_rock", base, dict(common, dual="terrain_rock", dual_cells="wall", decor="rock"))
    sg._save_tileset("tiles_water", base, dict(common, art="tree", dual="terrain_water", dual_cells="pit", decor="water"))
    sg._save_tileset("tiles_path", base, dict(common, art="tree", dual="terrain_path", decor="path"))
    sg._save_tileset("tiles_trail", base, dict(common, art="tree", dual="terrain_trail", decor="trail"))
    # 철길: 바닥은 풀밭 조각, 그 위 덧그림 층에 침목·레일 (이웃 철길 쪽을 보고 곧은 것·비스듬한 것)
    sg._save_tileset("tiles_rail", base + rail_tiles(),
                     dict(common, art="tree", connect_floor=True, overlay_prefix="rail_", dual="terrain_railbed", decor="path"))
    # 마을: 집(벽)은 그대로 그리고, 흙바닥만 이중 격자로 (칸 바닥은 풀밭)
    # 집·부서진 집 조각은 NatureRenderer 가 한 채씩 그린다: 칸 타일은 그림 없는 충돌 벽(wall_hidden)
    _add_hidden_tile("tiles_village")
    _patch_json("tiles_village", {"dual": "terrain_village", "base_floor": True, "decor": "village",
                                  "art": "house", "hidden_walls": True, "wall_over_floor": True})


def build_terrains() -> None:
    build_dual("terrain_water", water_painter_factory(), variants=3, wiggle=0.6, seed=1, slices=4)
    build_dual("terrain_path", dirt_painter("dirt", "brown", "sand", "stone_light", "brown", seed=2), seed=2, slices=4)
    # 쓰러진 나무 길: 짓밟힌 진흙 + 드문 잎 조각 (주황 점은 불씨처럼 보여 뺐다, 사용자 확인)
    build_dual("terrain_trail", dirt_painter("brown", "brown_dark", "dirt", "moss", "brown_dark", seed=3), seed=3, slices=4)
    build_dual("terrain_village", dirt_painter("dirt", "brown", "tan", "stone", "brown", seed=4), seed=4, slices=4)
    build_dual("terrain_rock", rock_painter_factory(), variants=2, wiggle=0.45, seed=5, slices=4)
    build_dual("terrain_railbed", dirt_painter("stone_dark", "shadow", "stone", "brown", "stone_dark", seed=7),
               variants=3, interior=4, wiggle=0.3, seed=7)
    build_dual("terrain_lush", lush_painter_factory(), variants=3, interior=4, wiggle=0.6, seed=6)
    # 연구소 마당 콘크리트: 사람이 깐 땅이라 경계는 거의 곧게 (모서리만 둥글게)
    build_dual("terrain_yard", concrete_painter_factory(), variants=2, wiggle=0.12, seed=8, slices=4)


def build_interiors() -> None:
    """집 안(실내 지역) 타일 + 가구 시트, 연구소 건물 칸 타일 (그림은 NatureRenderer 가 건물 하나로 그린다)."""
    import building_art
    for name in building_art.INTERIOR_STYLES:
        sg._save_tileset(name, building_art.interior_tiles(name))
    save_atlas("furniture", building_art.furniture_sprites())
    empty = Canvas(T, T)
    floors = grass_slices()
    base = floors + [("floor", floors[0][1]), ("wall_hidden", empty), ("wall_top", empty), ("pit", empty)]
    # 건물 자리도 마당 콘크리트로 친다 (건물 밑 기초 — 건물 앞에 턱이 생기지 않게)
    sg._save_tileset("tiles_labbldg", base, {"floor_slices": [2, GRASS_TEX // T], "hidden_walls": True,
                                             "wall_over_floor": True, "art": "lab_building", "dual": "terrain_yard"})
    # 제2연구소 건물 (챕터 1): 같은 칸 구조, 그림만 녹슬고 이끼 낀 것
    sg._save_tileset("tiles_labbldg2", base, {"floor_slices": [2, GRASS_TEX // T], "hidden_walls": True,
                                              "wall_over_floor": True, "art": "lab2_building", "dual": "terrain_yard"})
    # 연구소 마당: 칸 바닥은 풀밭, 그 위를 콘크리트 판(이중 격자)이 덮는다
    sg._save_tileset("tiles_yard", base, {"floor_slices": [2, GRASS_TEX // T], "hidden_walls": True,
                                          "wall_over_floor": True, "dual": "terrain_yard"})


def build_all() -> None:
    build_nature()
    build_interiors()
    build_world_tilesets()
    build_terrains()
