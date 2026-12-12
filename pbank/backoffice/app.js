(() => {
  'use strict';

  const VIEW_TITLES = {
    kyc: 'پرونده‌های KYC و غربالگری AML',
    accounts: 'حساب‌ها و مسدودسازی آنی',
    rules: 'جدول قوانین زنده (ZEN Engine)',
    sagas: 'ارکستراتور Saga و بازیابی تراکنش‌ها',
    rails: 'ریل‌های پرداخت، ISO و کلیدهای KMS',
    support: 'میز پشتیبانی مشتریان',
    audit: 'گزارش ممیزی زنجیره‌ای SHA-256',
  };

  const ROLE_LABELS = {
    super_admin: 'مدیر ارشد بانک',
    compliance_officer: 'افسر تطبیق (MLRO)',
    ops_admin: 'مدیر عملیات',
    support_agent: 'کارشناس پشتیبانی',
  };

  const KYC_STATUS_MAP = {
    auto_approved: { label: 'تأیید خودکار', cls: 'st-ok' },
    approved: { label: 'تأیید نهایی', cls: 'st-ok' },
    pending_manual_review: { label: 'در انتظار بررسی دستی', cls: 'st-warn' },
    escalated_to_mlro: { label: 'ارجاع به MLRO (کنترل دوگانه)', cls: 'st-danger' },
    rejected: { label: 'رد شده', cls: 'st-danger' },
  };

  const SAGA_STATUS_MAP = {
    settled: { label: 'تسویه نهایی', cls: 'st-ok' },
    ledger_debit_reserved: { label: 'وجه در دفترکل رزرو شده', cls: 'st-warn' },
    external_rail_dispatched: { label: 'ارسال‌شده به ریل بیرونی', cls: 'st-warn' },
    started: { label: 'شروع‌شده', cls: 'st-warn' },
    compensating: { label: 'در حال بازگشت جبرانی', cls: 'st-danger' },
    compensated: { label: 'بازگشت وجه انجام شد', cls: 'st-ok' },
  };

  const state = {
    activeView: 'kyc',
    token: '',
    principal: null,
    overview: null,
    lastVaultCiphertext: '',
    lastKmsAad: 'tazkira:user_demo',
  };

  function escHtml(raw) {
    return String(raw ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function formatAfn(value) {
    const num = Number(value) || 0;
    return num.toLocaleString('en-US');
  }

  function formatIsoTime(iso) {
    if (!iso) return '—';
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return String(iso);
    return d.toISOString().replace('T', ' ').slice(0, 19) + ' UTC';
  }

  function showFeedback(message, kind = 'ok') {
    const banner = document.getElementById('feedbackBanner');
    const text = document.getElementById('feedbackText');
    if (!banner || !text) return;
    banner.className = `feedback-banner visible ${kind}`;
    text.textContent = message;
  }

  function hideFeedback() {
    const banner = document.getElementById('feedbackBanner');
    if (banner) banner.className = 'feedback-banner';
  }

  async function apiRequest(path, options = {}) {
    const headers = Object.assign(
      { 'Content-Type': 'application/json' },
      state.token ? { 'X-PBank-Admin-Token': state.token } : {},
      options.headers || {}
    );
    const response = await fetch(path, {
      method: options.method || 'GET',
      headers,
      body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
    });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) {
      const msg = payload.error || `خطا در ارتباط با سرور (${response.status})`;
      throw new Error(msg);
    }
    return payload;
  }

  async function issueSession() {
    const select = document.getElementById('profileSelect');
    const mfaToggle = document.getElementById('mfaToggle');
    const profileKey = select ? select.value : 'super_admin';
    const mfaVerified = mfaToggle ? Boolean(mfaToggle.checked) : true;

    const data = await apiRequest('/api/admin/session', {
      method: 'POST',
      body: { profileKey, mfaVerified },
    });
    state.token = data.token;
    state.principal = data.principal;

    const officerMeta = document.getElementById('activeOfficerMeta');
    if (officerMeta && state.principal) {
      const officerName = String(state.principal.displayNameDari || '').split('—')[0].trim();
      const roleLabel = ROLE_LABELS[state.principal.role] || state.principal.role;
      const mfaLabel = state.principal.mfaVerified ? 'MFA تأییدشده' : 'بدون MFA';
      officerMeta.textContent = `${officerName} · ${roleLabel} · ${mfaLabel}`;
    }
  }

  async function loadOverview() {
    try {
      const data = await apiRequest('/api/admin/overview');
      state.overview = data;
      renderAll();
    } catch (err) {
      showFeedback(err.message || 'خطا در بارگذاری اطلاعات عملیات', 'error');
    }
  }

  function renderAll() {
    const ov = state.overview;
    if (!ov) return;

    const mlroCount = ov.kycCases.filter((c) => c.status === 'escalated_to_mlro').length;
    const frozenCount = ov.accounts.filter((a) => a.isFrozen).length;

    document.getElementById('kpiKycCount').textContent = String(ov.kycCases.length);
    document.getElementById('kpiMlroSub').textContent = `ارجاع‌شده به MLRO: ${mlroCount}`;
    document.getElementById('kpiAccountsCount').textContent = String(ov.accounts.length);
    document.getElementById('kpiFrozenSub').textContent = `حساب مسدود: ${frozenCount}`;
    document.getElementById('kpiVersionValue').textContent = `v${ov.decisionTable.version}`;
    document.getElementById('kpiKmsSub').textContent = `کلید فعال OpenBao: v${ov.kmsActiveVersion}`;
    document.getElementById('kpiAuditCount').textContent = String(ov.auditIntegrity.count);
    document.getElementById('kpiAuditIntegrity').textContent = ov.auditIntegrity.valid
      ? 'یکپارچگی هش: معتبر و بدون دست‌کاری'
      : `خطای یکپارچگی در ردیف ${ov.auditIntegrity.brokenIndex}`;

    renderKycTable(ov.kycCases);
    renderAccountsTable(ov.accounts);
    renderRulesTable(ov.decisionTable);
    renderSagasTable(ov.sagas);
    renderRailsTable(ov.rails, ov.kmsActiveVersion);
    renderTickets(ov.tickets);
    renderAuditTable(ov.auditChain, ov.auditIntegrity);
  }

  function renderKycTable(cases) {
    const tbody = document.getElementById('kycTableBody');
    if (!tbody) return;
    tbody.innerHTML = cases
      .map((c) => {
        const st = KYC_STATUS_MAP[c.status] || { label: c.status, cls: 'st-warn' };
        const makerInfo = c.makerAdminId
          ? `Maker ثبت شد${c.checkerAdminId ? ' · Checker تأیید کرد' : ' · در انتظار افسر دوم'}`
          : 'ثبت‌نشده';
        const isFinal = c.status === 'approved' || c.status === 'rejected';
        return `
          <tr>
            <td>
              <div style="font-weight:600">${escHtml(c.customerName)}</div>
              <div class="muted mono"><span class="ltr-val">${escHtml(c.documentRefMasked)}</span> · <span class="ltr-val">${escHtml(c.caseId.slice(0, 8))}</span></div>
            </td>
            <td class="tabular">سطح ${escHtml(c.requestedTier)}</td>
            <td class="mono"><span class="ltr-val">${escHtml((Number(c.sanctionsScore) * 100).toFixed(1))}%</span></td>
            <td>
              <span class="status-text ${st.cls}">
                <span class="status-dot"></span>
                <span>${escHtml(st.label)}</span>
              </span>
            </td>
            <td class="muted">${escHtml(makerInfo)}</td>
            <td>
              <div class="actions-row">
                <button
                  type="button"
                  class="btn btn-sm btn-primary"
                  data-action="kyc-approve"
                  data-case-id="${escHtml(c.caseId)}"
                  ${isFinal ? 'disabled' : ''}
                >تأیید پرونده</button>
                <button
                  type="button"
                  class="btn btn-sm btn-danger"
                  data-action="kyc-reject"
                  data-case-id="${escHtml(c.caseId)}"
                  ${isFinal ? 'disabled' : ''}
                >رد پرونده</button>
              </div>
            </td>
          </tr>
        `;
      })
      .join('');
  }

  function renderAccountsTable(accounts) {
    const tbody = document.getElementById('accountsTableBody');
    if (!tbody) return;
    tbody.innerHTML = accounts
      .map((a) => {
        const statusCls = a.isFrozen ? 'st-danger' : 'st-ok';
        const statusLabel = a.isFrozen ? `مسدود (${a.freezeReason || 'بررسی'})` : 'فعال';
        return `
          <tr>
            <td class="mono">${escHtml(a.tbAccountId)}</td>
            <td>
              <div style="font-weight:600">${escHtml(a.fullNameDari)}</div>
              <div class="muted mono">${escHtml(a.pbankAlias)}</div>
            </td>
            <td class="mono" style="direction:ltr;text-align:right">${escHtml(a.afghanIban)}</td>
            <td class="muted">سطح ${escHtml(a.kycTier)} · ${a.isPremium ? 'عضویت ویژه' : 'عادی'}</td>
            <td class="mono">${escHtml(formatAfn(a.balanceAfn))} AFN</td>
            <td>
              <span class="status-text ${statusCls}">
                <span class="status-dot"></span>
                <span>${escHtml(statusLabel)}</span>
              </span>
            </td>
            <td>
              <div class="actions-row">
                <input
                  type="text"
                  class="inline-reason-input"
                  data-freeze-reason="${escHtml(a.tbAccountId)}"
                  value="${a.isFrozen ? 'رفع مسدودی پس از احراز مدارک' : 'بررسی تطبیق AML و مسدودی موقت'}"
                  aria-label="دلیل مسدودسازی یا رفع مسدودی"
                />
                <button
                  type="button"
                  class="btn btn-sm ${a.isFrozen ? 'btn-primary' : 'btn-danger'}"
                  data-action="toggle-freeze"
                  data-account-id="${escHtml(a.tbAccountId)}"
                  data-next-freeze="${a.isFrozen ? 'false' : 'true'}"
                >${a.isFrozen ? 'رفع مسدودی' : 'مسدودسازی'}</button>
              </div>
            </td>
          </tr>
        `;
      })
      .join('');
  }

  function renderRulesTable(dt) {
    const meta = document.getElementById('rulesChecksumMeta');
    if (meta) {
      meta.textContent = `نسخه v${dt.version} · منتشرکننده: ${dt.updatedBy} · SHA-256: ${dt.checksumSha256.slice(0, 14)}...`;
    }
    const tbody = document.getElementById('rulesTableBody');
    if (!tbody) return;
    tbody.innerHTML = dt.rules
      .map(
        (r, idx) => `
          <tr data-rule-index="${idx}">
            <td class="mono">${escHtml(r.ruleId)}</td>
            <td class="mono">${escHtml(r.channel)}${r.isPremiumOnly ? ' · ویژه' : ''}</td>
            <td class="mono">${escHtml(formatAfn(r.minAmountAfn))} – ${escHtml(formatAfn(r.maxAmountAfn))}</td>
            <td>
              <input type="number" min="0" class="inline-rule-input" data-rule-field="flatFeeAfn" data-idx="${idx}" value="${escHtml(r.flatFeeAfn)}" />
            </td>
            <td>
              <input type="number" min="0" max="1000" class="inline-rule-input" data-rule-field="bpsFee" data-idx="${idx}" value="${escHtml(r.bpsFee)}" />
            </td>
            <td>
              <input type="number" min="0" max="1000" class="inline-rule-input" data-rule-field="cashbackBps" data-idx="${idx}" value="${escHtml(r.cashbackBps)}" />
            </td>
            <td class="muted">${escHtml(r.reason)}</td>
          </tr>
        `
      )
      .join('');
  }

  function renderSagasTable(sagas) {
    const tbody = document.getElementById('sagasTableBody');
    if (!tbody) return;
    tbody.innerHTML = sagas
      .map((s) => {
        const st = SAGA_STATUS_MAP[s.state] || { label: s.state, cls: 'st-warn' };
        const canCompensate = s.state !== 'settled' && s.state !== 'compensated';
        const stepsHtml = s.steps
          .map(
            (step) =>
              `<li><span class="mono">#${escHtml(step.stepIndex)}</span> ${escHtml(step.stepName)} · <span class="muted">${escHtml(step.status)}</span></li>`
          )
          .join('');
        return `
          <tr>
            <td>
              <div class="mono" style="font-weight:600">${escHtml(s.sagaId.slice(0, 13))}</div>
              <div class="muted mono">${escHtml(s.idempotencyKey)}</div>
            </td>
            <td>
              <div style="font-weight:600">${escHtml(s.kind)}</div>
              <div class="muted mono">${escHtml(s.railName)}</div>
            </td>
            <td class="mono">${escHtml(formatAfn(s.amountAfn))} AFN</td>
            <td>
              <span class="status-text ${st.cls}">
                <span class="status-dot"></span>
                <span>${escHtml(st.label)}</span>
              </span>
            </td>
            <td><ul class="step-list">${stepsHtml}</ul></td>
            <td>
              <button
                type="button"
                class="btn btn-sm btn-danger"
                data-action="compensate-saga"
                data-saga-id="${escHtml(s.sagaId)}"
                ${canCompensate ? '' : 'disabled'}
              >بازگشت جبرانی وجه</button>
            </td>
          </tr>
        `;
      })
      .join('');
  }

  function renderRailsTable(rails, kmsVersion) {
    const badge = document.getElementById('kmsVersionBadge');
    if (badge) badge.textContent = `نسخه فعال کلید: v${kmsVersion}`;
    const tbody = document.getElementById('railsTableBody');
    if (!tbody) return;
    tbody.innerHTML = rails
      .map((r) => {
        const cls =
          r.circuitState === 'closed'
            ? 'st-ok'
            : r.circuitState === 'half_open'
              ? 'st-warn'
              : 'st-danger';
        const label =
          r.circuitState === 'closed'
            ? 'بسته (سالم)'
            : r.circuitState === 'half_open'
              ? 'نیمه‌باز (آزمایشی)'
              : 'باز (قطع مدار)';
        return `
          <tr>
            <td class="mono" style="font-weight:600"><span class="ltr-val">${escHtml(r.railId)}</span></td>
            <td class="mono muted"><span class="ltr-val">${escHtml(r.group)}</span></td>
            <td class="tabular">اولویت ${escHtml(r.priority)}</td>
            <td class="mono"><span class="ltr-val">${escHtml(r.ewmaLatencyMs)} ms</span></td>
            <td class="mono"><span class="ltr-val">${escHtml(r.consecutiveFailures)} / 3</span></td>
            <td>
              <span class="status-text ${cls}">
                <span class="status-dot"></span>
                <span>${escHtml(label)}</span>
              </span>
            </td>
            <td>
              <div class="actions-row">
                <button
                  type="button"
                  class="btn btn-sm btn-danger"
                  data-action="rail-event"
                  data-rail-id="${escHtml(r.railId)}"
                  data-mode="trip_failure"
                >ثبت خطا</button>
                <button
                  type="button"
                  class="btn btn-sm"
                  data-action="rail-event"
                  data-rail-id="${escHtml(r.railId)}"
                  data-mode="recover"
                >بازیابی مدار</button>
              </div>
            </td>
          </tr>
        `;
      })
      .join('');
  }

  function renderTickets(tickets) {
    const container = document.getElementById('ticketsContainer');
    if (!container) return;
    container.innerHTML = tickets
      .map((t) => {
        const msgs = t.messages
          .map(
            (m) => `
              <div class="ticket-msg ${m.senderIsStaff ? 'staff' : ''}">
                <div style="display:flex;justify-content:space-between;margin-bottom:4px;font-size:12px">
                  <strong>${escHtml(m.senderLabel)}</strong>
                  <span class="muted mono">${escHtml(formatIsoTime(m.sentAt))}</span>
                </div>
                <div>${escHtml(m.body)}</div>
              </div>
            `
          )
          .join('');
        return `
          <div style="padding-bottom:18px;margin-bottom:18px;border-bottom:1px solid var(--border-hairline)">
            <div style="display:flex;justify-content:space-between;align-items:center;gap:12px">
              <div>
                <strong>${escHtml(t.subject)}</strong>
                <span class="muted"> · ${escHtml(t.customerName)} · ${escHtml(t.category)}</span>
              </div>
              <span class="status-text ${t.status === 'resolved' || t.status === 'closed' ? 'st-ok' : 'st-warn'}">
                <span class="status-dot"></span>
                <span>${escHtml(t.status)}</span>
              </span>
            </div>
            <div class="ticket-thread">${msgs}</div>
            <div style="display:flex;gap:10px;align-items:center;flex-wrap:wrap">
              <input
                type="text"
                class="text-input"
                style="flex:1;min-width:240px"
                data-ticket-reply-input="${escHtml(t.ticketId)}"
                placeholder="پاسخ رسمی کارشناس پشتیبانی را بنویسید..."
              />
              <select class="select-input" style="width:170px" data-ticket-status-select="${escHtml(t.ticketId)}">
                <option value="assigned_to_agent">در حال بررسی</option>
                <option value="resolved" selected>حل‌شده</option>
                <option value="closed">بسته‌شده</option>
              </select>
              <button
                type="button"
                class="btn btn-primary"
                data-action="reply-ticket"
                data-ticket-id="${escHtml(t.ticketId)}"
              >ارسال پاسخ</button>
            </div>
          </div>
        `;
      })
      .join('');
  }

  function renderAuditTable(entries, integrity) {
    const banner = document.getElementById('auditChainBanner');
    if (banner) {
      banner.textContent = integrity.valid
        ? `زنجیره معتبر · ${integrity.count} رکورد امضاشده با SHA-256`
        : `هشدار دست‌کاری در ردیف ${integrity.brokenIndex}`;
    }
    const tbody = document.getElementById('auditTableBody');
    if (!tbody) return;
    tbody.innerHTML = entries
      .map(
        (e) => `
          <tr>
            <td class="mono muted"><span class="ltr-val">${escHtml(formatIsoTime(e.recordedAt))}</span></td>
            <td class="mono" style="font-weight:600"><span class="ltr-val">${escHtml(e.action)}</span></td>
            <td>
              <div><span class="ltr-val">${escHtml(e.adminEmail)}</span></div>
              <div class="muted">${escHtml(ROLE_LABELS[e.adminRole] || e.adminRole)}</div>
            </td>
            <td class="mono"><span class="ltr-val">${escHtml(e.targetResource)}</span></td>
            <td>${escHtml(e.reason)}</td>
            <td class="mono muted" title="${escHtml(e.entryHash)}"><span class="ltr-val">${escHtml(e.entryHash.slice(0, 18))}...</span></td>
          </tr>
        `
      )
      .join('');
  }

  function switchView(viewName) {
    if (!VIEW_TITLES[viewName]) return;
    state.activeView = viewName;
    document.querySelectorAll('#sidebarNav .nav-item').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.view === viewName);
    });
    document.querySelectorAll('.view-section').forEach((sec) => {
      sec.classList.toggle('active', sec.id === `view-${viewName}`);
    });
    const crumb = document.getElementById('activeBreadcrumb');
    if (crumb) crumb.textContent = VIEW_TITLES[viewName];
  }

  async function handleActionClick(button) {
    const action = button.dataset.action;
    if (!action) return;
    hideFeedback();
    try {
      if (action === 'kyc-approve' || action === 'kyc-reject') {
        const caseId = button.dataset.caseId;
        const targetStatus = action === 'kyc-approve' ? 'approved' : 'rejected';
        const res = await apiRequest(`/api/admin/kyc/cases/${encodeURIComponent(caseId)}/decision`, {
          method: 'POST',
          body: {
            targetStatus,
            note: targetStatus === 'approved' ? 'تأیید مدارک در کنسول تطبیق پی‌بانک' : 'رد پرونده پس از بررسی تطبیق',
          },
        });
        const updated = res.case;
        if (updated.status === 'escalated_to_mlro' && updated.makerAdminId) {
          showFeedback(
            'تأیید مرحله اول (Maker) ثبت شد. اکنون نقش را به افسر دوم MLRO تغییر دهید تا تأیید نهایی انجام شود.',
            'ok'
          );
        } else {
          showFeedback(`وضعیت پرونده با موفقیت به «${updated.status}» تغییر یافت.`, 'ok');
        }
        await loadOverview();
      } else if (action === 'toggle-freeze') {
        const accountId = button.dataset.accountId;
        const freeze = button.dataset.nextFreeze === 'true';
        const reasonInput = document.querySelector(`[data-freeze-reason="${CSS.escape(accountId)}"]`);
        const reason = reasonInput ? reasonInput.value : '';
        await apiRequest(`/api/admin/accounts/${encodeURIComponent(accountId)}/freeze`, {
          method: 'POST',
          body: { freeze, reason },
        });
        showFeedback(
          freeze ? `حساب ${accountId} با موفقیت مسدود شد.` : `رفع مسدودی حساب ${accountId} انجام شد.`,
          'ok'
        );
        await loadOverview();
      } else if (action === 'compensate-saga') {
        const sagaId = button.dataset.sagaId;
        await apiRequest(`/api/admin/sagas/${encodeURIComponent(sagaId)}/compensate`, {
          method: 'POST',
          body: { failureReason: 'external_rail_timeout_compensated' },
        });
        showFeedback('بازگشت جبرانی Saga با موفقیت اجرا و وجه به حساب مشتری برگشت داده شد.', 'ok');
        await loadOverview();
      } else if (action === 'rail-event') {
        const railId = button.dataset.railId;
        const mode = button.dataset.mode;
        const res = await apiRequest(`/api/admin/rails/${encodeURIComponent(railId)}/event`, {
          method: 'POST',
          body: { mode },
        });
        showFeedback(
          `وضعیت ریل ${railId} به‌روزرسانی شد. مسیر فعال گروه اکنون: ${res.activeRouteForGroup || 'بدون ریل فعال'}`,
          'ok'
        );
        await loadOverview();
      } else if (action === 'reply-ticket') {
        const ticketId = button.dataset.ticketId;
        const input = document.querySelector(`[data-ticket-reply-input="${CSS.escape(ticketId)}"]`);
        const select = document.querySelector(`[data-ticket-status-select="${CSS.escape(ticketId)}"]`);
        const body = input ? input.value : '';
        const status = select ? select.value : 'resolved';
        await apiRequest(`/api/admin/support/tickets/${encodeURIComponent(ticketId)}/reply`, {
          method: 'POST',
          body: { body, status },
        });
        showFeedback('پاسخ کارشناس ثبت و وضعیت تکت به‌روزرسانی شد.', 'ok');
        await loadOverview();
      }
    } catch (err) {
      showFeedback(err.message || 'عملیات انجام نشد', 'error');
    }
  }

  function wireEvents() {
    document.getElementById('sidebarNav').addEventListener('click', (e) => {
      const btn = e.target.closest('.nav-item');
      if (btn && btn.dataset.view) switchView(btn.dataset.view);
    });

    document.body.addEventListener('click', (e) => {
      const actionBtn = e.target.closest('button[data-action]');
      if (actionBtn) handleActionClick(actionBtn);
    });

    document.getElementById('dismissFeedbackBtn').addEventListener('click', hideFeedback);

    document.getElementById('refreshBtn').addEventListener('click', async () => {
      hideFeedback();
      await loadOverview();
      showFeedback('تمام داده‌های عملیاتی به‌روزرسانی شد.', 'ok');
    });

    const onProfileChange = async () => {
      hideFeedback();
      try {
        await issueSession();
        await loadOverview();
        showFeedback(`نشست فعال به «${state.principal.displayNameDari}» تغییر یافت.`, 'ok');
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    };
    document.getElementById('profileSelect').addEventListener('change', onProfileChange);
    document.getElementById('mfaToggle').addEventListener('change', onProfileChange);

    document.getElementById('watchmanForm').addEventListener('submit', async (e) => {
      e.preventDefault();
      hideFeedback();
      const fullName = document.getElementById('amlNameInput').value.trim();
      const documentId = document.getElementById('amlDocInput').value.trim();
      const requestedTier = Number(document.getElementById('amlTierSelect').value || 2);
      if (!fullName) return;
      try {
        const res = await apiRequest('/api/admin/aml/screen', {
          method: 'POST',
          body: { fullName, documentId, requestedTier },
        });
        const box = document.getElementById('watchmanResultBox');
        const scorePct = (Number(res.screening.topScore) * 100).toFixed(1);
        box.style.display = 'block';
        box.textContent = `نتیجه غربالگری Watchman: وضعیت «${res.screening.disposition}» · بالاترین امتیاز تطابق: ${scorePct}% · پرونده ${res.createdCase.caseId.slice(0, 8)} ایجاد شد.`;
        showFeedback('غربالگری Watchman انجام و پرونده جدید در صف Ballerine ثبت شد.', 'ok');
        await loadOverview();
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    });

    document.getElementById('publishRulesBtn').addEventListener('click', async () => {
      hideFeedback();
      if (!state.overview) return;
      const clonedRules = state.overview.decisionTable.rules.map((r) => Object.assign({}, r));
      document.querySelectorAll('#rulesTableBody .inline-rule-input').forEach((inp) => {
        const idx = Number(inp.dataset.idx);
        const field = inp.dataset.ruleField;
        if (clonedRules[idx] && field) {
          clonedRules[idx][field] = Number(inp.value) || 0;
        }
      });
      const reason = document.getElementById('rulesPublishReason').value.trim();
      try {
        const res = await apiRequest('/api/admin/rules/decision-table', {
          method: 'POST',
          body: { rules: clonedRules, reason },
        });
        showFeedback(`جدول قوانین با موفقیت به نسخه v${res.decisionTable.version} ارتقا یافت.`, 'ok');
        await loadOverview();
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    });

    document.getElementById('evalRuleForm').addEventListener('submit', async (e) => {
      e.preventDefault();
      hideFeedback();
      const channel = document.getElementById('evalChannel').value;
      const [tierStr, premStr] = document.getElementById('evalTier').value.split('-');
      const amountAfn = Number(document.getElementById('evalAmount').value || 0);
      try {
        const res = await apiRequest('/api/admin/rules/evaluate', {
          method: 'POST',
          body: {
            channel,
            kycTier: Number(tierStr),
            isPremium: premStr === 'true',
            amountAfn,
          },
        });
        const box = document.getElementById('evalResultBox');
        box.style.display = 'block';
        box.textContent = `نسخه جدول: v${res.tableVersion} · قانون منطبق: ${res.matchedRuleId} · مجاز: ${res.allowed ? 'بلی' : 'خیر'} · کارمزد: ${formatAfn(res.feeAfn)} افغانی · پاداش نقدی: ${formatAfn(res.cashbackAfn)} افغانی (${res.reason})`;
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    });

    document.getElementById('packIso8583Btn').addEventListener('click', async () => {
      hideFeedback();
      const amountAfn = Number(document.getElementById('isoAmountInput').value || 25000);
      try {
        const res = await apiRequest('/api/admin/rails/iso8583/pack', {
          method: 'POST',
          body: { amountAfn },
        });
        document.getElementById('isoOutputBox').textContent =
          `ISO 8583 MTI: ${res.unpacked.mti} (${res.byteLength} bytes)\n` +
          `WIRE HEX:\n${res.wireHex}\n\n` +
          `ROUNDTRIP UNPACKED FIELDS:\n${JSON.stringify(res.unpacked.fields, null, 2)}`;
        showFeedback('فریم باینری ISO 8583 بسته‌بندی و با موفقیت بازگشایی شد.', 'ok');
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    });

    document.getElementById('buildPacs008Btn').addEventListener('click', async () => {
      hideFeedback();
      const amountAfn = Number(document.getElementById('isoAmountInput').value || 25000);
      const creditorName = document.getElementById('isoCreditorName').value.trim();
      const creditorBic = document.getElementById('isoCreditorBic').value.trim();
      try {
        const res = await apiRequest('/api/admin/rails/iso20022/pacs008', {
          method: 'POST',
          body: { amountAfn, creditorName, creditorBic },
        });
        document.getElementById('isoOutputBox').textContent = res.xml;
        showFeedback('پیام استاندارد ISO 20022 (pacs.008) جهت ارسال به DAB RTGS آماده شد.', 'ok');
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    });

    document.getElementById('kmsEncryptBtn').addEventListener('click', async () => {
      hideFeedback();
      const plaintext = document.getElementById('kmsPlainInput').value;
      try {
        const res = await apiRequest('/api/admin/kms/demo', {
          method: 'POST',
          body: { op: 'encrypt', aad: state.lastKmsAad, plaintext },
        });
        state.lastVaultCiphertext = res.ciphertext;
        document.getElementById('kmsOutputBox').textContent =
          `OP: ENCRYPT (AES-256-GCM + AAD)\nCIPHERTEXT:\n${res.ciphertext}\n\nDECRYPT CHECK:\n${res.decryptedCheck}`;
        showFeedback('داده با کلید فعال OpenBao Transit KMS رمزگذاری شد.', 'ok');
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    });

    document.getElementById('kmsRotateBtn').addEventListener('click', async () => {
      hideFeedback();
      try {
        const res = await apiRequest('/api/admin/kms/demo', {
          method: 'POST',
          body: { op: 'rotate' },
        });
        document.getElementById('kmsOutputBox').textContent =
          `OP: KEY ROTATION\nACTIVE KEK VERSION: v${res.activeVersion}\n(داده‌های قبلی همچنان قابل بازگشایی هستند؛ برای ارتقا دکمه Rewrap را بزنید)`;
        showFeedback(`کلید ارشد OpenBao KMS به نسخه v${res.activeVersion} چرخش یافت.`, 'ok');
        await loadOverview();
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    });

    document.getElementById('kmsRewrapBtn').addEventListener('click', async () => {
      hideFeedback();
      if (!state.lastVaultCiphertext) {
        showFeedback('ابتدا روی دکمه رمزگذاری (Encrypt) کلیک کنید تا متن رمزشده ایجاد شود.', 'error');
        return;
      }
      try {
        const res = await apiRequest('/api/admin/kms/demo', {
          method: 'POST',
          body: {
            op: 'rewrap',
            aad: state.lastKmsAad,
            ciphertext: state.lastVaultCiphertext,
          },
        });
        const oldPrefix = state.lastVaultCiphertext.split(':').slice(0, 2).join(':');
        const newPrefix = res.ciphertext.split(':').slice(0, 2).join(':');
        state.lastVaultCiphertext = res.ciphertext;
        document.getElementById('kmsOutputBox').textContent =
          `OP: ZERO-DOWNTIME REWRAP (${oldPrefix} -> ${newPrefix})\nNEW CIPHERTEXT:\n${res.ciphertext}\n\nDECRYPT VERIFICATION:\n${res.decryptedCheck}`;
        showFeedback(`بازرمزگذاری بدون توقف از ${oldPrefix} به ${newPrefix} انجام شد.`, 'ok');
      } catch (err) {
        showFeedback(err.message, 'error');
      }
    });
  }

  async function init() {
    wireEvents();
    try {
      await issueSession();
      await loadOverview();
    } catch (err) {
      showFeedback(err.message || 'خطا در راه‌اندازی کنسول عملیات', 'error');
    }
  }

  document.addEventListener('DOMContentLoaded', init);
})();
