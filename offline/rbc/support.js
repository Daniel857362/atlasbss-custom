/* Offline RBC intermission resource advisor. No timers, client, or network APIs. */
(function (root, factory) {
  "use strict";
  const api = factory();
  if (typeof module === "object" && module.exports) module.exports = api;
  else root.RBCSupport = api;
})(typeof globalThis !== "undefined" ? globalThis : this, function () {
  "use strict";

  const categories = ["material", "booster", "stacker"];
  const own = (o, k) => Object.prototype.hasOwnProperty.call(o, k);
  const rec = x => x !== null && typeof x === "object" && !Array.isArray(x);
  const integer = (x, min = 0, max = 1000000000) =>
    Number.isSafeInteger(x) && x >= min && x <= max;
  const id = x => typeof x === "string" &&
    /^[A-Za-z0-9][A-Za-z0-9_.:-]{0,63}$/.test(x) &&
    !["constructor", "prototype"].includes(x);
  const label = x => typeof x === "string" && x.trim().length > 0 && x.length <= 120;
  const sum = (m, k, v) => m.set(k, (m.get(k) || 0) + v);
  const get = (m, k) => m.get(k) || 0;
  const result = (status, reason, extra = {}) => ({
    status, reason, recommendations: [], alternatives: [], blocked: [], ...extra
  });

  // Returns an independent cost list. All spendable resources must be explicitly
  // named and quantities are positive whole units. No zero-cost implied actions.
  function readCosts(raw) {
    if (!rec(raw)) return null;
    const entries = Object.entries(raw);
    if (!entries.length || entries.length > 10) return null;
    if (entries.some(([key, n]) => !id(key) || !integer(n, 1))) return null;
    return entries;
  }

  // History is user-entered and must be reconfirmed before each evaluation.
  // Never synthesize successful uses from a recommendation.
  function readHistory(data, sessionId, round) {
    if (!rec(data) || data.confirmed !== true || data.sessionId !== sessionId ||
        !Array.isArray(data.entries) || data.entries.length > 1000) return null;
    const receipts = new Set(), plans = new Map(), kinds = new Map(), spent = new Map();
    const roundPlans = new Set();
    let thisRound = 0;
    for (const entry of data.entries) {
      if (!rec(entry) || !id(entry.receiptId) || receipts.has(entry.receiptId) ||
          !id(entry.planId) || !categories.includes(entry.category) ||
          !integer(entry.round, 1, round)) return null;
      const costs = readCosts(entry.costs);
      if (!costs) return null;
      receipts.add(entry.receiptId);
      sum(plans, entry.planId, 1);
      sum(kinds, entry.category, 1);
      for (const [key, count] of costs) sum(spent, key, count);
      if (entry.round === round) {
        thisRound++;
        roundPlans.add(entry.planId);
      }
    }
    return {total: receipts.size, thisRound, plans, kinds, spent, roundPlans};
  }

  function stackerFailure(candidate, costs) {
    // No implicit selection, sacrifice, or purchase. Check the exact sticker,
    // verify tickets explicitly (they may cost zero), and forbid unspecified spend.
    const s = candidate.stacker;
    if (!rec(s) || s.stickerApproved !== true || s.stickerProtected !== false ||
        !id(s.stickerResourceId) || !id(s.ticketResourceId) ||
        s.stickerResourceId === s.ticketResourceId ||
        s.ticketCostConfirmed !== true || !integer(s.ticketCost)) {
      return "sticker_or_ticket_unconfirmed";
    }
    const requirements = new Map(costs);
    if (get(requirements, s.stickerResourceId) !== 1 ||
        get(requirements, s.ticketResourceId) !== s.ticketCost ||
        costs.some(([key]) => key !== s.stickerResourceId && key !== s.ticketResourceId)) {
      return "stacker_cost_mismatch";
    }
    if (s.ticketCost > 0 && s.ticketSpendApproved !== true) return "ticket_spend_not_approved";
    return null;
  }

  function evaluate(input) {
    if (!rec(input)) return result("invalid", "invalid_input");
    // Intermission-only. Unknown, paused, omitted fields, active or finished
    // are not equivalent to an observed and explicitly confirmed intermission.
    if (input.phase !== "between" || input.roundComplete !== true || input.paused !== false)
      return result("locked", "confirmed_intermission_required");
    if (!id(input.sessionId) || !integer(input.round, 1, 100000))
      return result("invalid", "invalid_session_or_round");
    const s = input.support;
    if (!rec(s) || s.enabled !== true) return result("disabled", "support_not_enabled");
    if (!integer(s.minimumRound, 1, 100000) || !integer(s.sessionLimit, 0, 1000) ||
        !integer(s.perRoundLimit, 0, 1000) || !rec(s.categories) ||
        !Array.isArray(s.plans) || s.plans.length > 100 || !rec(s.resources)) {
      return result("invalid", "invalid_configuration");
    }
    if (input.round < s.minimumRound) return result("locked", "minimum_round_not_reached");
    const usage = readHistory(s.history, input.sessionId, input.round);
    if (!usage) return result("invalid", "history_confirmation_required");
    const remaining = {
      sessionUses: Math.max(0, s.sessionLimit - usage.total),
      roundUses: Math.max(0, s.perRoundLimit - usage.thisRound)
    };
    if (!remaining.sessionUses || !remaining.roundUses) {
      return result("budget_exhausted", "session_or_round_limit_reached", {remaining});
    }

    // Duplicate plan IDs are ambiguous; never silently merge or choose one.
    const seen = new Set();
    for (const p of s.plans) {
      if (!rec(p) || !id(p.id) || seen.has(p.id)) return result("invalid", "invalid_or_duplicate_plan_id");
      seen.add(p.id);
    }

    const eligible = [], blocked = [];
    for (const p of s.plans) {
      const deny = reason => blocked.push({id: p.id, label: label(p.label) ? p.label : p.id, reason});
      if (!label(p.label) || !categories.includes(p.category) ||
          !integer(p.priority, 1, 10) || !integer(p.sessionLimit, 0, 1000) ||
          !integer(p.minimumRound, 1, 100000)) {
        deny("invalid_plan"); continue;
      }
      const c = own(s.categories, p.category) ? s.categories[p.category] : undefined;
      // Separate explicit RBC settings per category. No inherited/global choice.
      if (!rec(c) || c.enabled !== true) { deny("category_disabled"); continue; }
      if (!integer(c.minimumRound, 1, 100000) || !integer(c.sessionLimit, 0, 1000)) {
        deny("invalid_category_limit"); continue;
      }
      if (p.allowed !== true) { deny("plan_not_allowed"); continue; }
      if (p.cooldownReady !== true) { deny("cooldown_not_confirmed_ready"); continue; }
      if (input.round < Math.max(c.minimumRound, p.minimumRound)) {
        deny("plan_minimum_round_not_reached"); continue;
      }
      if (get(usage.kinds, p.category) >= c.sessionLimit) {
        deny("category_session_limit_reached"); continue;
      }
      if (get(usage.plans, p.id) >= p.sessionLimit) {
        deny("plan_session_limit_reached"); continue;
      }
      // A specific plan is never suggested twice in the same round if its use
      // is already recorded, even if the global round cap is higher.
      if (usage.roundPlans.has(p.id)) { deny("already_recorded_this_round"); continue; }
      const costs = readCosts(p.costs);
      if (!costs) { deny("costs_unconfirmed"); continue; }
      if (p.category === "stacker") {
        const failure = stackerFailure(p, costs);
        if (failure) { deny(failure); continue; }
      }
      if (p.costConfirmed !== true) { deny("costs_unconfirmed"); continue; }
      let failure = null;
      const resources = [];
      for (const [key, count] of costs) {
        const r = own(s.resources, key) ? s.resources[key] : undefined;
        if (!rec(r) || !integer(r.quantity) || !integer(r.reserve) ||
            !integer(r.sessionLimit)) {
          failure = "inventory_or_resource_limit_unconfirmed:" + key; break;
        }
        // Quantity means CURRENT manually observed inventory. Historical uses
        // count against the session budget, not against quantity a second time.
        if (r.quantity - count < r.reserve) {
          failure = "insufficient_available_inventory:" + key; break;
        }
        const used = get(usage.spent, key);
        if (used + count > r.sessionLimit) {
          failure = "resource_session_limit_reached:" + key; break;
        }
        resources.push({
          id: key,
          cost: count,
          quantityAfter: r.quantity - count,
          reserve: r.reserve,
          budgetAfter: r.sessionLimit - used - count
        });
      }
      if (failure) { deny(failure); continue; }
      eligible.push({
        id: p.id, label: p.label, category: p.category, priority: p.priority,
        resources,
        reason: "all_manual_checks_passed"
      });
    }
    eligible.sort((a, b) => b.priority - a.priority || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
    if (!eligible.length) return result("none", "no_eligible_option", {remaining, blocked});
    // Alternatives are independent options, not a batch recommendation; their
    // resources can overlap. Re-enter verified counts/history after any use.
    return result("ready", "review_one_option_manually", {
      remaining, recommendations: [eligible[0]], alternatives: eligible.slice(1), blocked
    });
  }

  const example = {
    sessionId: "example-session", phase: "between", round: 5, roundComplete: true, paused: false,
    support: {
      enabled: true, minimumRound: 3, sessionLimit: 4, perRoundLimit: 1,
      categories: {
        material: {enabled: true, minimumRound: 4, sessionLimit: 2},
        booster: {enabled: true, minimumRound: 5, sessionLimit: 2},
        stacker: {enabled: true, minimumRound: 5, sessionLimit: 1}
      },
      resources: {
        sampleMaterial: {quantity: 10, reserve: 3, sessionLimit: 2},
        sampleBooster: {quantity: 4, reserve: 1, sessionLimit: 2},
        sampleSticker: {quantity: 1, reserve: 0, sessionLimit: 1},
        ticket: {quantity: 15, reserve: 10, sessionLimit: 2}
      },
      history: {confirmed: true, sessionId: "example-session", entries: []},
      plans: [
        {id: "material-option", label: "Example material", category: "material",
          allowed: true, priority: 6, minimumRound: 4, sessionLimit: 1,
          costs: {sampleMaterial: 1}, costConfirmed: true, cooldownReady: true},
        {id: "booster-option", label: "Example booster", category: "booster",
          allowed: true, priority: 7, minimumRound: 5, sessionLimit: 2,
          costs: {sampleBooster: 1}, costConfirmed: true, cooldownReady: true},
        {id: "stacker-option", label: "Example approved sticker", category: "stacker",
          allowed: true, priority: 5, minimumRound: 5, sessionLimit: 1,
          costs: {sampleSticker: 1, ticket: 1}, costConfirmed: true, cooldownReady: true,
          stacker: {stickerResourceId: "sampleSticker", ticketResourceId: "ticket",
            stickerApproved: true, stickerProtected: false, ticketCost: 1,
            ticketCostConfirmed: true, ticketSpendApproved: true}}
      ]
    }
  };

  return {evaluate, example};
});
