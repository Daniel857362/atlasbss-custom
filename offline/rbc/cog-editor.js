/* Offline manual comparison. No Roblox client, network or gameplay actions. */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.RbcCog = factory();
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';
  const keyOf = s => s.trim().normalize('NFC').toLowerCase();
  function names(input) {
    if (!Array.isArray(input)) return [];
    const unique = new Map();
    for (const raw of input) {
      if (typeof raw !== 'string') continue;
      const name = raw.trim().normalize('NFC');
      if (name && !unique.has(keyOf(name))) unique.set(keyOf(name), name);
    }
    return [...unique.values()].sort((a,b) => a.localeCompare(b, 'en', {numeric:true, sensitivity:'base'}) || (a < b ? -1 : a > b ? 1 : 0));
  }
  function newSelection(catalog = [], upgrades = null) {
    const list = names(catalog);
    const chosen = new Set(names(upgrades).map(keyOf));
    return {catalog:list, upgrades:Array.isArray(upgrades) ? list.filter(n => chosen.has(keyOf(n))) : null};
  }
  function withCatalog(state, list) { return newSelection(list, state.upgrades); }
  function toggleName(state, name) {
    if (typeof name !== 'string' || state.upgrades === null) return state;
    const canonical = state.catalog.find(n => keyOf(n) === keyOf(name));
    if (!canonical) return state;
    const next = new Set(state.upgrades);
    if (next.has(canonical)) next.delete(canonical); else next.add(canonical);
    return newSelection(state.catalog, [...next]);
  }
  function reset(state) { return {state:newSelection(state.catalog, []), undo:newSelection(state.catalog,state.upgrades)}; }
  function undo(state,saved) { return saved ? newSelection(state.catalog,saved.upgrades) : state; }
  function numeric(value) {
    if (typeof value === 'string') {
      value = value.trim().replace(',','.');
      if (!/^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$/.test(value)) return null;
      value = Number(value);
    }
    return typeof value === 'number' && Number.isFinite(value) ? value : null;
  }
  // Each row is an explicitly transcribed stat from BOTH offers, in identical units.
  // Never infer that a missing stat is zero, or that higher/lower is desirable.
  function compare(input = {}) {
    const verdict = (code, reason, rows = []) => ({code, reason, rows});
    if (input.keepOld === true) return verdict('keep','Включено «Оставить старый»: предложение не меняет рекомендацию.');
    if (input.complete !== true) return verdict('review','Сначала сверь все показатели и единицы обоих амулетов.');
    if (!Array.isArray(input.rows) || input.rows.length === 0) return verdict('review','Добавь хотя бы один показатель.');
    const seen = new Set(), details = [];
    for (const row of input.rows) {
      const label = typeof row?.name === 'string' ? row.name.trim() : '';
      const dir = row?.direction, a = numeric(row?.old), b = numeric(row?.next);
      if (!label || seen.has(keyOf(label)) || (dir !== 'higher' && dir !== 'lower') || a === null || b === null)
        return verdict('review','Проверь строки: нужны уникальное название, направление и оба числа. Пустое поле не равно нулю.');
      seen.add(keyOf(label));
      const better = a === b ? 0 : (dir === 'higher' ? b > a : b < a) ? 1 : -1;
      details.push({name:label,old:a,next:b,change:better});
    }
    const gain = details.some(r => r.change === 1), loss = details.some(r => r.change === -1);
    if (gain && loss) return verdict('review','Есть и улучшение, и ухудшение. Реши, какой показатель важнее.',details);
    if (gain) return verdict('better','Новый лучше хотя бы по одному показателю и не хуже по остальным введённым.',details);
    return verdict('keep',loss ? 'Новый хуже хотя бы по одному показателю и ни по одному не лучше.' : 'Показатели равны: преимущества у нового нет.',details);
  }
  function mount(host, options = {}) {
    if (!host || !host.ownerDocument) throw new TypeError('Expected DOM element');
    const d = host.ownerDocument;
    const key = 'rbc.manual.upgradeSelection.v1';
    let storage; try { storage = options.storage === undefined ? d.defaultView.localStorage : options.storage; } catch (_) {}
    let state = newSelection(), previous = null;
    try {
      const data = JSON.parse(storage?.getItem(key) || 'null');
      if (data && Array.isArray(data.catalog) && (Array.isArray(data.upgrades) || data.upgrades === null)) state=newSelection(data.catalog,data.upgrades);
    } catch (_) {}
    const wrapper = d.createElement('section'); wrapper.className = 'rbc-cog';
    wrapper.innerHTML = '<section><h2>Улучшения</h2><p>Введи видимые названия, по одному на строку. Список задаёшь ты; справочник игры не загружается.</p><label>Список названий<textarea data-id="source" rows="3" placeholder="Одно название на строку"></textarea></label> <button type="button" data-id="apply">Обновить список</button><p><label><input type="checkbox" data-id="filter"> Ограничить выбор отмеченными улучшениями</label></p><label>Поиск <input type="search" data-id="search"></label> <button type="button" data-id="reset">Reset All</button><p data-id="counter" aria-live="polite"></p><div data-id="list"></div><small data-id="save"></small></section><section><h2>Сравнение Cog Amulet</h2><p>Перепиши все показатели со старого и предложенного амулетов. Для процентов вводи число без знака %. Не сравнивай множитель с процентами.</p><div data-id="rows"></div><button type="button" data-id="add">+ Показатель</button><p><label><input type="checkbox" data-id="complete"> Я сверил все показатели и единицы обоих амулетов</label><br><label><input type="checkbox" data-id="keep"> Всегда оставлять старый</label></p><h3>Рекомендация</h3><p data-id="verdict" aria-live="polite"></p><ul data-id="details"></ul><small>Ни один амулет не принимается или отклоняется автоматически.</small></section>';
    host.appendChild(wrapper);
    const el = key => wrapper.querySelector('[data-id="' + key + '"]');
    const source=el('source'), list=el('list'), rows=el('rows');
    const texts={review:'Сравнить вручную',keep:'Оставить старый',better:'Новый лучше'};
    source.value=state.catalog.join('\n');
    function emit() {
      try {
        if (!storage) throw Error();
        storage.setItem(key,JSON.stringify(state)); el('save').textContent='Список сохранён в этом браузере.';
      } catch (_) { el('save').textContent='Сохранение в этом браузере недоступно: список действует до закрытия страницы.'; }
      if (typeof options.onUpgradesChange === 'function') options.onUpgradesChange(state.upgrades?.slice() ?? null);
    }
    function drawSelection() {
      const all = state.upgrades === null;
      el('filter').checked=!all; el('reset').textContent=previous ? 'Undo' : 'Reset All';
      el('counter').textContent=all ? 'Без фильтра: можно любое улучшение.' : 'Выбрано: ' + state.upgrades.length + ' / ' + state.catalog.length + (state.upgrades.length===0 ? '. Ни одно не разрешено.' : '.');
      const term=keyOf(el('search').value);
      list.replaceChildren();
      for (const name of state.catalog.filter(n => keyOf(n).includes(term))) {
        const label=d.createElement('label'), box=d.createElement('input');
        box.type='checkbox'; box.checked=all || state.upgrades.includes(name); box.disabled=all;
        box.onchange=() => { previous=null; state=toggleName(state,name); drawSelection(); emit(); };
        label.append(box, d.createTextNode(' '+name)); list.appendChild(label);
      }
      if (!list.childElementCount) list.textContent=state.catalog.length ? 'Совпадений нет.' : 'Список пока пуст.';
    }
    el('search').oninput=drawSelection;
    el('apply').onclick=() => { previous=null; state=withCatalog(state,source.value.split(/\r?\n/)); source.value=state.catalog.join('\n'); drawSelection(); emit(); };
    el('filter').onchange=() => { previous=null; state=newSelection(state.catalog,el('filter').checked ? state.catalog : null); drawSelection(); emit(); };
    el('reset').onclick=() => { if(previous){state=undo(state,previous); previous=null;} else {const r=reset(state);state=r.state;previous=r.undo;} drawSelection();emit(); };
    function rowInput(node) {
      const get = k => node.querySelector('[data-cell="'+k+'"]').value;
      return {name:get('name'),old:get('old'),next:get('next'),direction:get('direction')};
    }
    function drawVerdict() {
      const v=compare({rows:[...rows.children].map(rowInput),complete:el('complete').checked,keepOld:el('keep').checked});
      el('verdict').textContent=texts[v.code]+'. '+v.reason; el('details').replaceChildren();
      for (const r of v.rows) {
        const li=d.createElement('li'); li.textContent=r.name+': '+r.old+' → '+r.next+' ('+({1:'лучше',0:'так же','-1':'хуже'})[r.change]+')'; el('details').appendChild(li);
      }
    }
    function editedRows() { el('complete').checked=false; drawVerdict(); }
    function addRow() {
      const row=d.createElement('fieldset');
      row.innerHTML='<legend>Показатель</legend><label>Название <input data-cell="name" type="text"></label><label>Старый <input data-cell="old" inputmode="decimal"></label><label>Новый <input data-cell="next" inputmode="decimal"></label><label>Что лучше <select data-cell="direction"><option value="">Выбери</option><option value="higher">Больше</option><option value="lower">Меньше</option></select></label><button type="button">Убрать</button>';
      row.oninput=editedRows; row.onchange=editedRows; row.querySelector('button').onclick=()=>{row.remove();editedRows();};
      rows.appendChild(row); editedRows(); return row;
    }
    el('add').onclick=()=>{const r=addRow();r.querySelector('input').focus();};
    el('keep').onchange=drawVerdict; el('complete').onchange=drawVerdict;
    drawSelection(); addRow();
    return {getUpgrades:()=>state.upgrades?.slice() ?? null,destroy:()=>wrapper.remove()};
  }
  return {compare,names,newSelection,withCatalog,toggleName,reset,undo,mount};
});
