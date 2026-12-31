"use strict";
// This file is appended ONLY to an isolated copy by test-browser.cjs.
(() => {
  const tests=[];const $=id=>document.getElementById(id);
  function check(name,value){if(!value)throw Error(name);tests.push(name);}
  function set(id,value,event="input"){const e=$(id);if(typeof value==="boolean")e.checked=value;else e.value=value;e.dispatchEvent(new Event(event,{bubbles:true}));}
  function select(kind){set("prompt",kind,"change");}
  function match(id,s){return $(id).textContent.includes(s);}
  const outcome=document.createElement("pre");outcome.id="rbc-test-outcome";
  try{
    check("46 visible controls for preset",document.querySelectorAll("#bees input").length===46);
    $("demo").click();check("example uses separate values",match("output","Только пример")&&match("output","Первый выбор: Учебный B")&&$("cogs").value==="");
    set("session","A");set("round","3");set("phase","between");set("complete",true);set("cogs","40");set("reserve","15");
    select("bee");let [a,b]=$("rows").children;a.dataFields.name.value="Digital";a.dataFields.cost.value="0";b.dataFields.name.value="Vicious";b.dataFields.cost.value="0";
    $("run").click();check("bee recommendation",match("output","Первый выбор: Digital"));
    const d=[...document.querySelectorAll("#bees label")].find(x=>x.textContent==="Digital").querySelector("input");
    d.value=0;d.dispatchEvent(new Event("input",{bubbles:true}));$("run").click();check("edited preference changes first choice",match("output","Первый выбор: Vicious"));
    set("color","Blue","change");$("run").click();check("independent preset",match("output","Первый выбор: Digital"));set("color","Red","change");
    set("rrEnabled",true);set("used","0");set("limit","1");set("price","1");set("below","18");$("run").click();check("eligible reroll",match("output","рассмотреть один переброс"));
    set("used","1");$("run").click();check("confirmed limit",match("output","исчерпан"));select("upgrade");select("bee");check("round data retained within tab",$("used").value==="1");
    for(const [id,v] of Object.entries({driveCost:"25",driveLimit:"1",driveStock:"1",driveGoal:"3",driveEnable:true,driveConfirm:true}))set(id,v);
    $("reviewDrive").click();check("drive confirmation",match("driveResult","1 × Red Drive"));set("drive","Blue Drive","change");$("reviewDrive").click();check("no inherited opt-in",!$("driveEnable").checked&&match("driveResult","не разрешён"));
    set("target","3");$("run").click();check("target only after completion",match("output","цель 3 достигнута"));
    set("round","4");check("round change clears stale fields",$("used").value===""&&$("cogs").value===""&&$("rows").firstElementChild.dataFields.name.value===""&&!$("complete").checked);
    $("run").click();check("unconfirmed intermission stops",match("output","Нужно подтвердить"));
    set("paused",true);$("run").click();check("pause stops",match("output","Пауза"));
    outcome.dataset.result="pass";outcome.textContent=tests.length+" browser checks: "+tests.join("; ");
  }catch(e){outcome.dataset.result="fail";outcome.textContent="After "+tests.length+" checks: "+e.message;}
  document.body.append(outcome);
})();