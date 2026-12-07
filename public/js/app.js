/* LAN Game - Tic-Tac-Toe */
(function () {
  'use strict';

  const state = { roomId: '', side: 'X', room: null, timer: null };
  const CODE_KEY = 'lanGameRoom';
  const SIDE_KEY = 'lanGameSide';

  const $ = (sel) => document.querySelector(sel);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  }[c]));

  let toastTimer = null;
  function toast(message, isError) {
    const el = $('#toast');
    el.textContent = message;
    el.classList.toggle('error', !!isError);
    el.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('show'), 2400);
  }

  async function api(url, method, body) {
    const res = await fetch(url, {
      method: method || 'GET',
      headers: body ? { 'Content-Type': 'application/json' } : undefined,
      body: body ? JSON.stringify(body) : undefined,
      cache: 'no-store',
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.message || 'HTTP ' + res.status);
    return data;
  }

  function showGame() {
    $('#lobby').hidden = true;
    $('#game').hidden = false;
    clearInterval(state.timer);
    state.timer = setInterval(pollRoom, 1200);
  }

  function showLobby() {
    clearInterval(state.timer);
    state.timer = null;
    state.roomId = '';
    state.room = null;
    localStorage.removeItem(CODE_KEY);
    localStorage.removeItem(SIDE_KEY);
    $('#game').hidden = true;
    $('#lobby').hidden = false;
  }

  async function pollRoom() {
    if (!state.roomId) return;
    try {
      const data = await api('/api/room?id=' + encodeURIComponent(state.roomId));
      state.room = data.room;
      renderRoom();
      $('#connLed').className = 'led on';
    } catch (err) {
      $('#connLed').className = 'led';
      $('#connLed').style.background = 'var(--red)';
    }
  }

  function renderRoom() {
    const room = state.room;
    if (!room) return;
    $('#roomCode').textContent = room.id;
    $('#sideBadge').textContent = 'kamu: ' + state.side;
    $('#playerX').querySelector('.who').textContent = room.players.X ? 'pemain' : 'menunggu…';
    $('#playerO').querySelector('.who').textContent = room.players.O ? 'pemain' : 'menunggu…';
    $('#playerX').classList.toggle('active', room.turn === 'X' && !room.winner);
    $('#playerO').classList.toggle('active', room.turn === 'O' && !room.winner);

    const board = $('#board');
    board.innerHTML = '';
    (room.board || []).forEach((cell, i) => {
      const btn = document.createElement('button');
      btn.className = 'cell' + (cell ? ' filled ' + cell.toLowerCase() : '');
      if ((room.line || []).includes(i)) btn.classList.add('win');
      btn.textContent = cell || '';
      btn.setAttribute('aria-label', 'Kotak ' + (i + 1) + (cell ? ' berisi ' + cell : ' kosong'));
      btn.disabled = !!cell || !!room.winner;
      btn.addEventListener('click', () => playMove(i));
      board.appendChild(btn);
    });

    let status;
    if (room.winner === 'seri') status = 'Seri - tidak ada pemenang!';
    else if (room.winner) status = 'Pemenang: ' + room.winner + '!';
    else if (!room.players.X || !room.players.O) status = 'Menunggu pemain lain bergabung…';
    else status = 'Giliran ' + room.turn + (room.turn === state.side ? ' (kamu)' : '');
    $('#status').textContent = status;
  }

  async function playMove(cell) {
    try {
      const data = await api('/api/move', 'POST', { id: state.roomId, side: state.side, cell });
      state.room = data.room;
      renderRoom();
    } catch (err) {
      toast(err.message, true);
    }
  }

  $('#createBtn').addEventListener('click', async () => {
    try {
      const data = await api('/api/room', 'POST');
      state.roomId = data.room.id;
      state.side = 'X';
      localStorage.setItem(CODE_KEY, state.roomId);
      localStorage.setItem(SIDE_KEY, state.side);
      state.room = data.room;
      showGame();
      renderRoom();
    } catch (err) {
      toast('Gagal membuat room', true);
    }
  });

  $('#sidePick').addEventListener('click', (e) => {
    const btn = e.target.closest('.side');
    if (!btn) return;
    document.querySelectorAll('.side').forEach((s) => s.classList.toggle('active', s === btn));
  });

  $('#joinBtn').addEventListener('click', async () => {
    const code = $('#joinCode').value.trim().toUpperCase();
    if (!code) { toast('Isi kode room', true); return; }
    const side = document.querySelector('.side.active').dataset.side;
    try {
      const data = await api('/api/join', 'POST', { id: code, side });
      state.roomId = data.room.id;
      state.side = side;
      localStorage.setItem(CODE_KEY, state.roomId);
      localStorage.setItem(SIDE_KEY, state.side);
      state.room = data.room;
      showGame();
      renderRoom();
    } catch (err) {
      toast(err.message, true);
    }
  });

  $('#resetBtn').addEventListener('click', async () => {
    try {
      const data = await api('/api/reset', 'POST', { id: state.roomId });
      state.room = data.room;
      renderRoom();
    } catch (err) {
      toast(err.message, true);
    }
  });

  $('#leaveBtn').addEventListener('click', showLobby);

  function tickClock() {
    const now = new Date();
    $('#clock').textContent = String(now.getHours()).padStart(2, '0') + ':' + String(now.getMinutes()).padStart(2, '0');
  }

  // init: lanjutkan room lama jika ada
  tickClock();
  setInterval(tickClock, 15000);
  const savedRoom = localStorage.getItem(CODE_KEY);
  const savedSide = localStorage.getItem(SIDE_KEY);
  if (savedRoom && savedSide) {
    state.roomId = savedRoom;
    state.side = savedSide;
    showGame();
    pollRoom();
  }
})();
