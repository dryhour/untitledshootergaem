let S=7;const R=()=>(S=(S*16807)%2147483647)/2147483647,r1=n=>+n.toFixed(1),lp=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t],mir=P=>P.map(p=>[-p[0],p[1]]).reverse(),sh=(P,dx,dy)=>P.map(p=>[p[0]+dx,p[1]+dy]);
let defs='',gid=0,pre='g',o='';
const rgb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)),col=(pal,v)=>{v=Math.max(0,Math.min(.999,v))*(pal.length-1);const i=v|0,f=v-i,a=rgb(pal[i]),b=rgb(pal[i+1]);return'#'+a.map((x,k)=>Math.round(x+(b[k]-x)*f).toString(16).padStart(2,'0')).join('')};
const pt=P=>P.map(p=>r1(p[0])+' '+r1(p[1])).join('L'),pa=(P,f,x='')=>{o+=`<path d="M${pt(P)}Z" fill="${f}" ${x}/>`};
const lg=(a,b,c,d)=>{const i=pre+gid++;defs+=`<linearGradient id="${i}" gradientUnits="userSpaceOnUse" x1="${r1(a[0])}" y1="${r1(a[1])}" x2="${r1(b[0])}" y2="${r1(b[1])}"><stop stop-color="${c}"/><stop offset="1" stop-color="${d}"/></linearGradient>`;return`url(#${i})`};
const rg=(x,y,r,st)=>{const i=pre+gid++;defs+=`<radialGradient id="${i}" gradientUnits="userSpaceOnUse" cx="${x}" cy="${y}" r="${r}">${st.map(s=>`<stop offset="${s[0]}" stop-color="${s[1]}" stop-opacity="${s[2]}"/>`).join('')}</radialGradient>`;return`url(#${i})`};
const cen=P=>P.reduce((a,p)=>[a[0]+p[0]/P.length,a[1]+p[1]/P.length],[0,0]);
const lit=(a,b,c)=>{let n=[b[1]-a[1],a[0]-b[0]];const m=lp(a,b,.5),l=Math.hypot(...n)||1;if(n[0]*(m[0]-c[0])+n[1]*(m[1]-c[1])<0)n=[-n[0],-n[1]];return(-.42*n[0]-.9*n[1])/l};
const G=(n,f)=>{o+=`<g id="${n}">`;f();o+='</g>'};
const wear=(q,pal,k)=>{const at=(u,v)=>lp(lp(q[0],q[1],u),lp(q[3],q[2],u),v),len=Math.hypot(q[1][0]-q[0][0],q[1][1]-q[0][1]);for(let i=0;i<len/k;i++){const u=.04+R()*.84,w=(8+R()*16)/len,v=R()<.6?0:.3+R()*.5,h=.1+R()*.14;pa([at(u,v),at(Math.min(1,u+w),v),at(Math.min(1,u+w*(.4+R()*.5)),v+h),at(Math.max(0,u-w*.2),v+h*.8)],R()<.5?pal[0]:pal[4],`opacity="${r1(.12+R()*.2)}"`)}if(len>34){const u=.2+R()*.6;o+=`<path d="M${pt([at(u,0),at(u+.02,.45),at(u-.02,.7),at(u+.03,1)])}" stroke="${pal[0]}" stroke-opacity=".55" stroke-width=".9" fill="none"/>`}};
// band between two point lists
const band=(O,I,pal,closed,k=9)=>{const n=O.length,A=O.map((p,i)=>lp(p,I[i],.24)),B=O.map((p,i)=>lp(p,I[i],.8)),m=closed?n:n-1;
if(closed){o+=`<path d="M${pt(O)}ZM${pt([...I].reverse())}Z" fill="${pal[0]}" stroke="#050506" stroke-width="3" stroke-linejoin="miter" stroke-miterlimit="8"/>`}else pa([...O,...[...I].reverse()],pal[0],'stroke="#050506" stroke-width="3" stroke-miterlimit="8"');
for(let i=0;i<m;i++){const j=(i+1)%n,c=lp(I[i],I[j],.5),l=lit(O[i],O[j],c);
pa([O[i],O[j],A[j],A[i]],lg(O[i],O[j],col(pal,.68+.4*l),col(pal,.54+.4*l)));
pa([A[i],A[j],B[j],B[i]],lg(A[i],A[j],col(pal,.56+.16*l),col(pal,.42+.16*l)));
wear([A[i],A[j],B[j],B[i]],pal,k);
pa([B[i],B[j],I[j],I[i]],col(pal,.32-.3*l));
o+=`<path d="M${pt([A[i],A[j]])}" stroke="${col(pal,.95)}" stroke-opacity="${r1(.35+.35*l)}" stroke-width="1" fill="none"/>`}
if(!closed)for(const e of[0,n-1])o+=`<path d="M${pt([O[e],I[e]])}" stroke="${pal[4]}" stroke-opacity=".6" stroke-width="1.4"/>`};
// faceted solid: every edge rises to the nearest spine point
const gem=(P,sp,pal)=>{const c=cen(P),N=p=>sp.reduce((a,s)=>Math.hypot(s[0]-p[0],s[1]-p[1])<Math.hypot(a[0]-p[0],a[1]-p[1])?s:a);pa(P,pal[1],'stroke="#050506" stroke-width="3" stroke-miterlimit="8"');P.forEach((p,i)=>{const q=P[(i+1)%P.length],l=lit(p,q,c),a=N(p),b=N(q);pa(a===b?[p,q,a]:[p,q,b,a],lg(lp(p,q,.5),lp(a,b,.5),col(pal,.6+.42*l),col(pal,.46+.34*l)))});if(sp.length>1)o+=`<path d="M${pt(sp)}" stroke="${pal[4]}" stroke-opacity=".55" stroke-width="1" fill="none"/>`};
const blade=(a,b,w,pal,w2=w*.8,f=.34)=>{const d=[b[0]-a[0],b[1]-a[1]],l=Math.hypot(...d),n=[d[1]/l,-d[0]/l],u=lp(a,b,f),v=lp(a,b,f*.45);return[[a,[u[0]+n[0]*w,u[1]+n[1]*w],b,[v[0]-n[0]*w2,v[1]-n[1]*w2]],[lp(a,b,.14),lp(a,b,.7)]]};
const both=(g,pal)=>{gem(g[0],g[1],pal);gem(mir(g[0]),mir(g[1]),pal)};
const dia=(w,h,t,y=0,e=0,f=0)=>{const k=Math.hypot(w,h),a=w-t*k/h,b=h-t*k/w;return[[[0,y-h-e],[w,y],[0,y+h+f],[-w,y]],[[0,y-b],[a,y],[0,y+b],[-a,y]]]};
const top=(d,s)=>d.map(([T,r,B,l])=>[lp(l,B,s),l,T,r,lp(r,B,s)]),bot=(d,s,dy=0)=>d.map(([T,r,B,l])=>sh([lp(r,B,s),B,lp(l,B,s)],0,dy));
const duo=(O,I,pal)=>band([...O,...mir(O).slice(1)],[...I,...mir(I).slice(1)],pal);
const chev=(a,y,b,t,e=0)=>[[[a,y+t],[0,y+b+t+e],[-a,y+t]],[[a,y],[0,y+b],[-a,y]]];
const plate=(d,c,g,y=0)=>{const P=d[1].map(p=>[p[0]*1.06,(p[1]-y)*1.06+y]),h=P[2][1]-y;pa(P,c);pa(P,rg(0,y,h,[[0,g,.55],[.5,g,.16],[1,g,0]]));for(const s of[[1,1],[-1,1],[1,-1],[-1,-1]])pa([[0,y],[s[0]*P[1][0]*.62,y+s[1]*h*.3],[s[0]*P[1][0]*.42,y+s[1]*h*.52]],g,'opacity=".07"')};
const star=(y,w,h,pal,g,k=.2)=>{const n=w*k+2,T=[[0,y-h],[w,y],[0,y+h],[-w,y]],Q=[[n,y-n*1.15],[n,y+n*1.15],[-n,y+n*1.15],[-n,y-n*1.15]];const c=[0,y];pa([T[0],Q[0],T[1],Q[1],T[2],Q[2],T[3],Q[3]],pal[0],'stroke="#050506" stroke-opacity=".75" stroke-width="4" stroke-miterlimit="8"');T.forEach((t,i)=>{for(const q of[Q[(i+3)%4],Q[i]]){const l=lit(t,q,c);pa([c,t,q],lg(c,t,col(pal,.8+.3*l),col(pal,.5+.42*l)))}});
o+=`<circle cx="0" cy="${y}" r="${r1(w*.62)}" fill="${rg(0,y,w*.62,[[0,'#ffffff',1],[.18,g,.85],[.5,g,.25],[1,g,0]])}"/><path d="M${r1(-w*.75)} ${y}L0 ${y-1.1}L${r1(w*.75)} ${y}L0 ${y+1.1}ZM0 ${r1(y-h*.75)}L1.1 ${y}L0 ${r1(y+h*.75)}L-1.1 ${y}Z" fill="#fff" fill-opacity=".8"/>`};
const halo=(y,r,g,a=.3)=>{o+=`<circle id="Glow" cx="0" cy="${y}" r="${r}" fill="${rg(0,y,r,[[0,g,a],[.55,g,a*.35],[1,g,0]])}"/>`};
const draw=(id,f)=>{defs='';o='';gid=0;pre=id;S=id.charCodeAt(0)*977+id.length*31;f();return`<svg xmlns="http://www.w3.org/2000/svg" width="240" height="320" viewBox="-120 -160 240 320" fill="none"><defs>${defs}</defs>${o}</svg>`};
const P={copper:['#2a130c','#6b3420','#a55a3a','#d98d66','#ffd2b0'],bronze:['#2d1206','#7a3a17','#bd6a35','#ec9f64','#ffdcb4'],silver:['#1d1f22','#565a5f','#92979c','#cdd1d5','#ffffff'],gold:['#3a2204','#8a5a0c','#cf9420','#f7ca52','#fff3bd'],plat:['#0c2527','#2f6266','#5c999c','#9dd2d1','#e8ffff'],dia:['#0a1534','#27417f','#4a6db8','#8fb1ee','#eef6ff'],vio:['#1f0a35','#51237c','#8443b4','#b97fdc','#f3ddff'],lil:['#332144','#7a5a94','#b795cc','#e2cbee','#ffffff'],red:['#2e0506','#7e1212','#c92420','#f4604c','#ffd0bd'],steel:['#0f1012','#36393d','#666b70','#a6abb0','#f1f4f6'],white:['#343437','#85868a','#c6c7c9','#f0f0ee','#ffffff']};
const P2=P;P.gun=['#150f1d','#3d304c','#6f5d85','#b09ec5','#f6eeff'];
const fill=(y,c,b)=>pa([[0,y-84],[71,y],[84,y+17],[0,y+b],[-84,y+17],[-71,y]],c);
// rank lines under the crest: tip = crest's bottom tip, s = its slope
const lines=(n,tip,s,A,pal,h=20,g=5)=>{for(let i=n-1;i>=0;i--){const a=A[i],y=tip+g+i*(h+g+2);G('Bottom '+(i+2),()=>duo([[a,y-s*a+h],[0,y+h+2]],[[a,y-s*a],[0,y]],pal))}};
const axis=(a,b)=>{const dx=b[0]-a[0],dy=b[1]-a[1],L=Math.hypot(dx,dy),u=[dx/L,dy/L],v=[-u[1],u[0]];return[(t,k)=>[a[0]+u[0]*t+v[0]*k,a[1]+u[1]*t+v[1]*k],L]};
const rifle=(m,pal)=>{const X=Q=>m>0?Q:mir(Q),[at,L]=axis([-104,86],[108,-140]),g=(Q,S)=>gem(X(Q.map(q=>at(...q))),X(S.map(q=>at(...q))),pal);
g([[L-70,-5],[L-16,-5],[L-16,5],[L-70,5]],[[L-66,0],[L-20,0]]);
g([[L-30,-7],[L-4,-7],[L+2,-4],[L+2,4],[L-4,7],[L-30,7]],[[L-26,0],[L-4,0]]);for(const t of[L-23,L-14])pa(X([at(t,-7),at(t+4,-7),at(t+4,7),at(t,7)]),'#08080a','opacity=".7"');
g([[L-64,-6],[L-58,-21],[L-50,-21],[L-46,-6]],[[L-54,-12]]);
g([[L-150,-15],[L-70,-13],[L-63,-8],[L-63,9],[L-70,14],[L-150,16]],[[L-144,0],[L-68,0]]);
for(let t=L-116;t<L-76;t+=12)pa(X([at(t,-5),at(t+7,-5),at(t+7,5),at(t,5)]),'#08080a','opacity=".7"');
g([[-6,-10],[0,-13],[34,-11],[80,-7],[80,9],[44,12],[4,27],[-6,24]],[[4,4],[70,1]])};
const round=(c,deg,L,w)=>{const r=deg*Math.PI/180,q=(x,y)=>[c[0]+x*Math.cos(r)+y*Math.sin(r),c[1]+x*Math.sin(r)-y*Math.cos(r)];const f=X=>{gem(X([q(-w*.62,L*.6),q(-w*.6,L*.74),q(-w*.34,L*.9),q(0,L),q(w*.34,L*.9),q(w*.6,L*.74),q(w*.62,L*.6)]),X([q(0,L*.62),q(0,L*.86)]),P.red);gem(X([q(-w,0),q(-w,L*.5),q(-w*.66,L*.62),q(w*.66,L*.62),q(w,L*.5),q(w,0)]),X([q(0,4),q(0,L*.54)]),P.steel)};f(Q=>Q);f(mir)};
const E={
copper(n){halo(0,110,'#ff9a5e',.2);const d=dia(88,104,17);G('Plate',()=>plate(d,'#1d100b','#c26a3c'));G('Frame',()=>band(...top(d,.17),P.copper));G('Bottom 1',()=>band(...bot(d,.17,6),P.copper));lines(n,110,1.18,[64,48],P.copper);G('Star',()=>star(-1,44,68,P.copper,'#ffc08a'))},
bronze(n){halo(0,115,'#ff9a4e',.22);const d=dia(88,104,17);G('Plate',()=>plate(d,'#1f1008','#d0722f'));G('Side points',()=>both([[[107,-48],[99,4],[84,2],[68,-20]],[[93,-14]]],P.bronze));G('Frame',()=>band(...top(d,.14),P.bronze));G('Bottom 1',()=>band(...bot(d,.14,5),P.bronze));lines(n,109,1.18,[64,48],P.bronze);G('Star',()=>star(-1,45,68,P.bronze,'#ffc37e'))},
silver(n){halo(0,118,'#dfe8f2',.18);const y=-16,d=dia(86,100,16,y,6);G('Plate',()=>{fill(y,'#141517',104);plate(d,'#141517','#8d949b',y)});G('Frame',()=>band(...top(d,.1),P.silver));G('Bottom 1',()=>band(...chev(92,y+8,96,23,3),P.silver));lines(n,114,1.08,[72,53],P.silver);G('Star',()=>star(-6,46,76,P.silver,'#ffffff'))},
gold(n){halo(0,125,'#ffc23c',.28);const y=-16,d=dia(84,100,16,y,16);G('Plate',()=>{fill(y,'#191408',104);plate(d,'#191408','#c08a1c',y)});G('Frame',()=>band(...top(d,.08),P.gold));G('Bottom 1',()=>band(...chev(98,y+2,102,25,4,10),P.gold));lines(n,117,1.08,[76,56],P.gold);G('Star',()=>star(-7,47,78,P.gold,'#ffe79a'))},
plat(n){halo(0,125,'#6fe3e0',.26);const y=-14,d=dia(84,100,16,y,6);G('Back plates',()=>{const O=[[99,y-32],[34,y-90]],I=[[84,y-6],[24,y-70]];band(O,I,P.plat);band(mir(O),mir(I),P.plat)});G('Plate',()=>{fill(y,'#0c1a1b',104);plate(d,'#0c1a1b','#3f8f92',y)});G('Frame',()=>band(...top(d,.08),P.plat));G('Bottom 1',()=>band(...chev(100,y+1,103,26,5,8),P.plat));lines(n,121,1.08,[78,58],P.plat);G('Star',()=>star(-5,47,76,P.plat,'#c9ffff'))},
diamond(n){halo(0,135,'#4d8dff',.34);const d=dia(98,112,17,0,26,22);d[0][1][0]+=10;d[0][3][0]-=10;G('Back fins',()=>both([[[94,-92],[95,-34],[76,-30],[58,-62]],[[80,-52]]],P.dia));G('Lower blades',()=>both(blade([34,114],[108,26],19,P.dia),P.dia));G('Plate',()=>plate(d,'#0a1226','#2f66d8'));lines(n,134,1.24,[58,43],P.dia);G('Frame and bottom 1',()=>band(...d,P.dia,1));G('Star',()=>star(0,50,74,P.dia,'#9fd0ff'))},
vanguard(n){halo(0,130,'#a24be0',.34);const y=-14,d=dia(82,98,17,y,4);G('Rifle left',()=>rifle(-1,P.gun));G('Rifle right',()=>rifle(1,P.gun));G('Plate',()=>{fill(y,'#150a20',104);plate(d,'#150a20','#8a35c8',y)});G('Frame',()=>band(...top(d,.08),P.vio));G('Bottom 1',()=>band(...chev(97,y+2,102,26,5,10),P.lil));lines(n,121,1.1,[76,56],P.lil);G('Star',()=>star(-5,45,74,P.lil,'#d9a0ff'))},
special(n){halo(0,130,'#ff2a1e',.34);const y=-14,d=dia(82,98,17,y,4);G('Rounds',()=>{round([62,-14],44,94,13);round([42,-40],20,98,13)});G('Plate',()=>{fill(y,'#1a0606',104);plate(d,'#1a0606','#ff2a1e',y)});G('Frame',()=>band(...top(d,.08),P.red));G('Bottom 1',()=>band(...chev(97,y+2,102,26,5,10),P.red));lines(n,121,1.1,[76,56],P.red);
G('Knife',()=>{const e=[[0,-159],[8,-140],[14,-116],[16,-88],[16,-62]];for(let t=-62;t<-26;t+=9)e.push([11,t+3],[16,t+9]);e.push([13,-20],[13,-12]);gem([...e,...mir(e).slice(0,-1)],[[0,-136],[0,-100],[0,-60],[0,-20]],P.steel);pa([[0,-112],[4,-100],[4,-24],[-4,-24],[-4,-100]],'#0b0c0e','opacity=".6"');
gem([[-10,2],[10,2],[11,58],[-11,58]],[[0,8],[0,52]],P.steel);for(let t=12;t<54;t+=9)pa([[-10.5,t],[10.5,t],[10.5,t+4],[-10.5,t+4]],'#08080a','opacity=".72"');
gem([[-12,56],[12,56],[14,66],[0,80],[-14,66]],[[0,66]],P.steel);gem([[-31,-15],[31,-15],[34,-10],[34,-1],[30,4],[-30,4],[-34,-1],[-34,-10]],[[-26,-6],[26,-6]],P.steel)});
G('Core',()=>{gem([[0,-27],[13,-6],[0,15],[-13,-6]],[[0,-6]],P.red);o+=`<circle cx="0" cy="-6" r="24" fill="${rg(0,-6,24,[[0,'#ffe0d6',.95],[.2,'#ff6a55',.6],[1,'#ff2a1e',0]])}"/>`})},
elite(){halo(0,130,'#ffffff',.2);const y=-18,d=dia(84,98,16,y);G('Wings',()=>{both([[[40,70],[56,20],[118,-50],[109,2],[74,42]],[[60,38],[92,-6]]],P.white);both([[[26,82],[50,42],[115,-10],[102,36],[60,64]],[[50,58],[86,22]]],P.white)});G('Side points',()=>both([[[99,y-74],[92,y+6],[76,y+2],[58,y-26]],[[84,y-22]]],P.white));G('Plate',()=>plate(d,'#131314','#8c7440',y));G('Bottom 1',()=>duo([[100,24],[78,68],[0,132]],[[93,24],[52,49],[0,84]],P.white));G('Frame',()=>band(...d,P.white,1));G('Top spike',()=>gem([[0,-159],[17,y-88],[0,y-70],[-17,y-88]],[[0,y-96]],P.white));G('Star',()=>star(y,42,63,P.gold,'#ffe3a0'))}
};
// each arm: list of [distance out, half width], ending in a point at L
const spike=(y,Ls,prof,pal,w=6)=>{const rot=(p,k)=>k==0?p:k==1?[-p[1],p[0]]:k==2?[-p[0],-p[1]]:[p[1],-p[0]],mv=(Q,k)=>Q.map(p=>rot(p,k)).map(p=>[p[0],p[1]+y]);
const arm=L=>{const l=prof.map(([t,h])=>[-h,-t*L]);return[[0,0],...l,[0,-L],...l.map(p=>[-p[0],p[1]]).reverse()]};
Ls.forEach((L,k)=>pa(mv(arm(L),k),'#050506',`stroke="#050506" stroke-width="${w}" stroke-miterlimit="5"`));Ls.forEach((L,k)=>{const l=prof.map(([t,h])=>[0,-t*L]);gem(mv(arm(L),k),mv([[0,-2],...l,[0,-L+8]],k),pal)})};
const SO=(cr,core=1)=>{halo(0,130,'#ff2a1e',.36);const y=-20,d=dia(84,98,18,y);G('Blades',()=>{both([[[40,y-56],[104,y-116],[98,y-54],[66,y-26]],[[78,y-64]]],P.steel);both([[[64,y+28],[112,y+22],[96,y+62],[54,y+80]],[[80,y+48]]],P.steel)});G('Plate',()=>plate(d,'#1a0606','#ff2a1e',y));G('Bottom',()=>duo([[92,42],[68,76],[0,140]],[[85,39],[46,54],[0,88]],P.red));G('Frame',()=>band(...d,P.red,1));G('Cross',()=>cr(y));G('Core',()=>{gem([[0,y-25*core],[19*core,y],[0,y+25*core],[-19*core,y]],[[0,y]],P.red);o+=`<circle cx="0" cy="${y}" r="30" fill="${rg(0,y,30,[[0,'#ffe0d6',.8],[.25,'#ff6a55',.45],[1,'#ff2a1e',0]])}"/>`})};
const LL=[136,118,122,118];

const core=(y,k)=>G('Core',()=>{gem([[0,y-25*k],[19*k,y],[0,y+25*k],[-19*k,y]],[[0,y]],P.red);o+=`<circle cx="0" cy="${y}" r="${30*k}" fill="${rg(0,y,30*k,[[0,'#ffe0d6',.8],[.25,'#ff6a55',.45],[1,'#ff2a1e',0]])}"/>`});
const EL=(wp,wings,mid,spikeTop=1,bp=P.red)=>{halo(0,130,'#ff2a1e',.34);const y=-18,d=dia(84,98,16,y);G('Wings',()=>wings.forEach(w=>both(w,wp)));G('Plate',()=>plate(d,'#1a0606','#ff2a1e',y));G('Bottom',()=>duo([[100,24],[78,68],[0,132]],[[93,24],[52,49],[0,84]],bp));G('Frame',()=>band(...d,P.red,1));if(spikeTop)G('Top spike',()=>gem([[0,-159],[17,y-88],[0,y-70],[-17,y-88]],[[0,y-96]],wp));mid(y)};
const W1=[[[50,-56],[116,-108],[108,-30],[78,-2]],[[84,-54]]],W2=[[[36,72],[60,24],[118,-32],[106,24],[70,58]],[[60,46],[92,2]]],W3=[[[62,-2],[118,-70],[108,8],[60,64]],[[84,2]]];
const cr=(L,p=P.silver)=>y=>{G('Cross',()=>spike(y,L,[[.12,9],[.42,14]],p));core(y,.8)};
const big=y=>{G('Cross',()=>spike(y,[134,112,122,112],[[.12,11],[.42,17]],P.silver));core(y,1)};
const Wh=[[[44,-62],[112,-128],[106,-54],[74,-26]],[[82,-72]]],Wl=[[[60,0],[116,0],[104,44],[58,68]],[[82,24]]];
const halves=(n,w,h,t,y,pal,bg,gl,back,front)=>{const d=dia(w,h,t,y),b=d[1][2][1]-y,a=d[1][1][0],g=2.6,H=m=>[[[w*(1-g/h),y+m*g],[0,y+m*h],[-w*(1-g/h),y+m*g]],[[a*(1-g/b),y+m*g],[0,y+m*b],[-a*(1-g/b),y+m*g]]];if(back)back();G('Plate',()=>{pa(d[0],'#08080a');plate(d,bg,gl,y)});G('Top half',()=>{const q=H(-1);band(q[0].reverse(),q[1].reverse(),pal)});G('Bottom 1',()=>band(...H(1),pal));lines(n===1?1:0,y+h,h/w,[w*.75,w*.56],pal);if(front)front()};

// one outline round the whole badge: take every part's shape, drop the part's own stroke, and put one fat black copy behind
let SEAM=0,OUT_W=6;
const outline=t=>{const D=[];t=t.replace(/<path d="([^"]*)"([^>]*?) stroke="#050506"([^>]*?)\/>/g,(m,d,a,r)=>{D.push(d.split('ZM')[0].replace(/Z?$/,'Z'));return`<path d="${d}"${a}${SEAM?` stroke="#050506" stroke-width="${SEAM}" stroke-linejoin="round"`:''}/>`});const L=`<g id="Outline"><path d="${D.join('')}" fill="#050506" stroke="#050506" stroke-width="${OUT_W*2}" stroke-linejoin="round"/></g>`;return t.replace(/(<circle id="Glow"[^>]*\/>)/,(m)=>m+L)};
const mv=(g,x,y)=>g.map(Q=>Q.map(p=>[p[0]+x,p[1]+y]));
const wings=(list,k,pal)=>G('Wings',()=>list.slice(0,k).map((w,i)=>[w,i]).sort((a,b)=>b[0].z-a[0].z).forEach(([w])=>both(w.g,pal)));
const w=(z,g)=>({z,g});
const BW=[[[107,-48],[99,4],[84,2],[64,-20]],[[92,-14]]],CW=[[[104,-36],[98,4],[84,2],[68,-18]],[[90,-12]]];
// wings per rank: a list for 3, 2 and 1 (each wing: z = higher is further back, g = shape)
const FIN={
copper:[[],[w(0,[[[100,-34],[95,2],[82,0],[70,-18]],[[88,-12]]])],[w(0,[[[112,-58],[102,4],[84,2],[58,-28]],[[90,-18]]])]],
bronze:[[w(0,[[[104,-40],[97,4],[84,2],[68,-18]],[[90,-12]]])],[w(0,[[[116,-64],[104,4],[84,2],[56,-30]],[[92,-20]]])],[w(0,[[[116,-52],[104,4],[84,2],[62,-24]],[[92,-16]]]),w(1,[[[100,-104],[98,-40],[70,-20],[40,-52]],[[76,-54]]])]],
silver:[[w(0,[[[112,-76],[106,-34],[82,-14],[58,-48]],[[82,-42]]])],[w(0,[[[118,-50],[110,-2],[88,8],[72,-28]],[[96,-16]]]),w(1,[[[110,-96],[104,-50],[80,-22],[50,-58]],[[80,-54]]])],[w(0,[[[126,-58],[114,0],[88,10],[70,-28]],[[98,-18]]]),w(1,[[[116,-122],[108,-58],[80,-24],[42,-68]],[[80,-66]]])]],
gold:[[w(0,[[[118,-46],[110,0],[88,8],[74,-26]],[[96,-16]]]),w(1,[[[110,-90],[106,-46],[82,-18],[56,-52]],[[82,-50]]])],[w(0,[[[126,-52],[116,0],[90,8],[74,-28]],[[100,-16]]]),w(1,[[[120,-112],[112,-52],[82,-18],[50,-60]],[[84,-60]]])],[w(0,[[[130,-66],[118,2],[90,10],[70,-32]],[[100,-20]]]),w(1,[[[118,-142],[112,-64],[80,-22],[38,-76]],[[82,-76]]])]],
diamond:[0,1,2].map(n=>[w(1,[[[94,-92],[95,-34],[76,-30],[58,-62]],[[80,-52]]]),w(2,[[[66,-134],[74,-78],[54,-56],[32,-92]],[[56,-88]]]),w(0,[[[124,-58],[122,-6],[104,2],[84,-28]],[[104,-24]]])].slice(0,n+1))};
const wset=(L,pal)=>L.length&&G('Wings',()=>[...L].sort((a,b)=>b.z-a.z).forEach(x=>both(x.g,pal)));
// A: swept shards  B: long blades fanned out  C: broad cut plates
const PV={A:[w(0,[[[128,-62],[106,-14],[86,-10],[58,-46]],[[92,-32]]]),w(1,[[[116,-108],[100,-52],[74,-34],[38,-78]],[[78,-64]]]),w(2,[[[84,-146],[80,-88],[52,-60],[20,-100]],[[54,-94]]])],
B:[w(0,[[[132,-50],[104,-14],[84,-12],[70,-34]],[[96,-28]]]),w(1,[[[126,-96],[92,-32],[70,-34],[52,-60]],[[82,-54]]]),w(2,[[[100,-138],[70,-56],[48,-62],[32,-88]],[[60,-82]]])],
C:[w(0,[[[122,-54],[116,-16],[96,-4],[50,-60],[62,-84]],[[92,-44]]]),w(1,[[[122,-96],[112,-44],[60,-60],[30,-92],[62,-122]],[[80,-84]]]),w(2,[[[96,-140],[96,-88],[50,-70],[14,-112]],[[62,-104]]])]};
const PL=[[PV.A[0]],[PV.A[0],PV.A[1]],[w(0,[[[132,-74],[108,-10],[84,-8],[54,-52]],[[92,-34]]]),w(1,[[[114,-142],[96,-62],[68,-40],[24,-94]],[[72,-80]]])]];
for(const k of['copper','bronze','silver','gold','diamond'])FIN[k][0]=[];PL[0]=[];
// the 2s have one wing per side, Copper 2 none
FIN.copper[1]=[];
FIN.silver[1]=[w(0,[[[120,-86],[110,-22],[84,-6],[54,-52]],[[88,-40]]])];
FIN.gold[1]=[w(0,[[[124,-104],[114,-26],[86,-6],[50,-60]],[[88,-46]]])];
PL[1]=[w(0,[[[129,-88],[108,-18],[84,-8],[46,-62]],[[90,-42]]])];
FIN.diamond[1]=[w(0,[[[120,-108],[114,-34],[90,-14],[50,-70]],[[88,-56]]])];
 // the 3s are plain
let PK=process.env.PK||'A';
const F={
copper(n){halo(0,110,'#ff9a5e',.2);halves(n,88,104,18,0,P.copper,'#1d100b','#c26a3c',()=>wset(FIN.copper[n],P.copper),()=>G('Star',()=>star(0,44,68,P.copper,'#ffc08a')))},
bronze(n){halo(0,115,'#ff9a4e',.22);halves(n,88,104,18,0,P.bronze,'#1f1008','#d0722f',()=>wset(FIN.bronze[n],P.bronze),()=>G('Star',()=>star(0,45,68,P.bronze,'#ffc37e')))},
silver(n){halo(0,118,'#dfe8f2',.18);halves(n,95,113,19,-7,P.silver,'#141517','#8d949b',()=>wset(FIN.silver[n],P.silver),()=>{G('Top point',()=>gem([[0,-140],[11,-119],[0,-98],[-11,-119]],[[0,-119]],P.silver));G('Star',()=>star(-7,45,72,P.silver,'#ffffff'))})},
gold(n){halo(0,125,'#ffc23c',.28);halves(n,98,118,20,-9,P.gold,'#191408','#c08a1c',()=>wset(FIN.gold[n],P.gold),()=>{G('Top point',()=>gem([[0,-157],[14,-127],[0,-101],[-14,-127]],[[0,-127]],P.gold));G('Star',()=>star(-9,46,75,P.gold,'#ffe79a'))})},
plat(n){halo(0,125,'#6fe3e0',.26);const y=-3,pl=(O,I)=>{band(O,I,P.plat);band(mir(O),mir(I),P.plat)};halves(n,98,117,20,y,P.plat,'#0c1a1b','#3f8f92',()=>wset(PL[n],P.plat),()=>G('Star',()=>star(y,47,75,P.plat,'#c9ffff')))},
diamond(n){halo(0,135,'#4d8dff',.34);const d=dia(98,112,17,0,26,22);d[0][1][0]+=10;d[0][3][0]-=10;wset(FIN.diamond[n],P.dia);if(n>1)G('Lower blades',()=>both(blade([34,114],[108,26],19,P.dia),P.dia));G('Plate',()=>plate(d,'#0a1226','#2f66d8'));lines(n===1?1:0,134,1.24,[58,43],P.dia);G('Frame and bottom 1',()=>band(...d,P.dia,1));G('Star',()=>star(0,50,74,P.dia,'#9fd0ff'))},
vanguard(){halo(0,130,'#a24be0',.34);const y=-14,d=dia(80,98,17,y);G('Wings',()=>both([[[40,-70],[122,-128],[112,-50],[78,-14]],[[84,-68]]],P.vio));G('Plate',()=>plate(d,'#150a20','#8a35c8',y));G('Bottom',()=>duo([[92,34],[68,70],[0,136]],[[85,32],[46,50],[0,88]],P.lil));G('Frame',()=>band(...d,P.vio,1));G('Arrow',()=>gem([[0,y-64],[42,y+56],[0,y+32],[-42,y+56]],[[0,y+16]],P.lil))},
special(){EL(P.red,[Wh],y=>{G('Cross',()=>spike(y,[134,112,122,112],[[.12,11],[.42,17]],P.silver));core(y,1)},0)},
elite(){E.elite()},
// nobody's rank yet: bare iron, and a star that isn't lit
unranked(){halo(0,110,'#7d838b',.12);halves(0,88,104,18,0,P.iron,'#0b0c0e','#4a4f56',null,()=>G('Star',()=>gem([[0,-62],[9,-10],[40,0],[9,10],[0,62],[-9,10],[-40,0],[-9,-10]],[[0,0]],P.unlit)))}
};
P.iron=['#0d0e10','#2b2e33','#4d5259','#7c828a','#b9bfc7'];P.unlit=['#0b0c0e','#212429','#363a40','#50555c','#747a82'];

const fs=require('fs'),OUT=process.argv[2];const list=[];
const D={copper:'Copper',bronze:'Bronze',silver:'Silver',gold:'Gold',plat:'Platinum',diamond:'Diamond'};
const grab=(id,f)=>{const v=draw(id+'_',f),m=v.match(/<defs>(.*?)<\/defs>(.*)<\/svg>$/s);if(/NaN|undefined/.test(v))throw id;return{d:m[1],b:outline(m[2])}};
Object.keys(D).forEach((k,c)=>{for(const q of[3,2,1])list.push([D[k]+q,c,3-q,(D[k]+' '+q).toUpperCase(),grab(D[k]+q,()=>F[k](3-q))])});
[['Vanguard',6,'VANGUARD','vanguard'],['SpecialOperator',7,'SPECIAL OPERATOR','special'],['EliteOperator',8,'ELITE OPERATOR','elite']].forEach(([n,c,l,k])=>list.push([n,c,1,l,grab(n,()=>F[k]())]));
let sheet='',DF='',h='';
for(const[n,c,r,l,g]of list){const s=(w,ht)=>`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${ht}" viewBox="-140 -170 280 370" fill="none"><defs>${g.d}</defs>${g.b}</svg>`;fs.writeFileSync(OUT+'/'+n+'.svg',s(240.8,318.2));
const x=160+c*260,y=80+r*465+160;DF+=g.d;sheet+=`<g id="${n}" transform="translate(${x} ${y}) scale(.86)">${g.b}</g>`;l.replace(' OPERATOR','|OPERATOR').split('|').forEach((t,i)=>sheet+=`<text x="${x}" y="${y+222+i*34}" text-anchor="middle" font-family="Rajdhani, DIN Alternate, Arial, sans-serif" font-weight="700" font-size="32" fill="#C9CBCE">${t}</text>`);h+=s(420,555)}
{const g=grab('Unranked',()=>F.unranked());fs.writeFileSync(OUT+'/Unranked.svg',`<svg xmlns="http://www.w3.org/2000/svg" width="240.8" height="318.2" viewBox="-140 -170 280 370" fill="none"><defs>${g.d}</defs>${g.b}</svg>`)}
const all=`<svg xmlns="http://www.w3.org/2000/svg" width="2400" height="1510" viewBox="0 0 2400 1510" fill="none"><defs>${DF}</defs><rect width="2400" height="1510" fill="${process.env.BG||'#3a3f45'}"/>${sheet}</svg>`;fs.writeFileSync(OUT+'/AllRanks.svg',all);
fs.writeFileSync('p.html',`<body style="margin:0;width:2400px">${all}</body>`);
fs.writeFileSync('q.html',`<body style="margin:0;background:transparent;width:2940px;font-size:0">${h}</body>`);fs.writeFileSync('names.txt',list.map(a=>a[0]).join('\n'))
