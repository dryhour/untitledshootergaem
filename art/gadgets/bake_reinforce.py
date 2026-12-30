# as bake.py, with the reinforcement's steel: blender -b reinforce.blend --python bake_reinforce.py -- Color|Normal|Rough|Metal size samples threads outname object...
import os; H=os.path.dirname(os.path.abspath(__file__))+'/'; s=open(H+'bake.py').read()
s=s.replace("kind,size,smp,thr,*sheet=","kind,size,smp,thr,OUT,*sheet=").replace('{sheet[0]+"_" if sheet else ""}','{OUT}_').replace("__file__","H+'bake.py'")
NEW='''    elif N in('Armor','Edge'):   # blue-grey primer over rolled steel: worn on the ribs, rust running down from the bolts
        c,ro,me=paint((.050,.060,.074),(.078,.090,.106),BARE,.95) if N=='Armor' else paint((.034,.038,.045),(.052,.057,.066),BARE,1.)
        rs=K(g.ss(g.noise(P,9,5,.6,(1,1,.12)),.56,.72),g.ss(big,.42,.62)); c=g.mix(c,(.135,.058,.024),K(rs,.50)); c=g.mix(c,(.105,.045,.020),K(crev,g.ss(mid,.45,.6))); ro=g.m('MAXIMUM',ro,K(rs,.8)); me=g.m('MAXIMUM',me,.30)
'''
i=s.index("    elif N=='Steel':"); s=s[:i]+NEW+s[i:]; exec(s)
