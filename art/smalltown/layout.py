"""Small Nuked Town (quickplay) as rows in the way art/towers/build.py reads them (layout.json), and as parts for Studio (parts.txt).
Nothing is scaled: crates, walls to shoot through, the catwalk, the patio on B, doorways and both spawns are the big map's own sizes. What is
smaller is the town: B, the market and the defenders' yard stay where they are, the attackers' camp is 85 studs nearer, A 50 studs."""
import json, math, os
H = os.path.dirname(os.path.abspath(__file__)) + '/'
R = []
def add(f, n, x0, x1, z0, z1, y0=1.0, y1=25.0, mat='Conc', kind='PB', ry=0, size=None):
    t = math.radians(ry); c, s = round(math.cos(t), 6) + 0, round(math.sin(t), 6) + 0
    R.append(dict(folder=f, name=n, kind=kind, size=size or [x1 - x0, y1 - y0, z1 - z0], pos=[(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2], rot=[c, 0, s, 0, 1, 0, -s, 0, c], mat=mat))
W = lambda *a, **k: add('Walls', 'Building', *a, **k)
add('Floor', 'Floor', -110, 160, -499, -204, 0, 1)
add('Floor', 'ASite', -90, -46, -396, -352, 1, 1.1, 'Smoo'); add('Floor', 'BSite', 75, 115, -400, -360, 1, 3.4, 'Smoo')
# round the outside
W(-110, -90, -420, -205); W(140, 160, -460, -205); W(-110, -50, -225, -205); W(-50, 50, -215, -205); W(50, 110, -225, -205); W(110, 140, -265, -205)
W(-110, -54, -460, -420); W(-110, -22, -506, -460); W(-82, 160, -518, -497); W(26, 160, -504, -454); W(110, 160, -460, -420)
R.append(dict(folder='Walls', name='Building', kind='PB', size=[71, 24, 10], pos=[85.6, 13, -460.8], rot=[.906308, 0, -.422618, 0, 1, 0, .422618, 0, .906308], mat='Conc'))
# between the attackers' camp and the street across the town
W(-67, -26, -294, -255); W(-9, 32, -276, -264); W(32, 60, -276, -255); W(50, 60, -255, -245); W(60, 80, -265, -245)
# A: the house by A main, the house along the catwalk, the one on the site
W(-90, -49, -330, -314); W(-30, -16, -370, -314)
W(-71, -53, -360, -352); W(-71, -53, -375.2, -360, 1, 25); W(-53, -46, -376, -352)
# mid and B link
W(23, 50, -350, -326); W(23, 50, -306, -296); W(30, 50, -400, -375); W(10, 50, -430, -400)
# between A and the market
W(-42, 10, -430, -420); W(-16, 10, -420, -400); W(-16, -1, -400, -390)
# B, as it is
W(67, 100, -330, -299, 1, 33.238); W(67, 100, -299, -296); W(120, 140, -340, -296); W(67, 75, -385, -349); W(67, 95, -403, -385, 1, 7)
W(50, 80, -430, -420); W(80, 110, -430, -420, 21, 25); W(92.215, 98.005, -430, -420, 1, 21)
# what breaks
C = lambda x, y, z, s=(6, 6, 6): add('Cover', 'FullCover', x - s[0] / 2, x + s[0] / 2, z - s[2] / 2, z + s[2] / 2, y - s[1] / 2, y + s[1] / 2, 'Wood')
HC = lambda x, y, z, s: add('Cover', 'HalfCover', x - s[0] / 2, x + s[0] / 2, z - s[2] / 2, z + s[2] / 2, y - s[1] / 2, y + s[1] / 2)
HC(28.5, 12.6, -316, (3, 23.2, 20)); HC(106.5, 5.1, -401.5, (23, 8.2, 3)); HC(116.5, 5.1, -386, (3, 8.2, 28))
for p in ((105, 6.4, -371), (137, 4, -376), (-49, 4, -379), (-49, 10, -379), (-69, 4, -399), (-69, 10, -399), (-69, 4, -405), (-69, 10, -405), (-87, 4, -311), (-46, 4, -317),
          (26, 4, -353), (26, 10, -353), (26, 4, -359), (2, 4, -301), (2, 10, -301), (8, 4, -301), (8, 10, -301),
          (83, 4, -293), (83, 10, -293), (89, 4, -293), (89, 10, -293), (89, 4, -287), (128, 4, -268), (134, 4, -268), (134, 10, -268), (-63, 4, -297), (-57, 4, -297)): C(*p)
C(14, 2.5, -301, (6, 3, 6)); C(2, 4, -324); C(2, 2.5, -318, (6, 3, 6))      # (the last two: a way up to the catwalk)
# the catwalk
add('Ramps', 'Catwalk', -16, -1, -390, -318, 1, 9, 'Diam'); add('Ramps', 'Catwalk', -30, -16, -390, -370, 1, 9, 'Diam')
add('Ramps', 'Ramp', -30, -16, -404, -390, 1, 9, 'Diam', 'PW')
R.append(dict(folder='Ramps', name='Ramp', kind='PW', size=[30, 2.4, 10], pos=[90, 2.2, -355], rot=[-1, 0, 0, 0, 1, 0, 0, 0, -1], mat='Conc'))
add('Spawns', 'AttackerSpawn', -7, 7, -239, -225, 1, 1.2, 'Smoo'); add('Spawns', 'DefenderSpawn', -4, 10, -482, -468, 1, 1.2, 'Smoo', ry=180)
# The catwalk's end is closed: the attackers' camp can't see along it. The town is built without this wall and it is built by itself (build.py),
# so that the other houses stay as they look (their styles go by how many there are).
W(-16, -1, -318, -314); END = R[-1]
if __name__ == '__main__':
    json.dump([r for r in R if r is not END], open(H + 'layout.json', 'w'))
    END2 = dict(END, size=[14.95, 24, 4], pos=[-8.475, 13, -316])      # (a hair off the house next to it, or they would be one)
    json.dump([r if r is not END else END2 for r in R], open(H + 'layout_wall.json', 'w'))
    yaw = lambda r: round(math.degrees(math.atan2(r['rot'][2], r['rot'][0])), 3)
    open(H + 'parts.txt', 'w').write(';'.join('%s %s %s %s %s %g' % (r['folder'], r['name'], r['kind'], ' '.join('%g' % round(v, 4) for v in r['pos']), ' '.join('%g' % round(v, 4) for v in r['size']), yaw(r)) for r in R)); print(len(R), 'parts')
