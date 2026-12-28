const I=n=>`img/${n}`;
const AG={
 jumper:{n:"JUMPER",role:"DUELIST",kit:"ELECTRICITY",c:"#eb5f4b",g:["Grenade","GRENADE"],q:["Shock","SHOCK"],e:["Rift","VOLTAGE RIFT"],w:["CHARLIE AND SATINA USP .45","KLOBB M4-A1 TACTICAL","U-100 MK II"]},
 recruit:{n:"RECRUIT",role:"DUELIST",kit:"FIRE",c:"#f08c32",g:["Flash","FLASHBANG"],q:["FlameWall","FLAME WALL"],e:["FlameArmor","FLAME ARMOR"]},
 zemlya:{n:"ZEMLYA",role:"INITIATOR",kit:"EARTH",c:"#3caf78",g:["Drone","SHOOTABLE DRONE"],q:["Mud","EARTHQUAKE"],e:["Scan","SCAN"]},
 sailor:{n:"SAILOR",role:"CONTROLLER",kit:"WATER",c:"#8264dc",g:["Smoke","SMOKE"],q:["WaterWall","WATER WALL"],e:["Soothe","STIM PISTOL"]},
 pigeon:{n:"PIGEON",role:"SENTINEL",kit:"EXPLOSION",c:"#468ce6",g:["C4","C4"],q:["Crackers","FIRE CRACKERS"],e:["Dropcam","DROPCAM"]},
 ace:{n:"ACE",role:"INITIATOR",kit:"MILITARY",c:"#96a54b",g:["Flash","FLASHBANG"],q:["Grapple","GRAPPLE"],e:["Airstrike","AIRSTRIKE"]},
 graverobber:{n:"GRAVEROBBER",role:"SENTINEL",kit:"THEFT",c:"#e16923",g:["BearTrap","BEAR TRAP"],q:["Coffin","COFFIN"],e:["Graverob","SNATCH"]},
 reaper:{n:"REAPER",role:"CONTROLLER",kit:"SMOKE",c:"#968c78",g:["Grenade","GRENADE"],q:["Fog","MIST"],e:["Shroud","SMOKESCREEN"]},
 ghost:{n:"GHOST",role:"INITIATOR",kit:"SPIRIT",c:"#cddceb",g:["Flash","FLASHBANG"],q:["Experience","EXPERIENCE"],e:["Eye","EYE"]}};
const FR=[["N","nightowl","#6d5bd0"],["M","mako_7","#2f8f83"],["T","tinfoil","#b5533c"],["R","rookbishop","#46608a"],["K","kilo.wav","#8a6a2f"],["B","brickhouse","#7a3f63"],["O","orbitz","#3f6f4a"]];
const av=(i,s=46,st="")=>`<div class="av" style="width:${s}px;height:${s}px;font-size:${s*.38}px;background:${i<0?"#d9dce1;color:#111":FR[i][2]}">${i<0?"Y":FR[i][0]}${st}</div>`;
