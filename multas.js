(function () {
  const client = window.WK_SUPABASE_CLIENT;
  const bucketName = 'fleet-fine-pdfs';
  const staleDays = 15;
  const statuses = [
    'Pendente',
    'Aguardando solicitação ao Financeiro',
    'Pagamento solicitado ao Financeiro',
    'Pago'
  ];
  const state = { vehicles: [], verifications: [], fines: [], history: [], selectedVehicleId: '', loading: false, requestId: 0 };

  const escapeHtml = value => String(value ?? '').replace(/[&<>"']/g, character => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[character]);
  const today = () => {
    const now = new Date();
    return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
  };
  const formatDate = value => value ? new Date(`${value.slice(0, 10)}T00:00:00`).toLocaleDateString('pt-BR') : 'Não informado';
  const formatMoney = value => Number(value || 0).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' });
  const daysUntil = value => Math.round((Date.parse(`${value}T00:00:00Z`) - Date.parse(`${today()}T00:00:00Z`)) / 86400000);
  const showMessage = (message, isError = false) => {
    const element = document.getElementById('multasMessage');
    if (!element) return;
    element.textContent = message || '';
    element.classList.toggle('error', isError);
  };

  function getVehicle(id) { return state.vehicles.find(vehicle => vehicle.id === id); }
  function getVehicleFines(vehicleId) { return state.fines.filter(fine => fine.vehicle_id === vehicleId); }
  function latestVerification(vehicleId) {
    return state.verifications.find(item => item.vehicle_id === vehicleId) || null;
  }
  function isStale(vehicleId) {
    const latest = latestVerification(vehicleId);
    return !latest || daysUntil(latest.verified_on) <= -staleDays;
  }
  function dueClass(fine) {
    if (fine.status === 'Pago') return 'paid';
    const days = daysUntil(fine.due_date);
    if (days < 0) return 'overdue';
    if (days <= 7) return 'due-soon';
    return 'pending';
  }
  function dueLabel(fine) {
    if (fine.status === 'Pago') return 'Pago';
    const days = daysUntil(fine.due_date);
    if (days < 0) return `Vencida há ${Math.abs(days)} dia(s)`;
    if (days === 0) return 'Vence hoje';
    if (days <= 3) return `Vence em ${days} dia(s)`;
    if (days <= 7) return `Vence em ${days} dias`;
    return 'No prazo';
  }
  function statusClass(status) {
    if (status === 'Pago') return 'paid';
    if (status === 'Pagamento solicitado ao Financeiro') return 'requested';
    return 'pending';
  }
  function statusSelect(fine) {
    return `<select aria-label="Alterar status da multa" data-fine-status="${escapeHtml(fine.id)}">${statuses.map(status => `<option value="${escapeHtml(status)}" ${fine.status === status ? 'selected' : ''}>${escapeHtml(status)}</option>`).join('')}</select>`;
  }
  function matchesDueFilter(fine, filter) {
    if (!filter || fine.status === 'Pago') return !filter;
    const days = daysUntil(fine.due_date);
    if (filter === 'overdue') return days < 0;
    if (filter === 'today') return days === 0;
    if (filter === '3days') return days >= 0 && days <= 3;
    if (filter === '7days') return days >= 0 && days <= 7;
    return true;
  }
  function currentFilters() {
    return {
      category: document.getElementById('multasFilterCategory')?.value || '',
      plate: (document.getElementById('multasFilterPlate')?.value || '').trim().toUpperCase(),
      status: document.getElementById('multasFilterStatus')?.value || '',
      due: document.getElementById('multasFilterDue')?.value || ''
    };
  }
  function fineMatchesFilters(fine, filters) {
    return (!filters.status || fine.status === filters.status) && matchesDueFilter(fine, filters.due);
  }

  function renderMetrics() {
    const unpaid = state.fines.filter(fine => fine.status !== 'Pago');
    const upcoming = unpaid.filter(fine => daysUntil(fine.due_date) >= 0 && daysUntil(fine.due_date) <= 7).length;
    const overdue = unpaid.filter(fine => daysUntil(fine.due_date) < 0).length;
    const awaiting = state.fines.filter(fine => fine.status === 'Pagamento solicitado ao Financeiro').length;
    const verified = state.vehicles.filter(vehicle => !isStale(vehicle.id)).length;
    const metrics = [
      ['Total de cavalos', state.vehicles.filter(vehicle => vehicle.category === 'CAVALO').length, ''],
      ['Total de carretas', state.vehicles.filter(vehicle => vehicle.category === 'CARRETA').length, ''],
      ['Placas verificadas', verified, ''],
      ['Precisam de verificação', state.vehicles.length - verified, 'warning'],
      ['Multas pendentes', unpaid.length, 'warning'],
      ['Próximas do vencimento', upcoming, 'warning'],
      ['Multas vencidas', overdue, 'danger'],
      ['Aguardando confirmação', awaiting, '']
    ];
    document.getElementById('multasMetrics').innerHTML = metrics.map(([label, value, tone]) => `<div class="multas-metric ${tone}"><span>${label}</span><strong>${value}</strong></div>`).join('');
  }

  function renderFinanceAlerts(filters) {
    const rows = state.fines.filter(fine => fine.status !== 'Pago' &&
      ['Pendente', 'Aguardando solicitação ao Financeiro'].includes(fine.status) &&
      fineMatchesFilters(fine, filters) &&
      (!filters.category || getVehicle(fine.vehicle_id)?.category === filters.category) &&
      (!filters.plate || getVehicle(fine.vehicle_id)?.plate.includes(filters.plate)))
      .sort((a, b) => a.due_date.localeCompare(b.due_date));
    document.getElementById('financeiroCount').textContent = String(rows.length);
    document.getElementById('financeiroRows').innerHTML = rows.length ? rows.map(fine => {
      const vehicle = getVehicle(fine.vehicle_id);
      return `<tr><td>${escapeHtml(vehicle?.plate || 'Veículo')}</td><td>${escapeHtml(fine.citation_number)}</td><td>${formatMoney(fine.amount)}</td><td>${formatDate(fine.due_date)}</td><td><span class="multas-badge ${dueClass(fine)}">${escapeHtml(fine.status)} · ${dueLabel(fine)}</span></td><td><button type="button" data-open-fine-vehicle="${escapeHtml(fine.vehicle_id)}">Abrir</button> <button type="button" data-request-fine="${escapeHtml(fine.id)}">Registrar solicitação</button></td></tr>`;
    }).join('') : '<tr><td colspan="6" class="multas-empty">Nenhuma multa aguardando solicitação ao Financeiro.</td></tr>';
  }

  function renderVehicles(filters) {
    const vehicles = state.vehicles.filter(vehicle => (!filters.category || vehicle.category === filters.category) &&
      (!filters.plate || vehicle.plate.includes(filters.plate)) &&
      (!filters.status && !filters.due || getVehicleFines(vehicle.id).some(fine => fineMatchesFilters(fine, filters))));
    document.getElementById('multasVehicleGroups').innerHTML = ['CAVALO', 'CARRETA'].map(category => {
      const members = vehicles.filter(vehicle => vehicle.category === category);
      return `<section><h2 class="multas-category">${category === 'CAVALO' ? 'CAVALOS' : 'CARRETAS'} <span class="multas-count">${members.length}</span></h2><div class="multas-vehicle-grid">${members.map(vehicle => {
        const check = latestVerification(vehicle.id);
        const unpaidFines = getVehicleFines(vehicle.id).filter(fine => fine.status !== 'Pago');
        const overdue = unpaidFines.some(fine => daysUntil(fine.due_date) < 0);
        const verificationNeeded = isStale(vehicle.id);
        const statusClassName = overdue ? 'has-overdue' : verificationNeeded || unpaidFines.length ? 'needs-check' : '';
        const statusLabel = overdue ? 'Multa vencida' : verificationNeeded ? 'Verificação necessária' : unpaidFines.length ? `${unpaidFines.length} multa(s) pendente(s)` : 'Em dia';
        const statusBadge = overdue ? 'overdue' : verificationNeeded || unpaidFines.length ? 'pending' : 'paid';
        const verificationLabel = check ? `${check.no_fines_found ? 'Sem multas' : 'Última verificação'}: ${formatDate(check.verified_on)}` : 'Sem verificação registrada';
        return `<button type="button" class="multas-vehicle-card ${statusClassName}" data-open-vehicle="${escapeHtml(vehicle.id)}"><span class="multas-vehicle-category">${vehicle.category === 'CAVALO' ? 'CAVALO' : 'CARRETA'}</span><strong>${escapeHtml(vehicle.plate)}</strong><span class="multas-vehicle-meta"><span>${verificationLabel}</span><span>${unpaidFines.length} multa(s) pendente(s)</span></span><span class="multas-badge ${statusBadge}">${statusLabel}</span></button>`;
      }).join('')}</div></section>`;
    }).join('');
  }

  function renderHistory(fineId) {
    return state.history.filter(item => item.fine_id === fineId).map(item =>
      `<div>${escapeHtml(item.old_status || 'Criada')} → ${escapeHtml(item.new_status)} · ${new Date(item.changed_at).toLocaleString('pt-BR')}</div>`
    ).join('') || '<div>Status inicial registrado.</div>';
  }

  function renderVehicleDetail() {
    const vehicle = getVehicle(state.selectedVehicleId);
    if (!vehicle) return;
    const check = latestVerification(vehicle.id);
    const verificationNeeded = isStale(vehicle.id);
    const hasUnpaidFines = getVehicleFines(vehicle.id).some(fine => fine.status !== 'Pago');
    const noFinesConfirmed = Boolean(check && !verificationNeeded && !hasUnpaidFines);
    const summaryStatus = verificationNeeded ? 'Verificação necessária (15+ dias)' : noFinesConfirmed ? `Em dia · ${formatDate(check.verified_on)}` : `Última verificação: ${formatDate(check?.verified_on)}`;
    document.getElementById('multasVehicleSummary').innerHTML = `<div class="multas-vehicle-summary"><div><span class="multas-overline">${vehicle.category === 'CAVALO' ? 'CAVALO' : 'CARRETA'}</span><h2>${escapeHtml(vehicle.plate)}</h2></div><span class="multas-badge ${verificationNeeded ? 'pending' : noFinesConfirmed ? 'paid' : 'requested'}">${summaryStatus}</span></div>`;
    const vehicleHistory = state.verifications.filter(item => item.vehicle_id === vehicle.id);
    document.getElementById('multasVerificationHistory').innerHTML = vehicleHistory.length
      ? `<div class="multas-history-list">${vehicleHistory.map(item => `<span class="multas-history-date">${formatDate(item.verified_on)}${item.no_fines_found ? ' · Nenhuma multa encontrada' : ''}</span>`).join('')}</div>`
      : '<p class="multas-empty">Nenhuma verificação registrada.</p>';
    const dateInput = document.getElementById('multasVerificationDate');
    if (dateInput && !dateInput.value) dateInput.value = today();
    document.getElementById('multasFineForm').dataset.vehicleId = vehicle.id;

    const filters = currentFilters();
    const fines = getVehicleFines(vehicle.id).filter(fine => fineMatchesFilters(fine, filters)).sort((a, b) => a.due_date.localeCompare(b.due_date));
    document.getElementById('multasVehicleFineCount').textContent = String(fines.length);
    document.getElementById('multasVehicleFines').innerHTML = fines.length ? fines.map(fine => `
      <article class="multas-fine-card">
        <div class="multas-fine-card-head"><div><h4>Auto ${escapeHtml(fine.citation_number)}</h4><span class="multas-badge ${dueClass(fine)}">${escapeHtml(fine.status)} · ${dueLabel(fine)}</span></div><strong>${formatMoney(fine.amount)}</strong></div>
        <div class="multas-fine-meta"><span>Infração: ${formatDate(fine.infraction_date)}</span><span>Vencimento: ${formatDate(fine.due_date)}</span><span>${escapeHtml(fine.description)}</span>${fine.requested_at ? `<span>Solicitado: ${new Date(fine.requested_at).toLocaleString('pt-BR')}</span>` : ''}${fine.paid_at ? `<span>Pago: ${new Date(fine.paid_at).toLocaleString('pt-BR')}</span>` : ''}</div>
        ${fine.notes ? `<p>${escapeHtml(fine.notes)}</p>` : ''}
        <div class="multas-fine-actions">${fine.pdf_path ? `<button type="button" data-pdf-fine="${escapeHtml(fine.id)}" data-download="false">Abrir PDF</button><button type="button" data-pdf-fine="${escapeHtml(fine.id)}" data-download="true">Baixar PDF</button>` : '<span class="multas-empty">PDF não anexado.</span>'}${statusSelect(fine)}</div>
        <div class="multas-status-history">${renderHistory(fine.id)}</div>
      </article>`).join('') : '<div class="multas-empty">Nenhuma multa corresponde aos filtros.</div>';
  }

  function render() {
    const filters = currentFilters();
    renderMetrics();
    renderFinanceAlerts(filters);
    renderVehicles(filters);
    const detail = document.getElementById('multasVehicleDetail');
    const overview = document.getElementById('multasOverview');
    detail.hidden = !state.selectedVehicleId;
    overview.hidden = Boolean(state.selectedVehicleId);
    if (state.selectedVehicleId) renderVehicleDetail();
  }

  async function loadRows() {
    if (!client || !document.body.classList.contains('authenticated')) return;
    const requestId = ++state.requestId;
    state.loading = true;
    showMessage('Carregando dados persistidos no Supabase...');
    const [vehicles, verifications, fines, history] = await Promise.all([
      client.from('fleet_vehicles').select('*').order('category').order('plate'),
      client.from('fleet_fine_verifications').select('*').order('verified_on', { ascending: false }).order('created_at', { ascending: false }),
      client.from('fleet_traffic_fines').select('*').order('due_date'),
      client.from('fleet_fine_status_history').select('*').order('changed_at', { ascending: false })
    ]);
    if (requestId !== state.requestId) return;
    const failed = [vehicles, verifications, fines, history].find(result => result.error);
    if (failed) {
      state.loading = false;
      if (failed.error.code === 'PGRST205') {
        showMessage(`Tabela ausente no schema do Supabase: ${failed.error.message}. Execute supabase-migration-controle-multas.sql no SQL Editor do projeto e clique em Atualizar.`, true);
      } else {
        showMessage(`Não foi possível carregar o módulo: ${failed.error.message}`, true);
      }
      return;
    }
    state.vehicles = vehicles.data || [];
    state.verifications = verifications.data || [];
    state.fines = fines.data || [];
    state.history = history.data || [];
    state.loading = false;
    document.getElementById('multasFilterStatus').innerHTML = '<option value="">Todos</option>' + statuses.map(status => `<option value="${escapeHtml(status)}">${escapeHtml(status)}</option>`).join('');
    const horses = state.vehicles.filter(vehicle => vehicle.category === 'CAVALO').length;
    const trailers = state.vehicles.filter(vehicle => vehicle.category === 'CARRETA').length;
    if (horses !== 11 || trailers !== 16) {
      showMessage(`Dados carregados, mas a frota está incompleta: ${horses}/11 cavalos e ${trailers}/16 carretas.`, true);
    } else {
      showMessage(`${state.vehicles.length} veículos carregados: ${horses} cavalos e ${trailers} carretas.`);
    }
    render();
  }

  async function saveVerification(noFinesFound = false) {
    const date = document.getElementById('multasVerificationDate').value;
    if (!date || !state.selectedVehicleId) return showMessage('Informe a data consultada.', true);
    const hasUnpaidFines = getVehicleFines(state.selectedVehicleId).some(fine => fine.status !== 'Pago');
    if (noFinesFound && hasUnpaidFines) {
      return showMessage('Esta placa tem multa(s) não paga(s) cadastrada(s). Regularize ou confira os registros antes de marcá-la sem pendências.', true);
    }
    const verification = {
      vehicle_id: state.selectedVehicleId,
      verified_on: date
    };
    if (noFinesFound) verification.no_fines_found = true;
    let { error } = await client.from('fleet_fine_verifications').insert(verification);
    let explicitOutcomeStored = true;
    if (noFinesFound && error && ['42703', 'PGRST204'].includes(error.code) && error.message.includes('no_fines_found')) {
      const fallback = await client.from('fleet_fine_verifications').insert({
        vehicle_id: state.selectedVehicleId,
        verified_on: date
      });
      error = fallback.error;
      explicitOutcomeStored = false;
    }
    if (error) {
      return showMessage(`Não foi possível registrar: ${error.message}`, true);
    }
    const successMessage = noFinesFound
      ? explicitOutcomeStored
        ? 'Verificação registrada: placa Em dia, sem multas pendentes.'
        : 'Verificação registrada e placa Em dia. Reaplique a migration para guardar também o resultado detalhado no histórico.'
      : 'Verificação registrada no histórico.';
    showMessage(successMessage);
    await loadRows();
  }

  async function saveFine(event) {
    event.preventDefault();
    const form = event.currentTarget;
    const vehicleId = form.dataset.vehicleId;
    if (!vehicleId) return;
    const data = new FormData(form);
    const file = data.get('pdf');
    if (file?.size) {
      if (file.type !== 'application/pdf' && !file.name.toLowerCase().endsWith('.pdf')) return showMessage('O anexo precisa ser um arquivo PDF.', true);
      if (file.size > 25 * 1024 * 1024) return showMessage('O PDF excede o limite de 25 MB.', true);
    }
    const { data: fine, error } = await client.from('fleet_traffic_fines').insert({
      vehicle_id: vehicleId,
      citation_number: String(data.get('numero_auto')).trim(),
      infraction_date: data.get('data_infracao'),
      description: String(data.get('descricao')).trim(),
      amount: Number(data.get('valor')),
      due_date: data.get('data_vencimento'),
      notes: String(data.get('observacoes') || '').trim(),
      status: 'Pendente'
    }).select().single();
    if (error) return showMessage(`Não foi possível salvar a multa: ${error.message}`, true);

    let fileError = null;
    if (file?.size) {
      const safeName = file.name.normalize('NFKD').replace(/[^a-zA-Z0-9._-]/g, '-').slice(-100) || 'multa.pdf';
      const path = `${fine.id}/${crypto.randomUUID()}-${safeName}`;
      const upload = await client.storage.from(bucketName).upload(path, file, { contentType: 'application/pdf', upsert: false });
      if (upload.error) fileError = upload.error;
      else {
        const update = await client.from('fleet_traffic_fines').update({ pdf_path: path }).eq('id', fine.id);
        if (update.error) fileError = update.error;
      }
    }
    form.reset();
    showMessage(fileError ? `Multa salva, mas o PDF não foi anexado: ${fileError.message}` : 'Multa salva com status Pendente.');
    await loadRows();
  }

  async function updateFineStatus(id, status) {
    if (!statuses.includes(status)) return;
    const { error } = await client.from('fleet_traffic_fines').update({ status }).eq('id', id);
    if (error) return showMessage(`Não foi possível atualizar o status: ${error.message}`, true);
    showMessage('Status atualizado. A alteração e a data foram registradas no histórico.');
    await loadRows();
  }

  async function openFinePdf(id, download) {
    const fine = state.fines.find(item => item.id === id);
    if (!fine?.pdf_path) return;
    const pdfWindow = window.open('about:blank', '_blank');
    if (!pdfWindow) return showMessage('Permita a abertura de novas janelas para visualizar o PDF.', true);
    const { data, error } = await client.storage.from(bucketName).createSignedUrl(fine.pdf_path, 60, download ? { download: true } : undefined);
    if (error) {
      pdfWindow.close();
      return showMessage(`Não foi possível abrir o PDF: ${error.message}`, true);
    }
    pdfWindow.opener = null;
    pdfWindow.location.href = data.signedUrl;
  }

  function openVehicle(id) {
    state.selectedVehicleId = id;
    const form = document.getElementById('multasFineForm');
    if (form) form.reset();
    const date = document.getElementById('multasVerificationDate');
    if (date) date.value = today();
    render();
    document.getElementById('multasVehicleDetail').scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  function closeVehicle() {
    state.selectedVehicleId = '';
    render();
    document.getElementById('tab-multas').scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  async function init() {
    ['multasFilterCategory', 'multasFilterPlate', 'multasFilterStatus', 'multasFilterDue'].forEach(id => {
      document.getElementById(id).addEventListener('input', render);
      document.getElementById(id).addEventListener('change', render);
    });
    document.getElementById('multasFineForm').addEventListener('submit', saveFine);
    document.addEventListener('click', event => {
      const vehicleButton = event.target.closest('[data-open-vehicle], [data-open-fine-vehicle]');
      if (vehicleButton) return openVehicle(vehicleButton.dataset.openVehicle || vehicleButton.dataset.openFineVehicle);
      const requestButton = event.target.closest('[data-request-fine]');
      if (requestButton) return updateFineStatus(requestButton.dataset.requestFine, 'Pagamento solicitado ao Financeiro');
      const pdfButton = event.target.closest('[data-pdf-fine]');
      if (pdfButton) return openFinePdf(pdfButton.dataset.pdfFine, pdfButton.dataset.download === 'true');
    });
    document.addEventListener('change', event => {
      if (event.target.matches('[data-fine-status]')) updateFineStatus(event.target.dataset.fineStatus, event.target.value);
    });
    const observer = new MutationObserver(() => {
      if (document.body.classList.contains('authenticated')) loadRows();
      else {
        state.requestId++;
        state.vehicles = [];
        state.verifications = [];
        state.fines = [];
        state.history = [];
        state.selectedVehicleId = '';
      }
    });
    observer.observe(document.body, { attributes: true, attributeFilter: ['class'] });
    if (document.body.classList.contains('authenticated')) await loadRows();
  }

  window.carregarModuloMultas = loadRows;
  window.abrirVeiculoMultas = openVehicle;
  window.fecharDetalheVeiculo = closeVehicle;
  window.registrarVerificacaoMultas = saveVerification;
  window.registrarVerificacaoSemMultas = () => saveVerification(true);
  window.addEventListener('DOMContentLoaded', init);
})();