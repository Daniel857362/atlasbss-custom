"use strict";
// Tests a temporary copy in an isolated hidden browser profile; no game interaction.
const fs=require("node:fs"), os=require("node:os"), path=require("node:path"), cp=require("node:child_process");
const browser=process.argv[2];if(!browser||!path.isAbsolute(browser)||!fs.existsSync(browser))throw Error("Supply browser's absolute executable path.");
const parent=fs.realpathSync(os.tmpdir()), temp=fs.mkdtempSync(path.join(parent,"rbc-equip-smoke-"));const profile=path.join(temp,"profile");
const driver=()=>{
  const tests=[],$=id=>document.getElementById(id);
  const check=(name,v)=>{if(!v)throw Error(name);tests.push(name)};
  function set(id,v){const e=$(id);if(typeof v==="boolean")e.checked=v;else e.value=v;e.dispatchEvent(new Event("input",{bubbles:true}));}
  function result(s){$("review").click();return $("output").textContent.includes(s);}
  const report=document.createElement("pre");report.id="equipment-smoke";
  try{
    check("six color-specific preference controls",["mask","tool"].every(k=>["Blue","Red","White"].every(c=>!!$(k+c))));
    check("default off and five/four thresholds",!$("maskEnabled").checked&&!$("toolEnabled").checked&&$("maskMin").value==="5"&&$("toolMin").value==="4");
    set("round","5");set("phase","between");set("complete",true);set("color","Red");set("maskEnabled",true);set("maskCurrent","Fire Mask");set("maskOwn2",true);set("maskConfirmed",true);
    check("owned red mask",result("вручную рассмотреть Demon Mask"));
    set("maskOwn2",false);check("invalidated ownership",!$("maskConfirmed").checked&&result("Сверь и подтверди"));
    set("maskConfirmed",true);check("missing item no purchase",result("не покупать"));
    set("toolEnabled",true);set("toolCurrent","Petal Wand");set("toolOwn0",true);set("toolConfirmed",true);check("separate tool",result("вручную рассмотреть Dark Scythe"));
    set("pEnabled",true);set("pStacks","10");check("observed precision",result("10/10 Precision"));
    set("phase","running");set("gEnabled",true);set("gVisible","yes");check("no equipment review mid-round",result("Раунд идёт")&&result("Gold Cogmower виден"));
    set("round","7");check("new round clears observation",!$("complete").checked&&$("gVisible").value===""&&$("pStacks").value==="");
    set("paused",true);check("pause blocks",result("Пауза: никаких рекомендаций"));
    report.dataset.status="pass";report.textContent=tests.length+" browser checks: "+tests.join("; ");
  }catch(e){report.dataset.status="fail";report.textContent="After "+tests.length+": "+e.message;}
  document.body.append(report);
};
try {
 for(const name of ["equipment.js","equipment-ui.js"])fs.copyFileSync(path.join(__dirname,name),path.join(temp,name));
 const html=fs.readFileSync(path.join(__dirname,"equipment.html"),"utf8");
 fs.writeFileSync(path.join(temp,"index.html"),html.replace("</body>",'<script src="driver.js"></script></body>'));
 fs.writeFileSync(path.join(temp,"driver.js"),"("+driver.toString()+")()");
 const result=cp.spawnSync(browser,["--headless=new","--no-first-run","--no-default-browser-check","--disable-gpu","--disable-background-networking","--disable-component-update","--disable-sync","--disable-extensions","--disk-cache-size=1","--user-data-dir="+profile,"--dump-dom",require("node:url").pathToFileURL(path.join(temp,"index.html")).href],{encoding:"utf8",timeout:35000,maxBuffer:4*1024*1024,windowsHide:true});
 if(result.error)throw result.error;
 const match=/<pre id="equipment-smoke" data-status="(pass|fail)">([^<]*)<\/pre>/.exec(result.stdout);
 if(!match)throw Error("Browser did not report outcome. Exit "+result.status);
 if(match[1]!=="pass")throw Error(match[2]);console.log(match[2]);
}finally{
 const actual=fs.realpathSync(temp);
 if(path.dirname(actual)===parent&&path.basename(actual).startsWith("rbc-equip-smoke-"))
  fs.rmSync(actual,{recursive:true,force:true,maxRetries:4,retryDelay:200});
}