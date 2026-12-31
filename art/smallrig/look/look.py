# sh ../../thumbnail/turn.sh look blender -b rig.blend -t 2 -P look.py -- <views> <samples> <WxH> : quick pictures, as the big rig's look.py makes them
import os
H = os.path.dirname(os.path.abspath(__file__)) + '/'; s = open(H + '../../oilrig/look/look.py').read()
def sub(a, b, n=1):
    global s
    assert s.count(a) == n, (s.count(a), a[:80]); s = s.replace(a, b)
sub("kind not in 'PWRC'", "kind not in 'PWQC'"); sub("kind == 'R'", "kind == 'Q'", 2); sub("Matrix.Rotation(t, 3, 'Z')", "Matrix.Rotation(-t, 3, 'X')")
sub('threads = 3', 'threads = 2')
a = s.index('V = dict('); b = s.index('\n', a)
s = s[:a] + '''U = lambda x, y, h: (X(x), h + 1, Z(y))
V = dict(air=((-190, 130, 240), (0, 5, 0)), air2=((230, 110, 220), (0, 5, 0)), north=((160, 100, -260), (0, 5, 0)), top=((0, 330, 40), (0, 0, 0)),
    a=(U(352, 318, 7.6), U(420, 240, 8)), a2=(U(462, 232, 7.6), U(380, 300, 7)), heaven=(U(385, 178, 14.6), U(392, 300, 5)), b=(U(745, 338, 4.6), U(690, 240, 8)), b2=(U(668, 200, 10.6), U(712, 320, 2)), b3=(U(655, 320, 4.6), U(760, 270, 6)),
    mid=(U(580, 362, 4.6), U(530, 270, 6)), mid2=(U(536, 256, 6), U(570, 366, 4)), ct=(U(490, 233, 7.6), U(640, 233, 7)), att=(U(556, 545, 4.6), U(530, 440, 7)), atts=(U(556, 500, 4.6), U(556, 600, 8)), dfn=(U(556, 100, 10.6), U(530, 180, 12)),
    amain=(U(365, 455, 4.6), U(362, 340, 8)), bmain=(U(700, 440, 6), U(760, 390, 8)), door=(U(382, 385, 7.6), U(331, 407, 7)), stairs=(U(318, 416, 7.6), U(318, 330, -10)), pocketa=(U(304, 326, -10.4), U(305, 280, -10)), pocketin=(U(306, 296, -10.4), U(345, 276, -11)), under=(U(352, 280, -10), U(700, 280, -9)), ashort=(U(395, 351, 7.6), U(500, 351, 4)), sea=(U(740, 405, 7.6), U(748, 470, 3)))''' + s[b:]
exec(compile(s, H + 'look.py', 'exec'))
