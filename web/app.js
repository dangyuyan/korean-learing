// ---- config & device id ----
const API_BASE = localStorage.getItem("hanmadi_api") || "http://127.0.0.1:8000/api/v1";

function deviceId() {
  let id = localStorage.getItem("hanmadi_device_id");
  if (!id) {
    const rand = (crypto.getRandomValues(new Uint32Array(1))[0]) >>> 0;
    id = `device_web_${Date.now()}_${rand}`;
    localStorage.setItem("hanmadi_device_id", id);
  }
  return id;
}

function deviceHeaders() { return { "X-Device-Id": deviceId() }; }
function headers() { return { "Content-Type": "application/json", ...deviceHeaders() }; }

async function api(path, options = {}) {
  const res = await fetch(`${API_BASE}${path}`, { headers: headers(), ...options });
  let data = null;
  try { data = await res.json(); } catch (_) { /* empty body */ }
  if (!res.ok) {
    const msg = (data && (data.detail || data.message)) || `请求失败 (${res.status})`;
    throw new Error(typeof msg === "string" ? msg : JSON.stringify(msg));
  }
  return data;
}

// ---- tiny helpers ----
const $ = (sel) => document.querySelector(sel);
const $$ = (sel) => Array.from(document.querySelectorAll(sel));
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

let toastTimer;
function toast(msg, isErr = false) {
  const el = $("#toast");
  el.textContent = msg;
  el.className = "toast show" + (isErr ? " err" : "");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => (el.className = "toast"), 2600);
}

// ---- connection status ----
async function pingHealth() {
  const conn = $("#conn"), text = $("#conn-text");
  try {
    const base = API_BASE.replace(/\/api\/v1$/, "");
    const res = await fetch(`${base}/health`);
    const data = await res.json();
    conn.className = "conn ok";
    text.textContent = `已连接 · ${data.model || "ok"}`;
  } catch (_) {
    conn.className = "conn bad";
    text.textContent = "后端未连接";
  }
}

// ---- tab switching ----
$$(".tab").forEach((tab) => {
  tab.addEventListener("click", () => {
    $$(".tab").forEach((t) => t.classList.remove("is-active"));
    tab.classList.add("is-active");
    $$(".view").forEach((v) => v.classList.remove("is-active"));
    $(`#view-${tab.dataset.view}`).classList.add("is-active");
    if (tab.dataset.view === "books") loadBooks();
  });
});

// ================= 句子解析 =================
$("#samples").addEventListener("click", (e) => {
  if (e.target.classList.contains("chip")) $("#sentence").value = e.target.dataset.s;
});

const KIND_LABEL = { word: "词", particle: "助词", ending: "词尾", adverb: "副词" };

$("#analyze-btn").addEventListener("click", runAnalysis);
async function runAnalysis() {
  const sentence = $("#sentence").value.trim();
  const out = $("#analysis-out");
  const btn = $("#analyze-btn");
  if (!sentence) { toast("请输入韩语句子", true); return; }

  btn.disabled = true; btn.textContent = "正在解析…";
  out.innerHTML = `<div class="state"><div class="spinner"></div>大模型正在拆解句子…（首次调用可能较慢）</div>`;
  try {
    const r = await api("/analysis", { method: "POST", body: JSON.stringify({ sentence }) });
    out.innerHTML = renderAnalysis(r);
  } catch (err) {
    out.innerHTML = `<div class="state error">⚠️ ${esc(err.message)}</div>`;
  } finally {
    btn.disabled = false; btn.textContent = "开始解析";
  }
}

function renderAnalysis(r) {
  const tokens = (r.tokens || []).map((t) =>
    `<span class="token" data-kind="${esc(t.kind)}" title="${esc(KIND_LABEL[t.kind] || t.kind)}">${esc(t.text)}</span>`
  ).join("");

  const grammar = (r.grammar || []).map((g) => `
    <div class="grammar-item">
      <div class="grammar-form">${esc(g.form)}</div>
      <div class="grammar-body">
        <div class="g-label">${esc(g.label)} <span style="color:var(--ink-faint);font-size:12px">· ${esc(KIND_LABEL[g.kind] || g.kind)}</span></div>
        <div class="g-desc">${esc(g.description)}</div>
      </div>
    </div>`).join("");

  const words = (r.words || []).map((w) => `
    <tr>
      <td class="kr">${esc(w.word)}</td>
      <td>${esc(w.meaning)}</td>
      <td style="color:var(--ink-faint)">${esc(w.part_of_speech)}</td>
    </tr>`).join("");

  return `
    <div class="result-card">
      <div class="result-head">
        <p class="translation">${esc(r.translation)}</p>
        <p class="tip">💡 ${esc(r.tip)}</p>
      </div>
      <p class="section-label">Tokens · 分词</p>
      <div class="tokens">${tokens || '<span style="color:var(--ink-faint)">无</span>'}</div>
      <p class="section-label">Grammar · 语法解析</p>
      <div class="grammar-list">${grammar}</div>
      ${(r.words && r.words.length) ? `
        <p class="section-label">Vocabulary · 生词</p>
        <div class="words-wrap">
          <table class="word-table">
            <thead><tr><th>单词</th><th>释义</th><th>词性</th></tr></thead>
            <tbody>${words}</tbody>
          </table>
        </div>
      ` : ""}
    </div>`;
}

// ================= 词书 =================
const csvEl = $("#book-csv");
csvEl.addEventListener("input", updateParseHint);
function parseCsv() {
  const lines = csvEl.value.split("\n").map((l) => l.trim()).filter(Boolean);
  const start = /^word\s*,/i.test(lines[0] || "") || /^单词\s*,/.test(lines[0] || "") ? 1 : 0;
  return lines.slice(start).map((line) => {
    const c = line.split(",");
    return {
      word: (c[0] || "").trim(),
      meaning: (c[1] || "").trim(),
      part_of_speech: (c[2] || "").trim(),
      example: c.length > 3 ? c.slice(3).join(",").trim() : "",
    };
  }).filter((w) => w.word && w.meaning);
}
function updateParseHint() {
  const n = parseCsv().length;
  const hint = $("#parse-hint");
  hint.textContent = `已识别 ${n} 个有效词条`;
  hint.className = "parse-hint" + (n > 0 ? " ok" : "");
}

$("#pdf-input").addEventListener("change", async (event) => {
  const file = event.target.files?.[0];
  if (!file) return;
  const hint = $("#pdf-hint");
  hint.textContent = `正在识别「${file.name}」…`;
  hint.className = "pdf-hint loading";
  try {
    const form = new FormData();
    form.append("file", file); form.append("title", file.name.replace(/\.pdf$/i, ""));
    const res = await fetch(`${API_BASE}/word-books/preview-pdf`, { method: "POST", headers: deviceHeaders(), body: form });
    const data = await res.json();
    if (!res.ok) throw new Error(data.detail || "PDF 解析失败");
    $("#book-title").value = data.title;
    csvEl.value = data.words.map((word) => [word.word, word.meaning, word.part_of_speech || "", word.example || ""].join(",")).join("\n");
    updateParseHint();
    hint.textContent = `已识别 ${data.words.length} 个词条，请在下方检查后确认导入。`;
    hint.className = "pdf-hint ok";
    toast("PDF 已解析，请确认词书内容");
  } catch (error) {
    hint.textContent = `PDF 解析失败：${error.message}`;
    hint.className = "pdf-hint error";
    toast(error.message, true);
  } finally { event.target.value = ""; }
});

$("#import-btn").addEventListener("click", async () => {
  const title = $("#book-title").value.trim();
  const words = parseCsv();
  if (!title) { toast("请填写词书名称", true); return; }
  if (!words.length) { toast("没有有效词条，请检查 CSV 格式", true); return; }
  const btn = $("#import-btn");
  btn.disabled = true; btn.textContent = "导入中…";
  try {
    await api("/word-books/import", { method: "POST", body: JSON.stringify({ title, words }) });
    $("#book-title").value = ""; csvEl.value = ""; updateParseHint();
    toast(`已导入 ${words.length} 个单词`);
    loadBooks();
  } catch (e) {
    toast(e.message, true);
  } finally {
    btn.disabled = false; btn.textContent = "导入词书";
  }
});

$("#refresh-books").addEventListener("click", loadBooks);

async function loadBooks() {
  const list = $("#books-list");
  list.innerHTML = `<div class="empty">加载中…</div>`;
  try {
    const books = await api("/word-books");
    if (!books.length) { list.innerHTML = `<div class="empty">还没有词书，先在左侧导入一本吧。</div>`; return; }
    list.innerHTML = books.map((b) => `
      <div class="book-card">
        <div class="book-ico">📖</div>
        <div class="book-meta">
          <h4>${esc(b.title)}</h4>
          <p>${b.word_count} 个词${b.description ? " · " + esc(b.description) : ""}</p>
        </div>
        <button class="btn outline small" data-book="${b.id}" data-title="${esc(b.title)}">开始背词</button>
      </div>`).join("");
    $$("[data-book]").forEach((btn) =>
      btn.addEventListener("click", () => startStudy(+btn.dataset.book, btn.dataset.title))
    );
  } catch (e) {
    list.innerHTML = `<div class="empty">加载失败：${esc(e.message)}</div>`;
  }
}

// ================= 背词卡片 =================
let study = { cards: [], index: 0, bookId: null, title: "" };
const overlay = $("#study-overlay");
const cardEl = $("#flashcard");

async function startStudy(bookId, title) {
  study = { cards: [], index: 0, bookId, title };
  $("#study-book").textContent = title;
  overlay.classList.add("open");
  $("#flashcard-inner").innerHTML = `<div class="face front"><div class="spinner"></div></div>`;
  $("#grade-row").hidden = true;
  $("#flip-hint").textContent = "加载中…";
  try {
    study.cards = await api(`/word-books/${bookId}/study`);
    renderCard();
  } catch (e) {
    $("#flashcard-inner").innerHTML = `<div class="face front"><p>${esc(e.message)}</p></div>`;
    $("#flip-hint").textContent = "";
  }
}

function renderCard() {
  const { cards, index } = study;
  const total = cards.length;
  cardEl.classList.remove("flipped");
  if (!total) return finishStudy("这本词书暂时没有待复习的单词。");
  if (index >= total) return finishStudy("本轮复习完成，做得很好！");

  const c = cards[index];
  $("#study-progress").textContent = `${index + 1} / ${total}`;
  $("#study-bar-fill").style.width = `${(index) / total * 100}%`;
  $("#grade-row").hidden = true;
  $("#flip-hint").textContent = "点击卡片查看释义";
  $("#flashcard-inner").innerHTML = `
    <div class="face front">
      <p class="tag">KOREAN</p>
      <div class="kr-word">${esc(c.word)}</div>
    </div>
    <div class="face back">
      <div class="kr-word">${esc(c.word)}</div>
      <p class="meaning">${esc(c.meaning)}</p>
      ${c.part_of_speech ? `<p class="pos">${esc(c.part_of_speech)}</p>` : ""}
      ${c.example ? `<p class="example">${esc(c.example)}</p>` : ""}
    </div>`;
}

cardEl.addEventListener("click", () => {
  if (study.index >= study.cards.length || !study.cards.length) return;
  const flipped = cardEl.classList.toggle("flipped");
  $("#flip-hint").textContent = flipped ? "你记住这个词了吗？" : "点击卡片查看释义";
  $("#grade-row").hidden = !flipped;
});

async function grade(remembered) {
  const c = study.cards[study.index];
  if (!c) return;
  $("#grade-forgot").disabled = $("#grade-remember").disabled = true;
  try {
    await api(`/word-books/${study.bookId}/words/${c.id}/review`, {
      method: "POST", body: JSON.stringify({ remembered }),
    });
    study.index++;
    renderCard();
  } catch (e) {
    toast(e.message, true);
  } finally {
    $("#grade-forgot").disabled = $("#grade-remember").disabled = false;
  }
}
$("#grade-forgot").addEventListener("click", () => grade(false));
$("#grade-remember").addEventListener("click", () => grade(true));

function finishStudy(message) {
  $("#study-bar-fill").style.width = "100%";
  $("#study-progress").textContent = "";
  $("#flip-hint").textContent = "";
  $("#grade-row").hidden = true;
  $("#flashcard-inner").innerHTML = `<div class="face front study-done"><div class="emoji">🎉</div><p>${esc(message)}</p></div>`;
}

function closeStudy() { overlay.classList.remove("open"); }
$("#study-close").addEventListener("click", closeStudy);
overlay.addEventListener("click", (e) => { if (e.target === overlay) closeStudy(); });
document.addEventListener("keydown", (e) => { if (e.key === "Escape") closeStudy(); });

// ---- boot ----
pingHealth();
setInterval(pingHealth, 15000);
updateParseHint();
