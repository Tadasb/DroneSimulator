(() => {
  const STORAGE_KEY = "drone_leaderboard_override_v1";
  const ADMIN_EMAIL = "tadasb@gmail.com";

  const DEMO_ENTRIES = [
    {
      _key: "demo-1",
      Pilot: "Ace Viper",
      TanksDestroyed: 25,
      TotalTanks: 25,
      TimeSeconds: 41.2,
      BatteryChargedPercent: 0.0,
      BombsUsed: 26,
      TimeBonus: 5929,
      TotalScore: 30929,
      RecordedAt: "2026-12-08 02:55"
    },
    {
      _key: "demo-2",
      Pilot: "Sky Hawk",
      TanksDestroyed: 25,
      TotalTanks: 25,
      TimeSeconds: 58.6,
      BatteryChargedPercent: 25.4,
      BombsUsed: 31,
      TimeBonus: 5059,
      TotalScore: 30059,
      RecordedAt: "2026-12-08 03:02"
    },
    {
      _key: "demo-3",
      Pilot: "Pilot 1",
      TanksDestroyed: 19,
      TotalTanks: 25,
      TimeSeconds: 48.0,
      BatteryChargedPercent: 12.0,
      BombsUsed: 24,
      TimeBonus: 4222,
      TotalScore: 23222,
      RecordedAt: "2026-12-08 03:10"
    }
  ];

  const state = {
    entries: [],
    isAdmin: false,
    idToken: "",
    filterVictoriesOnly: false,
    searchText: "",
    autoRefreshTimer: null
  };

  const els = {
    statusPill: document.getElementById("status-pill"),
    lastSynced: document.getElementById("last-synced"),
    demoBanner: document.getElementById("demo-banner"),
    adminBar: document.getElementById("admin-bar"),
    btnAdminOpen: document.getElementById("btn-admin-open"),
    btnRefresh: document.getElementById("btn-refresh"),
    toggleAutoRefresh: document.getElementById("toggle-autorefresh"),
    autoRefreshSec: document.getElementById("autorefresh-sec"),
    btnExport: document.getElementById("btn-export"),
    btnConfigDb: document.getElementById("btn-config-db"),
    btnResetBoard: document.getElementById("btn-reset-board"),
    btnLogout: document.getElementById("btn-logout"),
    kpiRuns: document.getElementById("kpi-runs"),
    kpiTopScore: document.getElementById("kpi-top-score"),
    kpiFastest: document.getElementById("kpi-fastest"),
    kpiPilots: document.getElementById("kpi-pilots"),
    podiumStrip: document.getElementById("podium-strip"),
    searchPilot: document.getElementById("search-pilot"),
    filterAll: document.getElementById("filter-all"),
    filterVictories: document.getElementById("filter-victories"),
    tbody: document.getElementById("leaderboard-body"),
    emptyState: document.getElementById("empty-state"),
    modalLogin: document.getElementById("modal-login"),
    formLogin: document.getElementById("form-login"),
    loginModeHint: document.getElementById("login-mode-hint"),
    groupFirebaseAuth: document.getElementById("group-firebase-auth"),
    inputAdminEmail: document.getElementById("input-admin-email"),
    inputAdminPassword: document.getElementById("input-admin-password"),
    loginError: document.getElementById("login-error"),
    modalConfig: document.getElementById("modal-config"),
    formConfig: document.getElementById("form-config"),
    inputDbUrl: document.getElementById("input-db-url"),
    inputApiKey: document.getElementById("input-api-key"),
    btnClearLocalCfg: document.getElementById("btn-clear-local-cfg"),
    modalConfirmReset: document.getElementById("modal-confirm-reset"),
    btnConfirmReset: document.getElementById("btn-confirm-reset")
  };

  function getConfig() {
    const base = window.LEADERBOARD_CONFIG || {};
    let override = {};
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) {
        override = JSON.parse(raw) || {};
      }
    } catch {
      override = {};
    }
    return {
      databaseUrl: String(override.databaseUrl || base.databaseUrl || base.databaseURL || "")
        .trim()
        .replace(/\/+$/, ""),
      firebaseApiKey: String(override.firebaseApiKey || base.firebaseApiKey || base.apiKey || "").trim(),
      autoRefreshSeconds: Math.max(3, Number(base.autoRefreshSeconds) || 10)
    };
  }

  function formatTime(secondsVal) {
    const clamped = Math.max(0, Number(secondsVal) || 0);
    const mins = Math.floor(clamped / 60);
    const secs = clamped % 60;
    return `${String(mins).padStart(2, "0")}:${secs.toFixed(1).padStart(4, "0")}`;
  }

  function normalizeEntry(key, raw) {
    if (!raw || typeof raw !== "object") {
      return null;
    }
    return {
      _key: key,
      Pilot: String(raw.Pilot || "Unknown Pilot"),
      TanksDestroyed: Number(raw.TanksDestroyed) || 0,
      TotalTanks: Math.max(1, Number(raw.TotalTanks) || 25),
      TimeSeconds: Math.max(0, Number(raw.TimeSeconds) || 0),
      BatteryChargedPercent: Math.max(0, Number(raw.BatteryChargedPercent) || 0),
      BombsUsed: Math.max(0, Math.round(Number(raw.BombsUsed) || 0)),
      TimeBonus: Math.max(0, Number(raw.TimeBonus) || 0),
      TotalScore: Math.max(0, Number(raw.TotalScore) || 0),
      RecordedAt: String(raw.RecordedAt || "—")
    };
  }

  function sortEntries(list) {
    return list.slice().sort((a, b) => {
      if (b.TotalScore !== a.TotalScore) {
        return b.TotalScore - a.TotalScore;
      }
      return a.TimeSeconds - b.TimeSeconds;
    });
  }

  function buildAuthQuery() {
    return state.idToken ? `?auth=${encodeURIComponent(state.idToken)}` : "";
  }

  function setStatus(mode, text) {
    els.statusPill.className = "status-pill";
    if (mode === "live") {
      els.statusPill.classList.add("status-live");
      els.statusPill.textContent = "Live Firebase";
    } else if (mode === "offline") {
      els.statusPill.classList.add("status-offline");
      els.statusPill.textContent = "Offline / Error";
    } else {
      els.statusPill.classList.add("status-demo");
      els.statusPill.textContent = "Demo Mode";
    }
    if (text) {
      els.lastSynced.textContent = text;
    }
  }

  async function fetchLeaderboard() {
    const cfg = getConfig();
    if (!cfg.databaseUrl) {
      els.demoBanner.hidden = false;
      state.entries = sortEntries(DEMO_ENTRIES);
      setStatus("demo", "Sample data");
      renderAll();
      return;
    }

    els.demoBanner.hidden = true;
    els.btnRefresh.disabled = true;

    try {
      const resp = await fetch(`${cfg.databaseUrl}/leaderboard.json${buildAuthQuery()}`, {
        cache: "no-store"
      });
      if (!resp.ok) {
        throw new Error(`HTTP ${resp.status}`);
      }
      const data = await resp.json();
      const parsed = [];
      if (data && typeof data === "object") {
        for (const [key, val] of Object.entries(data)) {
          const item = normalizeEntry(key, val);
          if (item) {
            parsed.push(item);
          }
        }
      }
      state.entries = sortEntries(parsed);
      const stamp = new Date().toLocaleTimeString([], {
        hour: "2-digit",
        minute: "2-digit",
        second: "2-digit"
      });
      setStatus("live", `Synced ${stamp}`);
      renderAll();
    } catch (err) {
      setStatus("offline", `Sync failed (${err.message})`);
    } finally {
      els.btnRefresh.disabled = false;
    }
  }

  async function deleteSingleEntry(entryKey) {
    const cfg = getConfig();
    if (!state.isAdmin || !cfg.databaseUrl || !entryKey) {
      return;
    }
    try {
      const url = `${cfg.databaseUrl}/leaderboard/${encodeURIComponent(entryKey)}.json${buildAuthQuery()}`;
      const resp = await fetch(url, { method: "DELETE" });
      if (!resp.ok) {
        throw new Error(`HTTP ${resp.status}`);
      }
      await fetchLeaderboard();
    } catch (err) {
      setStatus("offline", `Delete failed (${err.message})`);
    }
  }

  async function resetLeaderboard() {
    const cfg = getConfig();
    if (!state.isAdmin || !cfg.databaseUrl) {
      closeModal("modal-confirm-reset");
      return;
    }
    try {
      const resp = await fetch(`${cfg.databaseUrl}/leaderboard.json${buildAuthQuery()}`, {
        method: "DELETE"
      });
      if (!resp.ok) {
        throw new Error(`HTTP ${resp.status}`);
      }
      closeModal("modal-confirm-reset");
      await fetchLeaderboard();
    } catch (err) {
      closeModal("modal-confirm-reset");
      setStatus("offline", `Reset failed (${err.message})`);
    }
  }

  function exportCsv() {
    const headers = [
      "Rank",
      "Pilot",
      "TanksDestroyed",
      "TotalTanks",
      "TimeSpent",
      "BatteryChargedPercent",
      "BombsUsed",
      "TimeBonus",
      "TotalScore",
      "RecordedAt"
    ];
    const escapeCsv = (val) => `"${String(val).replace(/"/g, '""')}"`;
    const lines = [headers.join(",")];
    state.entries.forEach((e, idx) => {
      lines.push([
        idx + 1,
        escapeCsv(e.Pilot),
        e.TanksDestroyed,
        e.TotalTanks,
        escapeCsv(formatTime(e.TimeSeconds)),
        e.BatteryChargedPercent.toFixed(1),
        e.BombsUsed,
        e.TimeBonus,
        e.TotalScore,
        escapeCsv(e.RecordedAt)
      ].join(","));
    });
    const blob = new Blob([lines.join("\n")], { type: "text/csv;charset=utf-8;" });
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = "drone-leaderboard.csv";
    document.body.appendChild(link);
    link.click();
    link.remove();
    URL.revokeObjectURL(url);
  }

  function renderKpis() {
    const entries = state.entries;
    els.kpiRuns.textContent = String(entries.length);
    els.kpiTopScore.textContent = entries.length ? entries[0].TotalScore.toLocaleString() : "0";

    const victories = entries.filter((e) => e.TanksDestroyed >= e.TotalTanks);
    if (victories.length) {
      const fastest = victories.reduce((min, cur) =>
        cur.TimeSeconds < min.TimeSeconds ? cur : min
      );
      els.kpiFastest.textContent = formatTime(fastest.TimeSeconds);
    } else {
      els.kpiFastest.textContent = "—";
    }

    const uniquePilots = new Set(entries.map((e) => e.Pilot.trim().toLowerCase()));
    els.kpiPilots.textContent = String(uniquePilots.size);
  }

  function renderPodium() {
    els.podiumStrip.replaceChildren();
    const top3 = state.entries.slice(0, 3);
    if (!top3.length) {
      els.podiumStrip.hidden = true;
      return;
    }
    els.podiumStrip.hidden = false;

    const labels = ["1st Place", "2nd Place", "3rd Place"];
    top3.forEach((entry, idx) => {
      const card = document.createElement("article");
      card.className = `podium-card podium-${idx + 1}`;

      const rankEl = document.createElement("span");
      rankEl.className = "podium-rank";
      rankEl.textContent = labels[idx];

      const pilotEl = document.createElement("strong");
      pilotEl.className = "podium-pilot";
      pilotEl.textContent = entry.Pilot;

      const metaEl = document.createElement("span");
      metaEl.className = "podium-meta";
      metaEl.textContent = `${entry.TotalScore.toLocaleString()} pts • ${entry.TanksDestroyed}/${entry.TotalTanks} tanks • ${formatTime(entry.TimeSeconds)}`;

      card.append(rankEl, pilotEl, metaEl);
      els.podiumStrip.appendChild(card);
    });
  }

  function renderTable() {
    const query = state.searchText.trim().toLowerCase();
    const ranked = state.entries.map((entry, idx) => ({ entry, globalRank: idx + 1 }));
    const filtered = ranked.filter(({ entry }) => {
      if (state.filterVictoriesOnly && entry.TanksDestroyed < entry.TotalTanks) {
        return false;
      }
      if (query && !entry.Pilot.toLowerCase().includes(query)) {
        return false;
      }
      return true;
    });

    els.tbody.replaceChildren();
    els.emptyState.hidden = filtered.length > 0;
    const cfg = getConfig();
    const canMutateDb = state.isAdmin && Boolean(cfg.databaseUrl);

    filtered.forEach(({ entry, globalRank }) => {
      const tr = document.createElement("tr");

      const tdRank = document.createElement("td");
      tdRank.className = "rank-num";
      tdRank.textContent = `#${globalRank}`;

      const tdPilot = document.createElement("td");
      tdPilot.textContent = entry.Pilot;

      const tdTanks = document.createElement("td");
      tdTanks.textContent = `${entry.TanksDestroyed} / ${entry.TotalTanks}`;

      const tdTime = document.createElement("td");
      tdTime.textContent = formatTime(entry.TimeSeconds);

      const tdBatteryCharged = document.createElement("td");
      tdBatteryCharged.textContent = `${entry.BatteryChargedPercent.toFixed(1)}%`;

      const tdBombsUsed = document.createElement("td");
      tdBombsUsed.textContent = String(entry.BombsUsed);

      const tdBonus = document.createElement("td");
      tdBonus.textContent = `+${entry.TimeBonus.toLocaleString()}`;

      const tdTotal = document.createElement("td");
      tdTotal.className = "score-cell";
      tdTotal.textContent = entry.TotalScore.toLocaleString();

      const tdDate = document.createElement("td");
      tdDate.textContent = entry.RecordedAt;

      const tdAction = document.createElement("td");
      tdAction.className = "col-admin";
      if (canMutateDb) {
        const delBtn = document.createElement("button");
        delBtn.type = "button";
        delBtn.className = "btn btn-danger btn-sm";
        delBtn.textContent = "Delete";
        delBtn.addEventListener("click", () => deleteSingleEntry(entry._key));
        tdAction.appendChild(delBtn);
      } else {
        tdAction.textContent = "Demo";
      }

      tr.append(
        tdRank,
        tdPilot,
        tdTanks,
        tdTime,
        tdBatteryCharged,
        tdBombsUsed,
        tdBonus,
        tdTotal,
        tdDate,
        tdAction
      );
      els.tbody.appendChild(tr);
    });
  }

  function renderAll() {
    renderKpis();
    renderPodium();
    renderTable();
  }

  function updateAdminUi() {
    const cfg = getConfig();
    document.body.classList.toggle("is-admin", state.isAdmin);
    els.adminBar.hidden = !state.isAdmin;
    els.btnAdminOpen.hidden = state.isAdmin;
    els.autoRefreshSec.textContent = String(cfg.autoRefreshSeconds);
    els.btnResetBoard.disabled = !cfg.databaseUrl;
    if (!state.isAdmin && state.autoRefreshTimer) {
      clearInterval(state.autoRefreshTimer);
      state.autoRefreshTimer = null;
      els.toggleAutoRefresh.checked = false;
    }
    renderTable();
  }

  function openModal(id) {
    const modal = document.getElementById(id);
    if (modal) {
      modal.hidden = false;
    }
  }

  function closeModal(id) {
    const modal = document.getElementById(id);
    if (modal) {
      modal.hidden = true;
    }
  }

  function prepareLoginModal() {
    const cfg = getConfig();
    els.groupFirebaseAuth.hidden = false;
    els.loginModeHint.textContent =
      "Sign in with the authorized Firebase administrator account.";
    if (!cfg.firebaseApiKey) {
      els.loginError.textContent = "Firebase Web API Key is missing in web/public/config.js.";
      els.loginError.hidden = false;
    } else {
      els.loginError.hidden = true;
      els.loginError.textContent = "";
    }
    openModal("modal-login");
  }

  async function handleLoginSubmit(event) {
    event.preventDefault();
    const cfg = getConfig();
    els.loginError.hidden = true;

    if (!cfg.firebaseApiKey) {
      els.loginError.textContent = "Firebase Web API Key is missing in web/public/config.js.";
      els.loginError.hidden = false;
      return;
    }

    const email = els.inputAdminEmail.value.trim();
    const password = els.inputAdminPassword.value;

    if (email.toLowerCase() !== ADMIN_EMAIL) {
      state.idToken = "";
      state.isAdmin = false;
      els.loginError.textContent =
        "Access denied: this account is not authorized as an administrator.";
      els.loginError.hidden = false;
      return;
    }

    if (!password) {
      els.loginError.textContent = "Please enter your password.";
      els.loginError.hidden = false;
      return;
    }

    try {
      const resp = await fetch(
        `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${encodeURIComponent(cfg.firebaseApiKey)}`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ email, password, returnSecureToken: true })
        }
      );
      const data = await resp.json();
      if (!resp.ok || !data.idToken) {
        throw new Error(data.error?.message || "Authentication failed");
      }
      if (String(data.email || "").trim().toLowerCase() !== ADMIN_EMAIL) {
        throw new Error("Unauthorized account");
      }
      state.idToken = data.idToken;
      state.isAdmin = true;
      els.inputAdminPassword.value = "";
      closeModal("modal-login");
      updateAdminUi();
      await fetchLeaderboard();
    } catch (err) {
      state.idToken = "";
      state.isAdmin = false;
      els.loginError.textContent = `Sign-in failed: ${err.message}`;
      els.loginError.hidden = false;
    }
  }

  function wireEvents() {
    document.querySelectorAll("[data-close]").forEach((btn) => {
      btn.addEventListener("click", () => closeModal(btn.getAttribute("data-close")));
    });

    els.btnAdminOpen.addEventListener("click", prepareLoginModal);
    els.formLogin.addEventListener("submit", handleLoginSubmit);

    els.btnLogout.addEventListener("click", () => {
      state.isAdmin = false;
      state.idToken = "";
      updateAdminUi();
    });

    els.btnRefresh.addEventListener("click", fetchLeaderboard);

    els.toggleAutoRefresh.addEventListener("change", () => {
      if (state.autoRefreshTimer) {
        clearInterval(state.autoRefreshTimer);
        state.autoRefreshTimer = null;
      }
      if (els.toggleAutoRefresh.checked && state.isAdmin) {
        const intervalMs = getConfig().autoRefreshSeconds * 1000;
        state.autoRefreshTimer = setInterval(fetchLeaderboard, intervalMs);
        fetchLeaderboard();
      }
    });

    els.btnExport.addEventListener("click", exportCsv);

    els.btnConfigDb.addEventListener("click", () => {
      const cfg = getConfig();
      els.inputDbUrl.value = cfg.databaseUrl;
      els.inputApiKey.value = cfg.firebaseApiKey;
      openModal("modal-config");
    });

    els.formConfig.addEventListener("submit", async (e) => {
      e.preventDefault();
      localStorage.setItem(
        STORAGE_KEY,
        JSON.stringify({
          databaseUrl: els.inputDbUrl.value.trim().replace(/\/+$/, ""),
          firebaseApiKey: els.inputApiKey.value.trim()
        })
      );
      closeModal("modal-config");
      updateAdminUi();
      await fetchLeaderboard();
    });

    els.btnClearLocalCfg.addEventListener("click", async () => {
      localStorage.removeItem(STORAGE_KEY);
      closeModal("modal-config");
      updateAdminUi();
      await fetchLeaderboard();
    });

    els.btnResetBoard.addEventListener("click", () => openModal("modal-confirm-reset"));
    els.btnConfirmReset.addEventListener("click", resetLeaderboard);

    els.searchPilot.addEventListener("input", () => {
      state.searchText = els.searchPilot.value;
      renderTable();
    });

    els.filterAll.addEventListener("click", () => {
      state.filterVictoriesOnly = false;
      els.filterAll.classList.add("active");
      els.filterVictories.classList.remove("active");
      renderTable();
    });

    els.filterVictories.addEventListener("click", () => {
      state.filterVictoriesOnly = true;
      els.filterVictories.classList.add("active");
      els.filterAll.classList.remove("active");
      renderTable();
    });
  }

  wireEvents();
  updateAdminUi();
  fetchLeaderboard();
})();
