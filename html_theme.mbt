///|
// Only the static script below can execute. The HTML test verifies the CSP hash.
const HTML_HEAD =
  #|<!doctype html>
  #|<html lang="zh-CN"><head><meta charset="utf-8">
  #|<meta name="viewport" content="width=device-width,initial-scale=1">
  #|<meta http-equiv="Content-Security-Policy" content="default-src 'none';style-src 'unsafe-inline';script-src 'sha256-Kn9xaFH7Ab30+GoY/jeN+lSIza94DukQSQWuqQGA7hs=';base-uri 'none';form-action 'none'">
  #|<title>稀疏重建质量报告 · ColmapAudit</title>
  #|<style>
  #|*{box-sizing:border-box}
  #|:root{--ink:#152c39;--muted:#566b79;--line:#e0e7ea;--teal:#08796d;--amber:#a6500c}
  #|body{margin:0;background:#f3f6f7;color:var(--ink);font:14px/1.55 "Segoe UI","PingFang SC","Microsoft YaHei",sans-serif;font-variant-numeric:tabular-nums}
  #|.wrap{width:min(1120px,92%);margin:auto}
  #|.row,.title,.brand,.badge,.legend,.legend span,.rules,.track,.bar,.tablefoot,.ends,h2,button,.search{display:flex;align-items:center;gap:10px}
  #|.row,.track,.tablefoot,.ends{justify-content:space-between}
  #|header{background:white;border-bottom:1px solid var(--line)}
  #|header .row{height:66px}
  #|.brand{font:bold 21px/1 "Segoe UI",sans-serif;letter-spacing:-.8px}
  #|.brand svg{width:30px}
  #|.icon{width:1.28em;height:1.28em;flex:none;stroke:currentColor;fill:none;stroke-width:1.8;stroke-linejoin:round;stroke-linecap:round}
  #|button,input{color:inherit;background:transparent;font:inherit;border:0;padding:0;min-width:0}
  #|button{cursor:pointer}
  #|.interactive{display:none}
  #|.ready .interactive{display:flex}
  #|#print,.search{padding:7px 13px;border:1px solid #d7e0e4;border-radius:8px;gap:7px;font-size:13px;color:#364e5c}
  #|#print:hover,.search:focus-within{border-color:var(--teal);color:var(--teal)}
  #|.title{margin:31px 0 22px;gap:16px;flex-wrap:wrap}
  #|h1,h2,h3,p,ul{margin:0}
  #|h1{font-size:27px;line-height:1.35;letter-spacing:.02em}
  #|h2{font-size:17px;line-height:1.4}
  #|h2 .icon{color:var(--teal)}
  #|h3{font-size:15px}
  #|.badge{border-radius:20px;padding:4px 11px;font-size:13px;gap:6px;font-weight:600}
  #|.badge:before,.legend span:before{content:"";width:8px;height:8px;background:currentColor;border-radius:50%}
  #|.review{color:var(--amber);background:#ffead1}
  #|.ok,.all{color:var(--teal);background:#dcf6ed}
  #|.partial{color:#245aa5;background:#e0ecff}
  #|.rules,.legend,.ends,.note,.tablefoot{color:var(--muted);font-size:13px}
  #|.rules{margin-left:auto;gap:14px;flex-wrap:wrap}
  #|.rules span+span{padding-left:14px;line-height:1;border-left:1px solid #bdcacf}
  #|.panel{min-width:0;background:white;border:1px solid #dfe6e9;border-radius:16px;padding:24px;box-shadow:0 2px 3px #213f5010}
  #|.capture{display:grid;grid-template-columns:164px minmax(0,1fr);align-items:center;padding:26px 30px;gap:30px}
  #|.circle{display:grid;place-items:center;justify-self:center;background:conic-gradient(var(--teal) var(--matched),#f5ad51 0);border-radius:50%;width:148px;height:148px}
  #|.circle div{background:white;width:124px;height:124px;display:flex;justify-content:center;align-items:center;flex-direction:column;gap:3px;border-radius:50%;color:var(--muted);font-size:13px}
  #|.circle strong{font-size:29px;font-weight:650;line-height:1.2;letter-spacing:-1px;color:var(--ink)}
  #|.sequence{min-width:0;border-left:1px solid var(--line);padding-left:32px}
  #|.legend{gap:18px;flex-wrap:wrap}
  #|.legend b{color:var(--ink)}
  #|.legend span{gap:6px}
  #|.legend span:before{background:var(--teal);border-radius:2px;width:10px;height:10px}
  #|.legend span+span:before{background:#f5ad51}
  #|em{font-style:normal}
  #|.timeline{display:flex;text-align:center;margin:16px 0 14px;overflow:hidden;border-radius:6px}
  #|.timeline span{flex:1;min-width:0}
  #|.frames{gap:5px;font-weight:600;line-height:38px}
  #|.frames span{border-radius:5px}
  #|.bands{height:25px;margin-bottom:3px}
  #|.ends{margin-bottom:10px}
  #|.hit{background:var(--teal);color:white}
  #|.miss{background:repeating-linear-gradient(125deg,#ffce87 0 7px,#ffd79e 7px 13px);color:#733800}
  #|ul{list-style:none;padding:0}
  #|.gaps,details ul{max-height:190px;overflow:auto}
  #|.gaps li,.all{display:flex;align-items:center;border-radius:7px;gap:18px;padding:10px 14px}
  #|.gaps li+li{margin-top:5px}
  #|.flag,details{background:#fff5e7;color:#87420a}
  #|.short{background:#f3f6f7;color:#445965}
  #|.gaps strong{margin-left:auto;font-size:13px}
  #|.gaps b,.gaps strong{flex:none}
  #|code{font:13px/1.6 Consolas,"SFMono-Regular",monospace;overflow-wrap:anywhere}
  #|code span{margin:0 4px}
  #|details{margin-top:10px;padding:8px 12px;border-radius:7px}
  #|summary{cursor:pointer}
  #|details li,.unknown p,.images p{margin-top:10px}
  #|.grid{display:grid;grid-template-columns:minmax(0,1.85fr) minmax(320px,1fr);gap:20px;margin:20px 0 40px}
  #|.images{display:flex;flex-direction:column}
  #|.search{width:183px;padding:6px 10px;color:var(--muted);background:#fafbfc}
  #|.search input{width:100%;outline:none}
  #|.search input::placeholder{color:#657884}
  #|.tablebox{margin:18px 0 0;overflow:auto;max-height:430px}
  #|table{border-collapse:collapse;width:100%;table-layout:fixed}
  #|th,td{text-align:left;padding:11px 12px;overflow-wrap:anywhere}
  #|th{font-size:13px;font-weight:500;position:sticky;top:0;background:#f1f5f6;color:#4e6470}
  #|th:first-child{width:15%;border-radius:6px 0 0 6px}
  #|th:last-child{width:40%;border-radius:0 6px 6px 0}
  #|th button{font-weight:inherit;gap:6px;cursor:default;pointer-events:none}
  #|.ready th button{pointer-events:auto;cursor:pointer}
  #|.ready th button:hover{color:var(--teal)}
  #|.ready th button:after{content:"↕";color:#657d87}
  #|.ready th[aria-sort=ascending] button:after{content:"↑";color:var(--teal)}
  #|.ready th[aria-sort=descending] button:after{content:"↓";color:var(--teal)}
  #|td{border-bottom:1px solid #e8edef;font-size:14px}
  #|td:first-child{color:var(--muted)}
  #|tbody tr:hover{background:#f3faf9}
  #|.bar i{display:block;height:9px;border-radius:6px;background:linear-gradient(to right,#219989 var(--amount),#e7efef var(--amount));flex:1}
  #|.bar b{min-width:2em;text-align:right;font-weight:600}
  #|.tablefoot{margin-top:auto;padding-top:15px}
  #|.metrics{display:flex;flex-direction:column;gap:19px}
  #|.numbers{display:grid;grid-template-columns:1fr 1fr;color:var(--muted);column-gap:12px;font-size:13px}
  #|.numbers strong{display:block;color:var(--ink);font-size:29px;line-height:1.25;letter-spacing:-.6px;font-weight:600;overflow-wrap:anywhere;margin-top:6px}
  #|.numbers div+div{border-left:1px solid var(--line);padding-left:22px}
  #|.track{padding:10px 14px;background:#f1f7f7;border-radius:7px;color:#345861}
  #|.track b{color:var(--teal);font-size:16px}
  #|h3{border-top:1px solid var(--line);padding-top:16px}
  #|.errors strong{font-size:25px}
  #|small{font-size:14px;font-weight:500;color:var(--muted);letter-spacing:0}
  #|.note{margin-top:auto}
  #|@media(max-width:940px){
  #|  .grid{grid-template-columns:1fr}.title{gap:12px}.rules{width:100%;margin:0}
  #|  .capture{gap:20px;grid-template-columns:132px minmax(0,1fr);padding:22px}
  #|  .circle{width:126px;height:126px}.circle div{width:106px;height:106px}.circle strong{font-size:25px}
  #|  .sequence{padding-left:22px}.frames{font-size:12px;gap:3px}
  #|}
  #|@media(max-width:700px){
  #|  header .row{height:56px}.brand{font-size:18px;gap:6px}.brand svg{width:25px}
  #|  .title{margin:20px 0 16px;gap:10px}h1{font-size:21px}.rules{gap:8px;font-size:12px}
  #|  .rules span+span{padding-left:8px}.panel{padding:17px;border-radius:12px}
  #|  .capture{display:block}.sequence{padding:0;border:0;margin-top:15px}
  #|  .sequence .row,.images .row{align-items:flex-start;flex-wrap:wrap}.legend{gap:12px}
  #|  .frames{flex-wrap:wrap;border-radius:0}.frames span{flex-basis:8.3%;line-height:30px}
  #|  .gaps li{gap:6px;flex-wrap:wrap;padding:9px}.gaps code{order:3;width:100%}
  #|  .grid{gap:14px;margin:14px 0}.search{width:100%}.tablefoot{font-size:11px;flex-wrap:wrap}
  #|  th,td{padding:10px 5px;font-size:12px}th:first-child{width:15%}th:last-child{width:37%}
  #|  .bar{gap:5px}.bar b{min-width:1.5em}code{font-size:12px}
  #|}
  #|@media print{
  #|  @page{margin:12mm}
  #|  *{print-color-adjust:exact}
  #|  body{background:white}.wrap{width:100%}.panel{box-shadow:none}
  #|  .ready .interactive,.ready th button:after,#empty,.tablefoot{display:none}
  #|  .grid,.images{display:block}.metrics{margin-top:18px}
  #|  .gaps,details ul,.tablebox{overflow:visible;max-height:none}
  #|  tr[hidden]{display:table-row}tr,.metrics,.gaps li{break-inside:avoid}
  #|  th{position:static}thead{display:table-header-group}
  #|}
  #|</style></head><body>

///|
const HTML_END =
  #|<script>(() => {
  #|  const $ = selector => document.querySelector(selector);
  #|  $('#print').onclick = () => window.print();
  #|  document.body.classList.add('ready');
  #|  const body = $('tbody');
  #|  if (!body) return;
  #|  const rows = Array.from(body.rows);
  #|  const filter = $('#filter');
  #|  filter.oninput = () => {
  #|    const query = filter.value.trim().toLowerCase();
  #|    let count = 0;
  #|    for (const row of rows) {
  #|      row.hidden = !row.cells[0].textContent.includes(query)
  #|        && !row.cells[1].textContent.toLowerCase().includes(query);
  #|      if (!row.hidden) count++;
  #|    }
  #|    $('#empty').hidden = count > 0;
  #|    $('#total').textContent = query ? '匹配 ' + count + ' / ' + rows.length + ' 张图像'
  #|                                    : '共 ' + count + ' 张图像';
  #|  };
  #|  for (const button of document.querySelectorAll('th button')) {
  #|    button.onclick = () => {
  #|      const head = button.parentNode;
  #|      const i = head.cellIndex;
  #|      const previous = head.getAttribute('aria-sort');
  #|      const desc = previous ? previous === 'ascending' : i === 2;
  #|      const active = $('th[aria-sort]');
  #|      if (active) active.removeAttribute('aria-sort');
  #|      head.setAttribute('aria-sort', desc ? 'descending' : 'ascending');
  #|      rows.sort((a, b) => {
  #|        const x = a.cells[i].textContent;
  #|        const y = b.cells[i].textContent;
  #|        const cmp = i === 1 ? x.localeCompare(y) : Number(x) - Number(y);
  #|        return (desc ? -cmp : cmp) || Number(a.cells[0].textContent) - Number(b.cells[0].textContent);
  #|      });
  #|      const ordered = document.createDocumentFragment();
  #|      rows.forEach(row => ordered.appendChild(row));
  #|      body.appendChild(ordered);
  #|    };
  #|  }
  #|})();</script></body></html>
