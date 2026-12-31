/* Run: node --test offline/rbc/cog.test.js */
const test=require('node:test');
const assert=require('node:assert/strict');
const {compare,names,newSelection,withCatalog,toggleName,reset,undo}=require('./cog-editor.js');
const row=(old,next,direction='higher',name='A')=>({name,old,next,direction});
const verdict=(...rows)=>compare({complete:true,rows}).code;
test('Keep old has priority even with incomplete data',()=>assert.equal(compare({keepOld:true}).code,'keep'));
test('Manual unless completeness explicitly confirmed',()=>assert.equal(compare({rows:[row(4,5)]}).code,'review'));
test('No stats, unknown stat, wrong units in value, unknown direction fail closed',()=>{
 for(const r of [[],[row('',10)],[row(1,undefined)],[row('3x',4)],[row(NaN,4)],[row('Infinity',4)],[row(3,4,'')],[row(true,2)],[row(1,2,'higher','')]]) assert.equal(verdict(...r),'review');
});
test('Duplicate names fail closed, do not double count',()=>assert.equal(verdict(row(3,5,'higher','Speed'),row(1,4,'lower',' SPEED ')),'review'));
test('Both stronger or equal+stronger, opposite directions, decimals and explicit zero',()=>{
 assert.equal(verdict(row(0,20),row('1,2','1.1','lower','B')),'better');
 assert.equal(verdict(row(1,'1.0'),row(0,1,'higher','B')),'better');
});
test('All equal, worse, mixed and row-level explanation',()=>{
 assert.equal(verdict(row(4,4)),'keep'); assert.equal(verdict(row(5,4)),'keep');
 const out=compare({complete:true,rows:[row(0,1),row(4,3,'higher','B')]});
 assert.equal(out.code,'review');assert.deepEqual(out.rows.map(r=>r.change),[1,-1]);
});
test('Catalog from explicit names only: normalized, de-duplicated, sorted',()=>{
 assert.deepEqual(names([' beta','Alpha','Beta','','Alpha',0]),['Alpha','beta']);
 assert.deepEqual(newSelection(['aa','BB'],['bb','unseen']).upgrades,['BB']);
});
test('Explicit empty allowlist differs from unrestricted',()=>{
 assert.deepEqual(newSelection(['A'],[]).upgrades,[]);
 assert.equal(newSelection(['A']).upgrades,null);
});
test('Reset from all, some or none then Undo restores exact state',()=>{
 for(const original of [null,[],['A'],['B','A']]){
   const s=newSelection(['B','A'],original),{state,undo:saved}=reset(s);
   assert.deepEqual(state.upgrades,[]);assert.deepEqual(undo(state,saved),s);
 }
});
test('Removed catalog entries cannot return through undo',()=>{
 const s=newSelection(['A','B'],['A','B']),r=reset(s);
 assert.deepEqual(undo(withCatalog(r.state,['B','C']),r.undo).upgrades,['B']);
});
test('Toggle only listed options, no implicit enable or mutation',()=>{
 const all=newSelection(['A']);assert.equal(toggleName(all,'A'),all);
 const s=newSelection(['A','B'],[]);assert.equal(toggleName(s,'Unknown'),s);
 const sel=toggleName(s,'a');assert.deepEqual(sel.upgrades,['A']);assert.deepEqual(toggleName(sel,'A').upgrades,[]);assert.deepEqual(s.upgrades,[]);
});
