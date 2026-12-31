"use strict";
const T=require("node:test"),A=require("node:assert/strict"),P=require("./equipment.js");
function base(){return {phase:"between",round:5,roundComplete:true,paused:false,color:"Red",mask:{...P.defaults.mask,enabled:true,current:"Fire Mask",ownershipConfirmed:true,owned:["Demon Mask","Fire Mask"]},tool:{...P.defaults.tool,enabled:true,current:"Petal Wand",ownershipConfirmed:true,owned:["Dark Scythe","Petal Wand"]},precision:{enabled:true,min:5,stacks:10},gold:{enabled:true,max:6,visible:true}}}
T("Defaults from exact RBC schema",()=>{
 A.deepEqual(P.defaults.mask,{enabled:false,min:5,byColor:{Blue:"Diamond Mask",Red:"Demon Mask",White:"Gummy Mask"}});
 A.deepEqual(P.defaults.tool,{enabled:false,min:4,byColor:{Blue:"Tide Popper",Red:"Dark Scythe",White:"Gummyballer"}});
 A.equal(P.items.mask.length,6);A.equal(P.items.tool.length,4);
});
T("Two independent opt-ins and threshold boundaries",()=>{
 const s=base();A.equal(P.review(s,"mask").item,"Demon Mask");A.equal(P.review(s,"tool").item,"Dark Scythe");
 s.round=4;A.equal(P.review(s,"mask").status,"wait");A.equal(P.review(s,"tool").status,"review");
 s.tool.enabled=false;A.equal(P.review(s,"tool").status,"off");s.mask.enabled=false;s.round=5;A.equal(P.review(s,"mask").status,"off");
});
T("Mutable selection for each of three colors, each category",()=>{
 for(const c of P.colors)for(const kind of ["mask","tool"]){
  const s=base(),v=P.items[kind].at(-1);s.color=c;s[kind]={...s[kind],current:"Other",byColor:{...s[kind].byColor,[c]:v},owned:[v]};
  A.equal(P.review(s,kind).item,v);
 }
});
T("No purchase, no random alternative, no unnecessary change",()=>{
 const s=base();s.mask.owned=["Honey Mask"];A.equal(P.review(s,"mask").status,"keep");A.equal(P.review(s,"mask").item,null);
 s.mask.current="Demon Mask";A.equal(P.review(s,"mask").status,"keep");s.mask.current="";A.equal(P.review(s,"mask").status,"unknown");
 s.mask.current="Other";s.mask.ownershipConfirmed=false;A.equal(P.review(s,"mask").status,"unknown");
 s.mask.ownershipConfirmed=true;s.mask.owned=["Wrong"];A.equal(P.review(s,"mask").status,"unknown");
});
T("Only confirmed between-round decision context",()=>{
 for(const patch of [{phase:"running"},{phase:"finished"},{phase:"unknown"},{roundComplete:false},{roundComplete:1},{paused:true},{paused:undefined},{paused:"false"},{round:0},{round:null},{round:1.2}]){
  const s={...base(),...patch};for(const kind of ["mask","tool"])A.equal(P.review(s,kind).status,"wait");
 }
 for(const color of ["?",null,[]])A.equal(P.review({...base(),color},"mask").status,"unknown");
 for(const min of [null,3,26,4.2,Infinity]){const s=base();s.mask.min=min;A.equal(P.review(s,"mask").status,"unknown");}
});
T("Precision only visible count, no promises",()=>{
 const s=base();A.equal(P.precision(s).status,"observed");A.match(P.precision(s).reason,/10\/10/);
 s.precision.stacks=0;A.match(P.precision(s).reason,/0\/10/);
 for(const x of [11,-1,null,NaN,0.5]){s.precision.stacks=x;A.equal(P.precision(s).status,"unknown");}
 s.precision.stacks=9;s.round=4;A.equal(P.precision(s).status,"wait");s.precision.min=16;A.equal(P.precision(s).status,"unknown");
});
T("Gold Cogmower only manually observed in active round and within threshold",()=>{
 const s=base();A.equal(P.gold(s).status,"wait");s.phase="running";A.equal(P.gold(s).status,"observed");A.match(P.gold(s).reason,/виден/);
 s.gold.visible=false;A.match(P.gold(s).reason,/не доказательство/);s.gold.visible=null;A.equal(P.gold(s).status,"unknown");
 s.round=7;s.gold.visible=true;A.equal(P.gold(s).status,"wait");s.gold.max=23;A.equal(P.gold(s).status,"unknown");
});
T("All assessments side effect free, fail closed for empty input",()=>{
 const s=base(),before=JSON.stringify(s);A.deepEqual(P.evaluate(s),P.evaluate(s));A.equal(JSON.stringify(s),before);
 for(const v of Object.values(P.evaluate(null)))A.equal(v.status,"wait");
});