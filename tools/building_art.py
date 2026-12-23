"""마을 집·부서진 집 조각 그림 (바깥 세상, NatureRenderer 가 집 한 채를 스프라이트 하나로 그린다).
world_art.build_nature 가 불러 nature 시트에 함께 넣는다. 다시 실행하면 같은 결과. 팔레트는 sprite_gen 것만.

집 한 채 = 벽 칸 7×5 (지붕 3줄 + 2층 벽 1줄 + 1층 앞면 1줄). 그림은 지붕이 양옆으로 조금 넘치고 굴뚝이 위로 솟는다.
  HOUSE_ORIGIN = 그림 안에서 집 칸 네모의 왼쪽 위 (그 칸에 맞춰 그린다)
"""
from __future__ import annotations

import random

import sprite_gen as sg
from sprite_gen import Canvas, c

CELL = 16
HW, HH = 7 * CELL, 5 * CELL          # 집 칸 네모 (112×80)
OVER = 4                              # 지붕이 양옆으로 넘치는 폭
TOP = 12                              # 굴뚝이 위로 솟는 높이
HOUSE_ORIGIN = (OVER, TOP)
ROOF_H = 3 * CELL                     # 지붕 높이 (칸 3줄)

# 지붕 색 묶음: (기와, 어두운 줄, 밝은 줄, 용마루)
ROOFS = [
    ("red", "crimson", "orange", "crimson"),
    ("stone", "stone_dark", "stone_light", "shadow"),
    ("brown", "brown_dark", "tan", "brown_dark"),
    ("blue", "navy", "sky", "navy"),
]
# 벽 색 묶음: (회벽, 회벽 그늘, 나무 기둥)
WALLS = [
    ("sand", "tan", "brown_dark"),
    ("pale", "stone_light", "brown"),
    ("tan", "brown", "brown_dark"),
]
HOUSE_VARIANTS = 6


def rect(cv: Canvas, x0: int, y0: int, x1: int, y1: int, col: str) -> None:
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            cv.set(x, y, c(col))


def house(variant: int) -> Canvas:
    rr = random.Random(9100 + variant)
    roof_base, roof_dark, roof_light, ridge = ROOFS[variant % len(ROOFS)]
    plaster, plaster_dark, beam = WALLS[(variant // 2 + variant) % len(WALLS)]
    ox, oy = HOUSE_ORIGIN
    W, H = HW + OVER * 2, HH + TOP
    cv = Canvas(W, H)

    # ---- 1층 앞면 (y 64~79): 나무판 벽 + 돌 기초 + 문 + 창문 + 화분
    fy = oy + 4 * CELL
    rect(cv, ox, fy, ox + HW - 1, fy + CELL - 1, plaster)
    for x in range(ox, ox + HW):
        if (x - ox) % 6 == 0:
            for y in range(fy, fy + 12):
                cv.set(x, y, c(plaster_dark))
    # 기초 돌 (아래 4px)
    for y in range(fy + 12, fy + 16):
        for x in range(ox, ox + HW):
            col = "stone" if ((x - ox) // 5 + (y - fy)) % 3 else "stone_dark"
            if y == fy + 12:
                col = "stone_light"
            if y == fy + 15:
                col = "outline"
            cv.set(x, y, c(col))
    # 문 (가운데)
    dx0 = ox + HW // 2 - 6
    rect(cv, dx0 - 1, fy + 1, dx0 + 12, fy + 14, beam)
    rect(cv, dx0, fy + 2, dx0 + 11, fy + 14, "brown")
    for x in (dx0 + 3, dx0 + 7):
        for y in range(fy + 3, fy + 15):
            cv.set(x, y, c("brown_dark"))
    rect(cv, dx0 + 1, fy + 2, dx0 + 10, fy + 2, "tan")
    cv.set(dx0 + 9, fy + 9, c("yellow"))
    rect(cv, dx0 - 2, fy + 15, dx0 + 13, fy + 15, "stone_light")     # 문턱 돌
    # 문 옆 등불
    lx = dx0 + 15
    cv.set(lx, fy + 3, c("outline"))
    rect(cv, lx - 1, fy + 4, lx + 1, fy + 6, "outline")
    cv.set(lx, fy + 5, c("yellow"))
    # 1층 창문 둘 + 화분
    for wx in (ox + 12, ox + HW - 26):
        rect(cv, wx - 1, fy + 2, wx + 12, fy + 10, beam)
        lit = rr.random() < 0.5
        rect(cv, wx, fy + 3, wx + 11, fy + 9, "yellow" if lit else "navy")
        if lit:
            rect(cv, wx, fy + 7, wx + 11, fy + 9, "orange")
        else:
            cv.set(wx + 1, fy + 4, c("sky"))
            cv.set(wx + 2, fy + 4, c("sky"))
        for y in range(fy + 3, fy + 10):
            cv.set(wx + 5, y, c(beam))
            cv.set(wx + 6, y, c(beam))
        rect(cv, wx - 1, fy + 11, wx + 12, fy + 12, "brown_dark")    # 화분 상자
        flowers = rr.choice(("red", "pink", "yellow"))
        for k in range(0, 12, 2):
            cv.set(wx + k, fy + 10, c("leaf"))
            cv.set(wx + k + 1, fy + 10, c(flowers if (k // 2) % 2 == 0 else "green"))
    # 통·상자 (앞면 양 끝)
    bx = ox + 1
    rect(cv, bx, fy + 8, bx + 5, fy + 15, "brown")
    for y in (fy + 9, fy + 13):
        rect(cv, bx, y, bx + 5, y, "brown_dark")
    rect(cv, bx, fy + 8, bx, fy + 15, "outline")
    rect(cv, bx + 5, fy + 8, bx + 5, fy + 15, "outline")
    cx_ = ox + HW - 8
    rect(cv, cx_, fy + 9, cx_ + 6, fy + 15, "tan")
    rect(cv, cx_, fy + 9, cx_ + 6, fy + 9, "outline")
    rect(cv, cx_, fy + 15, cx_ + 6, fy + 15, "outline")
    cv.line(cx_ + 1, fy + 10, cx_ + 5, fy + 14, c("brown"))
    cv.line(cx_ + 5, fy + 10, cx_ + 1, fy + 14, c("brown"))

    # ---- 2층 벽 (y 48~63): 회벽 + 나무 기둥·대각 버팀대 + 작은 창문
    uy = oy + 3 * CELL
    rect(cv, ox, uy, ox + HW - 1, uy + CELL - 1, plaster)
    # 회벽 얼룩
    for _ in range(18):
        x, y = rr.randrange(ox + 1, ox + HW - 1), rr.randrange(uy + 3, uy + 14)
        cv.set(x, y, c(plaster_dark))
    rect(cv, ox, uy + 14, ox + HW - 1, uy + 15, beam)                 # 층 사이 들보
    posts = list(range(ox, ox + HW, 28)) + [ox + HW - 2]
    for px in posts:
        rect(cv, px, uy, px + 1, uy + 15, beam)
    for i, px in enumerate(posts[:-1]):
        if i % 2 == 0:
            cv.line(px + 2, uy + 13, px + 12, uy + 3, c(beam))
    # 2층 창문 (덧문)
    for wx in (ox + 16, ox + HW - 26):
        rect(cv, wx - 1, uy + 3, wx + 10, uy + 11, beam)
        rect(cv, wx, uy + 4, wx + 9, uy + 10, "navy")
        cv.set(wx + 1, uy + 5, c("sky"))
        rect(cv, wx - 4, uy + 3, wx - 2, uy + 11, roof_dark)           # 덧문 (지붕과 같은 색 계열)
        rect(cv, wx + 11, uy + 3, wx + 13, uy + 11, roof_dark)
    # 처마 그늘 (지붕 바로 아래)
    for x in range(ox, ox + HW):
        cv.set(x, uy, c("shadow"))
        if (x + 1) % 2:
            cv.set(x, uy + 1, c("shadow"))
    # 벽 오른쪽 끝을 조금 어둡게 (빛은 왼쪽 위)
    for y in range(uy, fy + 12):
        cv.set(ox + HW - 1, y, c("outline"))
        if cv.px[y][ox] is not None:
            cv.set(ox, y, c("outline"))

    # ---- 지붕 (y oy-1 ~ oy+47): 위로 갈수록 좁아 보이는 기와 줄 (멀리 기울어진 면)
    X0, X1 = ox - OVER, ox + HW - 1 + OVER
    INSET = 4                                  # 용마루 쪽이 처마보다 이만큼 좁다 (멀리 기울어진 면)

    def span(yy: int) -> tuple[int, int]:
        t = (yy - oy) / float(ROOF_H)
        k = round(INSET * (1.0 - t))
        return X0 + k, X1 - k

    rows = [3, 3, 4, 4, 5, 5, 6, 6, 7, 7]
    y = oy + 2
    for ri, rh in enumerate(rows):
        shift = 0 if ri % 2 == 0 else 3
        for yy in range(y, min(y + rh, oy + ROOF_H - 1)):
            a, b = span(yy)
            for x in range(a, b + 1):
                col = roof_base
                if yy == y:
                    col = roof_light if (x + shift) % 6 != 0 else roof_dark
                elif yy == y + rh - 1:
                    col = roof_dark
                elif (x + shift) % 6 == 0:
                    col = roof_dark
                if x >= b - 1 and col == roof_base:
                    col = roof_dark              # 오른쪽 끝 그늘 (빛은 왼쪽 위)
                cv.set(x, yy, c(col))
        y += rh
    # 용마루 (맨 위)
    a, b = span(oy)
    rect(cv, a, oy - 1, b, oy + 1, ridge)
    rect(cv, a + 1, oy - 1, b - 1, oy - 1, roof_light)
    rect(cv, a, oy - 2, b, oy - 2, "outline")
    # 처마 끝 (아래) 판자 + 테두리
    rect(cv, X0, oy + ROOF_H - 2, X1, oy + ROOF_H - 1, "brown_dark")
    rect(cv, X0, oy + ROOF_H - 1, X1, oy + ROOF_H - 1, "outline")
    # 박공 끝 (양옆 비스듬한 테두리 + 나무 테)
    for yy in range(oy - 1, oy + ROOF_H):
        a, b = span(yy)
        cv.set(a, yy, c("outline"))
        cv.set(b, yy, c("outline"))
        if yy < oy + ROOF_H - 2:
            cv.set(a + 1, yy, c("brown"))
            cv.set(b - 1, yy, c("brown_dark"))
    x0, x1 = X0, X1
    # 지붕 위 이끼·얼룩 몇 점
    for _ in range(6):
        x, yy = rr.randrange(x0 + 2, x1 - 2), rr.randrange(oy + 4, oy + ROOF_H - 4)
        cv.set(x, yy, c("moss"))

    # ---- 굴뚝 (지붕 위로 솟음)
    chx = ox + (14 if variant % 2 == 0 else HW - 24)
    for yy in range(oy - TOP + 2, oy + 10):
        for x in range(chx, chx + 9):
            row_i = (yy - oy) // 3
            joint = (yy - oy) % 3 == 2 or (x - chx + (2 if row_i % 2 else 0)) % 4 == 3
            col = "stone_dark" if joint else "stone"
            if x == chx:
                col = "stone_light"
            if x == chx + 8:
                col = "outline"
            cv.set(x, yy, c(col))
    rect(cv, chx - 1, oy - TOP + 1, chx + 9, oy - TOP + 2, "stone_dark")
    rect(cv, chx + 2, oy - TOP + 1, chx + 6, oy - TOP + 1, "outline")      # 굴뚝 구멍
    rect(cv, chx - 1, oy - TOP, chx + 9, oy - TOP, "outline")
    return cv


def house_shadow() -> Canvas:
    """집 그림자: 오른쪽과 아래로 드리운다 (빛은 왼쪽 위). 반투명으로 그린다."""
    ox, oy = HOUSE_ORIGIN
    W, H = HW + OVER * 2 + 8, HH + TOP + 6
    cv = Canvas(W, H)
    for y in range(oy + 6, oy + HH + 4):
        for x in range(ox + HW, ox + HW + 7):
            cv.set(x, y, c("outline"))
    for y in range(oy + HH, oy + HH + 4):
        for x in range(ox + 5, ox + HW + 7):
            cv.set(x, y, c("outline"))
    return cv


def ruin(variant: int) -> Canvas:
    """부서진 집 조각 (한 칸, 16×22): 들쭉날쭉 부러진 회벽 + 그을린 기둥 + 무너진 기와 조각. 밑동이 칸 아래."""
    rr = random.Random(9200 + variant)
    cv = Canvas(16, 22)
    plaster, plaster_dark, beam = WALLS[variant % len(WALLS)]
    tops = [rr.randint(4, 12) for _ in range(16)]
    for x in range(16):
        for y in range(tops[x], 22):
            col = plaster if (x + y) % 7 else plaster_dark
            if y >= 18:
                col = "stone" if (x // 4 + y) % 2 else "stone_dark"
            cv.set(x, y, c(col))
        cv.set(x, tops[x], c("outline"))
        if rr.random() < 0.3:
            cv.set(x, tops[x] + 1, c("shadow"))      # 그을음
    for px in (2, 11):
        top = tops[px] - rr.randint(0, 3)
        for y in range(max(top, 1), 18):
            cv.set(px, y, c(beam))
            cv.set(px + 1, y, c("brown_dark" if beam != "brown_dark" else "shadow"))
    # 무너진 기와 조각
    roof = ROOFS[variant % len(ROOFS)]
    for _ in range(5):
        x, y = rr.randrange(1, 14), rr.randrange(16, 20)
        cv.set(x, y, c(roof[0]))
        cv.set(x + 1, y, c(roof[1]))
    for x in range(16):
        cv.set(x, 21, c("outline"))
    return cv


# ---------------------------------------------------------------------------
# 연구소 건물 바깥 모습 (칸 LAB_W×LAB_H). 평평한 콘크리트 지붕 + 앞면 벽, 오른쪽 아래에 골렘이 부수고 나간 구멍
# ---------------------------------------------------------------------------
LAB_W, LAB_H = 20, 9                  # 칸
LAB_ROOF_ROWS = 6
LAB_TOP = 16                          # 안테나가 위로 솟는 높이
LAB_ORIGIN = (2, LAB_TOP)
LAB_BREACH_COL = 15                   # 부서진 구멍이 있는 칸 (왼쪽부터, 두 칸 폭)
LAB_DOOR_COL = 6                      # 봉인된 정문 칸


def lab_building(breach: bool = True, sign: list[str] | None = None) -> Canvas:
    """breach = 골렘이 뚫고 나간 구멍 (제2연구소는 구멍 없이 봉인된 그대로) · sign = 정문 옆 표지판 글자 도트"""
    rr = random.Random(9300)
    ox, oy = LAB_ORIGIN
    W, H = LAB_W * CELL + ox * 2, LAB_H * CELL + oy
    cv = Canvas(W, H)
    rw = LAB_W * CELL
    roof_h = LAB_ROOF_ROWS * CELL
    # ---- 지붕: 콘크리트 판 + 이음매, 둘레 난간
    for y in range(oy, oy + roof_h):
        for x in range(ox, ox + rw):
            lx, ly = x - ox, y - oy
            col = "stone"
            if lx % 32 == 0 or ly % 24 == 0:
                col = "stone_dark"
            elif lx % 32 == 1 or ly % 24 == 1:
                col = "stone_light"
            elif rr.random() < 0.015:
                col = "stone_dark"
            cv.set(x, y, c(col))
    rect(cv, ox, oy, ox + rw - 1, oy + 2, "stone_light")              # 난간 윗면
    rect(cv, ox, oy, ox + rw - 1, oy, "pale")
    rect(cv, ox, oy, ox + 2, oy + roof_h - 1, "stone_light")
    rect(cv, ox + rw - 3, oy, ox + rw - 1, oy + roof_h - 1, "stone_dark")
    for x in range(ox, ox + rw):
        cv.set(x, oy - 1, c("outline"))
    for y in range(oy - 1, oy + LAB_H * CELL):
        cv.set(ox - 1, y, c("outline"))
        cv.set(ox + rw, y, c("outline"))

    def box(x: int, y: int, w: int, h: int, top: str, side: str) -> None:
        rect(cv, x, y, x + w - 1, y + h - 1, top)
        rect(cv, x, y + h, x + w - 1, y + h + 2, side)                  # 앞면
        rect(cv, x + w, y + 2, x + w + 2, y + h + 2, "stone_dark")      # 오른쪽 그림자
        rect(cv, x - 1, y - 1, x + w, y - 1, "outline")
        rect(cv, x - 1, y + h + 3, x + w, y + h + 3, "outline")
        rect(cv, x - 1, y - 1, x - 1, y + h + 3, "outline")
        rect(cv, x + w, y - 1, x + w, y + h + 3, "outline")

    # 환기구 상자 둘 (격자)
    for vx, vy in ((ox + 20, oy + 14), (ox + 118, oy + 40)):
        box(vx, vy, 16, 10, "stone_light", "stone_dark")
        for k in range(2, 14, 3):
            rect(cv, vx + k, vy + 2, vx + k, vy + 8, "stone_dark")
    # 냉각기 (둥근 날개)
    ax_, ay_ = ox + 200, oy + 16
    box(ax_, ay_, 22, 18, "stone_light", "stone_dark")
    for y in range(18):
        for x in range(22):
            dx, dy = x - 10.5, y - 8.5
            d = (dx * dx + dy * dy) ** 0.5
            if d <= 7.5:
                cv.set(ax_ + x, ay_ + y, c("shadow" if d > 6.5 else ("stone_dark" if (x + y) % 3 else "pale")))
    # 채광창 (푸른 유리)
    sx, sy = ox + 64, oy + 46
    box(sx, sy, 30, 16, "sky", "stone_dark")
    for x in range(sx, sx + 30):
        for y in range(sy, sy + 16):
            if (x - sx) % 10 == 0 or (y - sy) == 8:
                cv.set(x, y, c("stone_dark"))
            elif (x - sx + y - sy) % 11 == 0:
                cv.set(x, y, c("cyan"))
    # 지붕 위 배관 (가로로 길게)
    py_ = oy + 76
    rect(cv, ox + 8, py_, ox + 180, py_ + 1, "pale")
    rect(cv, ox + 8, py_ + 2, ox + 180, py_ + 2, "stone_dark")
    for x in range(ox + 20, ox + 180, 40):
        rect(cv, x, py_ - 1, x + 2, py_ + 3, "stone_light")
    # 노란·검은 줄무늬 점검구
    hx, hy = ox + 160, oy + 54
    for y in range(12):
        for x in range(12):
            col = "yellow" if ((x + y) // 3) % 2 == 0 else "outline"
            cv.set(hx + x, hy + y, c(col))
    rect(cv, hx + 3, hy + 3, hx + 8, hy + 8, "stone_dark")
    # 안테나 (위로 솟는다) + 붉은 불
    mx = ox + 40
    for y in range(oy - LAB_TOP + 3, oy + 12):
        cv.set(mx, y, c("stone_light"))
        cv.set(mx + 1, y, c("outline"))
    rect(cv, mx - 2, oy - LAB_TOP + 2, mx + 3, oy - LAB_TOP + 2, "outline")
    cv.set(mx, oy - LAB_TOP + 1, c("red"))
    for k in (6, 10):
        rect(cv, mx - 3, oy - LAB_TOP + k, mx + 4, oy - LAB_TOP + k, "stone_dark")
    # 무너진 지붕 (구멍 위쪽) — 골렘이 뚫고 나간 자리
    bx0 = ox + LAB_BREACH_COL * CELL if breach else ox + rw + 100
    for y in range(oy + roof_h - 26, oy + roof_h) if breach else ():
        for x in range(bx0 - 6, bx0 + 2 * CELL + 6):
            dx = (x - (bx0 + CELL)) / 22.0
            dy = (y - (oy + roof_h)) / 26.0
            if dx * dx + dy * dy <= 1.0 + 0.25 * (rr.random() - 0.5):
                cv.set(x, y, c("outline" if dy > -0.6 else "shadow"))
    for _ in range(14 if breach else 0):
        x = rr.randrange(bx0 - 4, bx0 + 2 * CELL + 4)
        y = rr.randrange(oy + roof_h - 24, oy + roof_h)
        if cv.px[y][x] in (c("outline"), c("shadow")):
            rect(cv, x, y, x + 1, y, "stone_light")
    for x in (bx0 + 4, bx0 + 13, bx0 + 22) if breach else ():
        cv.line(x, oy + roof_h - 18, x + 3, oy + roof_h - 8, c("brown"))   # 휜 철근
    # 지붕과 앞면 사이 처마 그늘
    fy = oy + roof_h
    # ---- 앞면 벽 (칸 3줄): 콘크리트 판, 작은 창, 봉인된 정문, 벽 등, 배관, 부서진 구멍
    for y in range(fy, fy + (LAB_H - LAB_ROOF_ROWS) * CELL):
        for x in range(ox, ox + rw):
            lx, ly = x - ox, y - fy
            col = "stone_light" if ly < 30 else "stone"
            if ly in (0, 1):
                col = "shadow"
            elif ly == 2:
                col = "stone_dark"
            elif ly % 15 == 0 or lx % 40 == 0:
                col = "stone" if ly < 30 else "stone_dark"
            if ly >= (LAB_H - LAB_ROOF_ROWS) * CELL - 3:
                col = "stone_dark" if ly < (LAB_H - LAB_ROOF_ROWS) * CELL - 1 else "outline"
            cv.set(x, y, c(col))
    # 작은 창 (어두운 유리, 금 간 것도)
    for wx in range(ox + 12, ox + rw - 20, 40):
        if abs(wx - (ox + LAB_DOOR_COL * CELL)) < 30 or wx > bx0 - 20:
            continue
        rect(cv, wx - 1, fy + 7, wx + 14, fy + 15, "outline")
        rect(cv, wx, fy + 8, wx + 13, fy + 14, "navy")
        rect(cv, wx + 1, fy + 9, wx + 3, fy + 9, "sky")
        if rr.random() < 0.5:
            cv.line(wx + 6, fy + 8, wx + 10, fy + 14, c("pale"))
    # 봉인된 정문 (줄무늬 + 붉은 등)
    dx0 = ox + LAB_DOOR_COL * CELL - 8
    rect(cv, dx0 - 2, fy + 8, dx0 + 33, fy + 47, "outline")
    rect(cv, dx0, fy + 10, dx0 + 31, fy + 45, "stone_dark")
    rect(cv, dx0 + 15, fy + 10, dx0 + 16, fy + 45, "outline")
    for y in range(fy + 36, fy + 44):
        for x in range(dx0, dx0 + 32):
            if ((x + y) // 3) % 2 == 0:
                cv.set(x, y, c("yellow"))
    rect(cv, dx0 + 12, fy + 4, dx0 + 19, fy + 6, "outline")
    rect(cv, dx0 + 13, fy + 5, dx0 + 18, fy + 5, "red")
    # 표지판 (실험동 B)
    rect(cv, dx0 + 40, fy + 14, dx0 + 52, fy + 24, "outline")
    rect(cv, dx0 + 41, fy + 15, dx0 + 51, fy + 23, "white")
    for y, row in enumerate(sign or ["xxx.", "x..x", "xxx.", "x..x", "xxx."]):
        for x, ch in enumerate(row):
            if ch == "x":
                cv.set(dx0 + 44 + x, fy + 17 + y, c("outline"))
    # 벽 등
    for lx in (dx0 - 10, dx0 + 42):
        rect(cv, lx, fy + 5, lx + 3, fy + 7, "outline")
        rect(cv, lx + 1, fy + 6, lx + 2, fy + 6, "yellow")
    # 세로 배관 (땅으로 들어간다)
    for px_ in (ox + 4, ox + rw - 60):
        rect(cv, px_, fy + 3, px_ + 2, fy + 47, "pale")
        rect(cv, px_ + 2, fy + 3, px_ + 2, fy + 47, "stone_dark")
        for y in range(fy + 10, fy + 46, 12):
            rect(cv, px_ - 1, y, px_ + 3, y + 1, "stone_dark")
    if not breach:
        return cv
    # ---- 부서진 구멍 (오른쪽 아래, 두 칸 폭)
    for y in range(fy + 4, fy + 48):
        for x in range(bx0 - 2, bx0 + 2 * CELL + 2):
            t = (y - fy) / 48.0
            half = 13 + 5 * t + 2 * (rr.random() - 0.5)
            if abs(x - (bx0 + CELL)) <= half and y > fy + 4 + abs(x - (bx0 + CELL)) * 0.35:
                inner = abs(x - (bx0 + CELL)) <= half - 2
                cv.set(x, y, c("outline" if inner else "stone_dark"))
    for _ in range(18):                                                  # 부서진 가장자리 조각
        x = rr.randrange(bx0 - 4, bx0 + 2 * CELL + 4)
        y = rr.randrange(fy + 4, fy + 46)
        if cv.px[y][x] == c("stone_dark"):
            cv.set(x, y, c("pale"))
    for x in range(bx0 - 6, bx0 + 2 * CELL + 6):                         # 밖으로 쏟아진 잔해
        for y in range(fy + 40, fy + 48):
            if rr.random() < 0.55 - (y - fy - 40) * 0.02:
                cv.set(x, y, c(rr.choice(("stone", "stone_light", "stone_dark"))))
    return cv


def lab2_building() -> Canvas:
    """제2연구소 (챕터 1): 같은 설계의 건물이지만 오래 버려져 녹슬고 이끼가 덮였다. 구멍 없이 봉인, 표지판 "2", 벽에 붉은 결정."""
    cv = lab_building(breach=False, sign=[".xx.", "x..x", "..x.", ".x..", "xxxx"])
    rr = random.Random(9411)
    ox, oy = LAB_ORIGIN
    rw = LAB_W * CELL
    roof_h = LAB_ROOF_ROWS * CELL
    wall_h = (LAB_H - LAB_ROOF_ROWS) * CELL
    # 녹물 자국: 지붕 끝과 벽에서 아래로 흘러내린 갈색 줄
    for _ in range(26):
        x = rr.randrange(ox + 4, ox + rw - 4)
        y0 = rr.randrange(oy + 4, oy + roof_h + wall_h - 12)
        for y in range(y0, min(y0 + rr.randrange(4, 14), oy + roof_h + wall_h - 3)):
            if cv.px[y][x] in (c("stone"), c("stone_light"), c("pale")):
                cv.set(x, y, c("brown" if rr.random() < 0.7 else "brown_dark"))
    # 이끼·덩굴: 지붕 가장자리와 벽 아래쪽에 무리 지어
    for _ in range(40):
        cx = rr.randrange(ox, ox + rw)
        cy = rr.choice((oy + rr.randrange(0, 10), oy + roof_h + wall_h - rr.randrange(4, 18)))
        for _k in range(rr.randrange(4, 12)):
            x, y = cx + rr.randrange(-4, 5), cy + rr.randrange(-3, 4)
            if 0 <= x < cv.w and 0 <= y < cv.h and cv.px[y][x] not in (None, c("outline")):
                cv.set(x, y, c(rr.choice(("moss", "moss", "green", "leaf"))))
    # 벽을 뚫고 돋은 붉은 결정 (안에서 무언가가 자라고 있다)
    for bx, by in ((ox + 210, oy + roof_h + 20), (ox + 262, oy + roof_h + 30), (ox + 40, oy + roof_h + 34)):
        for i, (dx, dy) in enumerate(((0, 0), (0, -1), (0, -2), (1, -1), (-1, 0), (1, 0), (0, -3), (2, 0))):
            cv.set(bx + dx, by + dy, c("red" if i % 3 else "crimson"))
        cv.set(bx, by - 3, c("pink"))
    return cv


def lab_shadow() -> Canvas:
    ox, oy = LAB_ORIGIN
    rw, rh = LAB_W * CELL, LAB_H * CELL
    cv = Canvas(rw + ox * 2 + 10, rh + oy + 8)
    for y in range(oy + 8, oy + rh + 6):
        for x in range(ox + rw, ox + rw + 9):
            cv.set(x, y, c("outline"))
    for y in range(oy + rh, oy + rh + 6):
        for x in range(ox + 6, ox + rw + 9):
            cv.set(x, y, c("outline"))
    return cv


# ---------------------------------------------------------------------------
# 집 안 (실내 지역): 나무 마루 + 벽지 벽 타일, 가구
# ---------------------------------------------------------------------------
# 집 안 꾸밈 (타일 그림 이름 → 벽지·바닥). 집마다 다르게 (build_world.py 의 INTERIORS 가 고른다)
INTERIOR_STYLES = {
    "tiles_interior": dict(wall="dots", floor="planks"),          # 꽃무늬 벽지 + 밝은 마루
    "tiles_interior_logs": dict(wall="logs", floor="planks_dark"),  # 통나무 벽 + 짙은 마루 (늙은 광부의 집)
    "tiles_interior_store": dict(wall="boards", floor="stone"),     # 판자 벽 + 돌바닥 (광산 창고)
    "tiles_interior_green": dict(wall="stripes", floor="planks"),   # 줄무늬 벽지 + 밝은 마루
}
# 마루 색: 밝은 널 · 어두운 널 · 이음매
PLANK_COLORS = {"planks": ("tan", "dirt", "brown", "brown_dark"), "planks_dark": ("dirt", "brown", "brown_dark", "shadow")}


def _floor_planks(seed: int, knots: int = 2, style: str = "planks") -> Canvas:
    """나무 마루: 가로 널빤지 (4px 폭), 이음매가 줄마다 어긋난다."""
    light, dark, seam, knot = PLANK_COLORS[style]
    rr = random.Random(seed)
    cv = Canvas(CELL, CELL)
    for y in range(CELL):
        row = y // 4
        joint = (row * 7 + seed) % 12 + 2
        for x in range(CELL):
            col = light if row % 2 == 0 else dark
            if y % 4 == 3:
                col = seam
            elif x == joint:
                col = seam
            elif rr.random() < 0.05:
                col = seam if col != seam else light
            cv.set(x, y, c(col))
    for _ in range(knots):
        x, y = rr.randrange(2, 14), rr.randrange(0, 4) * 4 + 1
        cv.set(x, y, c(knot))
    return cv


def _floor_stone(seed: int) -> Canvas:
    """돌바닥: 엇갈려 깐 네모 돌 (8px), 돌마다 밝기가 조금씩 다르다."""
    rr = random.Random(seed)
    cv = Canvas(CELL, CELL)
    tones = {}
    for y in range(CELL):
        row = y // 8
        off = 4 if row % 2 else 0
        for x in range(CELL):
            stone = ((x + off) // 8, row)
            if stone not in tones:
                tones[stone] = rr.choice(("stone_light", "stone_light", "stone_light", "stone"))
            col = tones[stone]
            # 바닥은 낮은 대비로: 이음매는 한 단계만 어둡게, 잔점은 드물게
            if y % 8 == 7 or (x + off) % 8 == 7:
                col = "stone" if col == "stone_light" else "stone_dark"
            elif rr.random() < 0.025:
                col = "stone" if col == "stone_light" else "stone_light"
            cv.set(x, y, c(col))
    return cv


def _floor(seed: int, style: str) -> Canvas:
    return _floor_stone(seed) if style == "stone" else _floor_planks(seed, style=style)


def _wall_cap(n: bool, s_: bool, w: bool, e: bool) -> Canvas:
    """벽 윗면 (어두운 나무 들보), 열린 쪽에 테두리."""
    cv = Canvas(CELL, CELL)
    cv.fill(c("brown_dark"))
    for y in range(0, CELL, 5):
        rect(cv, 0, y, CELL - 1, y, "shadow")
    if n:
        rect(cv, 0, 0, CELL - 1, 0, "outline")
        rect(cv, 0, 1, CELL - 1, 1, "brown")
    if w:
        rect(cv, 0, 0, 0, CELL - 1, "outline")
        rect(cv, 1, 1 if n else 0, 1, CELL - 1, "brown")
    if e:
        rect(cv, CELL - 1, 0, CELL - 1, CELL - 1, "outline")
    if s_:
        rect(cv, 0, CELL - 2, CELL - 1, CELL - 2, "brown")
        rect(cv, 0, CELL - 1, CELL - 1, CELL - 1, "outline")
    return cv


def _wallpaper(cv: Canvas, y0: int, y1: int, kind: int, style: str = "dots") -> None:
    """뒷벽 무늬 (y 는 타일 안 줄. 무늬 주기가 16 의 약수라 위층·아래층 타일이 이어진다).
    dots 옅은 바탕에 작은 꽃무늬 · stripes 세로 줄무늬 · logs 가로 통나무 · boards 세로 판자"""
    for y in range(y0, y1):
        for x in range(CELL):
            if style == "stripes":
                col = "leaf" if x % 8 == 0 else "lime" if x % 8 in (1, 7) and y % 2 == 0 else "sand"
            elif style == "logs":
                band = y % 4
                col = "brown_dark" if band == 3 else "tan" if band == 0 else "brown"
                # 통나무 끝 (줄마다 다른 자리)
                if band != 3 and x == ((y // 4) * 5 + 3) % CELL:
                    col = "brown_dark"
            elif style == "boards":
                col = "brown" if x % 4 == 3 else "dirt"
                if x % 4 == 1 and y % 8 == 2:
                    col = "stone_dark"          # 못
            else:
                col = "sand"
                if (x + (y // 4) * 2) % 8 == 0 and y % 4 == 1:
                    col = "pink" if kind % 2 == 0 else "tan"
                elif x % 8 == 4 and y % 4 == 3:
                    col = "tan"
            cv.set(x, y, c(col))


def _wall_face(kind: int, style: str = "dots") -> Canvas:
    """앞면 (방 안쪽 뒷벽 아래층): 벽 무늬 + (벽지면) 나무 징두리판 + 걸레받이."""
    cv = Canvas(CELL, CELL)
    if style in ("logs", "boards"):
        _wallpaper(cv, 0, 14, 0, style)
        rect(cv, 0, 14, CELL - 1, 14, "brown_dark")
    else:
        _wallpaper(cv, 0, 9, 0, style)
        rect(cv, 0, 9, CELL - 1, 9, "brown_dark")
        rect(cv, 0, 10, CELL - 1, 14, "brown")
        for x in range(0, CELL, 4):
            rect(cv, x, 10, x, 14, "brown_dark")
        rect(cv, 0, 10, CELL - 1, 10, "tan")
    rect(cv, 0, 15, CELL - 1, 15, "outline")
    if kind == 1:      # 작은 선반 + 병
        rect(cv, 3, 6, 12, 6, "brown_dark")
        for x, col in ((4, "green"), (7, "blue"), (10, "crimson")):
            rect(cv, x, 3, x + 1, 5, col)
    elif kind == 2:    # 벽걸이 등
        rect(cv, 7, 2, 8, 5, "outline")
        rect(cv, 6, 3, 9, 4, "yellow")
    elif kind == 3:    # 콘센트 판 (잔무늬)
        rect(cv, 6, 5, 9, 7, "pale")
    return cv


def _wall_upper(kind: int, style: str = "dots") -> Canvas:
    """뒷벽 위층: 벽 무늬 + 액자 · 창문 · 시계 · 위 테두리."""
    cv = Canvas(CELL, CELL)
    _wallpaper(cv, 0, CELL, 1, style)
    rect(cv, 0, 0, CELL - 1, 1, "brown_dark")          # 천장 몰딩
    if kind == 1:      # 액자 (풍경화)
        rect(cv, 3, 4, 12, 12, "brown_dark")
        rect(cv, 4, 5, 11, 8, "sky")
        rect(cv, 4, 9, 11, 11, "leaf")
        cv.set(9, 6, c("white"))
    elif kind == 2:    # 창문 (바깥 하늘·나무가 보인다)
        rect(cv, 2, 3, 13, 14, "brown_dark")
        rect(cv, 3, 4, 12, 13, "sky")
        rect(cv, 3, 10, 12, 13, "green")
        rect(cv, 7, 4, 8, 13, "brown_dark")
        rect(cv, 3, 8, 12, 8, "brown_dark")
        cv.set(4, 5, c("white"))
    elif kind == 3:    # 둥근 시계
        for y in range(16):
            for x in range(16):
                d = ((x - 7.5) ** 2 + (y - 8.5) ** 2) ** 0.5
                if d <= 4.5:
                    cv.set(x, y, c("pale" if d < 3.6 else "brown_dark"))
        rect(cv, 8, 6, 8, 8, "outline")
        rect(cv, 8, 8, 9, 8, "outline")
    return cv


def interior_tiles(name: str = "tiles_interior") -> list[tuple[str, Canvas]]:
    style = INTERIOR_STYLES[name]
    wall, floor = style["wall"], style["floor"]
    out: list[tuple[str, Canvas]] = []
    floors = [_floor(9400 + i, floor) for i in range(4)]
    out += [("floor", floors[0]), ("floor_b", floors[1]), ("floor_c", floors[2]), ("floor_d", floors[3])]
    shadow = floors[0].copy()
    for y in range(3):
        for x in range(CELL):
            if y < 2 or x % 2 == 0:
                shadow.set(x, y, c("shadow" if floor == "stone" else "brown_dark"))
    out.append(("floor_shadow", shadow))
    # 출입구 칸 (맵의 E): 바닥 위 문 앞 깔개 — 여기로 나간다는 표시
    mat = floors[1].copy()
    for y in range(3, 14):
        for x in range(2, 14):
            edge = y in (3, 13) or x in (2, 13)
            if edge:
                col = "brown_dark"
            elif y in (5, 11) or x in (4, 11):
                col = "tan"
            else:
                col = "crimson" if (x + y) % 2 else "red"
            mat.set(x, y, c(col))
    out.append(("floor_exit", mat))
    for mask in range(16):
        n, s_, w, e = bool(mask & 1), bool(mask & 2), bool(mask & 4), bool(mask & 8)
        suffix = ("n" if n else "") + ("s" if s_ else "") + ("w" if w else "") + ("e" if e else "")
        out.append(("wall_top" + ("_" + suffix if suffix else ""), _wall_cap(n, s_, w, e)))
    out.append(("wall_face", _wall_face(0, wall)))
    for k in (1, 2, 3):
        out.append((f"wall_face_alt{k}", _wall_face(k, wall)))
    out.append(("wall_face_upper", _wall_upper(0, wall)))
    for k in (1, 2, 3):
        out.append((f"wall_face_upper_alt{k}", _wall_upper(k, wall)))
    out.append(("pit", Canvas(CELL, CELL)))
    return out


def _furn(rows: list[str]) -> Canvas:
    cmap = {".": None, "o": "outline", "b": "brown_dark", "B": "brown", "t": "tan", "s": "sand", "w": "white",
            "p": "pale", "r": "red", "R": "crimson", "y": "yellow", "Y": "orange", "g": "green", "l": "leaf",
            "d": "stone_dark", "S": "stone", "L": "stone_light", "n": "navy", "u": "blue", "k": "shadow",
            "P": "pink", "m": "moss", "e": "skin", "D": "dirt", "v": "purple", "c": "cyan"}
    # 손으로 그린 줄 길이가 조금씩 달라도 되게 오른쪽을 빈칸으로 채운다
    width = max(len(r) for r in rows)
    return Canvas.from_rows([r.ljust(width, ".") for r in rows], cmap)


# 가구 그림을 놓는 자리: 그 가구 글자 칸의 왼쪽 위에서 그림 왼쪽 위까지 (px). 뒷벽에 붙는 것은 위로 올라간다
FURNITURE_OFFSETS = {
    "bed": (0, -4), "table": (0, 2), "chair": (3, 6), "stove": (0, -4), "shelf": (0, -6), "barrel": (2, 5),
    "crate": (2, 4), "plant": (2, 4), "rug": (0, 1), "rack": (0, -13), "cart": (0, 6), "counter": (0, 4),
    "wardrobe": (0, -3),
}


def furniture_sprites() -> list[tuple[str, Canvas, int, int]]:
    """가구 시트에 넣을 것: (이름, 그림, 기준점). 기준점 = 칸 왼쪽 위에 맞출 그림 안 자리 (= -놓는 자리)."""
    out = []
    for name, cv, _ax, _ay in furniture():
        ox, oy = FURNITURE_OFFSETS[name]
        out.append((name, cv, -ox, -oy))
    return out


def furniture() -> list[tuple[str, Canvas, int, int]]:
    """가구 그림 (이름, 그림, _, _). 놓는 자리는 FURNITURE_OFFSETS."""
    out = []
    bed = _furn([
        ".oooooooooooooo.",
        "obBBBBBBBBBBBBbo",
        "obBtttttttttBBbo",
        "obooooooooooooBo",
        "obwwwwwwwwwwwwbo",
        "obwppwwwwwwppwbo",
        "obwwwwwwwwwwwwbo",
        "obRRRRRRRRRRRRbo",
        "obrrrrrrrrrrrrbo",
        "obrRrrrrrrrrRrbo",
        "obrrrrRRrrrrrrbo",
        "obrrrrrrrrRrrrbo",
        "obrRrrrrrrrrrrbo",
        "obrrrrrrRrrrrrbo",
        "obrrrrrrrrrrRrbo",
        "obrrRrrrrrrrrrbo",
        "obrrrrrrrrrrrrbo",
        "obRRRRRRRRRRRRbo",
        "obBBBBBBBBBBBBbo",
        "obbbbbbbbbbbbbbo",
        "oBo..........oBo",
        "ooo..........ooo",
    ])
    out.append(("bed", bed, 0, 0))
    table = _furn([
        "..oooooooooooooooooooooooooooo..",
        ".otttttttttttttttttttttttttttto.",
        ".ottwwtttttttttttttttttyttttttto",
        ".otwppwtttttttttttttttyYyttttto.",
        ".ottwwttttttttttttttttoooottto.",
        ".otttttttttttttttttttttttttttto.",
        ".oBBBBBBBBBBBBBBBBBBBBBBBBBBBBo.",
        ".obbbbbbbbbbbbbbbbbbbbbbbbbbbbo.",
        ".oBo......................oBo..",
        ".oBo......................oBo..",
        ".oBo......................oBo..",
        ".ooo......................ooo..",
    ])
    out.append(("table", _pad(table, 32), 0, -4))
    chair = _furn([
        ".oooooooo.",
        ".obBBBBbo.",
        ".obBBBBbo.",
        ".oooooooo.",
        "ottttttttо".replace("о", "o"),
        "oBBBBBBBBo",
        "oBo....oBo",
        "ooo....ooo",
    ])
    out.append(("chair", chair, -3, 2))
    stove = _furn([
        "....oooooooo....",
        "....oSSSSSSo....",
        "....oddddddo....",
        "..oooooooooooo..",
        ".oLLLLLLLLLLLLo.",
        ".oLSSSSSSSSSSdo.",
        ".oSdkkkkkkkkSdo.",
        ".oSkkkYYyYkkSdo.",
        ".oSkkYyyyYkkSdo.",
        ".oSkYyywyyYkSdo.",
        ".oSkYyyyyyYkSdo.",
        ".oSkkYYYYYkkSdo.",
        ".oSddddddddddSo.",
        ".oLLLLLLLLLLLLo.",
        ".oSSSSSSSSSSSdo.",
        ".oooooooooooooo.",
    ])
    out.append(("stove", stove, 0, -10))
    shelf = _furn([
        "oooooooooooooooo",
        "obBBBBBBBBBBBBbo",
        "obrRuunngglyyPbo",
        "obrRuunngglyyPbo",
        "obrRuunngglyyPbo",
        "obbbbbbbbbbbbbbo",
        "obwpDDwpYYwpDDbo",
        "obwpDDwpYYwpDDbo",
        "obbbbbbbbbbbbbbo",
        "obgllgRRvvcctRbo",
        "obgllgRRvvcctRbo",
        "obgllgRRvvcctRbo",
        "obbbbbbbbbbbbbbo",
        "obBBBBBBBBBBBBbo",
        "oooooooooooooooo",
    ])
    out.append(("shelf", shelf, 0, -10))
    barrel = _furn([
        "..oooooooo..",
        ".oBtttttttBo",
        ".obbbbbbbbbo",
        "oBBBBBBBBBBo",
        "oBtBBBBBBBBo",
        "obbbbbbbbbbo",
        "oBtBBBBBBBBo",
        "oBBBBBBBBBBo",
        ".obbbbbbbbo.",
        "..oooooooo..",
    ])
    out.append(("barrel", barrel, -2, 2))
    crate = _furn([
        "oooooooooooo",
        "ottttttttttо".replace("о", "o"),
        "otBttttttBto",
        "ottBttttBtto",
        "otttBttBttto",
        "ottttBBtttto",
        "otttBttBttto",
        "ottBttttBtto",
        "otBttttttBto",
        "oBBBBBBBBBBo",
        "oooooooooooo",
    ])
    out.append(("crate", crate, -2, 1))
    plant = _furn([
        "...l.l.l...",
        "..lgllglgl.",
        ".lgllgglll.",
        "lgllglgllgl",
        ".lglllgllg.",
        "..gllglgl..",
        "..ooooooo..",
        "..oDDDDDo..",
        "..oBBBBBo..",
        "...oBBBo...",
        "...ooooo...",
    ])
    out.append(("plant", plant, -3, 0))
    rug = Canvas(48, 30)
    for y in range(30):
        for x in range(48):
            dx, dy = (x - 23.5) / 23.5, (y - 14.5) / 14.5
            d = dx * dx + dy * dy
            if d <= 1.0:
                col = "crimson" if d > 0.82 else ("red" if d > 0.62 else ("crimson" if d > 0.55 else "red"))
                if d < 0.3 and (x + y) % 6 == 0:
                    col = "orange"
                if 0.82 < d and (x // 2) % 2 == 0 and d > 0.9:
                    col = "yellow"
                rug.set(x, y, c(col))
    out.append(("rug", rug, 0, 0))
    rack = _furn([
        "oooooooooooooooo",
        "obbbbbbbbbbbbbbo",
        "obLLb.bLLb.byyob",
        "obLdb.bLdb.byYob",
        "ob.Bb.b.Bb.boobo",
        "ob.Bb.b.Bb..b..o",
        "ob.Bb.b.Bb..b..o",
        "ob.Bb.b.Bb..b..o",
        "obbbbbbbbbbbbbbo",
        "oooooooooooooooo",
    ])
    out.append(("rack", rack, 0, -4))
    cart = _furn([
        "...LddSLdSdL....",
        "..SLLSdLLSdddL..",
        ".oooooooooooooo.",
        ".oLLLLLLLLLLLLo.",
        ".oSSSSSSSSSSSdo.",
        ".odddddddddddd o".replace(" ", ""),
        "..oooooooooooo..",
        "..oko......oko..",
        "...o........o...",
    ])
    out.append(("cart", _pad(cart, 16), 0, -6))
    counter = _furn([
        "oooooooooooooooooooooooooooooooo",
        "otttttttttttttttttttttttttttttto",
        "otttwwtttttttttttttttDDDtttttyto",
        "oBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBo",
        "obBtBBBBBBBBBBBBBBBBBBBBBBBBtBbo",
        "obBtBBBBBBBBBBBBBBBBBBBBBBBBtBbo",
        "obBtBBBBBBBBBBBBBBBBBBBBBBBBtBbo",
        "obBtBBBBBBBBBBBBBBBBBBBBBBBBtBbo",
        "obbbbbbbbbbbbbbbbbbbbbbbbbbbbbbo",
        "oooooooooooooooooooooooooooooooo",
    ])
    out.append(("counter", counter, 0, -2))
    wardrobe = _furn([
        "oooooooooooooooo",
        "oBBBBBBBBBBBBBBo",
        "obtttttbbtttttbo",
        "obtBBBtbbtBBBtbo",
        "obtBBBtbbtBBBtbo",
        "obtBBBtbbtBBBtbo",
        "obtBBBybbyBBBtbo",
        "obtBBBtbbtBBBtbo",
        "obtBBBtbbtBBBtbo",
        "obtBBBtbbtBBBtbo",
        "obtttttbbtttttbo",
        "oBBBBBBBBBBBBBBo",
        "obbbbbbbbbbbbbbo",
        "oBo..........oBo",
        "ooo..........ooo",
    ])
    out.append(("wardrobe", wardrobe, 0, -12))
    return out


def _pad(cv: Canvas, width: int) -> Canvas:
    """행 길이가 모자란 그림을 오른쪽으로 채운다 (그리기 편하게)."""
    if cv.w >= width:
        return cv
    out = Canvas(width, cv.h)
    for y in range(cv.h):
        for x in range(cv.w):
            out.px[y][x] = cv.px[y][x]
    return out


def sprites() -> list[tuple[str, Canvas, int, int]]:
    """nature 시트에 넣을 것: (이름, 그림, 기준점 x, y). 집 기준점 = 집 칸 네모의 왼쪽 위."""
    out = []
    for v in range(HOUSE_VARIANTS):
        out.append((f"house_{v}", house(v), HOUSE_ORIGIN[0], HOUSE_ORIGIN[1]))
    out.append(("house_shadow", house_shadow(), HOUSE_ORIGIN[0], HOUSE_ORIGIN[1]))
    for v in range(3):
        out.append((f"ruin_{v}", ruin(v), 8, 21))
    out.append(("lab_building", lab_building(), LAB_ORIGIN[0], LAB_ORIGIN[1]))
    out.append(("lab_shadow", lab_shadow(), LAB_ORIGIN[0], LAB_ORIGIN[1]))
    out.append(("lab2_building", lab2_building(), LAB_ORIGIN[0], LAB_ORIGIN[1]))
    return out
