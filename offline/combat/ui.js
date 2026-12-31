"use strict";
(function(){
  const api=window.CombatJournal,$=id=>document.getElementById(id);
  let book=api.empty(),rows=[];
  const en={
    unknown:"Последнее состояние неизвестно", "not-observed":"Цель не наблюдалась в указанное время",
    "last-visible":"Последний раз видел цель", "last-defeat":"Последнее подтверждённое убийство; таймер неизвестен",
    "recorded-only":"Записанный остаток (без обратного отсчёта)", estimated:"Расчётный остаток от наблюдения",
    "expired-recheck":"Время по расчёту истекло — нужно проверить, респавн не подтверждён."
  };
  const errors={
    invalid_entry:"Некорректная запись.", explicit_confirmation_required:"Выберите состояние и подтвердите наблюдение.",
    invalid_observation_time:"Укажите корректное время не в будущем.",invalid_text:"Проверьте длину заметки и точки.",
    scope_required:"Укажите поле или точку.",no_fixed_timer_for_target:"Для этой цели не предусмотрен расчёт таймера.",
    invalid_visible_seconds:"Введите положительный целый видимый остаток в секундах.",invalid_time_basis:"Укажите основу отсчёта.",
    invalid_journal:"Неверный формат журнала.",duplicate_or_conflicting_observation:"В это время для этой цели и точки уже есть запись.",
    journal_full:"Журнал достиг лимита в 2000 записей.",invalid_utc_day:"Укажите корректную дату UTC."
  };
  const err=e=>errors[e.message]||"Не удалось прочитать данные. Проверьте формат.";
  function opt(select,value,label){const o=document.createElement("option");o.value=value;o.textContent=label||value;select.append(o);}
  for(const name of api.targets)opt($("target"),name);
  for(const name of api.amuletTypes)opt($("amulet"),name);
  function timeNow(){
    const d=new Date();$("at").value=new Date(d.getTime()-d.getTimezoneOffset()*60000).toISOString().slice(0,19);
  }
  function updateControls(){
    const allowed=api.allowCooldown($("target").value);
    const option=[...$("kind").options].find(o=>o.value==="cooldown");
    option.disabled=!allowed;
    if(!allowed&&$("kind").value==="cooldown")$("kind").value="unknown";
    $("cooldownBox").hidden=$("kind").value!=="cooldown";
    $("targetHelp").textContent=allowed?
      "Можно записать только непосредственно видимый остаток; никаких стандартных длительностей нет.":
      "Для этой цели только наблюдения/убийства, без расчёта таймера.";
    $("confirmed").checked=false;
  }
  function render(){
    const now=Date.now();
    try{
      const latest=api.read(book,now);
      $("latest").textContent=latest.length?latest.map(e=>{
        const head=e.target+(e.scope?" — "+e.scope:"")+" • "+new Date(e.at).toLocaleString();
        let text=en[e.status]||e.status;
        if(e.status==="estimated")text+=": "+e.remaining+" сек.";
        else if(e.status==="recorded-only")text+=": "+e.seconds+" сек. на момент записи.";
        return head+"\n"+text+(e.note?"\n"+e.note:"");
      }).join("\n\n"):"Нет данных.";
      const totals=api.daily(book,$("day").value,now);
      $("daily").textContent=Object.entries(totals).length?
        Object.entries(totals).map(([name,n])=>name+": "+n).join("\n")+
          "\nТолько ваши подтверждённые записи по UTC; это не подтверждение игровой награды.":
        "Нет подтверждённых записей за выбранную дату UTC.";
    }catch(e){$("latest").textContent=err(e);$("daily").textContent=err(e);}
  }
  $("target").addEventListener("change",updateControls);
  $("kind").addEventListener("change",updateControls);
  for(const id of ["scope","at","seconds","basis","note"])$(id).addEventListener("input",()=>$("confirmed").checked=false);
  $("now").addEventListener("click",()=>{timeNow();$("confirmed").checked=false;});
  $("record").addEventListener("click",()=>{
    try{
      const at=new Date($("at").value).toISOString();
      const entry={target:$("target").value,scope:$("scope").value,kind:$("kind").value,at,
        note:$("note").value,confirmed:$("confirmed").checked,seconds:Number($("seconds").value),basis:$("basis").value};
      book=api.add(book,entry);
      $("notice").textContent="Запись сохранена в текущем журнале.";
      $("confirmed").checked=false;
      $("note").value="";
      $("replace").checked=false;
      render();
    }catch(e){$("notice").textContent=err(e);}
  });
  $("refresh").addEventListener("click",render);
  $("day").addEventListener("change",render);
  $("export").addEventListener("click",()=>{
    $("json").value=JSON.stringify(book,null,2);$("replace").checked=false;
    $("importNotice").textContent="JSON сформирован; сохраните его вручную.";
  });
  $("json").addEventListener("input",()=>$("replace").checked=false);
  $("import").addEventListener("click",()=>{
    if(!$("replace").checked){$("importNotice").textContent="Подтвердите замену журнала.";return;}
    try{
      const next=api.validate(JSON.parse($("json").value),Date.now());
      book=next;$("replace").checked=false;$("importNotice").textContent="Журнал восстановлен.";render();
    }catch(e){$("replace").checked=false;$("importNotice").textContent=err(e)+" Текущий журнал сохранён.";}
  });
  function addRow(){
    const row=document.createElement("div");row.className="stat";
    const refs={};
    for(const [key,caption,type] of [
      ["name","Статистика","text"],["current","Текущий","number"],["candidate","Новый","number"],
      ["unit","Единица","text"],["prefer","Предпочтение","select"]]){
      const label=document.createElement("label");label.textContent=caption;
      const field=document.createElement(type==="select"?"select":"input");
      if(type==="select"){opt(field,"","Выберите");opt(field,"higher","Больше");opt(field,"lower","Меньше");}
      else{field.type=type;if(type==="number")field.step="any";else field.maxLength=key==="name"?64:16;}
      field.setAttribute("aria-label",caption);field.addEventListener("input",()=>$("amuletConfirmed").checked=false);
      refs[key]=field;label.append(field);row.append(label);
    }
    const del=document.createElement("button");del.type="button";del.textContent="Убрать";
    del.addEventListener("click",()=>{rows=rows.filter(r=>r.row!==row);row.remove();$("amuletConfirmed").checked=false;});
    row.append(del);$("stats").append(row);rows.push({row,refs});$("amuletConfirmed").checked=false;
  }
  $("statAdd").addEventListener("click",()=>{if(rows.length<25)addRow();});
  $("amulet").addEventListener("change",()=>$("amuletConfirmed").checked=false);
  $("compare").addEventListener("click",()=>{
    const number=e=>e.value.trim()===""?NaN:Number(e.value);
    const r=api.compare({type:$("amulet").value,confirmed:$("amuletConfirmed").checked,
      stats:rows.map(({refs:x})=>({name:x.name.value,unit:x.unit.value,current:number(x.current),candidate:number(x.candidate),prefer:x.prefer.value}))});
    const names={incomplete:"Не хватает подтверждённых сопоставимых данных.",tradeoff:"Размен характеристик: решите вручную.",
      candidate:"Новый не хуже по указанным числовым характеристикам и лучше хотя бы по одной.",
      current:"Текущий не хуже по указанным числовым характеристикам и лучше хотя бы по одной.",
      equal:"Указанные числовые характеристики равны."};
    $("comparison").textContent=[names[r.outcome],...r.stats.map(s=>s.name+": "+s.current+" → "+s.candidate+" "+s.unit+
      " ("+(s.verdict==="improved"?"лучше":s.verdict==="worse"?"хуже":"равно")+")")].join("\n");
  });
  addRow();timeNow();$("day").value=new Date().toISOString().slice(0,10);updateControls();render();
})();
