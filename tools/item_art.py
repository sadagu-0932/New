"""스토리판 상자·새 아이템 아이콘 (패시브·아티팩트·설계도·몬스터 수집품). sprite_gen.py 가 불러 쓴다.
다시 실행하면 같은 결과. 팔레트는 sprite_gen 의 것만 쓴다."""
from __future__ import annotations

import sprite_gen as sg
from sprite_gen import Canvas, c

CMAP = {
    ".": None, "o": "outline", "k": "shadow", "b": "brown_dark", "B": "brown", "t": "tan", "s": "stone_light",
    "S": "stone", "d": "stone_dark", "y": "yellow", "Y": "orange", "w": "white", "p": "pale", "c": "cyan",
    "C": "sky", "n": "navy", "u": "blue", "r": "red", "R": "crimson", "m": "plum", "v": "purple", "g": "green_dark",
    "G": "green", "l": "green_light", "P": "pink", "e": "skin",
}


def rows(rs: list[str]) -> Canvas:
    return Canvas.from_rows(rs, CMAP)


# ---------------------------------------------------------------------------
# 상자 (16x16): 닫힌 것(뚜껑 위 반짝임 2프레임) · 열린 것
# ---------------------------------------------------------------------------
CHEST_BODY = [
    ".oooooooooooooo.",
    ".obbsbbbbbbsbbo.",
    ".oBBsBBBBBBsBBo.",
    ".oBBsBBBBBBsBBo.",
    ".obbsbbbbbbsbbo.",
    ".oooooooooooooo.",
    "..kkkkkkkkkkkk..",
    "................",
    "................",
]


def chest_closed(glint: bool) -> Canvas:
    top = [
        "................",
        "................",
        "................",
        "..oooooooooooo..",
        ".otttttttttttto." if not glint else ".otttttttwtttto.",
        ".oBBsBBBBBBsBBo.",
        ".oBBsBBBBBBsBBo.",
        ".ooooooyyoooooo.",
    ]
    body = list(CHEST_BODY)
    body[1] = ".obbsbbyYbbsbbo."
    return rows(top + body[1:])


def chest_open() -> Canvas:
    top = [
        "................",
        "..oooooooooooo..",
        ".otbbbbbbbbbbto.",
        ".otbbbbbbbbbbto.",
        ".oooooooooooooo.",
        ".okkkykkkkykkko.",
        ".okykkkyykkkyko.",
    ]
    return rows(top + CHEST_BODY)


def chest_frames() -> list[tuple[str, list[Canvas], float, bool]]:
    return [
        ("chest", [chest_closed(False), chest_closed(False), chest_closed(True)], 2.0, True),
        ("chest_open", [chest_open()], 1.0, False),
    ]


# ---------------------------------------------------------------------------
# 아이콘 (16x16)
# ---------------------------------------------------------------------------
def _frame() -> Canvas:
    return sg.icon_frame()


def blueprint(kind: str) -> Canvas:
    """설계도: 푸른 도면 종이 위에 흰 선으로 만들 물건의 윤곽."""
    cv = _frame()
    for y in range(3, 13):
        cv.line(2, y, 13, y, c("blue"))
    cv.line(2, 2, 13, 2, c("navy"))
    cv.line(2, 13, 13, 13, c("navy"))
    cv.line(1, 3, 1, 12, c("navy"))
    cv.line(14, 3, 14, 12, c("navy"))
    for x in range(4, 13, 3):
        for y in range(4, 12, 3):
            cv.set(x, y, c("sky"))
    cv.set(13, 3, c("pale"))
    cv.set(12, 3, c("pale"))
    cv.set(13, 4, c("pale"))
    w = c("white")
    if kind == "gun":
        cv.line(4, 6, 11, 6, w)
        cv.line(4, 7, 7, 7, w)
        cv.line(5, 8, 5, 10, w)
        cv.set(11, 7, w)
    elif kind == "armor":
        cv.line(5, 5, 10, 5, w)
        cv.line(4, 6, 4, 8, w)
        cv.line(11, 6, 11, 8, w)
        cv.line(5, 6, 5, 10, w)
        cv.line(10, 6, 10, 10, w)
        cv.line(5, 10, 10, 10, w)
    elif kind == "helmet":
        cv.line(6, 5, 9, 5, w)
        cv.line(5, 6, 5, 8, w)
        cv.line(10, 6, 10, 8, w)
        cv.line(4, 9, 11, 9, w)
    elif kind == "pants":
        cv.line(5, 5, 10, 5, w)
        cv.line(5, 6, 5, 10, w)
        cv.line(10, 6, 10, 10, w)
        cv.line(7, 7, 7, 10, w)
        cv.line(8, 7, 8, 10, w)
    return cv


def rune(symbol: list[str], ring: str = "purple", plate: str = "plum") -> Canvas:
    """패시브: 둥근 마석 판에 새긴 문양 (몸에 새겨지는 능력)."""
    cv = _frame()
    for y in range(16):
        for x in range(16):
            dx, dy = x - 7.5, y - 7.5
            d = (dx * dx + dy * dy) ** 0.5
            if d <= 6.4:
                cv.set(x, y, c(plate))
            if 5.4 < d <= 6.4:
                cv.set(x, y, c(ring))
            if 6.4 < d <= 7.3 and dy > -1:
                cv.set(x, y, c("outline"))
    cv.set(5, 3, c("pale"))
    cv.set(4, 4, c("pale"))
    sym = rows(symbol)
    sg_paste(cv, sym, 4, 4)
    return cv


def sg_paste(dst: Canvas, src: Canvas, ox: int, oy: int) -> None:
    for y in range(src.h):
        for x in range(src.w):
            v = src.px[y][x]
            if v is not None:
                dst.set(ox + x, oy + y, v)


PASSIVE_SYMBOLS = {
    # 단련된 몸 (최대 체력): 하트
    "passive_hp": [".rr.rr..", "rrrrrrr.", "rrrrrrr.", ".rrrrr..", "..rrr...", "...r....", "........", "........"],
    # 날랜 발 (이동 속도): 겹 갈매기 화살표
    "passive_speed": ["........", "c..c....", ".c..c...", "..c..c..", ".c..c...", "c..c....", "........", "........"],
    # 탄띠 정비 (탄창): 탄 세 발
    "passive_mag": ["........", ".y.y.y..", ".y.y.y..", ".Y.Y.Y..", ".Y.Y.Y..", ".s.s.s..", "........", "........"],
    # 손에 익은 후려치기 (근접 적중 탄약): 둥근 호 + 탄
    "passive_melee": ["..YYY...", ".Y...Y..", "Y.....Y.", "...y....", "...y....", "...Y....", "........", "........"],
    # 몸놀림 (회피 쿨타임): 소용돌이
    "passive_dodge": ["..lll...", ".l...l..", ".l.l.l..", ".l.ll...", "..l.....", "...lll..", "........", "........"],
}


def artifact(kind: str) -> Canvas:
    cv = _frame()
    art = {
        # 마석 심장: 붉은 결정 하트
        "art_heart": [
            "................",
            "................",
            "................",
            "...oo....oo.....",
            "..oRRo..oRRo....",
            ".oRrwRooRrRRo...",
            ".oRrrRRRRrRRo...",
            ".oRRrrRRRRRRo...",
            "..oRRRRRRRRo....",
            "...oRRRRRRo.....",
            "....oRRRRo......",
            ".....oRRo.......",
            "......oo........",
            "................",
            "................",
            "................",
        ],
        # 공명석: 끈에 꿴 푸른 결정
        "art_resonance": [
            "................",
            "....bb..........",
            "...b..b.........",
            "..b....b........",
            "..b....b........",
            "...b..b.........",
            "....oo..........",
            "...ocCo.........",
            "..ocwCCo........",
            "..oCCCuo........",
            "..oCCuuo........",
            "...oCuo.........",
            "....oo..........",
            "................",
            "................",
            "................",
        ],
        # 굳은 핵: 돌 틀에 박힌 주황 핵
        "art_core": [
            "................",
            "................",
            ".....oooooo.....",
            "....odSSSSdo....",
            "...odSYYYYSdo...",
            "...oSYyyyYYSo...",
            "...oSYywyYYSo...",
            "...oSYyyyYYSo...",
            "...oSYYYYYYSo...",
            "...odSYYYYSdo...",
            "....odSSSSdo....",
            ".....oooooo.....",
            "................",
            "................",
            "................",
            "................",
        ],
        # 바람 깃털
        "art_feather": [
            "................",
            "...........oo...",
            "..........owpo..",
            ".........owwpo..",
            "........owwpo...",
            ".......owwpo....",
            "......owwpo.....",
            ".....owwpo......",
            "....owwpo.......",
            "...owpo.........",
            "...opo..........",
            "..oo............",
            ".o..............",
            "................",
            "................",
            "................",
        ],
        # 연구소 인식표: 사슬에 매달린 금속 판
        "art_tag": [
            "................",
            "....d.d.d.......",
            "...d.....d......",
            "...d.....d......",
            "....d...d.......",
            ".....oooo.......",
            "....osssso......",
            "....oswwso......",
            "....osddso......",
            "....osssso......",
            "....osddso......",
            "....osssso......",
            ".....oooo.......",
            "................",
            "................",
            "................",
        ],
    }[kind]
    sg_paste(cv, rows(art), 0, 0)
    return cv


def collectible(kind: str) -> Canvas:
    cv = _frame()
    art = {
        # 돌진형의 뿔
        "horn": [
            "................",
            "................",
            "..........oo....",
            ".........opwo...",
            "........optpo...",
            ".......optto....",
            "......opttto....",
            ".....optttto....",
            "....otttttto....",
            "...otttttBo.....",
            "...oBBttBBo.....",
            "....oBBBBo......",
            ".....oooo.......",
            "................",
            "................",
            "................",
        ],
        # 사격형 마석 핵
        "core": [
            "................",
            "................",
            "................",
            ".....oooooo.....",
            "....ovvvvvvo....",
            "...ovPwvvvvvo...",
            "...ovPPvvvvvo...",
            "...ovvvvvvmvo...",
            "...ovvvvvmmvo...",
            "...ovvvvmmmvo...",
            "....ovmmmmvo....",
            ".....oooooo.....",
            "......kkkk......",
            "................",
            "................",
            "................",
        ],
        # 탄막형 결정
        "crystal": [
            "................",
            "......o.........",
            ".....oPo....o...",
            ".....oPo...oPo..",
            "....oPwPo..oPo..",
            "....oPPPo.oPPo..",
            "..o.oPPvo.oPvo..",
            ".oPooPvvo.oPvo..",
            ".oPPoPvvooPvvo..",
            ".oPvoPvvoPvvo...",
            "..oPvvvvvvvo....",
            "...ommmmmmo.....",
            "....oooooo......",
            "................",
            "................",
            "................",
        ],
        # 골렘 핵 조각
        "golem": [
            "................",
            "................",
            "......oooo......",
            ".....oddSSo.....",
            "....odSSSSSo....",
            "...odSYYYSSo....",
            "...odYyyYSSdo...",
            "...odYywYSSdo...",
            "...oddYYSSdo....",
            "....oddSSddo....",
            ".....oddddo.....",
            "......oooo......",
            "................",
            "................",
            "................",
            "................",
        ],
    }[kind]
    sg_paste(cv, rows(art), 0, 0)
    return cv


def skill_item_icons() -> list[tuple[str, Canvas]]:
    """스킬 아이템 아이콘 = 그 스킬의 아이콘 그림 (sprite_gen 이 먼저 만든 skill_icons 시트에서 읽어 팔레트 색으로 되돌린다)."""
    import json
    from PIL import Image
    meta = json.loads((sg.OUT / "skill_icons.json").read_text(encoding="utf-8"))
    img = Image.open(sg.OUT / "skill_icons.png").convert("RGBA")
    index = {rgb: i for i, rgb in enumerate(sg.PAL_RGB)}
    out = []
    for sid in ("blink", "absorb", "decoy", "mark", "shockwave"):
        row = meta["animations"][sid]["row"]
        cv = Canvas(16, 16)
        for y in range(16):
            for x in range(16):
                r, g, b, a = img.getpixel((x, row * 16 + y))
                if a:
                    cv.px[y][x] = index[(r, g, b)]
        out.append((f"skill_{sid}", cv))
    return out


def extra_icons() -> list[tuple[str, Canvas]]:
    out: list[tuple[str, Canvas]] = skill_item_icons()
    for kind in ("gun", "armor", "helmet", "pants"):
        out.append((f"bp_{kind}", blueprint(kind)))
    for name, sym in PASSIVE_SYMBOLS.items():
        out.append((name, rune(sym)))
    for kind in ("art_heart", "art_resonance", "art_core", "art_feather", "art_tag"):
        out.append((kind, artifact(kind)))
    for kind in ("horn", "core", "crystal", "golem"):
        out.append((f"col_{kind}", collectible(kind)))
    # 빈 아티팩트 칸 윤곽
    slot = Canvas(16, 16)
    src = artifact("art_resonance")
    for y in range(16):
        for x in range(16):
            if src.px[y][x] is not None and src.px[y][x] != c("shadow") and 1 < y < 15 and 0 < x < 15:
                slot.set(x, y, c("stone_dark"))
    out.append(("slot_artifact", slot))
    return out
