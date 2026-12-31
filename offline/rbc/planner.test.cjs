"use strict";
const test=require("node:test");
const a=require("node:assert/strict");
const P=require("./planner.js");
const q=(name,p=7,e=4,cost=0)=>({name,progress:p,economy:e,cost});
const base=()=>({sessionId:"A",phase:"between",round:3,roundComplete:true,paused:false,cogs:40,reserve:15,stopAfter:0,offers:{quest:[q("A",9,2),q("B",6,7)],bee:[{name:"Digital Bee",level:1,cost:0},{name:"Vicious",level:20,cost:0}],upgrade:[q("Sun",4,9),q("Moon",8,5)]}});
const run=(patch,kind="quest")=>P.evaluate({...base(),...patch,prompt:kind});
const rr=(data={},cat="quest")=>({[cat]:{enabled:true,used:0,limit:2,price:10,below:8,sessionId:"A",round:3,...data}});
const drive=(o={},s={})=>P.reviewDrive({...base(),...s},{name:"Red Drive",enabled:true,onlyCogsConfirmed:true,sessionId:"A",round:3,cost:25,remaining:2,owned:1,target:3,...o});
test("editor preserves 46 names and independent presets",()=>{
  a.equal(P.names.length,46);a.equal(new Set(P.names).size,46);a.equal(P.preset("Red").Precise,14);a.equal(P.preset("Blue").Buoyant,14);a.equal(P.preset("White").Vector,14);
  for(const color of ["Red","Blue","White"])for(const n of P.names)a.ok(P.preset(color)[n]>=0&&P.preset(color)[n]<=20);
  let p=P.preset("Blue");p.Digital=0;a.equal(P.preset("Blue").Digital,18);a.throws(()=>P.preset("green"));
});
test("balanced defaults; opt-in alternatives weight economic vs progress differently",()=>{
  a.equal(run({}).choices.quest.pick.name,"B");a.equal(run({strategy:"rounds"}).choices.quest.pick.name,"A");
  a.equal(run({strategy:"cogs"}).choices.quest.pick.name,"B");a.equal(run({strategy:"other"}).status,"invalid");
});
test("lifecycle guards, pause, setup, explicit stopping after completion",()=>{
  for(const [patch,status] of [[{phase:"unknown"},"unconfirmed"],[{phase:"running",stopAfter:1},"running"],[{phase:"finished"},"finished"],[{roundComplete:false,stopAfter:1},"unconfirmed"],[{paused:true},"paused"],[{stopAfter:3},"target"],[{stopAfter:4},"review"],[{round:1,phase:"setup",roundComplete:false,stopAfter:1},"review"],[{phase:"setup",round:2,roundComplete:false},"unconfirmed"],[{round:0},"invalid"],[{round:NaN},"invalid"],[{stopAfter:-1},"invalid"]])a.equal(run(patch).status,status);
});
test("missing/invalid budget, blank price/score and unavailable rows never become free or eligible",()=>{
  for(const bad of [{cogs:null},{reserve:-1},{cogs:Infinity},{cogs:0.2}])a.equal(run(bad).status,"invalid");
  const result=run({offers:{quest:[q("X",10,10,26),q("Y",5,0,null),q("Z",99,0),{...q("W"),available:false},q("ok",2,3,25)]}}).choices.quest;
  a.equal(result.pick.name,"ok");a.equal(result.rejected.length,4);a.equal(result.ranked.length,1);
  a.equal(run({reserve:80,offers:{quest:[q("free"),q("paid",10,10,1)]}}).choices.quest.pick.name,"free");
});
test("bee priority > bee level, case/suffix aliases, 0 remains permitted",()=>{
  a.equal(run({},"bee").choices.bee.pick.name,"Digital Bee");a.equal(run({bees:{"Digital Bee":10,Vicious:10}},"bee").choices.bee.pick.name,"Vicious");
  a.equal(run({bees:{"Digital":20,"vicious bee":19}},"bee").choices.bee.pick.name,"Digital Bee");
  a.equal(run({bees:{Baby:0},offers:{bee:[{name:"Baby",cost:0}]}},"bee").choices.bee.pick.score,0);
  a.equal(run({bees:{Digital:99}},"bee").status,"invalid");a.equal(run({bees:{Unknown:3}},"bee").status,"invalid");
  a.equal(run({offers:{bee:[{name:"Unknown",cost:0}]}},"bee").choices.bee.pick,null);
});
test("custom upgrade whitelist null vs empty, exact name case-insensitive, stable tie",()=>{
  a.equal(run({upgrades:[]},"upgrade").choices.upgrade.pick,null);a.equal(run({upgrades:["  sUn "]},"upgrade").choices.upgrade.pick.name,"Sun");
  a.equal(run({upgrades:["su"]},"upgrade").choices.upgrade.pick,null);
  a.equal(run({upgrades:null,offers:{upgrade:[q("first",5,5,4),q("cheaper",5,5,1),q("third",5,5,1)]}},"upgrade").choices.upgrade.pick.name,"cheaper");
});
test("reroll demands explicit same-session/same-round count, limit, confirmed cost and weak alternatives",()=>{
  a.equal(run({rerolls:rr()}).choices.quest.reroll,true);
  for(const patch of [{enabled:false},{sessionId:"B"},{round:4},{used:2},{used:null},{limit:null},{price:26},{below:6},{price:undefined},{below:11},{limit:-1}])a.equal(run({rerolls:rr(patch)}).choices.quest.reroll,false);
  a.equal(run({rerolls:rr(),offers:{quest:[q("known",2,1),q("unknown",2,1,null)]}}).choices.quest.reroll,false);
  a.equal(run({rerolls:rr(),offers:{quest:[]}}).choices.quest.reroll,false);
});
test("distinct reroll limits for bee vs upgrade, exact threshold and repeat rendering side-effect free",()=>{
  const s={...base(),rerolls:{...rr({}, "quest"),...rr({below:19},"bee"),...rr({below:6},"upgrade")}};
  const record=JSON.stringify(s);const v=P.evaluate(s);
  a.equal(v.choices.bee.reroll,true);a.equal(v.choices.upgrade.reroll,false);a.deepEqual(P.evaluate(s),v);a.equal(JSON.stringify(s),record);
});
test("drive review is a single explicit user decision; no assumed prices, resources, or second purchase",()=>{
  a.equal(drive().suggest,true);a.match(drive().reason,/1 × Red Drive/);a.equal(drive({name:"Blue Drive",enabled:false}).suggest,false);
  for(const patch of [{name:"?"},{cost:null},{cost:26},{remaining:0},{owned:3},{onlyCogsConfirmed:false},{round:2},{sessionId:"B"}])a.equal(drive(patch).suggest,false);
  for(const patch of [{phase:"running"},{phase:"finished"},{phase:"setup",round:1,roundComplete:false},{roundComplete:false},{paused:true},{stopAfter:3}])a.equal(drive({},patch).suggest,false);
});
test("invalid containers, paused state type, strategy and unsafe float or huge inputs fail closed",()=>{
  for(const x of [null,1,false,""])a.equal(P.evaluate(x).status,"invalid");
  for(const patch of [{strategy:["cogs"]},{color:["Red"]},{reserve:2**54},{paused:"false"},{bees:[]},{upgrades:"all"},{prompt:"__proto__"}])a.equal(P.evaluate({...base(),...patch}).status,"invalid");
});
