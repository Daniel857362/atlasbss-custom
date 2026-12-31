/* Manual Combat notebook: user observations only, no game integration. */
(function(root,factory){
  "use strict";
  if(typeof module==="object"&&module.exports)module.exports=factory();
  else root.CombatJournal=factory();
})(typeof globalThis!=="undefined"?globalThis:this,function(){
  "use strict";
  const boss=["Commando Chick","Coconut Crab","Tunnel Bear","King Beetle","Stump Snail"];
  const mobs=["Ladybug","Rhino Beetle","Spider","Mantis","Scorpion","Werewolf"];
  const event=["Aphid","Vicious Bee","Windy Bee","Mondo Chick","Snowbear","Robo Party","Ant Challenge","Other"];
  const targets=Object.freeze([...boss,...mobs,...event]);
  const timerTargets=new Set([...boss,...mobs]);
  const mobTargets=new Set(mobs);
  const kinds=Object.freeze(["visible","not-observed","defeat","cooldown","unknown"]);
  const amuletTypes=Object.freeze(["King Beetle Amulet","Shell Amulet","Ant Amulet"]);
  const text=(x,max)=>typeof x==="string"&&x.length<=max&&!/[\u0000-\u001f]/.test(x);
  const validTime=t=>typeof t==="string"&&Number.isFinite(Date.parse(t))&&new Date(t).toISOString()===t;
  const maxDuration=31536000; // Validation bound only, not a game cooldown.
  function empty(){return {schema:1,entries:[]};}
  function targetKey(x){return JSON.stringify([x.target,x.scope.toLowerCase()]);}
  function entryKey(x){return JSON.stringify([targetKey(x),x.at]);}
  function normalize(entry,now){
    if(!entry||typeof entry!=="object"||Array.isArray(entry)||!Number.isFinite(now))
      throw Error("invalid_entry");
    const {target,kind,confirmed}=entry;
    if(!targets.includes(target)||!kinds.includes(kind)||confirmed!==true)
      throw Error("explicit_confirmation_required");
    if(!validTime(entry.at)||Date.parse(entry.at)>now)throw Error("invalid_observation_time");
    if(!text(entry.scope,80)||!text(entry.note,300))throw Error("invalid_text");
    const scope=entry.scope.trim();
    if((mobTargets.has(target)||target==="Other")&&!scope)throw Error("scope_required");
    const result={target,kind,scope,at:entry.at,note:entry.note.trim(),confirmed:true};
    if(kind==="cooldown"){
      if(!timerTargets.has(target))throw Error("no_fixed_timer_for_target");
      if(!Number.isSafeInteger(entry.seconds)||entry.seconds<=0||entry.seconds>maxDuration)
        throw Error("invalid_visible_seconds");
      if(!["wall","unknown"].includes(entry.basis))throw Error("invalid_time_basis");
      result.seconds=entry.seconds;result.basis=entry.basis;
    }
    return result;
  }
  function validate(book,now){
    if(!book||book.schema!==1||!Array.isArray(book.entries)||book.entries.length>2000)
      throw Error("invalid_journal");
    const seen=new Set(),entries=[];
    for(const raw of book.entries){
      const e=normalize(raw,now),k=entryKey(e);
      if(seen.has(k))throw Error("duplicate_or_conflicting_observation");
      seen.add(k);entries.push(e);
    }
    return {schema:1,entries};
  }
  function add(book,entry,now=Date.now()){
    const valid=validate(book,now),e=normalize(entry,now);
    if(valid.entries.length>=2000)throw Error("journal_full");
    if(valid.entries.some(x=>entryKey(x)===entryKey(e)))throw Error("duplicate_or_conflicting_observation");
    return {schema:1,entries:[...valid.entries,e]};
  }
  function read(book,now=Date.now()){
    const {entries}=validate(book,now);
    const latest=new Map();
    for(const e of entries){
      const k=targetKey(e);
      if(!latest.has(k)||latest.get(k).at<e.at)latest.set(k,e);
    }
    return [...latest.values()].sort((a,b)=>a.target.localeCompare(b.target)||a.scope.localeCompare(b.scope)).map(e=>{
      let status=e.kind,remaining=null;
      if(e.kind==="cooldown"){
        if(e.basis==="wall"){
          remaining=Math.max(0,Math.ceil(e.seconds-(now-Date.parse(e.at))/1000));
          status=remaining>0?"estimated":"expired-recheck";
        }else status="recorded-only";
      }else if(e.kind==="defeat")status="last-defeat";
      else if(e.kind==="visible")status="last-visible";
      return {...e,status,remaining};
    });
  }
  function daily(book,selectedDay,now=Date.now()){
    const {entries}=validate(book,now);
    if(typeof selectedDay!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(selectedDay)||
      !validTime(selectedDay+"T00:00:00.000Z"))throw Error("invalid_utc_day");
    const totals={};
    for(const e of entries){
      if(e.kind==="defeat"&&e.at.slice(0,10)===selectedDay)totals[e.target]=(totals[e.target]||0)+1;
    }
    return totals;
  }
  function compare(input){
    if(!input||!amuletTypes.includes(input.type)||input.confirmed!==true||
       !Array.isArray(input.stats)||!input.stats.length||input.stats.length>25)
      return {outcome:"incomplete",stats:[]};
    const names=new Set(),stats=[];
    let better=0,worse=0;
    for(const row of input.stats){
      if(!row||!text(row.name,64)||!row.name.trim()||!text(row.unit,16)||
        !Number.isFinite(row.current)||!Number.isFinite(row.candidate)||
        Math.abs(row.current)>1e12||Math.abs(row.candidate)>1e12||
        !["higher","lower"].includes(row.prefer))return {outcome:"incomplete",stats:[]};
      const name=row.name.trim(),key=name.toLowerCase();
      if(names.has(key))return {outcome:"incomplete",stats:[]};
      names.add(key);
      const delta=row.candidate-row.current;
      const preference=Math.sign(delta)*(row.prefer==="higher"?1:-1);
      if(preference>0)better++;
      if(preference<0)worse++;
      stats.push({name,unit:row.unit.trim(),current:row.current,candidate:row.candidate,
        delta,verdict:preference>0?"improved":preference<0?"worse":"equal"});
    }
    return {outcome:better&&worse?"tradeoff":better?"candidate":worse?"current":"equal",stats};
  }
  return Object.freeze({targets,kinds,amuletTypes,allowCooldown:name=>timerTargets.has(name),
    needsScope:name=>mobTargets.has(name)||name==="Other",empty,validate,add,read,daily,compare});
});
