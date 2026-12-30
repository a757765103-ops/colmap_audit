///|
/// Only the opt-in report may display local images. The script is static,
/// its digest never depends on input paths, matches or image names.
fn photo_head() -> String {
  HTML_HEAD
  .replace_all(
    old="script-src ",
    new="img-src file:;script-src 'sha256-\{PHOTO_DIGEST}' ",
  )
  .replace_all(old="</style>", new=PHOTO_STYLE + "</style>")
}

///|
fn PhotoReview::panel(
  self : PhotoReview,
  out : StringBuilder,
  listed : Bool,
) -> Unit {
  let data = ToJson::to_json(self)
    .stringify()
    .replace_all(old="<", new="\\u003c")
  out.write_string(
    (
      $|<script type="application/json" id="photo-data" data-listed="\{listed}">\{data}</script>
    ),
  )
  out.write_string(PHOTO_MARKUP)
  out.write_string("<script>" + PHOTO_SCRIPT + "</script>")
}

///|
const PHOTO_DIGEST = "2mkiM8zW4CYAO/jGuvWLz5tlJTbcb6QH6Z3o5Lz0vI8="

///|
const PHOTO_STYLE =
  #|#review [hidden],#viewer [hidden]{display:none!important}
  #|#review .title{gap:14px}
  #|#review .capture{grid-template-columns:146px minmax(0,1fr);padding:22px 28px;gap:26px}
  #|#review .circle{width:138px;height:138px}
  #|#review .circle div{width:116px;height:116px}
  #|#review .circle strong{font-size:26px}
  #|#review .row{flex-wrap:wrap}
  #|.browse{margin-left:auto;color:var(--teal);font-weight:600;gap:6px}
  #|#totals,#toggle,.hint,#key,#viewerInfo{font-size:13px;color:var(--muted)}
  #|#totals b{font-size:16px;color:var(--ink);margin:0 3px}
  #|#totals .warn{color:var(--amber)}
  #|#strip{display:flex;gap:2px;margin:15px 0 11px}
  #|#strip button{flex:1;height:29px;border-radius:2px;min-width:0;background:var(--color)}
  #|#strip button[aria-current=true],#strip button:hover{box-shadow:0 3px var(--ink);transform:translateY(-2px)}
  #|#key,#key span,#nav,#toggle{display:flex;align-items:center}
  #|#key{flex-wrap:wrap;gap:5px 22px}
  #|#key span{gap:7px}
  #|#key span:before{content:"";width:10px;height:10px;border-radius:3px;background:var(--color)}
  #|.hint{margin-top:12px}
  #|#scopeNote{border-top:1px solid var(--line);padding-top:10px}
  #|.photoHeader{margin:23px 0 13px}
  #|.photoHeader h2{font-size:19px}
  #|#nav{background:white;border:1px solid #cddcde;border-radius:8px;max-width:100%;overflow:hidden}
  #|#nav button,#nav select{height:35px}
  #|#nav button{padding:0 12px;font-size:22px;line-height:1;flex:none}
  #|#nav button:hover{background:#e8f5f3}
  #|#nav select{font:13px "Segoe UI","Microsoft YaHei",sans-serif;min-width:0;color:var(--ink);background:white;border:solid var(--line);border-width:0 1px;padding:0 7px;max-width:295px}
  #|#cards{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:15px}
  #|.picture{display:block;text-align:left;background:white;border:1px solid var(--line);border-radius:12px;overflow:hidden;position:relative;box-shadow:0 2px 3px #17344909}
  #|.picture:hover{box-shadow:0 4px 13px #17344926}
  #|.picture.missing{border-color:#ebb37a;background:#fffbf5}
  #|.picture[aria-current=true]{outline:2px solid var(--teal);outline-offset:2px}
  #|.picture.missing[aria-current=true]{outline-color:#dd802e}
  #|.thumbnail{display:grid;place-items:center;aspect-ratio:4/3;width:100%;overflow:hidden;background:#e7edef;color:#526975;position:relative}
  #|.thumbnail img{width:100%;height:100%;object-fit:contain;position:absolute}
  #|.thumbno{position:absolute;left:9px;top:9px;color:white;background:#102532dc;line-height:1.6;border-radius:5px;padding:2px 9px;font-size:13px;font-weight:600}
  #|.missing .thumbno{background:#a54f0bec}
  #|.caption{display:block;min-width:0;padding:10px 12px 12px}
  #|.caption code{display:block;font-size:14px;font-weight:600;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
  #|.caption span{display:flex;align-items:center;justify-content:space-between;gap:4px;flex-wrap:wrap;margin-top:6px;font-size:12px;color:var(--muted)}
  #|.caption b{font-size:12px;font-weight:600;background:#e1f5ef;color:#08665e;padding:2px 7px;border-radius:5px}
  #|.missing .caption b{background:#ffe6c5;color:#923e0a}
  #|#pairPanel{margin-top:22px}
  #|#toggle{gap:7px;cursor:pointer}
  #|#toggle input{width:16px;height:16px;accent-color:var(--teal);cursor:pointer}
  #|#pairText{margin:8px 0 0;color:#4c636e;overflow-wrap:anywhere}
  #|#pairNames,#pairImages{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));align-items:center}
  #|#pairNames{gap:12px;margin:14px 0 7px}
  #|#pairNames button{color:var(--teal);font-weight:600;font-size:13px;text-align:left;overflow-wrap:anywhere}
  #|#pairNames button:hover,.browse:hover{text-decoration:underline}
  #|#pairImages{background:#e9eff0;border-radius:9px;overflow:hidden;position:relative;min-height:50px}
  #|#pairImages button{width:100%;display:block;color:var(--muted)}
  #|#pairImages img{display:block;width:100%;height:auto;image-orientation:none}
  #|#overlay{position:absolute;inset:0;width:100%;height:100%;pointer-events:none;filter:drop-shadow(0 1px 1px #172d36a0)}
  #|#pairText b{color:var(--ink)}
  #|#guide{margin:12px 0 0;padding:10px 14px;border-radius:8px;background:#eff7f6;color:#325758;font-size:13px}
  #|#guide b{color:#0a625a}#guide p+p{margin-top:3px}
  #|#pairImages button{cursor:zoom-in}
  #|#pairImages.onMatch button{cursor:pointer}
  #|#overlay line{stroke:var(--match);stroke-width:1.9;stroke-linecap:round}
  #|#overlay circle{stroke:#132e3b;stroke-width:1.15;fill:var(--match)}
  #|#overlay.focused g:not(.chosen){opacity:.095}
  #|#overlay .chosen line{stroke-width:3;filter:drop-shadow(0 0 1.5px #172d36)}
  #|#overlay .chosen circle{stroke:white;stroke-width:2.5;filter:drop-shadow(0 0 2px #112e38)}
  #|#pairImages .lens{position:absolute;pointer-events:none;border:3px solid var(--match);box-shadow:0 0 0 2px white,0 3px 16px #10232d99;background:#263945;border-radius:12px;overflow:hidden}
  #|#pairImages .lens img{position:absolute;left:50%;top:50%;max-width:none}
  #|.lens:after{position:absolute;content:"";inset:50% auto auto 50%;transform:translate(-50%,-50%);width:10px;height:10px;border-radius:50%;border:2px solid var(--match);box-shadow:0 0 0 1px #142b39,0 0 0 2px white}
  #|.lens b{position:absolute;top:0;left:0;background:var(--match);color:#102435;border-radius:0 0 7px;font-size:12px;line-height:20px;min-width:23px;text-align:center}
  #|#matchTools,#matchPicks,#matchPicks button{display:flex;align-items:center;flex-wrap:wrap}
  #|#matchTools{justify-content:space-between;margin:13px 0 0;gap:8px}
  #|#matchPicks{gap:6px}
  #|#matchPicks button{font-size:13px;height:32px;min-width:36px;padding:0 7px;gap:5px;justify-content:center;border-radius:6px;border:1px solid #d6e1e2;font-weight:600;background:white;color:#304655}
  #|#matchPicks button:before{content:"";background:var(--match);border:1px solid #0a203952;border-radius:50%;width:9px;height:9px;box-sizing:border-box}
  #|#matchPicks button.chosen{border-color:#143949;background:#143949;color:white}
  #|#matchPicks button:focus-visible{outline:2px solid var(--teal);outline-offset:2px}
  #|#matchStatus{color:#325758;font-weight:600;font-size:13px}
  #|#registrationHelp{margin:7px 0 0;color:#405b68}
  #|@media(max-width:700px){
  #|  #matchPicks{display:grid;grid-template-columns:repeat(8,minmax(0,1fr));width:100%;gap:4px}
  #|  #matchPicks button{padding:1px 0;min-width:0;gap:2px;font-size:12px}
  #|  #matchPicks button:before{width:6px;height:6px}
  #|  #guide{padding:9px 10px}
  #|  .lens b{min-width:18px;line-height:16px;font-size:11px}
  #|}
  #|#primaryNote{padding:10px 14px;border-left:3px solid var(--teal);color:#32555e;background:#e8f2f2}
  #|#viewer{padding:0;border:0;border-radius:14px;max-width:96vw;width:min(1040px,96vw);color:var(--ink)}
  #|#viewer::backdrop{background:#102230db}
  #|#viewer .row{padding:12px 18px;overflow-wrap:anywhere;gap:10px}
  #|#viewer button{font-size:24px;line-height:1.2}
  #|#viewer a{color:var(--teal);flex:none}
  #|#lightbox{position:relative;background:#0f2029;color:white}
  #|#largePhoto{display:grid;place-items:center;height:min(67vh,780px)}
  #|#largePhoto img{height:min(67vh,780px);width:100%;object-fit:contain;min-width:0}
  #|#lightbox button{position:absolute;top:50%;transform:translateY(-50%);color:white;background:#10232cd9;height:42px;width:42px;border-radius:50%;justify-content:center;font-size:30px}
  #|#prevPhoto{left:10px}#nextPhoto{right:10px}
  #|@media(max-width:920px){
  #|  #cards{grid-template-columns:repeat(2,minmax(0,1fr))}
  #|  #strip{gap:1px}
  #|  #review .capture{grid-template-columns:115px minmax(0,1fr);gap:16px;padding:18px}
  #|  #review .circle{width:112px;height:112px}#review .circle div{width:94px;height:94px}
  #|  #review .circle strong{font-size:22px}
  #|}
  #|@media(max-width:700px){
  #|  #review .capture{display:block;padding:16px}
  #|  #review .circle{margin:auto}
  #|  #review .title{gap:8px}
  #|  #strip{flex-wrap:wrap;row-gap:5px}#strip button{min-width:4px;height:22px}
  #|  #key{gap:5px 12px}
  #|  #cards{gap:10px}.caption{padding:8px}
  #|  .caption code{font-size:12px}
  #|  #nav{width:100%}#pick{flex:1;max-width:none!important}
  #|  #pairPanel{padding:14px}.thumbno{font-size:11px;left:5px;top:5px}
  #|  #viewer .row{font-size:12px;padding:9px}
  #|}
  #|@media print{
  #|  #nav,.browse,#toggle,#viewer,#matchTools,.lens,#guide p+p{display:none!important}
  #|  #overlay.focused g:not(.chosen){opacity:1}
  #|  #pairPanel,#cards{break-inside:avoid}
  #|  #cards{grid-template-columns:repeat(4,minmax(0,1fr))}
  #|  .caption code{white-space:normal}
  #|}

///|
const PHOTO_MARKUP =
  #|<section id="review" hidden aria-label="照片检查">
  #|  <div class="title"><h1 id="reviewTitle">照片注册与匹配</h1><span id="scope" class="badge partial"></span>
  #|    <button class="browse" id="browse" type="button">浏览原图 <span aria-hidden="true">↗</span></button>
  #|  </div>
  #|  <section class="panel capture" id="coverage">
  #|    <div class="circle"><div><strong id="rate"></strong>注册覆盖率</div></div>
  #|    <div class="sequence">
  #|      <div class="row"><h2>拍摄顺序</h2><div id="totals"></div></div>
  #|      <div id="strip" aria-label="选择一张照片"></div>
  #|      <div id="key"></div><p class="hint" id="scopeNote"></p>
  #|    </div>
  #|  </section>
  #|  <div class="photoHeader row">
  #|    <h2 id="photoHeading">照片预览</h2>
  #|    <div id="nav">
  #|      <button type="button" id="back" aria-label="上一张照片">‹</button>
  #|      <select id="pick" aria-label="按序号和文件名选择照片"></select>
  #|      <button type="button" id="forward" aria-label="下一张照片">›</button>
  #|    </div>
  #|  </div>
  #|  <div id="cards"></div><p id="unavailable" class="hint" hidden></p>
  #|  <section class="panel" id="pairPanel">
  #|    <div class="row"><h2>两张照片里的同一处细节</h2><label id="toggle"><input type="checkbox" id="lines" checked>显示连线</label></div>
  #|    <p id="pairText" aria-live="polite"></p>
  #|    <div id="pairContent" hidden>
  #|      <div id="guide" hidden>
  #|        <p><b>顺着一条彩线看两端。</b>COLMAP 认为两个圆点指向同一处细节，比如窗角。颜色只用来区分点对。</p>
  #|        <p>悬停在线或圆点上可放大两端。点击可固定，再点一次取消。线太密时，直接选下方编号。</p>
  #|      </div>
  #|      <div id="pairNames"></div>
  #|      <div id="pairImages"><svg id="overlay" aria-label="匹配点连线" role="img"></svg></div>
  #|      <div id="matchTools" hidden>
  #|        <div id="matchPicks" role="group" aria-label="按编号查看匹配点"></div>
  #|        <span id="matchStatus" role="status"></span>
  #|      </div>
  #|      <p id="pairNote" class="hint"></p>
  #|      <p id="registrationHelp" class="hint">找到相同细节只是第一步。COLMAP 还需要算出拍照时相机的位置和朝向，才算注册成功。</p>
  #|    </div>
  #|  </section>
  #|  <p class="hint" id="primaryNote" hidden>下面的缺口、三维点、轨迹和复查状态只针对主模型。其他模型仅用于上方的注册核对。</p>
  #|</section>
  #|<noscript><p>启用 JavaScript 后可浏览本地照片。下方的模型统计可直接阅读。</p></noscript>
  #|<dialog id="viewer" aria-labelledby="viewerTitle">
  #|  <div class="row"><strong id="viewerTitle"></strong><button id="dismiss" aria-label="关闭照片">×</button></div>
  #|  <div id="lightbox"><button id="prevPhoto" aria-label="上一张">‹</button><div id="largePhoto"></div><button id="nextPhoto" aria-label="下一张">›</button></div>
  #|  <div class="row"><span id="viewerInfo"></span><a href="#" id="original" target="_blank" rel="noreferrer">打开原图 ↗</a></div>
  #|</dialog>

///|
const PHOTO_SCRIPT =
  #|(() => {
  #|  'use strict';
  #|  const byId = id => document.getElementById(id);
  #|  const source = byId('photo-data');
  #|  const {photos, folder, database, model_count: models} = JSON.parse(source.textContent);
  #|  const listed = source.dataset.listed === 'true';
  #|  const multi = models > 1;
  #|  const n = photos.length;
  #|  const el = (tag, text, css) => {
  #|    const node = document.createElement(tag);
  #|    if (text != null) node.textContent = text;
  #|    if (css) node.className = css;
  #|    return node;
  #|  };
  #|  const button = (label, action) => {
  #|    const b = el('button');
  #|    b.type = 'button';
  #|    b.setAttribute('aria-label', label);
  #|    b.onclick = action;
  #|    return b;
  #|  };
  #|  // Never interpret a filename as markup, a URL or a path above the image root.
  #|  function localUrl(photo) {
  #|    const parts = photo.name.split('/');
  #|    if (!photo.available || /[:\\\x00-\x1f]/.test(folder + photo.name) ||
  #|        /^(\/|\\)/.test(folder) || parts.some(s => !s || s === '.' || s === '..') ||
  #|        !/\.(jpe?g|png|webp|avif|gif|bmp)$/i.test(photo.name)) return null;
  #|    return './' + folder.split('/').concat(parts).map(encodeURIComponent).join('/');
  #|  }
  #|  function image(parent, i) {
  #|    const photo = photos[i], url = localUrl(photo);
  #|    if (!url) {
  #|      parent.textContent = '原图不可用';
  #|      return null;
  #|    }
  #|    const img = el('img');
  #|    img.alt = photo.name;
  #|    img.src = url;
  #|    img.addEventListener('error', () => img.replaceWith('无法打开原图'));
  #|    parent.append(img);
  #|    return img;
  #|  }
  #|  const missing = photos.filter(p => !p.models.length).length;
  #|  const absent = photos.filter(p => !localUrl(p)).length;
  #|  const label = p => !p.models.length ? '未注册'
  #|    : multi ? '模型 ' + p.models.join('、') : '已注册';
  #|  const fullName = i => '#' + (i + 1) + '  ' + photos[i].name;
  #|  const color = i => i == null ? '#ee953b'
  #|    : ['#087e72','#4579b4','#8270b8','#378eaa'][i] || 'hsl(' + (i * 137 % 360) + ' 40% 43%)';
  #|  byId('review').hidden = false;
  #|  byId('reviewTitle').textContent = database ? '照片注册与匹配' : '照片预览';
  #|  byId('scope').textContent = !listed ? '按图像 ID 排列'
  #|    : multi ? '联合核对 ' + models + ' 个模型' : '按采集清单核对';
  #|  byId('primaryNote').hidden = !multi;
  #|  byId('coverage').hidden = !listed;
  #|  if (!n) {
  #|    byId('photoHeading').textContent = '没有可预览的照片';
  #|    for (const id of ['nav','browse','pairPanel']) byId(id).hidden = true;
  #|    return;
  #|  }
  #|  if (listed) {
  #|    const rate = 100 * (n - missing) / n;
  #|    byId('rate').textContent = rate.toFixed(2) + '%';
  #|    byId('coverage').querySelector('.circle').style.setProperty('--matched',rate + '%');
  #|    byId('totals').append('共 ',el('b',n),' 张　 已注册 ',el('b',n-missing),'　 未注册 ',el('b',missing,'warn'));
  #|    const counts = Array(models).fill(0);
  #|    for (const photo of photos) if (photo.models.length) counts[photo.models[0]]++;
  #|    const key = (text, index) => {
  #|      const item = el('span',text);
  #|      item.style.setProperty('--color',color(index));
  #|      byId('key').append(item);
  #|    };
  #|    counts.forEach((count,i) => key((multi ? '模型 ' + i : '已注册') + ' · ' + count + ' 张',i));
  #|    key('未注册 · ' + missing + ' 张',null);
  #|    byId('scopeNote').textContent = multi
  #|      ? '模型 0 是主模型，其余按传入顺序编号。重复照片只计入首次出现的模型。点击色条切换照片。'
  #|      : '缺口表示照片未出现在当前模型中。点击色条或用下方列表选择照片。';
  #|  }
  #|  if (absent) {
  #|    const msg = byId('unavailable');
  #|    msg.hidden = false;
  #|    msg.textContent = absent + ' 张原图不可用。请核对图片目录、文件格式和权限。注册统计不受影响。';
  #|  }
  #|  photos.forEach((p,i) => byId('pick').add(new Option(fullName(i) + ' · ' + label(p), String(i))));
  #|  let current = 0;
  #|  // Bound the number of clickable timeline cells for long capture lists.
  #|  function timeline() {
  #|    if (!listed) return;
  #|    const root = byId('strip');
  #|    const first = Math.max(0,Math.min(n-200,current-100));
  #|    root.replaceChildren();
  #|    for (let i=first; i<Math.min(first+200,n); i++) {
  #|      const p = photos[i];
  #|      const title = fullName(i) + ' · ' + label(p);
  #|      const item = button(title,() => select(i));
  #|      item.title = title;
  #|      item.style.setProperty('--color',color(p.models[0]));
  #|      if (i === current) item.setAttribute('aria-current','true');
  #|      root.append(item);
  #|    }
  #|    if (n>200) byId('scopeNote').textContent =
  #|      '当前显示第 ' + (first+1) + '–' + (first+200) + ' 张。图例统计完整清单，重复照片只计入首次出现的模型。';
  #|  }
  #|  function cards() {
  #|    const p = photos[current];
  #|    byId('photoHeading').textContent = '第 ' + (current+1) + ' 张 · ' + label(p);
  #|    const root = byId('cards');
  #|    root.replaceChildren();
  #|    const first = Math.max(0,Math.min(n-4,current-1));
  #|    for (let i=first; i<Math.min(first+4,n); i++) {
  #|      const p = photos[i];
  #|      const card = button('查看 ' + fullName(i) + ' · ' + label(p), () => show(i));
  #|      card.className = 'picture' + (p.models.length ? '' : ' missing');
  #|      if (i===current) card.setAttribute('aria-current','true');
  #|      const thumb = el('span',null,'thumbnail');
  #|      image(thumb,i);
  #|      thumb.append(el('span','#'+(i+1),'thumbno'));
  #|      const caption = el('span',null,'caption');
  #|      const name = el('code',p.name);
  #|      name.title = p.name;
  #|      const stats = el('span');
  #|      stats.append(el('b',label(p)));
  #|      if (p.keypoints != null) stats.append(p.keypoints.toLocaleString('zh-CN') + ' 个特征点');
  #|      caption.append(name,stats);
  #|      card.append(thumb,caption);
  #|      root.append(card);
  #|    }
  #|  }
  #|  const pairImages = byId('pairImages'), svg = byId('overlay');
  #|  let draw = () => {};
  #|  new ResizeObserver(() => draw()).observe(pairImages);
  #|  byId('lines').onchange = () => { pinned = -1; draw(); };
  #|  function shape(parent, tag, attrs) {
  #|    const node = document.createElementNS('http://www.w3.org/2000/svg',tag);
  #|    for (const [key,value] of Object.entries(attrs)) node.setAttribute(key,value);
  #|    parent.append(node);
  #|    return node;
  #|  }
  #|  // Work in displayed CSS pixels. Prefer an endpoint to a line crossing it.
  #|  const colors = ['#54f5ff','#ffaf54','#eb92ff','#70ffa9','#ff7889','#f7ed55','#77bcff','#ff95cc',
  #|    '#54ffd5','#ff9565','#b4a5ff','#bcff52','#ff80ad','#ffcf62','#59d9ff','#a5ffbf'];
  #|  const picks = byId('matchPicks'), tools = byId('matchTools');
  #|  let spots = [], pinned = -1, activeSpot = -1;
  #|  function nearest(e) {
  #|    const box = pairImages.getBoundingClientRect();
  #|    const x = e.clientX-box.left, y = e.clientY-box.top;
  #|    const touch = e.pointerType === 'touch';
  #|    let endpoint = -1, segment = -1, radius = touch?15:10, width = touch?9:5;
  #|    spots.forEach(({a,b},i) => {
  #|      const dx = b[0]-a[0], dy = b[1]-a[1];
  #|      const ax = x-a[0], ay = y-a[1];
  #|      const dist = Math.min(Math.hypot(ax,ay),Math.hypot(x-b[0],y-b[1]));
  #|      if (dist < radius) { radius = dist; endpoint = i; }
  #|      const t = Math.max(0,Math.min(1,(ax*dx+ay*dy)/(dx*dx+dy*dy || 1)));
  #|      const gap = Math.hypot(ax-t*dx,ay-t*dy);
  #|      if (gap < width) { width = gap; segment = i; }
  #|    });
  #|    return endpoint >= 0 ? endpoint : segment;
  #|  }
  #|  function magnify(index,point,img) {
  #|    const bounds = pairImages.getBoundingClientRect(), rect = img.getBoundingClientRect();
  #|    const side = Math.min(104,Math.floor(rect.width*.34),Math.floor(rect.height*.48));
  #|    if (side < 40) return;
  #|    const x = point[0] - (rect.left-bounds.left), y = point[1] - (rect.top-bounds.top);
  #|    const lens = el('span',null,'lens');
  #|    lens.setAttribute('aria-hidden','true');
  #|    lens.style.setProperty('--match',spots[index].color);
  #|    lens.style.width = lens.style.height = side+'px';
  #|    // In a short viewport, shift sideways instead of obscuring the point.
  #|    let left = Math.max(5,Math.min(rect.width-side-5,x-side/2));
  #|    let top = y-side-18;
  #|    if (top<5) top = y+18;
  #|    if (top+side+5>rect.height) {
  #|      top = Math.max(5,Math.min(rect.height-side-5,y-side/2));
  #|      left = x<rect.width/2 ? x+14 : x-side-14;
  #|    }
  #|    lens.style.left = (rect.left-bounds.left+left)+'px';
  #|    lens.style.top = (rect.top-bounds.top+top)+'px';
  #|    const detail = img.cloneNode(false);
  #|    detail.alt = '';
  #|    detail.style.width = rect.width*3+'px';
  #|    detail.style.transform = 'translate('+(-100*x/rect.width)+'%,'+(-100*y/rect.height)+'%)';
  #|    lens.append(detail,el('b',index+1));
  #|    pairImages.append(lens);
  #|  }
  #|  function highlight(index) {
  #|    if (!spots.length) return;
  #|    byId('matchStatus').textContent = index < 0 ? '显示全部 '+spots.length+' 对' :
  #|      '第 '+(index+1)+' 对'+(pinned>=0?' · 已固定':' · 查看两端');
  #|    if (activeSpot === index) return;
  #|    activeSpot = index;
  #|    pairImages.querySelectorAll('.lens').forEach(node => node.remove());
  #|    svg.classList.toggle('focused',index>=0);
  #|    spots.forEach(({group,chip},i) => {
  #|      group.classList.toggle('chosen',i===index);
  #|      chip.classList.toggle('chosen',i===index);
  #|      group.querySelectorAll('circle').forEach(c=>c.setAttribute('r',i===index?7:4));
  #|    });
  #|    if (index>=0) {
  #|      const {a,b} = spots[index];
  #|      const images = pairImages.querySelectorAll('button img');
  #|      magnify(index,a,images[0]);
  #|      magnify(index,b,images[1]);
  #|    }
  #|  }
  #|  function pin(index) {
  #|    pinned = pinned===index ? -1 : index;
  #|    spots.forEach(({chip},i)=>chip.setAttribute('aria-pressed',String(i===pinned)));
  #|    highlight(pinned);
  #|  }
  #|  pairImages.addEventListener('pointermove',e=>{
  #|    if (e.pointerType==='touch' || !spots.length) return;
  #|    const hit = nearest(e);
  #|    pairImages.classList.toggle('onMatch',hit>=0);
  #|    if (pinned<0 && hit!==activeSpot) highlight(hit);
  #|  });
  #|  pairImages.addEventListener('pointerleave',()=>{
  #|    pairImages.classList.remove('onMatch');
  #|    if (spots.length) highlight(pinned);
  #|  });
  #|  pairImages.addEventListener('click',e=>{
  #|    if (!e.detail || !spots.length) return;
  #|    const hit = nearest(e);
  #|    if (hit>=0) {
  #|      e.stopPropagation();
  #|      pin(hit);
  #|    }
  #|  },true);
  #|  document.addEventListener('keydown',e=>{
  #|    if (e.key==='Escape' && pinned>=0 && !byId('viewer').open) pin(-1);
  #|  });
  #|  function clearLines(keepControls=false) {
  #|    spots = [];
  #|    activeSpot = -1;
  #|    svg.replaceChildren();
  #|    svg.classList.remove('focused');
  #|    pairImages.classList.remove('onMatch');
  #|    pairImages.querySelectorAll('.lens').forEach(node=>node.remove());
  #|    // Keep focused buttons in place while resize changes the SVG coordinates.
  #|    if (!keepControls) {
  #|      picks.replaceChildren();
  #|      tools.hidden = byId('guide').hidden = true;
  #|    }
  #|  }
  #|  function addLine(a,b) {
  #|    const i = spots.length, color = colors[i % colors.length];
  #|    const group = shape(svg,'g',{});
  #|    group.style.setProperty('--match',color);
  #|    shape(group,'line',{x1:a[0],y1:a[1],x2:b[0],y2:b[1]});
  #|    for (const [cx,cy] of [a,b]) shape(group,'circle',{cx,cy,r:4});
  #|    const chip = picks.children[i] || addPicker(i,color);
  #|    chip.classList.remove('chosen');
  #|    chip.setAttribute('aria-pressed',String(i===pinned));
  #|    spots.push({a,b,color,chip,group});
  #|  }
  #|  function addPicker(i,color) {
  #|    const chip = button('固定第 '+(i+1)+' 对匹配点',()=>pin(i));
  #|    chip.textContent = i+1;
  #|    chip.style.setProperty('--match',color);
  #|    chip.onpointerenter = e=>{if (pinned<0 && e.pointerType!=='touch') highlight(i);};
  #|    chip.onfocus = ()=>{if (pinned<0 && chip.matches(':focus-visible')) highlight(i);};
  #|    chip.onpointerleave = chip.onblur = ()=>highlight(pinned);
  #|    picks.append(chip);
  #|    return chip;
  #|  }
  #|  function matches() {
  #|    byId('pairPanel').hidden = !database;
  #|    if (!database) return;
  #|    const p = photos[current], pair = p.best;
  #|    const text = byId('pairText'), note = byId('pairNote');
  #|    pinned = -1;
  #|    clearLines();
  #|    pairImages.replaceChildren(svg);
  #|    byId('pairNames').replaceChildren();
  #|    byId('pairContent').hidden = byId('toggle').hidden = true;
  #|    draw = () => {};
  #|    if (!pair || !pair.lines.length || !photos[pair.other]) {
  #|      text.textContent = !p.available ? '当前原图不可用。'
  #|        : p.keypoints == null ? '指定数据库中没有这张照片。'
  #|        : '清单里的可用原图中，没有与这张照片通过几何验证的配对。';
  #|      return;
  #|    }
  #|    const q = photos[pair.other];
  #|    text.replaceChildren('第 '+(current+1)+' 张和第 '+(pair.other+1)+' 张有 ',
  #|      el('b',pair.count.toLocaleString('zh-CN')+' 对'),'匹配点通过了几何验证。');
  #|    byId('pairContent').hidden = false;
  #|    note.textContent = '正在读取原图…';
  #|    const images = [current,pair.other].map(i => {
  #|      const title = button('查看 '+fullName(i),() => show(i));
  #|      title.textContent = fullName(i);
  #|      byId('pairNames').append(title);
  #|      const frame = button('放大 '+fullName(i),() => show(i));
  #|      pairImages.insertBefore(frame,svg);
  #|      const img = image(frame,i);
  #|      if (img) for (const event of ['load','error']) img.addEventListener(event,() => draw());
  #|      return img;
  #|    });
  #|    draw = () => {
  #|      clearLines(byId('lines').checked);
  #|      byId('toggle').hidden = true;
  #|      if (images.some(img => img && !img.complete)) return;
  #|      if (images.some((img,j) => {
  #|        const size = (j===0?p:q).size;
  #|        return !img || !size || img.naturalWidth!==size[0] || img.naturalHeight!==size[1];
  #|      })) {
  #|        note.textContent = '原图读取失败或尺寸与数据库不符，已隐藏连线。请使用提取特征时的原图。';
  #|        return;
  #|      }
  #|      byId('toggle').hidden = false;
  #|      if (!byId('lines').checked) {
  #|        note.textContent = '连线已隐藏。勾选“显示连线”可查看两张照片中对应的位置。';
  #|        return;
  #|      }
  #|      note.textContent = '图中显示 '+pair.lines.length+' 对匹配点，共 '+pair.count.toLocaleString('zh-CN')+' 对。数据来自指定的 COLMAP 数据库。';
  #|      tools.hidden = byId('guide').hidden = false;
  #|      const box = pairImages.getBoundingClientRect();
  #|      const rects = images.map(img => img.getBoundingClientRect());
  #|      const point = (j,x,y) => [
  #|        rects[j].left-box.left + rects[j].width*x/images[j].naturalWidth,
  #|        rects[j].top-box.top + rects[j].height*y/images[j].naturalHeight
  #|      ];
  #|      for (const [x,y,u,v] of pair.lines) {
  #|        addLine(point(0,x,y),point(1,u,v));
  #|      }
  #|      highlight(pinned);
  #|    };
  #|    draw();
  #|  }
  #|  function select(index) {
  #|    current = (index+n)%n;
  #|    byId('pick').value = String(current);
  #|    timeline();
  #|    cards();
  #|    matches();
  #|  }
  #|  const viewer = byId('viewer');
  #|  let active = 0;
  #|  function show(index) {
  #|    active = (index+n)%n;
  #|    const p = photos[active];
  #|    const large = byId('largePhoto');
  #|    large.replaceChildren();
  #|    image(large,active);
  #|    const link = byId('original');
  #|    link.hidden = !localUrl(p);
  #|    link.href = localUrl(p) || '#';
  #|    byId('viewerTitle').textContent = fullName(active);
  #|    byId('viewerInfo').textContent = (active+1)+' / '+n+'　'+label(p);
  #|    if (!viewer.open) viewer.showModal();
  #|  }
  #|  byId('browse').onclick = () => show(current);
  #|  viewer.addEventListener('close',() => {
  #|    if (current !== active) select(active);
  #|  });
  #|  byId('dismiss').onclick = () => viewer.close();
  #|  byId('nextPhoto').onclick = () => show(active+1);
  #|  byId('prevPhoto').onclick = () => show(active-1);
  #|  viewer.addEventListener('keydown',e => {
  #|    if (e.key==='ArrowLeft' || e.key==='ArrowRight') {
  #|      e.preventDefault();
  #|      show(active+(e.key==='ArrowRight'?1:-1));
  #|    }
  #|  });
  #|  byId('back').onclick = () => select(current-1);
  #|  byId('forward').onclick = () => select(current+1);
  #|  byId('pick').onchange = e => select(Number(e.target.value));
  #|  const choices = [p => !p.models.length && p.best, p => !p.models.length, p => p.best, p => p.available];
  #|  const found = choices.map(test => photos.findIndex(test)).find(i => i>=0);
  #|  select(found ?? 0);
  #|})();
