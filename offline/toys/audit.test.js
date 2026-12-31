"use strict";
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const api=require("./audit.js");
let count=0;
function test(name,fn){fn();count++;console.log("PASS "+name);}
const root=path.resolve(__dirname,"../..");
test("all 64 visible schema IDs covered exactly",()=>{
  const text=fs.readFileSync(path.join(root,"src/ui_schema/6.toys.luau"),"utf8").split("--todo auto blender")[0];
  const ids=[...text.matchAll(/UI\.(?:Switch|Button|Dropdown|Slider|TextBox)\(\s*"[^"]+",\s*"([^"]+)"/g)].map(m=>m[1]).sort();
  assert.equal(ids.length,64);
  assert.deepEqual(api.controls.map(c=>c.id).sort(),ids);
  assert.equal(new Set(ids).size,64);
});
test("four navigation sections and eleven folders",()=>{
  assert.equal(new Set(api.controls.map(c=>c.nav)).size,4);
  assert.equal(new Set(api.controls.map(c=>c.group)).size,11);
  const groups={Toys:5,Dispensers:9,Beesmas:8,"Memory Match":6,"Gummy Beacon":3,Boosters:9,"Wind Shrine":6,Stickers:7,"Dapper Bear Shop":7,Materials:2,"Nectar Condenser":2};
  for(const [key,n] of Object.entries(groups)) assert.equal(api.filter("",key).length,n);
});
test("source statuses exact, no default live confirmations",()=>{
  const r=api.report({});
  assert.equal(r.summary.wired,17);assert.equal(r.summary.partial,35);assert.equal(r.summary.stub,12);
  assert.equal(r.summary.unchecked,64);assert.equal(r.summary["observed-ok"],0);
});
test("all stub groups and partial Farm Winds",()=>{
  for(const g of ["Gummy Beacon","Dapper Bear Shop","Nectar Condenser"])
    assert.ok(api.filter("",g).every(c=>c.status==="stub"));
  for(const id of ["winds_farm","winds_fields_bl"]) assert.equal(api.controls.find(c=>c.id===id).status,"partial");
});
test("stub task files are actually empty modules",()=>{
  for(const file of ["gummy_beacon","dapper_shop","nectar_condenser"])
    assert.equal(fs.readFileSync(path.join(root,"src/tasks/main",file+".luau"),"utf8").trim(),"return nil");
});
test("search case-insensitive, filters intersect",()=>{
  assert.equal(api.filter(" DAPPER ","Dapper Bear Shop","stub").length,7);
  assert.equal(api.filter("glitter","Boosters","wired").length,1);
  assert.equal(api.filter("Dapper","","wired").length,0);
});
test("read-only source data",()=>{
  assert.throws(()=>{api.controls[0].status="stub";},TypeError);
  assert.throws(()=>api.controls.push({}),TypeError);
});
test("reject unknown ID and unsupported outcome",()=>{
  assert.throws(()=>api.record({},"not-a-control","observed-ok","test"));
  assert.throws(()=>api.record({},"toys_enabled","executed","test"));
});
test("non-default observation needs note and length limit",()=>{
  assert.throws(()=>api.record({},"toys_enabled","observed-ok"," "));
  assert.throws(()=>api.record({},"toys_enabled","ui-observed","x".repeat(501)));
});
test("observation immutable, independent of source status",()=>{
  const prior={};
  const next=api.record(prior,"gummy_beacon","ui-observed","saw control");
  assert.deepEqual(prior,{});
  const r=api.report(next);
  assert.equal(r.summary.stub,12);assert.equal(r.summary["ui-observed"],1);
  const row=r.rows.find(c=>c.id==="gummy_beacon");
  assert.equal(row.sourceStatus,"stub");assert.equal(row.observation,"ui-observed");
  assert.equal(row.sourceConflict,false);
});
test("reported functioning stub flagged as version conflict",()=>{
  const obs=api.record({},"gummy_beacon","observed-ok","previous session, manually reported");
  const row=api.report(obs).rows.find(c=>c.id==="gummy_beacon");
  assert.equal(row.sourceConflict,true);assert.equal(row.sourceStatus,"stub");
});
test("reset manual note without altering other observations",()=>{
  const a=api.record({},"materials","observed-failed","No evidence of completion");
  const b=api.record(a,"toys_enabled","ui-observed","toggle visible");
  const c=api.record(b,"materials","unchecked","");
  assert.equal(api.report(c).summary.unchecked,63);
  assert.equal(api.report(b).summary["observed-failed"],1);
  assert.ok(c.toys_enabled);
});
test("untrusted malformed observation not exported as verified",()=>{
  for(const bad of [{outcome:"observed-ok",note:""}, {outcome:"not-valid",note:"x"}, {outcome:"ui-observed",note:22}])
    assert.equal(api.report({toys_enabled:bad}).summary.unchecked,64);
});
test("browser export and local interface smoke",()=>{
  const read=f=>fs.readFileSync(path.join(__dirname,f),"utf8");
  function el(tag){
    return {tag,value:"",textContent:"",children:[],handlers:{},appendChild(o){this.children.push(o);return o;},
      replaceChildren(){this.children=[];},setAttribute(){},addEventListener(k,fn){this.handlers[k]=fn;},focus(){}};
  }
  const elements=Object.fromEntries(["commit","query","group","status","generate","summary","cards","report"].map(x=>[x,el(x)]));
  const html=read("index.html");
  assert.match(html,/<script src="audit\.js"><\/script>/);
  assert.doesNotMatch(html,/<script[^>]+src="https?:/);
  const context=vm.createContext({document:{getElementById:k=>elements[k],createElement:el}});
  context.window=context;
  vm.runInContext(read("audit.js"),context);
  vm.runInContext(html.match(/<script>([\s\S]*?)<\/script>/)[1],context);
  assert.equal(elements.cards.children.length,64);
  elements.status.value="stub";elements.status.handlers.change();
  assert.equal(elements.cards.children.length,12);
  const card=elements.cards.children[0];
  card.children.find(c=>c.tag==="select").value="ui-observed";
  card.children.find(c=>c.tag==="textarea").value="Control was visible";
  card.children.find(c=>c.tag==="button").handlers.click();
  elements.generate.handlers.click();
  assert.equal(JSON.parse(elements.report.value).summary["ui-observed"],1);
});
console.log("PASS "+count+" offline audit checks.");
