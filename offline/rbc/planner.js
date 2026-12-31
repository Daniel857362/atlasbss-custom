/* Offline decision aid: no game API, storage, network, timers or output side effects. */
(function (root, factory) {
  "use strict";
  if (typeof module === "object" && module.exports) module.exports = factory();
  else root.RBCPlanner = factory();
})(typeof globalThis === "object" ? globalThis : this, function () {
  "use strict";
  const names = Object.freeze(("Baby Basic Bear Bomber Brave Bubble Bucko Bumble Buoyant Carpenter Cobalt Commander Cool Crimson Demo Demon Diamond Digital Exhausted Festive Fire Frosty Fuzzy Gummy Hasty Honey Lion Looker Music Ninja Photon Precise Puppy Rad Rage Rascal Riley Shocked Shy Spicy Stubborn Tabby Tadpole Vector Vicious Windy").split(" "));
  const bases = {Digital:18,Vicious:14,Tabby:9,Music:8,Bear:8,Fuzzy:8,Photon:7,Vector:6,Precise:6,Spicy:6,Tadpole:6,Buoyant:6};
  const bonus = {Red:{Precise:8,Spicy:8,Riley:4,Fire:3},Blue:{Buoyant:8,Tadpole:8,Bucko:4,Bubble:4},White:{Vector:8,Gummy:8,Carpenter:6,Photon:5}};
  const modes = Object.freeze({balanced:Object.freeze([50,50]),rounds:Object.freeze([80,20]),cogs:Object.freeze([20,80])});
  const prompts = Object.freeze(["quest","bee","upgrade"]);
  const txt = v => typeof v === "string" ? v.trim() : "";
  const norm = v => txt(v).normalize("NFKC").toLowerCase();
  const whole = (v, max=Number.MAX_SAFE_INTEGER) => Number.isSafeInteger(v) && v >= 0 && v <= max;
  const object = v => v !== null && typeof v === "object" && !Array.isArray(v);
  const own = (o,k) => Object.prototype.hasOwnProperty.call(o,k);
  function preset(color) {
    if (!own(bonus,color)) throw Error("Неизвестный цвет пресета.");
    return Object.fromEntries(names.map(n => [n, (bases[n]||1)+(bonus[color][n]||0)]));
  }
  function canonical(name) {
    const key = norm(name).replace(/\s+bee$/i,"");
    return names.find(n => n.toLowerCase()===key) || null;
  }
  function finish(status,reason,choices={}) {return {status,reason,choices};}
  function rank(kind, raw, input, settings) {
    const rejected=[], ranked=[]; let incomplete=false;
    if (!Array.isArray(raw)) return {pick:null,ranked,rejected,reroll:false,reason:"Варианты для этого экрана не введены."};
    for (let i=0;i<raw.length;i++){
      const row=raw[i]; const name=txt(row?.name);
      let err = !name ? "нет названия" : null;
      const cost = row?.cost;
      if (!err && row.available === false) err="недоступен по твоей отметке";
      if (!err && !whole(cost)) err="неизвестна цена: укажи 0 только для бесплатного варианта";
      if (!err && cost>settings.budget) err="после покупки останется меньше резерва";
      let score=null, level=null, explanation="";
      if (!err && kind==="bee") {
        const cname=canonical(name), p=cname===null?null:settings.bees[cname];
        if (!whole(p,20)) err="нужен известный вид пчелы и приоритет 0–20";
        else if (row.level!==undefined && !whole(row.level,100)) err="уровень должен быть целым 0–100";
        else {score=p;level=row.level??0;explanation="приоритет "+p+"/20; уровень "+level+" разрешает ничью";}
      } else if (!err) {
        if (kind==="upgrade" && settings.allowed!==null && !settings.allowed.has(norm(name))) err="вне выбранного списка улучшений";
        if (!err && (!whole(row.progress,10) || !whole(row.economy,10))) err="нужны обе оценки 0–10";
        if (!err) {
          score = (row.progress*settings.weights[0]+row.economy*settings.weights[1])/100;
          explanation=row.progress+" × "+settings.weights[0]+"% + "+row.economy+" × "+settings.weights[1]+"% = "+score+"/10";
        }
      }
      if (err) {
        if (!["недоступен по твоей отметке","после покупки останется меньше резерва","вне выбранного списка улучшений"].includes(err)) incomplete=true;
        rejected.push({name:name||"Вариант "+(i+1),reason:err});
      }
      else ranked.push({name,score,cost,level,order:i,explanation});
    }
    ranked.sort((a,b)=>b.score-a.score || (b.level??0)-(a.level??0) || a.cost-b.cost || a.order-b.order);
    const pick=ranked[0]??null;
    let reason=pick ? "Первый выбор: "+pick.name+". "+pick.explanation+"." : "Подходящего подтверждённого варианта нет.";
    // One manually entered prompt only; no clicks, no implicit counter or rollover.
    let reroll=false, rerollReason="";
    const rr=input.rerolls?.[kind], max=kind==="bee"?20:10;
    if (!rr || rr.enabled!==true) rerollReason="Совет о перебросе выключен.";
    else if (!txt(input.sessionId)||rr.sessionId!==input.sessionId||rr.round!==input.round) rerollReason="Счётчик не подтверждён для этой попытки и раунда.";
    else if (!whole(rr.used)||!whole(rr.limit)||!whole(rr.price)||!whole(rr.below,max)) rerollReason="Нужны введённые вручную лимит, число использований, цена и порог.";
    else if (rr.used>=rr.limit) rerollReason="Лимит перебросов исчерпан.";
    else if (rr.price>settings.budget) rerollReason="Цена переброса затрагивает резерв Cogs.";
    else if (!pick || incomplete) rerollReason="Неполный список или нет доступного выбора: реши вручную, не трать Cogs по этому совету.";
    else if (pick.score>=rr.below) rerollReason="Лучший вариант уже не ниже порога.";
    else {reroll=true;rerollReason="Можно вручную рассмотреть один переброс за "+rr.price+" Cogs: лучший результат "+pick.score+" ниже порога "+rr.below+". Новый вариант не гарантирован.";}
    return {pick,ranked,rejected,reason,reroll,rerollReason};
  }
  function evaluate(input) {
    if(!object(input)) return finish("invalid","Нужен снимок, введённый вручную.");
    if(input.paused===true) return finish("paused","Пауза: никаких предложений.");
    if(input.paused!==undefined && typeof input.paused!=="boolean") return finish("invalid","Проверь значение паузы.");
    if(!whole(input.round) || input.round<1) return finish("invalid","Укажи номер раунда (целое число от 1).");
    if(input.phase==="finished") return finish("finished","Испытание завершено. Планировщик не получает и не выдаёт наград.");
    if(input.phase==="running") return finish("running","Раунд идёт. Продолжай текущую задачу; покупок и перебросов не предлагаю.");
    const setup=input.phase==="setup" && input.round===1 && input.roundComplete===false;
    if(!setup && (input.phase!=="between" || input.roundComplete!==true)) return finish("unconfirmed","Нужно подтвердить окончание раунда или указать подготовку к первому. Ничего не предлагаю.");
    const target=input.stopAfter??0;
    if(!whole(target)) return finish("invalid","Целевой раунд: 0 (без цели) или положительное целое.");
    if(!setup && target>0 && input.round>=target) return finish("target","Раунд "+input.round+" завершён, цель "+target+" достигнута. Если хочешь закончить, сделай это вручную.");
    const strat=input.strategy??"balanced"; const color=input.color??"Red";
    if(typeof strat!=="string"||typeof color!=="string"||!own(modes,strat)||!own(bonus,color)) return finish("invalid","Неизвестная стратегия или цвет.");
    if(!whole(input.cogs)||!whole(input.reserve)) return finish("invalid","Укажи текущие Cogs и неприкосновенный остаток.");
    if(!object(input.offers)) return finish("invalid","Нужны варианты с открытого экрана.");
    if(input.upgrades!=null && (!Array.isArray(input.upgrades)||input.upgrades.some(n=>!txt(n)))) return finish("invalid","Выбери список разрешённых улучшений либо отключи фильтр.");
    if(input.bees!==undefined&&!object(input.bees)) return finish("invalid","Приоритеты пчёл: пары «имя: число 0–20».");
    const bees=preset(color);
    for(const [name,v] of Object.entries(input.bees||{})) {
      const n=canonical(name); if(!n||!whole(v,20)) return finish("invalid","Неверный приоритет или неизвестный вид: "+name+".");
      bees[n]=v;
    }
    const selected=input.prompt==null?prompts:[input.prompt];
    if(!selected.every(k=>prompts.includes(k))) return finish("invalid","Неизвестный тип выбора.");
    const settings={bees,weights:modes[strat],budget:Math.max(0,input.cogs-input.reserve),allowed:input.upgrades==null?null:new Set(input.upgrades.map(norm))};
    const choices=Object.fromEntries(selected.map(k=>[k,rank(k,input.offers[k],input,settings)]));
    return finish("review","Доступно сверх резерва: "+settings.budget+" Cogs. Сравнение для одного открытого экрана; после любого выбора обнови остаток и варианты.",choices);
  }
  // A separate human checklist. It does not purchase and never suggests a batch.
  function reviewDrive(input, offer) {
    const no = why=>({suggest:false,reason:why});
    const state=evaluate({...input,offers:{},prompt:"quest"});
    if (state.status!=="review") return no(state.reason);
    if (input.phase!=="between" || input.roundComplete!==true) return no("Магазин: только после подтверждённого окончания раунда.");
    const types=["Red Drive","Blue Drive","White Drive","Glitched Drive"];
    if(!object(offer)||!types.includes(offer.name)||offer.enabled!==true) return no("Этот тип Drive не разрешён вручную.");
    if(offer.onlyCogsConfirmed!==true) return no("Проверь, что цена целиком в Cogs и все остальные условия выполнены. Иначе решай вручную.");
    if(!txt(input.sessionId)||offer.sessionId!==input.sessionId||offer.round!==input.round) return no("Предложение не подтверждено для текущего раунда и попытки.");
    if(!whole(offer.cost)||!whole(offer.remaining)||!whole(offer.owned)||!whole(offer.target))return no("Введи цену, оставшийся лимит магазина, количество в инвентаре и желаемое количество.");
    if(offer.owned>=offer.target) return no("Желаемое количество уже достигнуто.");
    if(offer.remaining<1) return no("В текущем предложении не осталось доступных покупок.");
    if(offer.cost>Math.max(0,input.cogs-input.reserve))return no("Покупка затронет резерв Cogs.");
    return {suggest:true,reason:"Можно вручную рассмотреть 1 × "+offer.name+" по введённой цене "+offer.cost+" Cogs. Остаток: "+(input.cogs-offer.cost)+". После покупки перепроверь цену и лимит; это не автоматическая покупка."};
  }
  return Object.freeze({evaluate,preset,names,modes,reviewDrive});
});