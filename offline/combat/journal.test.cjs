"use strict";
const assert=require("node:assert/strict");
const J=require("./journal.js");
const t=Date.parse("2026-12-31T12:15:00.000Z");
let n=0;
function test(label,fn){fn();n++;console.log("PASS "+label);}
function e(extras={}){return {target:"Ladybug",scope:"Field A",kind:"cooldown",confirmed:true,
  at:"2026-12-31T12:10:00.000Z",seconds:600,basis:"wall",note:"Visible example",...extras};}
function one(entry=e()){return J.add(J.empty(),entry,t);}
test("empty journal",()=>assert.deepEqual(J.read(J.empty(),t),[]));
test("manual known-time estimate",()=>assert.equal(J.read(one(),t)[0].remaining,300));
test("elapsed estimate not spawn confirmation",()=>{
  const r=J.read(one(),t+300000)[0];assert.equal(r.remaining,0);assert.equal(r.status,"expired-recheck");
});
test("unknown time basis preserves recorded value",()=>{
  const r=J.read(one(e({basis:"unknown"})),t+3600000)[0];assert.equal(r.status,"recorded-only");assert.equal(r.remaining,null);assert.equal(r.seconds,600);
});
test("defeat creates no guessed cooldown",()=>{
  const r=J.read(one(e({kind:"defeat"})),t)[0];assert.equal(r.status,"last-defeat");assert.equal(r.remaining,null);assert.ok(!("seconds" in r));
});
test("visible not claimed current",()=>assert.equal(J.read(one(e({kind:"visible"})),t)[0].status,"last-visible"));
test("unknown stays unknown",()=>assert.equal(J.read(one(e({kind:"unknown"})),t)[0].status,"unknown"));
for(const name of ["Aphid","Vicious Bee","Windy Bee","Mondo Chick","Snowbear","Robo Party","Ant Challenge","Other"]){
  test("no guessed cooldown for "+name,()=>assert.throws(()=>one(e({target:name})),/no_fixed_timer/));
}
test("fixed boss timers only accept direct observation",()=>assert.equal(J.read(one(e({target:"King Beetle",scope:""})),t)[0].remaining,300));
test("ordinary mob requires separate location",()=>assert.throws(()=>one(e({scope:""})),/scope_required/));
test("two same mobs in different locations remain separate",()=>{
  const b=J.add(one(),e({scope:"Field B"}),t);assert.equal(J.read(b,t).length,2);
});
test("same location normalized and newest wins; out-of-order input safe",()=>{
  const b=J.add(one(e({at:"2026-12-31T12:12:00.000Z",kind:"visible"})),e({scope:"field a"}),t);
  const r=J.read(b,t);assert.equal(r.length,1);assert.equal(r[0].status,"last-visible");
});
test("duplicate same moment rejected",()=>assert.throws(()=>J.add(one(),e({scope:"field a",kind:"defeat"}),t),/duplicate/));
test("future or invalid time rejected",()=>{
  assert.throws(()=>one(e({at:"2026-12-31T12:20:00.000Z"})),/invalid_observation_time/);
  assert.throws(()=>one(e({at:"2026-02-31T12:20:00.000Z"})),/invalid_observation_time/);
});
test("no implicit confirmation",()=>assert.throws(()=>one(e({confirmed:false})),/explicit_confirmation_required/));
test("zero and invalid duration rejected",()=>{
  for(const s of [0,-5,2.4,Infinity,NaN,"90"])assert.throws(()=>one(e({seconds:s})),/invalid_visible_seconds/);
});
test("bad clock basis rejected",()=>assert.throws(()=>one(e({basis:"game-clock-guessed"})),/invalid_time_basis/));
test("append and read do not mutate old journal",()=>{
  const b=one(),old=JSON.stringify(b);J.add(b,e({kind:"visible",at:"2026-12-31T12:11:00.000Z"}),t);
  J.read(b,t);assert.equal(JSON.stringify(b),old);
});
test("invalid imported entry rejects entire journal",()=>{
  const b=one();assert.throws(()=>J.validate({schema:1,entries:[...b.entries,e({confirmed:false})]},t),/explicit_confirmation_required/);
  assert.equal(b.entries.length,1);
});
test("UTC counters count explicit defeats only and separate dates",()=>{
  let b=one(e({target:"Vicious Bee",scope:"",kind:"defeat",at:"2026-12-30T23:59:59.000Z"}));
  b=J.add(b,e({target:"Vicious Bee",scope:"",kind:"defeat",at:"2026-12-31T00:00:00.000Z"}),t);
  b=J.add(b,e({target:"Vicious Bee",scope:"",kind:"visible",at:"2026-12-31T00:01:00.000Z"}),t);
  b=J.add(b,e({target:"Windy Bee",scope:"",kind:"defeat"}),t);
  assert.deepEqual(J.daily(b,"2026-12-30",t),{"Vicious Bee":1});
  assert.deepEqual(J.daily(b,"2026-12-31",t),{"Vicious Bee":1,"Windy Bee":1});
});
test("invalid UTC day",()=>assert.throws(()=>J.daily(J.empty(),"2026-02-31",t),/invalid_utc_day/));
function c(stats,type="King Beetle Amulet",confirmed=true){return J.compare({type,confirmed,stats});}
function stat(name,current,candidate,prefer="higher"){return {name,unit:"%",current,candidate,prefer};}
test("candidate Pareto dominance only over supplied numeric stats",()=>assert.equal(c([stat("A",1,2),stat("B",5,5)]).outcome,"candidate"));
test("current dominance",()=>assert.equal(c([stat("A",2,1)]).outcome,"current"));
test("tradeoff no automatic recommendation",()=>assert.equal(c([stat("A",1,2),stat("B",3,2)]).outcome,"tradeoff"));
test("explicit lower preference",()=>assert.equal(c([stat("A",4,2,"lower")]).outcome,"candidate"));
test("equal",()=>assert.equal(c([stat("A",0,0)]).outcome,"equal"));
test("incomplete or unknown values blocked",()=>{
  assert.equal(c([stat("A",undefined,0)]).outcome,"incomplete");
  assert.equal(c([stat("A",NaN,0)]).outcome,"incomplete");
  assert.equal(c([stat("A",1,2)],"Cog Amulet").outcome,"incomplete");
  assert.equal(c([stat("A",1,2)],"Shell Amulet",false).outcome,"incomplete");
});
test("duplicate stat names blocked",()=>assert.equal(c([stat("A",1,2),stat(" a ",5,2)]).outcome,"incomplete"));
test("all three comparable amulet types",()=>{for(const type of J.amuletTypes)assert.equal(c([stat("A",2,3)],type).outcome,"candidate");});
console.log("PASS "+n+" offline Combat checks.");
