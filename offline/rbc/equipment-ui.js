(() => {
  "use strict";
  const P=globalThis.RBCEquipment,$=id=>document.getElementById(id);
  const el=(tag,text=null)=>{const e=document.createElement(tag);if(text!==null)e.textContent=text;return e;};
  function label(title,field,check=false){const l=el("label");if(check){l.className="check";l.append(field,document.createTextNode(title));}else l.append(document.createTextNode(title),field);return l;}
  function check(id){const e=el("input");e.type="checkbox";e.id=id;return e;}
  function number(id,min,max,value){const e=el("input");e.type="number";e.id=id;e.min=min;e.max=max;e.step=1;e.value=value;return e;}
  function select(id,options,current=""){const e=el("select");e.id=id;for(const [v,t] of options){const o=el("option",t);o.value=v;e.append(o);}e.value=current;return e;}
  function config(type,title){
    const d=P.defaults[type], names=P.items[type], box=$(type);
    box.append(el("h3",title),label("Показывать рекомендации",check(type+"Enabled"),true),label("Минимальный раунд",number(type+"Min",4,25,d.min)));
    for(const c of P.colors)box.append(label("Best "+c+" "+(type==="mask"?"Mask":"Tool"),select(type+c,names.map(n=>[n,n]),d.byColor[c])));
    box.append(label("Надето сейчас",select(type+"Current",[["","Не знаю"],...names.map(n=>[n,n]),["Other","Другая вещь / ничего"]],"")));
    const own=el("fieldset");own.append(el("legend","Уже имеющиеся вещи"));
    for(const [i,n] of names.entries())own.append(label(n,check(type+"Own"+i),true));
    own.append(label("Подтверждаю список",check(type+"Confirmed"),true));box.append(own);
    for(const [i] of names.entries())$(type+"Own"+i).oninput=()=>{$(type+"Confirmed").checked=false;};
  }
  config("mask","Маска");config("tool","Инструмент");
  const val=id=>$(id).value, yes=id=>$(id).checked, num=id=>val(id).trim()===""?null:Number(val(id));
  function collect(type){
    return {enabled:yes(type+"Enabled"),min:num(type+"Min"),current:val(type+"Current"),ownershipConfirmed:yes(type+"Confirmed"),byColor:Object.fromEntries(P.colors.map(c=>[c,val(type+c)])),owned:P.items[type].filter((_,i)=>yes(type+"Own"+i))};
  }
  function evaluate(){
    const snapshot={round:num("round"),phase:val("phase"),color:val("color"),roundComplete:yes("complete"),paused:yes("paused"),mask:collect("mask"),tool:collect("tool"),precision:{enabled:yes("pEnabled"),min:num("pMin"),stacks:num("pStacks")},gold:{enabled:yes("gEnabled"),max:num("gMax"),visible:val("gVisible")==="yes"?true:val("gVisible")==="no"?false:null}};
    const r=P.evaluate(snapshot);
    $("output").textContent=["mask","tool","precision","gold"].map((k,i)=>["Маска","Инструмент","Precision","Gold Cogmower"][i]+": "+r[k].reason).join("\n\n");
  }
  $("review").onclick=evaluate;
  $("round").oninput=$("phase").oninput=()=>{$("complete").checked=false;$("pStacks").value="";$("gVisible").value="";};
  document.addEventListener("input",()=>$("output").textContent="Данные изменились. Проверь заново.");
})();