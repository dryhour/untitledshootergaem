// The parts of the emblems the game moves by themselves, as six 1024 pictures of four squares each (MultiKill.luau has the same table).
//   node sheets.js <folder>    writes sheet1..6.svg; sheets.sh makes the pictures of them
// Sheet 1 to 5, a kill each: what is behind the plate, the plate, the soldier, the soldier shot in the head.
// Sheet 6: the knife, PENTAKILL's stars, a soft glow, the plate's shape in white.
const fs=require('fs'),{L,layer}=require('./emblem.js'),OUT=process.argv[2];
const SPAN={back:245,plate:154,head:134}; // how far a square reaches from the emblem's middle
const HEAD=['Face','Goggles','Helmet','Night vision'],SHOT=['Face','Goggles','Helmet','Bullet hole','Night vision'];
const sheet=(n,cells)=>{let d='',b='';cells.forEach(([span,parts,i,how,raw],k)=>{let g=raw||'';for(const p of parts){const[a,c]=layer(p,i,how);d+=a;g+=c}
 b+=`<svg x="${k%2*512}" y="${(k>>1)*512}" width="512" height="512" viewBox="${-span} ${-span} ${2*span} ${2*span}">${g}</svg>`});
 fs.writeFileSync(`${OUT}/sheet${n}.svg`,`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" fill="none"><defs>${d}<radialGradient id="soft"><stop offset="0" stop-color="#fff"/><stop offset=".3" stop-color="#fff" stop-opacity=".55"/><stop offset=".65" stop-color="#fff" stop-opacity=".13"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs>${b}</svg>`)};
for(let i=0;i<5;i++)sheet(i+1,[[SPAN.back,['Back'],i],[SPAN.plate,['Plate'],i],[SPAN.head,HEAD,i],[SPAN.head,SHOT,i,'head']]);
sheet(6,[[SPAN.back,['Blade','Hilt'],0],[SPAN.back,['Stars'],4],[100,[],0,'','<circle r="98" fill="url(#soft)"/>'],[SPAN.plate,[],0,'','<path d="M0 -147L135 0L0 147L-135 0Z" fill="#fff"/>']]);
