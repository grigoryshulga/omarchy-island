var GROUP_ORDER = {attention: 0, failed: 1, working: 2, done: 3, idle: 4};

function statusRole(status) {
  if (status === "attention") return "warning";
  if (status === "failed") return "danger";
  if (status === "working") return "info";
  if (status === "done") return "success";
  return "secondaryText";
}

function statusGroup(row) {
  var status = row && row.status;
  return GROUP_ORDER.hasOwnProperty(status) ? status : "idle";
}

function compareRows(a, b) {
  var ga = GROUP_ORDER[statusGroup(a)], gb = GROUP_ORDER[statusGroup(b)];
  if (ga !== gb) return ga - gb;
  var wa = (a && a.waiting) || 0, wb = (b && b.waiting) || 0;
  if (wa !== wb) return wb - wa;
  var ua = (a && a.unread) || 0, ub = (b && b.unread) || 0;
  if (ua !== ub) return ub - ua;
  var ta = (a && a.updatedAt) || 0, tb = (b && b.updatedAt) || 0;
  if (ta !== tb) return tb - ta;
  var na = String((a && a.title) || ""), nb = String((b && b.title) || "");
  return na < nb ? -1 : na > nb ? 1 : 0;
}

function counts(rows, includeUnread) {
  var result = {attention: 0, failed: 0, working: 0, done: 0, unread: 0, total: 0};
  if (!Array.isArray(rows)) return result;
  var countUnread = includeUnread !== false;
  for (var i = 0; i < rows.length; i++) {
    var row = rows[i];
    if (!row) continue;
    result.total++;
    var g = statusGroup(row);
    if (g === "attention") result.attention++;
    else if (g === "failed") result.failed++;
    else if (g === "working") result.working++;
    else if (g === "done") result.done++;
    if (countUnread && row.unread > 0) result.unread += row.unread;
  }
  return result;
}

function summaryRows(rows, includeUnread, limit) {
  if (!Array.isArray(rows) || !rows.length) return [];
  var max = typeof limit === "number" && limit > 0 ? limit : 3;
  var showUnread = includeUnread !== false;
  var eligible = rows.filter(function(row) {
    if (!row) return false;
    var g = statusGroup(row);
    if (g === "attention" || g === "failed" || g === "working") return true;
    if (g === "done") return showUnread || !(row.unread > 0);
    return showUnread && row.unread > 0;
  });
  eligible.sort(compareRows);
  return eligible.slice(0, max);
}

// Disconnecting resets the baseline so reconnects and initial snapshots stay quiet.
function transitions(previous, snapshot) {
  if (!snapshot || snapshot.status !== "connected") return {baseline: null, alerts: []};
  var rows = Array.isArray(snapshot.rows) ? snapshot.rows : [];
  var next = {};
  for (var i = 0; i < rows.length; i++) {
    if (rows[i] && rows[i].id) next[rows[i].id] = statusGroup(rows[i]);
  }
  if (!previous) return {baseline: next, alerts: []};
  var alerts = [];
  for (var j = 0; j < rows.length; j++) {
    var row = rows[j];
    if (!row || !row.id) continue;
    var before = previous[row.id];
    var now = statusGroup(row);
    if (!before && (now === "attention" || now === "failed")) {
      alerts.push(row);
    } else if (before && before !== now && (now === "attention" || now === "failed" || (before === "working" && (now === "done" || now === "idle")))) {
      alerts.push(row);
    }
  }
  alerts.sort(compareRows);
  return {baseline: next, alerts: alerts};
}

if (typeof module !== "undefined") {
  module.exports = {
    statusRole: statusRole,
    statusGroup: statusGroup,
    compareRows: compareRows,
    counts: counts,
    summaryRows: summaryRows,
    transitions: transitions
  };
}
