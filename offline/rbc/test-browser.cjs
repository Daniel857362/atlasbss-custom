"use strict";
// Run with: node test-browser.cjs <absolute path to Chrome / Edge / Chromium>
const fs=require("node:fs"), os=require("node:os"), path=require("node:path"), cp=require("node:child_process");
const browser=process.argv[2];if(!browser||!path.isAbsolute(browser)||!fs.existsSync(browser))throw Error("Supply the absolute browser executable path.");
const parent=fs.realpathSync(os.tmpdir()), temp=fs.mkdtempSync(path.join(parent,"rbc-local-smoke-"));const profile=path.join(temp,"profile");
try {
  for(const name of ["planner.js","round-ui.js","browser-checks.js"])fs.copyFileSync(path.join(__dirname,name),path.join(temp,name));
  const html=fs.readFileSync(path.join(__dirname,"index.html"),"utf8");
  fs.writeFileSync(path.join(temp,"index.html"),html.replace("</body>",'<script src="browser-checks.js"></script></body>'));
  const r=cp.spawnSync(browser,["--headless=new","--no-first-run","--no-default-browser-check","--disable-gpu","--disable-background-networking","--disable-component-update","--disable-sync","--disable-extensions","--disk-cache-size=1","--user-data-dir="+profile,"--dump-dom",require("node:url").pathToFileURL(path.join(temp,"index.html")).href],{encoding:"utf8",timeout:35000,maxBuffer:4*1024*1024,windowsHide:true});
  if(r.error)throw r.error;
  const match=/<pre id="rbc-test-outcome" data-result="(pass|fail)">([^<]*)<\/pre>/.exec(r.stdout);
  if(!match)throw Error("Browser did not report a DOM test result. Exit "+r.status+".");
  if(match[1]!=="pass")throw Error(match[2]);console.log(match[2]);
}finally{
  const pathCreated=fs.realpathSync(temp);
  if(path.dirname(pathCreated)===parent&&path.basename(pathCreated).startsWith("rbc-local-smoke-"))
    fs.rmSync(pathCreated,{recursive:true,force:true,maxRetries:4,retryDelay:200});
}