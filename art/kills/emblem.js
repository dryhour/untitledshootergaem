// The kill emblems: a masked soldier in a combat helmet on a bolted diamond of armour plate, and for each kill the kit that goes with its number:
// two stripes, three diamonds set in a second frame, four-tube night vision, five stars. Colours and the dark outline are the rank badges'.
//   node emblem.js <out folder>    writes KillEmblems.svg: all of them on one board (it can be dragged into Figma)
// The middle is at 0,0 and the diamond is 130 by 142 from it.
const fs=require('fs'),OUT=process.argv[2]||'.',INK='#050506';
const r1=n=>+n.toFixed(1),lp=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t],mir=P=>P.map(p=>[-p[0],p[1],p[2]]).reverse(),rad=d=>d*Math.PI/180;
const rgb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)),col=(pal,v)=>{v=Math.max(0,Math.min(.999,v))*(pal.length-1);const i=v|0,f=v-i,a=rgb(pal[i]),b=rgb(pal[i+1]);return'#'+a.map((x,k)=>Math.round(x+(b[k]-x)*f).toString(16).padStart(2,'0')).join('')};
let defs='',o='',gid=0,pre='';
const add=s=>{o+=s},id=()=>pre+gid++;
const lg=(a,b,st)=>{const i=id();defs+=`<linearGradient id="${i}" gradientUnits="userSpaceOnUse" x1="${r1(a[0])}" y1="${r1(a[1])}" x2="${r1(b[0])}" y2="${r1(b[1])}">${st.map(s=>`<stop offset="${s[0]}" stop-color="${s[1]}"${s[2]==null?'':` stop-opacity="${s[2]}"`}/>`).join('')}</linearGradient>`;return`url(#${i})`};
const rg=(x,y,r,st)=>{const i=id();defs+=`<radialGradient id="${i}" gradientUnits="userSpaceOnUse" cx="${r1(x)}" cy="${r1(y)}" r="${r}">${st.map(s=>`<stop offset="${s[0]}" stop-color="${s[1]}" stop-opacity="${s[2]==null?1:s[2]}"/>`).join('')}</radialGradient>`;return`url(#${i})`};
// a smooth line through the points; one with a third value is a corner
const sm=(P,open,t=.18)=>{const n=P.length,at=i=>open?P[Math.max(0,Math.min(n-1,i))]:P[(i+n)%n];let d=`M${r1(P[0][0])} ${r1(P[0][1])}`;for(let i=0;i<(open?n-1:n);i++){const a=at(i-1),b=at(i),c=at(i+1),e=at(i+2),k=b[2]?0:t,m=c[2]?0:t;d+=`C${r1(b[0]+(c[0]-a[0])*k)} ${r1(b[1]+(c[1]-a[1])*k)} ${r1(c[0]-(e[0]-b[0])*m)} ${r1(c[1]-(e[1]-b[1])*m)} ${r1(c[0])} ${r1(c[1])}`}return d+(open?'':'Z')};
const circ=(x,y,r)=>`M${r1(x-r)} ${r1(y)}A${r} ${r} 0 1 1 ${r1(x+r)} ${r1(y)}A${r} ${r} 0 1 1 ${r1(x-r)} ${r1(y)}Z`;
const box=P=>[Math.min(...P.map(p=>p[0])),Math.min(...P.map(p=>p[1])),Math.max(...P.map(p=>p[0])),Math.max(...P.map(p=>p[1]))];
const clip=(d,f)=>{const i=id();defs+=`<clipPath id="${i}"><path d="${d}" clip-rule="evenodd"/></clipPath>`;add(`<g clip-path="url(#${i})">`);f();add('</g>')};
const ink=(d,w=5)=>add(`<path d="${d}" fill="${INK}" stroke="${INK}" stroke-width="${w*2}" stroke-linejoin="round"/>`);
// a rounded solid lit from the top left: a light rim there, a dark one opposite. `e`: how wide the rims are
const puff=(d,b,pal,e=4,hi=.8,lo=.3)=>{const w=b[2]-b[0],h=b[3]-b[1];clip(d,()=>{
 add(`<path d="${d}" fill="${col(pal,1)}"/>`);
 add(`<path d="${d}" transform="translate(${r1(e*.55)} ${r1(e*.7)})" fill="${lg([b[0]+w*.25,b[1]],[b[0]+w*.7,b[3]],[[0,col(pal,hi)],[.5,col(pal,(hi+lo)/2)],[1,col(pal,lo)]])}"/>`);
 add(`<path fill-rule="evenodd" d="M-300 -300H300V300H-300Z${d}" transform="translate(${r1(-e*.6)} ${r1(-e*.8)})" fill="${col(pal,.14)}" fill-opacity=".6"/>`)})};
const P={silver:['#16181b','#4b5056','#8e949a','#d2d6da','#ffffff'],blue:['#071534','#1d458f','#3a78d6','#86b8ff','#eef6ff'],teal:['#03211f','#0c5a52','#169c8b','#4fe0c8','#e2fff8'],violet:['#1b0735','#4d1c86','#8a3fd1','#c28bf5','#f7e9ff'],gold:['#3a1f03','#8f580a','#dc961c','#ffd152','#fff6cc'],steel:['#0d0f12','#383d43','#737a82','#bcc2c9','#ffffff'],grip:['#08090a','#1a1d20','#33383d','#565d64','#8b939b']};
const TIER=[
 {name:'ELIMINATION',pal:P.silver,g:'#dfe8f2',bg:['#2c3137','#0b0c0e'],bone:['#1b1d21','#585e65','#a0a6ac','#e2e5e8','#ffffff'],eye:'#ffffff'},
 {name:'DOUBLE KILL',pal:P.blue,g:'#4d9bff',bg:['#1b3f86','#050b1c'],bone:['#121d36','#4a6088','#98a9c6','#e1e9f5','#ffffff'],eye:'#62b0ff'},
 {name:'TRIPLE KILL',pal:P.teal,g:'#2ff0cf',bg:['#0d6357','#031210'],bone:['#0c2826','#43756f','#92b3ae','#dcebe8','#ffffff'],eye:'#3dffdc'},
 {name:'QUADRA KILL',pal:P.violet,g:'#a84dff',bg:['#51208f','#0d0419'],bone:['#1f1136','#62508c','#a598c0','#e6e0f0','#ffffff'],eye:'#cb74ff'},
 {name:'PENTAKILL',pal:P.gold,g:'#ffb52e',bg:['#8a4a08','#170c02'],bone:['#2d1806','#83603a','#c4aa84','#f3e6cd','#ffffff'],eye:'#ffb81f'}];
const mix=(a,b,k)=>a.map((h,i)=>{const p=rgb(h),q=rgb(b[i]);return'#'+p.map((x,j)=>Math.round(x+(q[j]-x)*k).toString(16).padStart(2,'0')).join('')});
const IRON=['#0c0e10','#30353a','#60676e','#a2a9b0','#eef1f3'];
for(const t of TIER){t.metal=mix(t.pal,IRON,.3);t.helm=mix(t.pal,['#0c0e0c','#2b302a','#4f564b','#838b7a','#d3d8ca'],.58)}
const pt=P=>P.map(p=>r1(p[0])+' '+r1(p[1])).join('L'),poly=P=>'M'+pt(P)+'Z',cen=P=>P.reduce((a,p)=>[a[0]+p[0]/P.length,a[1]+p[1]/P.length],[0,0]);
const pa=(P,f,x='')=>add(`<path d="${poly(P)}" fill="${f}" ${x}/>`);
const lit=(a,b,c)=>{let n=[b[1]-a[1],a[0]-b[0]];const m=lp(a,b,.5),l=Math.hypot(...n)||1;if(n[0]*(m[0]-c[0])+n[1]*(m[1]-c[1])<0)n=[-n[0],-n[1]];return(-.45*n[0]-.89*n[1])/l};
// a cut metal plate: a flat face, its edges ground off
const slab=(Q,pal,e=5,v=.52,c=cen(Q))=>{const n=Q.length,I=Q.map((p,i)=>{const a=Q[(i+n-1)%n],b=Q[(i+1)%n],u=[p[0]-a[0],p[1]-a[1]],w=[b[0]-p[0],b[1]-p[1]],lu=Math.hypot(...u),lw=Math.hypot(...w),s=Math.sign(Q.reduce((k,q,j)=>{const z=Q[(j+1)%n];return k+q[0]*z[1]-z[0]*q[1]},0)),nu=[-u[1]/lu*s,u[0]/lu*s],nw=[-w[1]/lw*s,w[0]/lw*s],d=1+nu[0]*nw[0]+nu[1]*nw[1];return[p[0]+(nu[0]+nw[0])*e/Math.max(d,.35),p[1]+(nu[1]+nw[1])*e/Math.max(d,.35)]});
 const b=box(Q);pa(I,lg([b[0],b[1]],[b[0]+(b[2]-b[0])*.4,b[3]],[[0,col(pal,v+.12)],[1,col(pal,v-.14)]]));Q.forEach((p,i)=>{const j=(i+1)%n,l=lit(p,Q[j],lp(I[i],I[j],.5));const l2=((-.45*((Q[j][1]-p[1]))+.89*(Q[j][0]-p[0]))/Math.hypot(Q[j][0]-p[0],Q[j][1]-p[1]));const sg=Math.sign(Q.reduce((k,q,m)=>{const z=Q[(m+1)%n];return k+q[0]*z[1]-z[0]*q[1]},0));pa([p,Q[j],I[j],I[i]],col(pal,.55+.42*l2*sg))});return I};
const both=f=>{f(q=>q);f(mir)};
// a bent horn: the line down its middle, how wide it is along it (0 to 1)
const horn=(C,wide)=>{const n=26,L=[],R=[],at=t=>{const k=Math.min(t*(C.length-1),C.length-1.0001),i=k|0,f=k-i,g=j=>C[Math.max(0,Math.min(C.length-1,j))],[a,b,c,d]=[g(i-1),g(i),g(i+1),g(i+2)];return[0,1].map(j=>.5*(2*b[j]+(c[j]-a[j])*f+(2*a[j]-5*b[j]+4*c[j]-d[j])*f*f+(3*b[j]-a[j]-3*c[j]+d[j])*f**3))};for(let i=0;i<=n;i++){const t=i/n,p=at(t),q=at(Math.min(1,t+.01)),s=at(Math.max(0,t-.01)),dx=q[0]-s[0],dy=q[1]-s[1],l=Math.hypot(dx,dy)||1,w=wide(t);L.push([p[0]-dy/l*w,p[1]+dx/l*w]);R.push([p[0]+dy/l*w,p[1]-dx/l*w])}return{P:[...L,...R.reverse()],L,R:[...R].reverse(),at}};
const arc=(R,a0,a1,w,n=24)=>{const A=[],B=[];for(let i=0;i<=n;i++){const t=(1-Math.cos(Math.PI*i/n))/2,a=rad(a0+(a1-a0)*t),h=w(t);A.push([Math.cos(a)*(R+h),Math.sin(a)*(R+h)]);B.push([Math.cos(a)*(R-h),Math.sin(a)*(R-h)])}return[...A,...B.reverse()]};
const solid=(P,pal,e,hi,lo)=>{const d=sm(P);puff(d,box(P),pal,e,hi,lo)};
const orb=(x,y,r,t)=>{add(`<circle cx="${r1(x)}" cy="${r1(y)}" r="${r}" fill="${rg(x-r*.3,y-r*.4,r*1.35,[[0,'#ffffff'],[.28,t.pal[3]],[.65,t.pal[2]],[1,t.pal[0]]])}"/><ellipse cx="${r1(x-r*.32)}" cy="${r1(y-r*.42)}" rx="${r1(r*.3)}" ry="${r1(r*.2)}" fill="#fff" fill-opacity=".9"/>`)};
const ring=(d,b,t,e=5)=>puff(d,b,t.pal,e,.82,.28);

// ---- the soldier: a cloth hood, an armoured mask over the jaw, goggles that glow in the emblem's colour
const sym=H=>[...H,...mir(H).filter(p=>p[0]!==0)];
const FACE=sym([[0,-60],[54,-44],[60,-8],[57,20],[45,48],[26,69],[0,75]]),MASK=sym([[0,7],[10,10],[21,21],[49,15],[48,34],[34,58],[17,74],[0,74]]);
const face=t=>{const h=t.helm,m=t.metal;pa(FACE,lg([-40,-40],[40,70],[[0,col(h,.4)],[1,col(h,.1)]]));
 both(q=>add(`<path d="M${pt(q([[58,-2],[50,6],[47,16]]))}M${pt(q([[59,8],[52,14]]))}" stroke="${h[0]}" stroke-width="2" stroke-opacity=".8" fill="none"/>`));
 ink(poly(MASK),3.4);slab(MASK,m,4.5,.6);
 // the plate down its middle with the vents, the cheek plates, two bolts
 const mid=sym([[0,18],[12,24],[14,40],[10,67],[0,67]]);pa(mid.map(p=>[p[0]*1.18,p[1]]),INK);slab(mid,m,3,.72);
 for(const[y,w]of[[33,8.6],[41,8.4],[49,7.6],[57,6.8]])pa([[-w,y],[w,y],[w-.8,y+4.2],[-w+.8,y+4.2]],INK);
 both(q=>{for(const k of[0,1,2])pa(q([[23+k*7.2,34-k*1.6],[27+k*7.2,33-k*1.6],[23.5+k*5.4,48-k*4],[20+k*5.4,49-k*4]]),INK);const c=q([[42,23]])[0];add(`<circle cx="${c[0]}" cy="${c[1]}" r="2.6" fill="${INK}"/><circle cx="${c[0]}" cy="${c[1]}" r="1.5" fill="${m[3]}"/>`)})};
const GOG=sym([[0,-24],[22,-28],[55,-33],[63,-22],[60,2],[47,15],[24,15],[9,3],[0,0]]),LENS=sym([[0,-13],[10,-14],[52,-26],[56,-19],[53,-1],[44,8],[27,8],[13,-4],[0,-7]]);
const eyes=t=>{ink(poly(GOG),3.6);slab(GOG,t.metal,4,.36);pa(LENS.map(p=>[p[0]*1.03,p[1]<-9?p[1]-1.8:p[1]+1.8]),INK);
 pa(LENS,lg([0,-26],[0,9],[[0,t.pal[1]],[.35,t.pal[2]],[.7,t.eye],[1,'#ffffff']]));
 clip(poly(LENS),()=>{both(q=>{const c=q([[34,2]])[0];add(`<circle cx="${c[0]}" cy="${c[1]}" r="26" fill="${rg(c[0],c[1],26,[[0,'#ffffff',.95],[.35,t.eye,.8],[1,t.eye,0]])}"/>`)});
  for(const[x,w]of[[-40,9],[-25,4],[24,9],[39,4]])pa([[x,-30],[x+w,-30],[x+w-16,12],[x-16,12]],'#ffffff','fill-opacity=".38"')});
 both(q=>{const c=q([[34,-6]])[0];add(`<circle cx="${c[0]}" cy="${c[1]}" r="44" fill="${rg(c[0],c[1],44,[[0,t.eye,.32],[.5,t.eye,.1],[1,t.eye,0]])}"/>`)})};
// ---- a combat helmet: rails at its sides, the mount for night vision in front, its chin strap
const HM=[[0,-106],[30,-102],[55,-84],[67,-56],[69,-24],[62,-9],[54,-13],[50,-29],[30,-35],[0,-37]],HA=[...HM,...mir(HM).slice(1,-1)],HD=sm(HA,0,.13);
const strap=t=>both(m=>{const S=m([[54,-16],[64,-12],[52,32],[41,56],[34,60],[43,28]]);pa(S,t.helm[0]);pa(m([[56,-14],[61,-12],[49.5,30],[39,54],[37,55],[46,28]]),t.helm[1]);const q=m([[50,16],[58,18],[55,28],[47,26]]);pa(q,INK);pa(m([[51.5,18],[56,19.3],[54,26],[49.3,24.6]]),t.helm[3])});
const mount=t=>{pa([[-17,-84],[17,-84],[20,-78],[15,-49],[-15,-49],[-20,-78]],INK);slab([[-14,-82],[14,-82],[17,-77],[12.5,-51],[-12.5,-51],[-17,-77]],t.metal,3,.42);pa([[-6,-74],[6,-74],[5,-57],[-5,-57]],INK);for(const p of[[-11,-77],[11,-77],[0,-53.6]])add(`<circle cx="${p[0]}" cy="${p[1]}" r="1.9" fill="${INK}"/>`)};
const helmet=(t,i,how)=>{const h=t.helm;ink(HD,4.6);strap(t);puff(HD,box(HA),h,6,.72,.26);clip(HD,()=>{
 // camouflage, cut like ours: hard corners
 for(const[q,v]of[[[[-70,-60],[-48,-76],[-34,-70],[-38,-54],[-54,-44],[-72,-46]],.2],[[[-30,-108],[-8,-110],[-4,-94],[-22,-88],[-36,-94]],.2],[[[26,-104],[46,-94],[42,-80],[56,-70],[44,-62],[28,-74],[20,-90]],.2],[[[-46,-40],[-26,-52],[-22,-34],[-40,-26]],.62],[[[24,-58],[40,-54],[52,-40],[48,-26],[30,-34]],.62],[[[-56,-88],[-40,-96],[-34,-84],[-46,-78]],.62],[[[56,-64],[72,-58],[70,-40],[60,-46]],.24]])pa(q,col(h,v),'fill-opacity=".6"');
 add(`<path fill-rule="evenodd" d="M-300 -300H300V300H-300Z${HD}" transform="translate(2.6 3.4)" fill="${h[3]}"/>`);
 add(`<path d="${sm([[-52,-62],[-40,-84],[-20,-96],[-24,-90],[-38,-78],[-47,-60]])}" fill="#fff" fill-opacity=".5"/><path d="${sm([[70,-22],[50,-27],[30,-33],[0,-35],[-30,-33],[-50,-27],[-70,-22]],1)}" stroke="${h[0]}" stroke-width="7" fill="none"/><path d="${sm([[50,-33],[30,-39],[0,-41],[-30,-39],[-50,-33]],1)}" stroke="${h[4]}" stroke-opacity=".55" stroke-width="1.2" fill="none"/>`)});
 both(m=>{pa(m([[55,-55],[74,-50],[76,-26],[70,-20],[57,-27]]),INK);slab(m([[58,-51],[71,-47],[73,-28],[69,-24],[60,-30]]),t.metal,2.4,.4);for(const y of[-44,-37])pa(m([[60,y],[71.5,y+2],[71.8,y+4.6],[60.2,y+2.6]]),INK)});
 if(how!=='head'||i===3)mount(t)}; // (shot, the hole is where the mount was)
// night vision with four tubes, down over its eyes
const nods=t=>{const T=[[-45,-4,14],[-15.5,2,16],[15.5,2,16],[45,-4,14]],g=t.metal;const arm=[[-8,-62],[8,-62],[9,-22],[-9,-22]],bar=[[-58,-25],[-40,-24],[-14,-20],[14,-20],[40,-24],[58,-25],[56,-10],[-56,-10]];
 ink(poly(arm)+poly(bar)+T.map(p=>circ(...p)).join(''),4.4);slab(bar,g,3.4,.4);slab(arm,g,3,.55);
 T.forEach(([x,y,r])=>add(`<circle cx="${x}" cy="${y}" r="${r}" fill="${lg([x-r*.6,y-r],[x+r*.6,y+r],[[0,g[3]],[.45,g[1]],[1,g[0]]])}"/><circle cx="${x}" cy="${y}" r="${r1(r*.78)}" fill="${INK}"/><circle cx="${x}" cy="${y}" r="${r1(r*.66)}" fill="${rg(x+r*.1,y+r*.16,r*.7,[[0,'#ffffff'],[.3,t.eye],[.75,t.pal[2]],[1,t.pal[0]]])}"/><path d="M${r1(x-r*.42)} ${r1(y-r*.12)}A${r1(r*.46)} ${r1(r*.46)} 0 0 1 ${r1(x+r*.05)} ${r1(y-r*.44)}" stroke="#fff" stroke-opacity=".9" stroke-width="2" stroke-linecap="round" fill="none"/>`))};
// ---- a shot through the helmet: a clean round hole, the metal round it pushed in and bare, thin cracks in the paint
const hole=(t,i)=>{const h=t.helm,x=0,y=0,at=(a,l,s=0)=>[Math.cos(rad(a))*l-Math.sin(rad(a))*s,Math.sin(rad(a))*l+Math.cos(rad(a))*s];
 const[X,Y,Z]=i===3?[36,-70,.95]:[7,-70,1.42];
 clip(HD,()=>{add(`<g transform="translate(${X} ${Y}) scale(${Z})">`);add(`<circle cx="${x}" cy="${y}" r="27" fill="${rg(x-3,y-3,27,[[0,INK,.8],[.5,INK,.55],[1,INK,0]])}"/><path d="${sm([at(20,26),at(50,24),at(85,25),at(60,28)])}" fill="${h[4]}" fill-opacity=".5"/>`);
 for(const[a,l,k]of[[-112,34,4],[-40,30,-3],[14,30,3],[78,36,-4],[168,34,4]]){const Q=[at(a,12,1.7),at(a,l*.55,k+.9),at(a,l,k*.3),at(a,l*.55,k-.9),at(a,12,-1.7)];add(`<path d="M${pt(Q.map(p=>[p[0]+1,p[1]+1.1]))}Z" fill="${h[4]}" fill-opacity=".8"/>`);pa(Q,INK)}add('</g>')});add(`<g transform="translate(${X} ${Y}) scale(${Z})">`);
 const rim=Array.from({length:28},(_,i)=>at(i*360/28,15.2+.35*Math.sin(i*.67)+.25*Math.sin(i*1.12+1)));
 add(`<path d="${sm(rim)}" fill="${lg(at(225,16),at(45,16),[[0,IRON[1]],[.5,IRON[3]],[1,'#ffffff']])}" stroke="${INK}" stroke-width="1.6"/><circle cx="${x}" cy="${y}" r="11" fill="${INK}"/><path d="M${pt([at(160,9.6)])}A9.6 9.6 0 0 0 ${pt([at(30,9.6)])}" stroke="${t.eye}" stroke-width="1.8" stroke-linecap="round" stroke-opacity=".85" fill="none"/></g>`)};
const big=f=>{add('<g transform="translate(0 1) scale(1.08)">');f();add('</g>')};
const SH=[[0,-142],[130,0],[0,142],[-130,0]],grow=(Q,k)=>Q.map(p=>[p[0]*k,p[1]*k]);
const star=(x,y,r,t)=>{const Q=Array.from({length:10},(_,i)=>{const a=rad(-90+i*36),q=i%2?r*.42:r;return[x+Math.cos(a)*q,y+Math.sin(a)*q]});return{d:poly(Q),f(){Q.forEach((p,i)=>{const q=Q[(i+1)%10],l=lit(p,q,[x,y]);pa([[x,y],p,q],col(t.pal,i%2?.92+.1*l:.5+.12*l))})}}};
const L={
 Glow:t=>add(`<circle r="190" fill="${rg(0,0,190,[[0,t.g,.36],[.5,t.g,.13],[.8,t.g,.03],[1,t.g,0]])}"/>`),
 // each kill's own: two stripes, three diamonds, (the night vision is in front), five stars and a pair of wings cut from plate
 Back:(t,i)=>{
  if(i===1){const k=142/130,c=y=>[[-84,y-84*k],[0,y],[84,y-84*k],[84,y-84*k+27],[0,y+27],[-84,y-84*k+27]],A=[c(154),c(188)];ink(A.map(poly).join(''));A.forEach(q=>slab(q,t.pal,5,.56))}
  if(i===2){// a second frame broken at the top, a diamond at each of its other corners
   const k=142/130,b=[[30,-(158-30)*k],[158,0],[0,158*k],[0,(158-19)*k],[139,0],[21,-(139-21)*k]],D=(x,y,q)=>[[x,y-q*k],[x+q,y],[x,y+q*k],[x-q,y]],A=[[-152,0],[152,0],[0,175]],O=A.map(p=>D(...p,31));
   ink([b,mir(b),...O].map(poly).join(''));both(m=>slab(m(b),t.metal,4.5,.5));O.forEach((q,j)=>{slab(q,t.pal,5,.5);const[x,y]=A[j],e=D(x,y,17);pa(D(x,y,20),INK);e.forEach((p,n)=>pa([[x,y],p,e[(n+1)%4]],[t.eye,t.pal[1],t.pal[2],'#ffffff'][n]))})}
  if(i===3){const b=[[86,-72],[104,-72],[168,0],[104,72],[86,72],[86,62],[142,0],[86,-62]];ink([b,mir(b)].map(poly).join(''));both(m=>slab(m(b),t.pal,5,.54))}
  if(i===4){const w=[[66,-64],[206,-132],[196,-88],[176,-70],[180,-50],[156,-30],[158,-10],[118,22]];ink([w,mir(w)].map(poly).join(''));both(m=>{slab(m(w),t.pal,6,.5);for(const q of[[[112,-52],[178,-92]],[[132,-26],[160,-44]]])add(`<path d="M${pt(m(q))}" stroke="${t.pal[0]}" stroke-width="4" stroke-opacity=".7"/>`)});}},
 Stars:(t,i)=>{if(i!==4)return;const S=[-2,-1,0,1,2].map(k=>star(k*48,178-Math.abs(k)*50,[26,22,20][Math.abs(k)],t));ink(S.map(q=>q.d).join(''));S.forEach(q=>q.f())},
 Blade:t=>{const Q=[[-17,-160],[17,-160],[17,150],[9,180],[-6,210],[-17,182]];ink(poly(Q));slab(Q,P.steel,6,.62);pa([[-4,-158],[4,-158],[4,136],[0,146],[-4,136]],INK,'fill-opacity=".6"')},
 Plate:t=>{ink(poly(SH));slab(SH,t.metal,6,.5);const a=grow(SH,.86),b=grow(SH,.8);pa(a,INK);pa(grow(SH,.845),t.eye);pa(b.map(p=>[p[0]*1.02,p[1]*1.02]),INK);pa(b,lg([0,-80],[0,84],[[0,t.bg[0]],[1,t.bg[1]]]));
  clip(poly(b),()=>{for(let k=-4;k<5;k++)add(`<path d="M${k*34-60} 100L${k*34+60} -100" stroke="#fff" stroke-opacity=".045" stroke-width="12"/>`)});
  for(const[x,y]of[[-114,0],[114,0],[0,122]])add(`<circle cx="${x*1.03}" cy="${y*1.02}" r="4.6" fill="${INK}"/><circle cx="${r1(x*1.03)}" cy="${r1(y*1.02)}" r="3.5" fill="${t.metal[3]}"/><path d="M${r1(x*1.03-2.6)} ${r1(y*1.02+1.4)}L${r1(x*1.03+2.6)} ${r1(y*1.02-1.4)}" stroke="${INK}" stroke-width="1.3"/>`)},
 Hilt:t=>{add('<g transform="translate(0 -16)">');const g=[[-12,-206],[12,-206],[14,-196],[12,-148],[-12,-148],[-14,-196]],q=[[-44,-150],[44,-150],[50,-140],[44,-130],[-44,-130],[-50,-140]],p=[[-14,-220],[14,-220],[16,-206],[-16,-206]];ink([g,q,p].map(poly).join(''));slab(g,P.grip,3,.45);for(let y=-198;y<-154;y+=9)pa([[-14,y],[14,y],[14,y+4],[-14,y+4]],INK,'fill-opacity=".75"');slab(q,t.metal,4.5,.55);slab(p,t.metal,3.5,.55);add('</g>')},
 Face:t=>big(()=>{ink(poly(FACE),4.6);face(t)}),Goggles:(t,i)=>{if(i!==3)big(()=>eyes(t))},Helmet:(t,i,how)=>big(()=>helmet(t,i,how)),
 'Bullet hole':(t,i)=>big(()=>hole(t,i)),
 'Night vision':(t,i)=>{if(i===3)big(()=>nods(t))}};
let n=0;const layer=(k,i,how)=>{defs='';o='';gid=0;pre='k'+(n++)+'_';L[k](TIER[i],i,how);if(/NaN|undefined/.test(defs+o))throw k;return[defs,o]};
const emblem=(i,how='')=>{let d='',b='';for(const k in L){if((k==='Blade'||k==='Hilt')&&how!=='knife'||k==='Bullet hole'&&how!=='head')continue;const g=layer(k,i,how);d+=g[0];if(g[1])b+=`<g id="${k}">${g[1]}</g>`}return[d,b]};
module.exports={L,TIER,layer,emblem};
if(require.main===module){let Df='',B='';const put=(id,x,y,s,i,how)=>{const[d,b]=emblem(i,how);Df+=d;B+=`<g id="${id}" transform="translate(${x} ${y}) scale(${s})">${b}</g>`};
const text=(s,x,y,z,c='#ffffff')=>{B+=`<text x="${x}" y="${y}" text-anchor="middle" font-family="Montserrat, Gotham, Arial, sans-serif" font-weight="800" font-size="${z}" fill="${c}">${s}</text>`};
const pips=(x,y,i,s=1)=>{for(let k=0;k<5;k++)B+=`<rect x="-8" y="-8" width="16" height="16" transform="translate(${x+(k-2)*36*s} ${y}) scale(${s}) rotate(45)" fill="${k<=i?TIER[i].eye:'#000'}" fill-opacity="${k<=i?1:.3}" stroke="${k<=i?TIER[i].eye:'#fff'}" stroke-opacity="${k<=i?1:.5}" stroke-width="2"/>`};
TIER.forEach((t,i)=>{const x=250+i*480;put(t.name,x,262,1.02,i);text(t.name,x,540,36);pips(x,585,i)});
put('Knife kill',250,955,.86,0,'knife');text('KNIFE KILL',250,1200,30);put('Headshot',690,925,1.1,1,'head');text('HEADSHOT',690,1200,30);put('Headshot, five kills',1130,935,.98,4,'head');text('PENTAKILL, HEADSHOT',1130,1200,30);
B+='<rect x="1400" y="730" width="980" height="470" fill="#5a6570"/>';TIER.forEach((t,i)=>{const x=1500+i*193;put('Small '+t.name,x,840,.44,i);text(t.name,x,950,16);pips(x,970,i,.5);put('Small headshot '+t.name,x,1085,.44,i,'head')});
fs.writeFileSync(OUT+'/KillEmblems.svg',`<svg xmlns="http://www.w3.org/2000/svg" width="2420" height="1240" viewBox="0 0 2420 1240" fill="none"><defs>${Df}</defs><rect width="2420" height="1240" fill="#1b1e23"/>${B}</svg>`)}
