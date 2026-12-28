"""The six streets from Stewart Street down to the sea, into the same traced.json: python3 trace_sea.py, after trace.py.

Every number is [metres along the street, metres to the left of its line]. Where a kerb runs was not read off by hand but measured: kerbs_sea.json has it from the laser survey of 2023 (tools/streets/kerbs.py), within some 0.1 m where nothing stood in the way.
Paint, crossings and what grows in the medians are read off two photographs, pulled straight along those lines:
  NOAA emergency imagery of 28 January 2025, at 14 cm a pixel     Olympic Boulevard up to 2210, Lincoln Boulevard from 455, Santa Monica Boulevard up to 340, Ocean Avenue from 575, the California Incline, the highway
  USDA NAIP 2022, 0.6 m a pixel                                   everything between: crossings, stop lines and yellow lines within 0.5 m, dashes and arrows after the number of lanes in the map
Of January 2025 only the road's own surface was taken: the red and white barriers of a building site on Olympic Boulevard are left out. The survey and the photograph disagree by up to 3 m on the Incline, where the photograph was pulled over the edge of the bluff: there the laser counts.
"""
import json
from pathlib import Path

from trace import W, Y, G, Z, ZY, arrow, at, bar, beside, boxes, dashed, double, green, line, words, zebra

HERE = Path(__file__).parent
MEASURED = json.loads((HERE / "kerbs_sea.json").read_text())


def off(row, by, a, b): return [[a, round(at(row, a) + by, 2)]] + [[s, round(o + by, 2)] for s, o in row if a < s < b] + [[b, round(at(row, b) + by, 2)]]


def median(left, right, a, b, paths=(), nose=2.6, top="ground"):
    """What lies between two kerbs from a to b, round at both ends, in pieces between the footpaths across it."""
    def edge(row, s):
        # A half round nose.
        d = min(s - a, b - s)
        middle, half = (at(left, s) + at(right, s)) / 2, (at(left, s) - at(right, s)) / 2
        if d < nose: half *= (1 - (1 - d / nose) ** 2) ** 0.5 * 0.92 + 0.08
        return round(middle + (half if row is left else -half), 2)
    out, cuts = [], [a] + [v for p in sorted(paths) for v in (p - 0.65, p + 0.65)] + [b]
    for k, (s0, s1) in enumerate(zip(cuts, cuts[1:])):
        s = sorted({s0, s1, *(a + nose * f for f in (0.05, 0.2, 0.5) if s0 < a + nose * f < s1), *(b - nose * f for f in (0.05, 0.2, 0.5) if s0 < b - nose * f < s1), *(p[0] for row in (left, right) for p in row if s0 < p[0] < s1)})
        out.append(dict(ring=[[round(v, 2), edge(left, v)] for v in s] + [[round(v, 2), edge(right, v)] for v in reversed(s)], **({} if k % 2 else {"top": top})))
    return out


def verge(row, by, spans, top="ground"):
    """A planted strip behind a kerb: `by` from it, to the left if that is more than nothing."""
    k = 1 if by > 0 else -1
    return [dict(ring=off(row, 0.2 * k, a, b) + off(row, by, a, b)[::-1], top=top) for a, b in spans]


def olympic():
    k = MEASURED["kerbs"]["olympic"]
    L, ML, MR, R, S = (k[n] for n in ("L", "ML", "MR", "R", "S"))
    left = [[33, 16.5], [38, 19.5], [57, 17.8]] + [p for p in L if p[0] > 72 and p[0] < 2372] + [[2378, 16.5]]
    # Behind 11th Street the other carriageway goes its own way, and the bank of the freeway begins.
    left += [[2384, 8.0], [2390, 1.0], [2396, -3.6]] + [p for p in S if 2442 < p[0] < 2606] + [[2612, 0.4], [2640, 0.6]]
    # Across Stewart Street and across Lincoln Boulevard it goes on, or the crossings would be patched together from the map.
    right = [[33, -13.2], [57, -13.4]] + [p for p in R if 62 < p[0] < 2611] + [[2612, -16.6], [2640, -15.0]]
    islands = [*median(ML, MR, 71, 488.5), *median(ML, MR, 532.5, 728), *median(ML, MR, 777, 1152), *median(ML, MR, 1183, 1517, (1280.5, 1296.3, 1402.5, 1418)), *median(ML, MR, 1547.5, 1882.5, (1643, 1664.5)), *median(ML, MR, 1914, 2249, (2008.6, 2031.4, 2130.6, 2152.6)),
               *median(ML, MR, 2281, 2378.5, (2373.5,))]
    islands += verge(R, -1.6, [[140, 151], [170, 410], [522, 548], [625, 728], [838, 895], [975, 1005], [1660, 1760]]) + verge(L, 1.2, [[200, 480], [540, 715], [940, 1036]])
    paint = []
    # The slanted crossings of 26th Street and Cloverfield Boulevard, the yellow ones before two schools, the white ones.
    paint += [zebra(33.5, 13.6, -11.6, 5.0), zebra(67.4, 17.0, -11.6, 5.0), beside(37.5, 55, -15.2, 4.2), beside(39, 56, 19.2, 4.0), bar(30.2, 1.0, -12.0), bar(72.4, 17.0, 3.3)]
    paint += [zebra(500.5, 13.5, -10.5, 4.2, t=486.0), beside(491, 508, -14.8, 4.2), bar(483.5, -4.2, -12.0), bar(531, 14.6, 4.0), bar(727, 0.6, -15.6, 733.5), zebra(731.5, 8.6, -14.6, 4.0, t=742.5), zebra(768.5, 15.0, -9.6, 3.6, t=782.0), beside(748, 772, -17.0, 4.2), bar(772.5, 16.6, 3.4, 778)]
    paint += [zebra(960.4, -4.0, -11.4, 2.8, width=0.5, gap=0.8), bar(953.4, -4.0, -11.4), bar(964.6, -4.0, -11.4), bar(917.2, 14.6, 7.4), words("KEEP", 940, -5.6), words("CLEAR", 945.5, -5.6), words("KEEP", 940, -9.2), words("CLEAR", 945.5, -9.2)]
    yellow = dict(finish=ZY, width=0.6, gap=0.75)
    paint += [zebra(1154, 14.0, -13.0, 4.0, t=1150.5, **yellow), zebra(1179, 15.0, -12.6, 4.0, **yellow), beside(1152, 1176, -15.2, 4.0, **yellow), beside(1157, 1177, 18.2, 4.0, **yellow), bar(1148.0, -1.1, -13.0), bar(1182.6, 16.0, 3.2)]
    paint += [zebra(1520.7, 13.6, -11.6, 4.0, **yellow), zebra(1544, 13.8, -11.4, 4.2, **yellow), beside(1525, 1538, -16.4, 4.0, **yellow), beside(1526, 1540, 18.6, 4.0, **yellow), bar(1517.6, -1.1, -13.8), bar(1547.0, 16.0, 3.0)]
    paint += [dict(finish=G, ring=[[s, o], [s + 1.5, o], [s + 1.5, o + 0.6], [s, o + 0.6]]) for s in (1524, 1540) for o in range(-10, 13, 2)]
    paint += [zebra(1887.2, 16.0, -14.0, 4.8), zebra(1910.4, 14.6, -14.0, 4.8), beside(1892, 1907, -17.2, 4.4), beside(1892, 1906, 18.0, 4.4), bar(1883.8, -0.8, -13.8), bar(1914.4, 15.4, 2.0)]
    paint += [dict(finish=G, ring=[[s, o], [s + 1.4, o], [s + 1.4, o + 0.7], [s, o + 0.7]]) for s in (1893, 1902.5) for o in range(-13, 16, 2)]
    paint += [zebra(2252.6, 14.6, -14.0, 4.6), zebra(2276.6, 14.6, -14.0, 4.6), beside(2257, 2272, -17.0, 4.2), bar(2249.6, -1.0, -14.4), bar(2280.6, 16.0, 3.0)]
    paint += [zebra(2615.0, 0.6, -15.4, 4.2), beside(2619, 2638, -18.4, 4.2), bar(2611.4, 0.2, -16.2)]
    # Two lanes each way. Where the median is narrow, one or two more to turn left.
    for a, b in [(76, 480), (560, 625), (788, 950), (968, 1120), (1186, 1488), (1550, 1858), (1918, 2222), (2284, 2470)]: paint.append(dashed(off(MR, -3.7, a, b) if b < 2378 else off(MR, -3.7, a, 2372) + [[2384, -7.3], [b, -7.6]]))
    for a, b in [(76, 116), (1186, 1212), (1550, 1586), (1918, 1946), (2284, 2312)]: paint += [line(off(ML, 3.3, a, a + 0.62 * (b - a)), width=0.15), dashed(off(ML, 6.7, a, b)), arrow("left", a + 5, at(ML, a + 5) + 1.7, -1), arrow("left", a + 0.55 * (b - a), at(ML, a + 0.55 * (b - a)) + 1.7, -1)]
    for a, b in [(118, 482), (536, 724), (834, 912), (922, 1148), (1216, 1512), (1590, 1880), (1950, 2246), (2316, 2370)]: paint.append(dashed(off(ML, 3.6, a, b)))
    for a, b in [(1122, 1147), (1492, 1516), (1862, 1882), (2224, 2248)]: paint += [line(off(MR, -3.2, a, b), width=0.15), dashed(off(MR, -6.6, a, b)), arrow("left", b - 5, at(MR, b - 5) - 1.6), arrow("left", a + 6, at(MR, a + 6) - 1.6)]
    paint += [line([[566, -11.9], [580, -12.2], [600, -12.9], [612, -13.3]], width=0.15), dashed([[628, -5.6], [690, -5.7]]), line([[690, -5.7], [727, -5.7]], width=0.15), dashed([[628, -9.0], [728, -9.1]]), dashed([[628, -12.3], [690, -12.6]]), line([[690, -12.6], [730, -12.8]], width=0.15),
              dashed([[640, -2.2], [690, -2.3]]), line([[690, -2.3], [726, -2.3]], width=0.15), *[arrow(way, s, o) for s in (716, 696) for way, o in (("left", -0.6), ("left", -4.0), ("right", -14.6))]]
    paint += [dashed([[2446, -4.0], [2560, -3.8]]), line([[2560, -3.8], [2610, -3.8]], width=0.15), dashed([[2470, -7.9], [2560, -7.9]]), line([[2560, -7.9], [2610, -7.9]], width=0.15), dashed([[2446, -11.8], [2560, -11.9]]), line([[2560, -11.9], [2610, -12.0]], width=0.15),
              *[arrow(way, s, o) for s in (2604, 2572) for way, o in (("left", -1.8), ("left straight", -5.8), ("straight right", -9.9), ("right", -14.0))]]
    n = lambda row, lanes, sign: [[s, round(at(row, s) + sign * (0.4 + 1.65 * lanes), 2)] for s in sorted({p[0] for p in row})]
    ways = {i: n(MR, c, -1) for i, c in (("384337534", 2), ("384337538", 2), ("384338130", 2), ("384338125", 4), ("405275984", 5), ("30608729", 2), ("398353624", 3), ("30608913", 2), ("406468216", 3), ("406468223", 2), ("406468221", 3), ("406468225", 2), ("406468217", 3), ("406468222", 2))}
    ways |= {"30603501": [[2378, -7.4], [2480, -7.8]], "181418915": -7.9, "382194764": -7.9}
    ways |= {i: n(ML, c, 1) for i, c in (("398353626", 2), ("398353618", 3), ("398353619", 2), ("384338131", 2), ("398353623", 4), ("181418916", 2), ("398353622", 3), ("406468224", 2), ("406468218", 3), ("398353617", 2), ("406468219", 3), ("406468226", 2))}
    return dict(key="olympic", name="Olympic Boulevard", surface="concrete_road", instead={"way/" + i: v for i, v in ways.items()}, kerbs=dict(left=left, right=right), corner=7.0, islands=islands, paint=paint,
                backs=dict(left=[[s, round(o + 3.4, 2)] for s, o in left if s < 2376] + [[2378, None]], right=[[s, round(o - 3.4, 2)] for s, o in right]))


def lincoln():
    k = MEASURED["kerbs"]["lincoln"]
    left, right = [[44, 20.5], [60, 20.5]] + k["L"][1:-1] + [[708, 9.5], [728, 9.6]], [[44, -5.0]] + k["R"][:-1] + [[708, -9.3], [728, -9.3]]
    paint = [zebra(60.2, 15.0, 1.4, 4.2), bar(64.0, 15.8, 6.0), line([[64, 6.2], [80, 5.9], [100, 5.5], [118, 4.0]], Y), double([[120, 2.8], [135, 1.6], [150, 0.7], [170, 0.0], [200, -1.0], [214, -1.0], [226, 0.2], [240, 1.0], [284, 1.2]]),
             line([[64, 9.0], [80, 8.3], [96, 7.4]], width=0.15), dashed([[96, 7.4], [115, 6.0], [135, 4.2], [160, 3.2], [200, 2.4], [230, 3.8], [284, 4.4]]), dashed([[64, 0.0], [110, -0.9], [150, -3.4], [200, -4.8], [240, -5.0], [284, -4.9]]),
             line([[230, -2.0], [284, -2.0]], width=0.15), arrow("left", 278, -0.4), arrow("left", 236, -0.4), bar(284.6, 1.0, -8.6), line([[242.6, 0.9], [242.6, -8.6]], width=0.3), line([[258, 0.9], [258, -8.6]], width=0.3), words("KEEP", 248, -3.4), words("CLEAR", 252.6, -3.4), words("KEEP", 248, -6.9), words("CLEAR", 252.6, -6.9),
             zebra(287.6, 9.0, -8.6, 4.4), zebra(313.8, 9.0, -8.0, 4.2), beside(292, 310, 12.8, 4.2), beside(292, 310, -12.0, 4.2), bar(317.6, 9.2, 0.0),
             line([[317.6, 2.9], [340, 2.9]], width=0.15), arrow("left", 322, 1.4, -1), dashed([[318, 6.0], [492, 6.0]]), double([[318, -0.2], [345, -0.1], [372, 0.2], [440, 0.6], [462, 2.4], [493, 2.4]]), dashed([[318, -3.4], [440, -3.2], [493, -3.8]]),
             line([[345.8, 9.0], [345.8, 0.2]], width=0.3), line([[361.8, 9.0], [361.8, 0.2]], width=0.3), words("KEEP", 356, 3.2, -1), words("CLEAR", 351, 3.2, -1), words("KEEP", 356, 6.8, -1), words("CLEAR", 351, 6.8, -1),
             line([[462, -0.7], [493, -0.7]], width=0.15), arrow("left", 464, 0.8), arrow("left", 489, 0.8), bar(493.4, 2.6, -8.4), zebra(497, 5.2, -8.4, 4.8), zebra(519.8, 8.8, -8.0, 4.8), beside(501, 518, -11.8, 4.2), beside(502, 517, 12.0, 4.2), bar(523.5, 9.0, -0.4),
             line([[523.5, 2.6], [534, 2.6]], width=0.15), line([[523.5, 5.4], [534, 5.4]], width=0.15), dashed([[534, 5.2], [560, 3.9], [680, 3.8], [704, 4.6]]), arrow("left", 531.6, 1.2, -1), arrow("left", 548.6, 1.0, -1), double([[524, -0.4], [545, -0.2], [562, 0.2], [650, 0.2], [672, -0.2], [684, 1.0], [698, 1.2]]),
             dashed([[524, -3.6], [600, -3.2], [660, -3.4], [698, -4.6]]), line([[682.6, -1.9], [698.4, -1.9]], width=0.15), arrow("left", 683.4, -0.4), bar(699.6, 1.2, -7.4), zebra(703, 4.4, -7.2, 4.6), beside(709, 723, -11.6, 4.0), beside(708, 724, 11.8, 4.4)]
    ways = {"740884640": [[60, 0.0], [100, -0.4], [150, -2.6]], "740884637": [[60, 11.0], [100, 8.6], [130, 6.4], [150, 4.8]], "397487917": [[150, 0.9], [170, 0.5], [208, 0.0]], "384338962": 0.0, "292089118": 0.0, "146119062": 0.2, "508783561": 0.2, "397487927": 0.2, "104358624": 0.3, "397487918": 0.6, "397487919": 0.4, "397487916": 0.3}
    return dict(key="lincoln", name="Lincoln Boulevard", instead={"way/" + i: v for i, v in ways.items()}, kerbs=dict(left=left, right=right), corner=6.0, paint=paint,
                islands=[dict(ring=off(k["ML"], 0.0, 63, 120) + off(k["MR"], 0.0, 63, 120)[::-1])] + verge(k["R"], -1.2, [[140, 152], [178, 200], [320, 340], [440, 485], [540, 552], [575, 610], [625, 690]]) + verge(k["L"], 1.3, [[150, 168], [195, 215], [330, 345], [380, 430], [530, 605], [625, 690]]),
                backs=dict(left=[[s, round(o + 3.4, 2)] for s, o in left], right=[[s, round(o - 3.2, 2)] for s, o in right]))


def santa_monica():
    k = MEASURED["kerbs"]["smb"]
    left, right = [[38, 9.6]] + k["L"][:-1] + [[905, 8.6], [914, 8.8]], [[38, -9.4]] + k["R"][:-1] + [[905, -5.4], [914, -5.6]]
    paint = [zebra(41.0, 8.4, -8.8, 4.4), zebra(65.0, 8.4, -8.6, 4.4), beside(45.5, 61, -11.6, 4.0), beside(47, 60, 12.6, 4.4), bar(70.6, 9.0, -2.0), zebra(165.4, 9.0, -7.0, 4.2), zebra(184.4, 9.4, -7.0, 4.0), beside(168, 182, -9.6, 3.8), beside(167, 182, 12.2, 3.8), bar(162.0, 1.8, -7.0), bar(187.8, 9.6, 0.0),
             zebra(286.6, 9.6, -6.0, 4.0), zebra(306.8, 9.6, -6.0, 4.0), beside(293, 304.5, -8.8, 4.0), beside(288, 303, 13.2, 3.8), bar(283.2, 1.8, -7.0), bar(310.2, 10.0, 0.0), zebra(408.8, 9.6, -5.6, 4.0), zebra(431.6, 7.4, -4.4, 4.0), beside(413, 427, -8.4, 4.0), beside(413, 427, 12.6, 4.0), bar(405.4, 1.8, -6.0), bar(435.0, 8.0, 1.6),
             zebra(529.8, 7.6, -4.2, 4.2), zebra(551.6, 7.6, -4.2, 4.2), beside(534, 548, -8.0, 4.0), beside(534, 548, 11.4, 4.0), bar(526.4, 1.5, -4.4), bar(555.2, 7.8, 1.6), zebra(653.0, 7.6, -4.2, 4.2), zebra(674.0, 7.6, -4.2, 4.2), bar(649.6, 1.5, -4.4), bar(677.4, 7.8, 1.6),
             zebra(773.4, 7.8, -4.4, 4.2), zebra(796.6, 7.8, -4.4, 4.2), beside(778, 793, -8.0, 4.0), beside(778, 793, 11.6, 4.0), bar(770, 1.5, -4.6), bar(800, 8.0, 1.6), zebra(896.8, 8.0, -4.4, 4.2), bar(893.2, 1.5, -4.4)]
    for a, b in ((72, 161), (189, 282), (311, 404)):
        # A lane to turn left at either end, a yellow line on both sides of what lies between.
        paint += [line([[a, 1.9], [a + 24, 1.9]], width=0.15), arrow("left", a + 6, 0.4, -1), arrow("left", a + 20, 0.4, -1), double([[a, -1.1], [a + 30, -1.1], [a + 46, 1.9], [b, 1.9]]), line([[b - 24, -1.1], [b, -1.1]], width=0.15), arrow("left", b - 6, 0.4), arrow("left", b - 20, 0.4),
                  dashed([[a, 5.2], [b, 5.2]]), dashed([[a, -4.3], [b, -4.3]])]
    for a, b in ((436, 525), (556, 648), (678, 769), (801, 892)): paint += [double([[a, 1.6], [b, 1.6]]), dashed([[a, 4.8], [b, 4.8]]), dashed([[a, -1.5], [b, -1.5]])]
    ways = {i: v for i, v in (("406467536", 0.9), ("197409447", 0.9), ("406467528", 0.9), ("406467544", 0.9), ("406467541", 0.9), ("406467551", 0.9), ("406467527", 0.9), ("406467538", 0.9), ("384809717", 0.9), ("406467545", 0.9), ("406467535", 1.2), ("1165372380", 1.6), ("256206048", 1.6), ("384315920", 1.6), ("13426952", 1.6), ("603531511", 1.6))}
    return dict(key="smb", name="Santa Monica Boulevard", instead={"way/" + i: v for i, v in ways.items()}, kerbs=dict(left=left, right=right), corner=5.0, islands=[], paint=paint,
                backs=dict(left=[[s, round(o + 4.4, 2)] for s, o in left], right=[[s, round(o - 4.2, 2)] for s, o in right]))


def ocean_avenue():
    k = MEASURED["kerbs"]["ocean"]
    left, right, IL, IR = [[38, 11.6]] + [p for p in k["L"] if p[0] < 655] + [[658, 10.0], [690, 9.6]], [[38, -11.4]] + [p for p in k["R"] if p[0] < 655] + [[658, -11.0], [690, -11.0]], k["IL"], k["IR"]
    strip = lambda a, b: dict(ring=off(IL, 0.0, a, b) + off(IR, 0.0, a, b)[::-1])
    islands = [strip(66, 246), strip(270, 451), strip(485, 625)] + verge(k["R"], -1.4, [[112, 180], [200, 240], [280, 440], [495, 560], [615, 650]])
    paint = [zebra(41.2, 10.6, -10.4, 4.6), zebra(62.4, 10.6, -10.6, 4.8), zebra(248.6, 10.8, -11.0, 4.6), zebra(268.0, 10.8, -11.0, 4.6), zebra(455.0, 11.6, -10.2, 4.6), zebra(484.0, 11.6, -10.0, 4.6), zebra(664.6, 9.6, -10.0, 4.6), beside(670, 684, 11.4, 4.6), bar(66.6, 4.2, -1.8), bar(245.0, -1.9, -7.6), bar(271.6, 4.0, -1.8), bar(451.6, -1.9, -7.4), bar(487.6, 5.0, 2.2), bar(661.0, 2.2, -6.4)]
    for a, b in ((66.5, 244.5), (272, 451), (487.5, 660)):
        # The cycle track of two ways behind its kerb, and the cycle lane along the houses.
        track = [[s, round((at(left, s) + at(IL, s)) / 2, 2)] for s in range(int(a) + 1, int(b), 12)] + [[b, round((at(left, b) + at(IL, b)) / 2, 2)]]
        paint += [dashed(track, 0.9, 2.7, finish=Y), band_green(track[0][0], b, IL, left), line([[a, -7.7 if a < 480 else -6.5], [b, -7.7 if a < 480 else -6.5]]), line([[a, -9.5 if a < 480 else -8.9], [b, -9.5 if a < 480 else -8.9]]), green([a, -8.6 if a < 480 else -7.7], [b, -8.6 if a < 480 else -7.7], wide=1.6)]
    paint += [line([[67, 1.2], [118, 1.2]], width=0.15), arrow("left", 74, -0.4, -1), arrow("left", 112, -0.4, -1), double([[67, -1.9], [244, -1.9]]), line([[124, 1.2], [214, 1.2]], Y), line([[216, 1.2], [244, 1.2]], width=0.15), arrow("left", 239, -0.4), line([[67, 4.0], [76, 4.1], [244, 4.2]]), dashed([[67, -4.9], [244, -4.9]]),
              line([[272, 1.2], [300, 1.2]], width=0.15), arrow("left", 278, -0.4, -1), arrow("left", 296, -0.4, -1), double([[272, -1.9], [330, -1.9], [350, -0.8], [420, -0.8], [430, 1.0], [451, 1.0]]), line([[424, -1.9], [451, -1.9]], width=0.15), arrow("left", 446, -0.4), line([[284, 4.2], [443, 4.6]]), dashed([[272, -4.9], [451, -4.8]]),
              double([[488, 2.3], [660, 2.3]]), dashed([[490, -0.7], [600, -0.7]]), line([[600, -0.7], [660, -0.7]], width=0.15), line([[488, -3.9], [660, -3.9]], width=0.15), line([[488, 5.0], [640, 4.8]]), *[arrow("left", s, o) for s in (654, 622, 590) for o in (0.8, -2.3)], arrow("straight", 654, -5.2), arrow("straight", 622, -5.2)]
    ways = {"384314827": -1.8, "397524139": -1.8, "168953781": -1.8, "683382937": -1.8, "397470295": -1.6, "676885971": -0.6, "42901367": -0.7}
    return dict(key="ocean_avenue", name="Ocean Avenue", instead={"way/" + i: v for i, v in ways.items()}, kerbs=dict(left=left, right=right), corner=6.0, islands=islands, paint=paint,
                backs=dict(left=[[s, round(o + 2.8, 2)] for s, o in left], right=[[s, round(o - 3.6, 2)] for s, o in right]))


def band_green(a, b, low, high): return dict(finish=G, ring=off(high, -0.35, a, b) + off(low, 0.35, a, b)[::-1])


def incline():
    k = MEASURED["kerbs"]["incline"]
    left, right = [[50, 10.0]] + k["L"][:-1] + [[478, 4.6], [488, 3.0], [522, -10.0]], [[50, -9.4]] + k["R"][:-2] + [[492, -9.2], [505, -11.0], [512, -14.5], [518, -19.0], [522, -24.0]]
    paint = [double([[84, 0.4], [100, 0.0], [440, -0.1], [452, 1.2], [488, 1.8]]), line(off(left, -0.45, 98, 470)), line(off(right, 0.45, 98, 440)), line([[72, 3.6], [98, 3.6]], width=0.15), bar(70, 8.6, 1.0),
             line([[452, -1.9], [488, -1.8]], width=0.15), arrow("left", 484, 0.0), arrow("left", 462, -0.2), arrow("right", 484, -4.4), arrow("right", 462, -4.0), bar(490.0, 1.8, -8.6)]
    ways = {"1290364468": [[66, 0.6], [92, 0.2]], "23008980": [[92, 0.0], [440, -0.1], [466, -0.6]], "1317546300": -1.0, "1290364467": [[473, -1.6], [500, -2.0]]}
    return dict(key="incline", name="California Incline", surface="concrete_road", instead={"way/" + i: v for i, v in ways.items()}, kerbs=dict(left=left, right=right), corner=7.0, islands=[], paint=paint,
                backs=dict(left=[[66, 13.0], [80, 11.0], [96, 9.4], [390, 9.2], [400, 8.0], [440, 6.6], [478, 5.4], [479, None]], right=[[66, -12.0], [92, -7.4], [97, None]]))


def highway():
    k = MEASURED["kerbs"]["pch"]
    left, right = k["L"], [[0, -11.4], [56, -12.0]] + [p for p in k["R"] if 64 < p[0] < 152 or p[0] > 208]
    end = left[-1][0]
    right = [p for p in right if p[0] < end] + [[end, -12.0]]
    wide = dict(dash=3.66, gap=10.97)
    paint = [bar(18.4, 0.9, -10.8), line([[0, 0.9], [18.4, 0.9]], Y, apart=0.1), *[line([[0, o], [18.4, o]], width=0.15) for o in (-2.2, -5.3, -8.4)], dashed([[0, 4.0], [18, 4.0]], **wide), dashed([[0, 7.2], [18, 7.2]], **wide), bar(57.4, 7.4, -2.2), line([[57.4, 1.0], [214, 1.0]], width=0.15), line([[57.4, -2.3], [246, -2.3]], Y, apart=0.1), line([[262, 0.8], [end, 0.7]], Y), dashed([[262, 0.45], [end, 0.4]], finish=Y, dash=3.0, gap=9.0), line([[258, -2.3], [end, -2.5]], Y), dashed([[258, -1.95], [end, -2.15]], finish=Y, dash=3.0, gap=9.0), line([[246, -2.3], [262, 0.4]], Y),
             line([[57.4, -5.4], [76, -5.4]], width=0.15), dashed([[76, -5.4], [end, -5.7]], **wide), dashed([[60, -8.6], [end, -8.8]], **wide), dashed([[60, 4.0], [end, 3.8]], **wide), dashed([[60, 7.2], [end, 6.9]], **wide), line(off(right, 0.6, 66, end)),
             *[arrow("left", s, -0.7, -1) for s in (125, 194, 232)], line([[213, 1.0], [213, 7.2]], width=0.2), line([[219, 1.0], [219, 7.2]], width=0.2), line([[236.6, 1.0], [236.6, 7.2]], width=0.2), line([[219, 1.0], [236.6, 1.0]], width=0.2),
             *[words(t, s, o, -1, tall=3.0, wide=2.2) for t, s in (("KEEP", 231, ), ("CLEAR", 223.5)) for o in (2.6, 5.7)], *[words(t, s, o, tall=3.0, wide=2.2) for t, s in (("SIGNAL", 536), ("AHEAD", 552)) for o in (-4.1, -7.2, -10.2)]]
    ways = {"1033720998": -2.0, "1033720997": [[0, -2.0], [60, -2.2], [240, -2.3]], "1033720996": -2.4, "1033720995": -2.5}
    return dict(key="pch", name="Pacific Coast Highway", instead={"way/" + i: v for i, v in ways.items()}, kerbs=dict(left=left, right=right), corner=8.0, islands=[], paint=paint, backs=dict(left=[[s, round(o + 2.6, 2)] for s, o in left], right=[[0, None], [1, None]]))


if __name__ == "__main__":
    out = HERE / "traced.json"
    was = json.loads(out.read_text())
    new = [dict(one, line=MEASURED["lines"][name]) for name, one in (("olympic", olympic()), ("lincoln", lincoln()), ("smb", santa_monica()), ("ocean", ocean_avenue()), ("incline", incline()), ("pch", highway()))]
    rows = [one for one in was["streets"] if one["key"] not in {n["key"] for n in new}] + new
    out.write_text('{"about": ' + json.dumps(was["about"]) + ', "streets": [\n' + ",\n".join(json.dumps(one, separators=(",", ":")) for one in rows) + "\n]}\n")
    print(", ".join(f"{one['name']}: {len(one['paint'])} marks, {len(one['islands'])} islands" for one in new))
