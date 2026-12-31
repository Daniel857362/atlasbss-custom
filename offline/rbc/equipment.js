/* Offline manual checklist. No game IO or automatic actions. */
((root,create)=>{
  if(typeof module==="object"&&module.exports)module.exports=create();
  else root.RBCEquipment=create();
})(typeof globalThis==="object"?globalThis:this,()=>{
  "use strict";
  const colors=Object.freeze(["Blue","Red","White"]);
  const items=Object.freeze({mask:Object.freeze(["Diamond Mask","Bubble Mask","Demon Mask","Fire Mask","Gummy Mask","Honey Mask"]),tool:Object.freeze(["Dark Scythe","Gummyballer","Tide Popper","Petal Wand"])});
  const defaults=Object.freeze({
    mask:Object.freeze({enabled:false,min:5,byColor:Object.freeze({Blue:"Diamond Mask",Red:"Demon Mask",White:"Gummy Mask"})}),
    tool:Object.freeze({enabled:false,min:4,byColor:Object.freeze({Blue:"Tide Popper",Red:"Dark Scythe",White:"Gummyballer"})})
  });
  const result=(status,reason,item=null)=>({status,reason,item});
  const integer=(n,min,max=Number.MAX_SAFE_INTEGER)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
  function environment(s){
    if (!s||typeof s!=="object"||Array.isArray(s)) return "Нет введённого состояния.";
    if(s.paused===true)return "Пауза: никаких рекомендаций.";
    if(s.paused!==false)return "Состояние паузы не указано.";
    if(!["between","running"].includes(s.phase))return "Фаза не подтверждена или испытание завершено.";
    if(s.phase==="between"&&s.roundComplete!==true)return "Окончание раунда не подтверждено.";
    if(!integer(s.round,1))return "Укажи раунд, который рассматриваешь.";
    return null;
  }
  function review(s,type){
    const reason=environment(s);if(reason)return result("wait",reason);
    if(s.phase!=="between")return result("wait","Раунд идёт. Проверь комплект в подтверждённом перерыве.");
    if(!colors.includes(s.color))return result("unknown","Укажи актуальный цвет задачи.");
    if(!Object.hasOwn(items,type))return result("unknown","Неизвестный тип экипировки.");
    const conf=s[type];if(!conf||conf.enabled!==true)return result("off","Рекомендации выключены.");
    if(!integer(conf.min,4,25))return result("unknown","Минимальный раунд должен быть 4–25.");
    if(s.round<conf.min)return result("wait","Для этого типа задан более поздний раунд.");
    const target=conf.byColor?.[s.color];
    if(!items[type].includes(target))return result("unknown","Не выбрана допустимая вещь для этого цвета.");
    if(typeof conf.current!=="string"||!conf.current.trim())return result("unknown","Укажи, чем уже экипирован игрок.");
    if(conf.current===target)return result("keep","Уже выбран нужный предмет: "+target,target);
    if(conf.ownershipConfirmed!==true||!Array.isArray(conf.owned)||conf.owned.some(x=>!items[type].includes(x)))return result("unknown","Сверь и подтверди список уже имеющихся вещей.");
    if(!conf.owned.includes(target))return result("keep","Предпочтительный предмет не подтверждён во владении. Оставь нынешний комплект; не покупать.",null);
    return result("review","Можно вручную рассмотреть "+target+". Убедись, что смена доступна в игровом интерфейсе. Это не экипировка.",target);
  }
  function precision(s){
    const issue=environment(s);if(issue)return result("wait",issue);
    const p=s.precision;
    if(!p||p.enabled!==true)return result("off","Отметка Precision отключена.");
    if(!integer(p.min,1,15))return result("unknown","Порог Precision: 1–15.");
    if(s.round<p.min)return result("wait","Минимальный раунд Precision ещё не достигнут.");
    if(!integer(p.stacks,0,10))return result("unknown","Не введены видимые стаки Precision (0–10).");
    if(p.stacks===10)return result("observed","На твоём снимке 10/10 Precision. Сохранение стаков не подтверждено.");
    return result("observed","На твоём снимке "+p.stacks+"/10 Precision. Это показание, а не поддержание баффа.");
  }
  function gold(s){
    const issue=environment(s);if(issue)return result("wait",issue);
    const g=s.gold;
    if(!g||g.enabled!==true)return result("off","Отметка Gold Cogmower отключена.");
    if(!integer(g.max,1,22))return result("unknown","Максимальный раунд Gold Cogmower: 1–22.");
    if(s.round>g.max)return result("wait","Раунд выше заданного максимума.");
    if(s.phase!=="running")return result("wait","Не оцениваю наличие моба вне активного раунда.");
    if(g.visible!==true&&g.visible!==false)return result("unknown","Факт появления не подтверждён.");
    return result("observed",g.visible?"Ты отметил, что Gold Cogmower виден. Его наличие/результат боя не проверялись.":"На твоём снимке Gold Cogmower не отмечен. Это не доказательство его отсутствия.");
  }
  function evaluate(s){
    return {mask:review(s,"mask"),tool:review(s,"tool"),precision:precision(s),gold:gold(s)};
  }
  return Object.freeze({colors,items,defaults,review,precision,gold,evaluate});
});