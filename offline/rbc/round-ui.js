(() => {
  "use strict";
  const P=globalThis.RBCPlanner, $=id=>document.getElementById(id);
  const el=(tag,text,klass)=>{const e=document.createElement(tag);if(text!=null)e.textContent=text;if(klass)e.className=klass;return e;};
  const num=e=>e.value.trim()===""?null:Number(e.value);
  const prefs=Object.fromEntries(["Red","Blue","White"].map(c=>[c,P.preset(c)]));
  const rows={quest:[],bee:[],upgrade:[]}, rr={quest:{},bee:{},upgrade:{}};
  const rrIds=["used","limit","price","below"];
  let kind=$("prompt").value;
  const clearResult=()=>{$("output").replaceChildren(el("p","Данные изменились. Нажми «Сравнить варианты»."));};
  function renderBees(){
    const color=$("color").value;
    $("bees").replaceChildren(...P.names.map(n=>{
      const label=el("label",n);const f=el("input");
      f.type="number";f.min=0;f.max=20;f.step=1;f.value=prefs[color][n]??"";
      f.addEventListener("input",()=>{prefs[color][n]=num(f);});
      label.append(f);return label;
    }));
  }
  function newOption(d={}){
    const row=el("div",null,"offer"), model={};
    function field(key,title,options){
      const label=el("label",title), f=el(options?"select":"input");
      if(options){
        for(const n of ["",...P.names]){
          const o=el("option",n||"Выбери вид");o.value=n;f.append(o);
        }
      } else if(key!=="name"){
        f.type="number";f.step=1;f.min=0;
        if(key==="economy"||key==="progress")f.max=10;if(key==="level")f.max=100;
      }
      f.value=d[key]??"";model[key]=f;label.append(f);row.append(label);
    }
    field("name",kind==="bee"?"Вид пчелы":"Название",kind==="bee");
    if(kind==="bee") field("level","Уровень (необязательно)");
    else {field("progress","Продвижение /10");field("economy","Экономика /10");}
    field("cost","Цена, Cogs");
    const del=el("button","Убрать");del.type="button";del.setAttribute("aria-label","Убрать этот вариант");
    del.onclick=()=>{row.remove();clearResult();};row.append(del);row.dataFields=model;$("rows").append(row);
  }
  function rowData(){
    return Array.from($("rows").children,row=>Object.fromEntries(Object.entries(row.dataFields)
      .map(([k,f])=>[k,k==="name"?f.value.trim():num(f)])
      .filter(([k,v])=>k!=="level"||v!==null)));
  }
  function renderOptions(){
    $("rows").replaceChildren();
    for(const d of rows[kind].length?rows[kind]:[{},{}]) newOption(d);
    $("offerHelp").textContent=kind==="bee"?"Выбери предложенные виды. Уровень необязателен; цена должна быть указана, даже если она 0.":"Оцени каждое предложение от 0 до 10. Укажи видимую цену; введи 0 только для бесплатного варианта.";
    const r=rr[kind];$("rrEnabled").checked=r.enabled===true;
    for(const k of rrIds) $(k).value=r[k]??(k==="limit"?0:"");
    $("below").max=kind==="bee"?20:10;
  }
  function rerollData(){return Object.fromEntries([["enabled",$("rrEnabled").checked],...rrIds.map(k=>[k,num($(k))])]);}
  function input(){
    const round=num($("round")), sessionId=$("session").value.trim();
    return {phase:$("phase").value,sessionId,round,roundComplete:$("complete").checked,paused:$("paused").checked,strategy:$("strategy").value,color:$("color").value,
      cogs:num($("cogs")),reserve:num($("reserve")),stopAfter:num($("target")),prompt:kind,bees:{...prefs[$("color").value]},
      upgrades:$("filter").checked?$("whitelist").value.split(/\r?\n/).map(s=>s.trim()).filter(Boolean):null,offers:{[kind]:rowData()},
      rerolls:{[kind]:{...rerollData(),sessionId,round}}};
  }
  function renderResult(state, heading, prompt){
    const out=$("output");out.replaceChildren();
    if(heading)out.append(el("h3",heading));
    out.append(el("p",state.reason));
    const c=state.choices[prompt];if(!c)return;
    out.append(el("p",c.reason,"good"));
    if(c.ranked.length){const ol=el("ol");for(const opt of c.ranked)ol.append(el("li",opt.name+" · "+opt.explanation+" · "+opt.cost+" Cogs"));out.append(ol);}
    if(c.rejected.length){const ul=el("ul");for(const opt of c.rejected)ul.append(el("li",opt.name+": "+opt.reason));out.append(el("p","Не вошли в сравнение:"),ul);}
    out.append(el("p",c.rerollReason,c.reroll?"warning":"sub"));
  }
  $("prompt").onchange=()=>{
    rows[kind]=rowData();rr[kind]=rerollData();kind=$("prompt").value;renderOptions();clearResult();
  };
  $("add").onclick=()=>{newOption();clearResult();};
  $("run").onclick=()=>renderResult(P.evaluate(input()),"",kind);
  $("color").onchange=()=>{renderBees();clearResult();};
  for(const id of ["round","session"])$(id).addEventListener("input",()=>{
    for(const key of Object.keys(rows))rows[key]=[];
    $("rows").replaceChildren();newOption();newOption();
    $("cogs").value="";resetDrive();
    for(const r of Object.values(rr)){delete r.used;delete r.price;}
    $("used").value="";$("price").value="";$("complete").checked=false;
  });
  function resetDrive(){for(const id of ["driveCost","driveLimit","driveStock","driveGoal"])$(id).value="";$("driveEnable").checked=false;$("driveConfirm").checked=false;$("driveResult").textContent="Пока ничего не проверено.";}
  $("drive").onchange=resetDrive;
  $("reviewDrive").onclick=()=>{
    const s=input(); const o={name:$("drive").value,enabled:$("driveEnable").checked,onlyCogsConfirmed:$("driveConfirm").checked,sessionId:s.sessionId,round:s.round,
      cost:num($("driveCost")),remaining:num($("driveLimit")),owned:num($("driveStock")),target:num($("driveGoal"))};
    const result=P.reviewDrive(s,o);$("driveResult").textContent=result.reason;
  };
  document.addEventListener("input",e=>{if(e.target.id!=="restore"){clearResult();$("driveResult").textContent="Данные изменились. Проверь предложение заново.";}});
  $("demo").onclick=()=>{
    const s={phase:"between",round:3,roundComplete:true,strategy:"balanced",cogs:30,reserve:15,prompt:"quest",offers:{quest:[
      {name:"Учебный A",progress:8,economy:4,cost:0},{name:"Учебный B",progress:5,economy:8,cost:0},{name:"Учебный C",progress:9,economy:9,cost:20}]}};
    renderResult(P.evaluate(s),"Только пример: 30 Cogs, резерв 15, баланс 50/50","quest");
  };
  function validPrefs(p){
    return p&&p.format==="rbc-offline-preferences-v1"&&Object.hasOwn(P.modes,p.strategy)&&["Red","Blue","White"].includes(p.color)
      &&(p.reserve===null||Number.isSafeInteger(p.reserve)&&p.reserve>=0)&&Number.isSafeInteger(p.stopAfter)&&p.stopAfter>=0
      &&typeof p.filter==="boolean"&&typeof p.whitelist==="string"&&p.whitelist.length<=20000&&p.bees&&["Red","Blue","White"].every(c=>
        p.bees[c]&&P.names.every(n=>Number.isSafeInteger(p.bees[c][n])&&p.bees[c][n]>=0&&p.bees[c][n]<=20));
  }
  $("save").onclick=()=>{
    const p={format:"rbc-offline-preferences-v1",strategy:$("strategy").value,color:$("color").value,reserve:num($("reserve")),stopAfter:num($("target")),filter:$("filter").checked,whitelist:$("whitelist").value,bees:prefs};
    if(!validPrefs(p)){$("fileStatus").textContent="Настройки не сохранены. Проверь приоритеты, резерв, цель и список.";return;}
    const url=URL.createObjectURL(new Blob([JSON.stringify(p,null,2)],{type:"application/json"}));
    const a=el("a");a.href=url;a.download="rbc-preferences.json";document.body.append(a);a.click();a.remove();
    setTimeout(()=>URL.revokeObjectURL(url),2000);
    $("fileStatus").textContent="Запрошено локальное сохранение настроек. Счётчики попытки не включены.";
  };
  $("restore").onchange=async e=>{
    const f=e.target.files[0];if(!f)return;
    try{
      if(f.size>100000) throw Error();
      const p=JSON.parse(await f.text());if(!validPrefs(p))throw Error();
      for(const c of ["Red","Blue","White"])for(const n of P.names)prefs[c][n]=p.bees[c][n];
      $("strategy").value=p.strategy;$("color").value=p.color;$("reserve").value=p.reserve??"";$("target").value=p.stopAfter;
      $("filter").checked=p.filter;$("whitelist").value=p.whitelist;renderBees();clearResult();$("fileStatus").textContent="Личные настройки восстановлены.";
    }catch{$("fileStatus").textContent="Файл не распознан. Настройки не изменены.";}finally{e.target.value="";}
  };
  renderBees();renderOptions();
})();