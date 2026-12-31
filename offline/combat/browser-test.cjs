"use strict";
// Uses an isolated temporary browser profile and a local copy, no game access.
const fs=require("node:fs"),os=require("node:os"),path=require("node:path"),cp=require("node:child_process"),url=require("node:url");
const executable=process.argv[2];
if(!executable||!path.isAbsolute(executable)||!fs.existsSync(executable))throw Error("Supply browser's full executable path.");
const parent=fs.realpathSync(os.tmpdir()),temp=fs.mkdtempSync(path.join(parent,"combat-smoke-"));
function driver(){
  const checks=[],$=id=>document.getElementById(id);
  const set=(id,value)=>{const e=$(id);if(typeof value==="boolean")e.checked=value;else e.value=value;e.dispatchEvent(new Event("input",{bubbles:true}));e.dispatchEvent(new Event("change",{bubbles:true}));};
  const check=(name,ok)=>{if(!ok)throw Error(name);checks.push(name);};
  const report=document.createElement("pre");report.id="combat-smoke";
  try{
    check("opens actual page",!!window.CombatJournal&&$("target").options.length>=18&&getComputedStyle($("cooldownBox")).display==="none");
    set("target","Ladybug");set("scope","Field A");set("kind","cooldown");set("seconds","900");set("basis","wall");
    check("visible cooldown inputs",getComputedStyle($("cooldownBox")).display!=="none");
    $("record").click();check("unconfirmed rejected",$("latest").textContent==="Нет данных.");
    set("confirmed",true);$("record").click();
    check("first manual timer stored",$("latest").textContent.includes("Field A")&&$("latest").textContent.includes("Расчётный остаток"));
    set("scope","Field B");set("basis","unknown");set("confirmed",true);$("record").click();
    check("two locations, unknown basis no countdown",$("latest").textContent.includes("Field B")&&$("latest").textContent.includes("без обратного отсчёта"));
    set("target","Aphid");
    check("Aphid has no timer",Array.from($("kind").options).find(o=>o.value==="cooldown").disabled&&$("cooldownBox").hidden);
    set("target","Vicious Bee");set("kind","defeat");set("scope","");set("confirmed",true);$("record").click();
    check("manual UTC defeat count",$("daily").textContent.includes("Vicious Bee: 1"));
    $("record").click();check("second click does not duplicate",$("daily").textContent.includes("Vicious Bee: 1"));
    $("export").click();const saved=$("json").value;
    check("JSON exported",JSON.parse(saved).entries.length===3);
    $("json").value="{}";set("replace",true);$("import").click();
    check("invalid import preserves current journal",$("latest").textContent.includes("Field B")&&$("importNotice").textContent.includes("Текущий журнал сохранён"));
    $("json").value=saved;set("replace",true);$("import").click();
    check("validated import",$("importNotice").textContent.includes("восстановлен"));
    const inputs=$("stats").querySelectorAll("input");inputs[0].value="Sample";inputs[1].value="4";inputs[2].value="5";inputs[3].value="%";
    $("compare").click();check("comparison requires confirmation",$("comparison").textContent.includes("Не хватает"));
    $("stats").querySelector("select").value="higher";set("amuletConfirmed",true);$("compare").click();check("explicit numeric comparison",$("comparison").textContent.includes("Новый не хуже"));
    $("statAdd").click();check("extra stat invalidates confirmation",!$("amuletConfirmed").checked&&$("stats").children.length===2);
    report.dataset.status="pass";report.textContent=checks.length+" actual browser checks.";
  }catch(e){report.dataset.status="fail";report.textContent="After "+checks.length+": "+e.message;}
  document.body.append(report);
}
try{
  for(const f of ["journal.js","ui.js"])fs.copyFileSync(path.join(__dirname,f),path.join(temp,f));
  fs.writeFileSync(path.join(temp,"index.html"),fs.readFileSync(path.join(__dirname,"index.html"),"utf8").replace("</body>",'<script src="driver.js"></script></body>'));
  fs.writeFileSync(path.join(temp,"driver.js"),"("+driver.toString()+")()");
  const result=cp.spawnSync(executable,["--headless=new","--no-first-run","--no-default-browser-check","--disable-gpu",
    "--disable-background-networking","--disable-component-update","--disable-sync","--disable-extensions","--disk-cache-size=1",
    "--user-data-dir="+path.join(temp,"profile"),"--dump-dom",url.pathToFileURL(path.join(temp,"index.html")).href],
    {encoding:"utf8",timeout:35000,maxBuffer:4*1024*1024,windowsHide:true});
  if(result.error)throw result.error;
  const match=/<pre id="combat-smoke" data-status="(pass|fail)">([^<]*)<\/pre>/.exec(result.stdout);
  if(!match)throw Error("Browser did not report outcome. Exit "+result.status);
  if(match[1]!=="pass")throw Error(match[2]);console.log(match[2]);
}finally{
  const actual=fs.realpathSync(temp);
  if(path.dirname(actual)===parent&&path.basename(actual).startsWith("combat-smoke-"))
    fs.rmSync(actual,{recursive:true,force:true,maxRetries:4,retryDelay:200});
}
