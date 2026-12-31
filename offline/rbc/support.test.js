"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const api = require("./support.js");
let passed = 0;
function clone(x) { return JSON.parse(JSON.stringify(x)); }
function fresh() { return clone(api.example); }
function check(name, run) {
  try { run(); passed++; console.log("PASS " + name); }
  catch (e) { console.error("FAIL " + name); throw e; }
}
function scenario(name, mutate, verify) {
  check(name, () => {
    const x = fresh();
    mutate(x);
    verify(api.evaluate(x), x);
  });
}
function status(s, why) {
  return r => {
    assert.equal(r.status, s);
    assert.equal(r.reason, why);
    assert.deepEqual(r.recommendations, []);
  };
}
function block(planId, reason) {
  return r => {
    assert.ok(r.blocked.some(b => b.id === planId && b.reason === reason),
      JSON.stringify(r.blocked));
    assert.ok(!r.recommendations.some(b => b.id === planId));
    assert.ok(!r.alternatives.some(b => b.id === planId));
  };
}
function receipt(round, planId = "booster-option", category = "booster", costs = {sampleBooster:1}, receiptId = "r1") {
  return {round, planId, category, costs, receiptId};
}
check("empty/untyped input", () => status("invalid","invalid_input")(api.evaluate(null)));
scenario("default sample explicitly approved", () => {}, r => {
  assert.equal(r.status,"ready");
  assert.deepEqual(r.recommendations.map(o => o.id), ["booster-option"]);
  assert.deepEqual(r.alternatives.map(o => o.id), ["material-option","stacker-option"]);
  assert.deepEqual(r.remaining,{sessionUses:4, roundUses:1});
  assert.equal(r.recommendations[0].resources[0].quantityAfter,3);
  assert.equal(r.recommendations[0].resources[0].budgetAfter,1);
});
for (const phase of ["running","finished","unknown","inactive",undefined,"Complete"]) {
  scenario("locks non-intermission phase " + phase, x => { x.phase=phase; },
    status("locked","confirmed_intermission_required"));
}
for (const paused of [true,undefined,null,0]) {
  scenario("locks pause not explicitly false " + paused, x => { x.paused=paused; },
    status("locked","confirmed_intermission_required"));
}
for (const complete of [false,undefined,"true",1]) {
  scenario("locks round not explicitly confirmed " + complete, x => { x.roundComplete=complete; },
    status("locked","confirmed_intermission_required"));
}
scenario("missing session", x => { delete x.sessionId; }, status("invalid","invalid_session_or_round"));
scenario("invalid round", x => {x.round=2.2;}, status("invalid","invalid_session_or_round"));
scenario("disabled", x => {x.support.enabled=false;}, status("disabled","support_not_enabled"));
scenario("minimum round", x => {x.round=2;}, status("locked","minimum_round_not_reached"));
scenario("negative budget", x => {x.support.perRoundLimit=-1;}, status("invalid","invalid_configuration"));
scenario("undefined overall budget", x => {delete x.support.sessionLimit;}, status("invalid","invalid_configuration"));
scenario("session cap zero", x => {x.support.sessionLimit=0;}, status("budget_exhausted","session_or_round_limit_reached"));
scenario("round cap zero", x => {x.support.perRoundLimit=0;}, status("budget_exhausted","session_or_round_limit_reached"));
scenario("missing ledger", x => {delete x.support.history;}, status("invalid","history_confirmation_required"));
scenario("ledger not reconfirmed", x => {x.support.history.confirmed=false;}, status("invalid","history_confirmation_required"));
scenario("different ledger session", x => {x.support.history.sessionId="different";}, status("invalid","history_confirmation_required"));
scenario("duplicate receipt", x => {x.support.history.entries=[receipt(3),receipt(4)];}, status("invalid","history_confirmation_required"));
scenario("future receipt", x => {x.support.history.entries=[receipt(6)];}, status("invalid","history_confirmation_required"));
scenario("receipt missing actual cost", x => {x.support.history.entries=[receipt(3)]; delete x.support.history.entries[0].costs;}, status("invalid","history_confirmation_required"));
scenario("malformed history quantity", x => {x.support.history.entries=[receipt(3,"booster-option","booster",{sampleBooster:-1})];}, status("invalid","history_confirmation_required"));
scenario("spent in current round", x => {x.support.history.entries=[receipt(5)];}, status("budget_exhausted","session_or_round_limit_reached"));
scenario("past round does not consume current round limit", x => {x.support.history.entries=[receipt(4)];}, r => {
  assert.equal(r.status,"ready");
  assert.deepEqual(r.remaining,{sessionUses:3,roundUses:1});
  assert.equal(r.recommendations[0].id,"booster-option");
  assert.equal(r.recommendations[0].resources[0].quantityAfter,3);
  assert.equal(r.recommendations[0].resources[0].budgetAfter,0);
});
scenario("every category counts overall budget", x => {x.support.sessionLimit=1; x.support.history.entries=[receipt(4,"material-option","material",{sampleMaterial:1})];},
  status("budget_exhausted","session_or_round_limit_reached"));
scenario("duplicate plan in same intermission even when overall round cap increased", x => {
  x.support.perRoundLimit=2; x.support.history.entries=[receipt(5)];
}, block("booster-option","already_recorded_this_round"));
scenario("duplicate plan ID rejected", x => {x.support.plans.push(clone(x.support.plans[0]));}, status("invalid","invalid_or_duplicate_plan_id"));
scenario("malformed priority", x => {x.support.plans[0].priority="10";}, block("material-option","invalid_plan"));
scenario("RBC materials disabled, other categories independent", x => {x.support.categories.material.enabled=false;}, block("material-option","category_disabled"));
scenario("missing RBC materials opt-in not inferred from global flag", x => {
  delete x.support.categories.material;
  x.globalMaterialsEnabled=true;
}, block("material-option","category_disabled"));
scenario("booster allowlist", x => {x.support.plans[1].allowed=false;}, block("booster-option","plan_not_allowed"));
scenario("undefined cooldown", x => {delete x.support.plans[1].cooldownReady;}, block("booster-option","cooldown_not_confirmed_ready"));
scenario("explicit cooldown false", x => {x.support.plans[1].cooldownReady=false;}, block("booster-option","cooldown_not_confirmed_ready"));
scenario("minimum category round", x => {x.support.categories.booster.minimumRound=6;}, block("booster-option","plan_minimum_round_not_reached"));
scenario("minimum option round", x => {x.support.plans[1].minimumRound=6;}, block("booster-option","plan_minimum_round_not_reached"));
scenario("minimum round inclusive", x => {x.support.plans[1].minimumRound=x.round;}, r=>assert.equal(r.recommendations[0].id,"booster-option"));
scenario("category budget", x => {x.support.categories.booster.sessionLimit=1; x.support.history.entries=[receipt(4,"other-booster")];}, block("booster-option","category_session_limit_reached"));
scenario("plan budget", x => {x.support.plans[1].sessionLimit=1; x.support.history.entries=[receipt(4)];}, block("booster-option","plan_session_limit_reached"));
scenario("unknown inventory", x => {delete x.support.resources.sampleBooster;}, block("booster-option","inventory_or_resource_limit_unconfirmed:sampleBooster"));
scenario("unknown resource budget", x => {delete x.support.resources.sampleBooster.sessionLimit;}, block("booster-option","inventory_or_resource_limit_unconfirmed:sampleBooster"));
scenario("reserve protects inventory", x => {x.support.resources.sampleBooster.quantity=1;}, block("booster-option","insufficient_available_inventory:sampleBooster"));
scenario("exact reserve allowed", x => {x.support.resources.sampleBooster.quantity=2;}, r=>assert.equal(r.recommendations[0].resources[0].quantityAfter,1));
scenario("historical spend not subtracted from current inventory again", x => {
  x.support.resources.sampleBooster.quantity=2; x.support.history.entries=[receipt(4)];
}, r=>assert.equal(r.recommendations[0].resources[0].quantityAfter,1));
scenario("same resource under another plan counts against budget", x => {
  x.support.resources.sampleBooster.sessionLimit=1; x.support.history.entries=[receipt(4,"other-id","material")];
}, block("booster-option","resource_session_limit_reached:sampleBooster"));
scenario("cost must be explicitly confirmed", x => {x.support.plans[1].costConfirmed=false;}, block("booster-option","costs_unconfirmed"));
scenario("negative cost cannot be a spend", x => {x.support.plans[1].costs.sampleBooster=-1;}, block("booster-option","costs_unconfirmed"));
scenario("protected sticker", x => {x.support.plans[2].stacker.stickerProtected=true;}, block("stacker-option","sticker_or_ticket_unconfirmed"));
scenario("unchecked sticker", x => {delete x.support.plans[2].stacker.stickerApproved;}, block("stacker-option","sticker_or_ticket_unconfirmed"));
scenario("unknown ticket cost", x => {x.support.plans[2].stacker.ticketCostConfirmed=false;}, block("stacker-option","sticker_or_ticket_unconfirmed"));
scenario("ticket spend not approved", x => {x.support.plans[2].stacker.ticketSpendApproved=false;}, block("stacker-option","ticket_spend_not_approved"));
scenario("stacker inconsistent ticket cost", x => {x.support.plans[2].stacker.ticketCost=2;}, block("stacker-option","stacker_cost_mismatch"));
scenario("stacker inconsistent sticker amount", x => {x.support.plans[2].costs.sampleSticker=2;}, block("stacker-option","stacker_cost_mismatch"));
scenario("stacker unconfirmed extra resource", x => {x.support.plans[2].costs.sampleBooster=1;}, block("stacker-option","stacker_cost_mismatch"));
scenario("stacker no ticket cost confirmed and no spend", x => {
  delete x.support.plans[2].costs.ticket; x.support.plans[2].stacker.ticketCost=0; x.support.plans[2].stacker.ticketSpendApproved=false;
  delete x.support.resources.ticket;
}, r=>assert.ok(r.alternatives.some(a=>a.id==="stacker-option" && a.resources.length===1)));
scenario("ticket reserve", x => {x.support.resources.ticket.reserve=15;}, block("stacker-option","insufficient_available_inventory:ticket"));
scenario("ticket session budget", x => {x.support.resources.ticket.sessionLimit=1; x.support.history.entries=[receipt(4,"other-plan","material",{ticket:1})];},
  block("stacker-option","resource_session_limit_reached:ticket"));
scenario("all categories disabled", x => {for(const c of Object.values(x.support.categories)) c.enabled=false;}, status("none","no_eligible_option"));
scenario("priority ties sorted deterministically", x => {
  x.support.plans.forEach(p=>p.priority=10); x.support.plans.reverse();
}, r=>assert.equal(r.recommendations[0].id,"booster-option"));
scenario("one recommendation, alternatives not spending cumulatively", x => {
  x.support.plans[0].costs={sampleBooster:1}; x.support.resources.sampleBooster.quantity=2;
}, r=>{
  assert.equal(r.recommendations.length,1);
  assert.ok(r.alternatives.some(a=>a.id==="material-option"));
  assert.equal(r.recommendations[0].resources[0].quantityAfter,1);
});
check("stateless, does not mutate explicit snapshot", () => {
  const x = fresh(); const original=clone(x);
  assert.deepEqual(api.evaluate(x),api.evaluate(x));
  assert.deepEqual(x,original);
});
check("new session with newly confirmed history starts independent budget", () => {
  const x = fresh(); x.support.history.entries=[receipt(5)];
  assert.equal(api.evaluate(x).status,"budget_exhausted");
  x.sessionId="new-session";
  assert.equal(api.evaluate(x).status,"invalid");
  x.support.history={sessionId:"new-session",confirmed:true,entries:[]};
  assert.equal(api.evaluate(x).status,"ready");
});
check("browser UMD export and local interface smoke", () => {
  const files = name => fs.readFileSync(path.join(__dirname,name),"utf8");
  const html = files("support.html");
  assert.match(html, /<script src="support\.js"><\/script>/);
  assert.doesNotMatch(html,/<script[^>]+src="https?:/);
  const elements = {};
  for (const id of ["snapshot","output","sampleNotice","review","sample","blank"]) {
    elements[id]={value:"",textContent:"",handlers:{},addEventListener(type, cb){this.handlers[type]=cb;}};
    assert.ok(html.includes('id="' + id + '"'));
  }
  const context=vm.createContext({document:{getElementById:id=>elements[id]}});
  context.window=context;
  vm.runInContext(files("support.js"),context);
  assert.ok(context.RBCSupport);
  const inline=html.match(/<script>\s*([\s\S]*?)<\/script>/)[1];
  vm.runInContext(inline,context);
  elements.review.handlers.click();
  assert.match(elements.output.textContent,/Заблокировано/);
  elements.sample.handlers.click();
  elements.review.handlers.click();
  assert.match(elements.output.textContent,/Демонстрационные данные/);
  assert.match(elements.output.textContent,/Example booster/);
  elements.snapshot.value="{";
  elements.snapshot.handlers.input();
  elements.review.handlers.click();
  assert.match(elements.output.textContent,/Неверный формат JSON/);
  elements.blank.handlers.click();
  assert.equal(elements.snapshot.value,"{");
  assert.match(elements.output.textContent,/сначала исправьте JSON/);
  const x = fresh();
  x.support.resources.sampleBooster.quantity=7;
  x.support.history.entries=[receipt(4)];
  elements.snapshot.value=JSON.stringify(x);
  elements.snapshot.handlers.input();
  elements.blank.handlers.click();
  const after=JSON.parse(elements.snapshot.value);
  assert.equal(after.support.resources.sampleBooster.quantity,7);
  assert.deepEqual(after.support.history.entries,x.support.history.entries);
  assert.equal(after.support.history.confirmed,false);
  assert.equal(after.support.plans[1].cooldownReady,false);
  assert.equal(after.support.plans[1].allowed,true);
  elements.review.handlers.click();
  assert.match(elements.output.textContent,/Заблокировано/);
});
console.log("PASS " + passed + " offline support scenarios.");
