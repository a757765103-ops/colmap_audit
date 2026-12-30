///|
/// All paths enter the document as escaped text, never as URLs or JavaScript.
fn html_text(value : String) -> String {
  value
  .replace_all(old="&", new="&amp;")
  .replace_all(old="<", new="&lt;")
  .replace_all(old=">", new="&gt;")
  .replace_all(old="\"", new="&quot;")
  .replace_all(old="'", new="&#39;")
}

///|
fn percent(part : Int32, total : Int32) -> String {
  if total == 0 {
    return "0"
  }
  (100.0 * part.to_double() / total.to_double()).to_string()
}

///|
fn html_icon(path : String) -> String {
  (
    $|<svg class="icon" viewBox="0 0 24 24" aria-hidden="true"><path d="\{path}"/></svg>
  )
}

///|
/// Render numbered frames on short manifests. Long manifests use one
/// proportionally sized span per run, not one DOM element per photograph.
fn frame_span(
  out : StringBuilder,
  first : Int32,
  last : Int32,
  missing : Bool,
  short : Bool,
) -> Unit {
  if first > last {
    return
  }
  let kind = if missing { "miss" } else { "hit" }
  let label = if missing { "未注册" } else { "已匹配" }
  if short {
    for i in first..<=last {
      out.write_string(
        (
          $|<span class="\{kind}" title="第 \{i} 张 · \{label}">\{i}</span>
        ),
      )
    }
  } else {
    let n = last - first + 1
    out.write_string(
      (
        $|<span class="\{kind}" style="flex-grow:\{n}" title="第 \{first}–\{last} 张 · \{label}"></span>
      ),
    )
  }
}

///|
fn Registration::timeline(self : Registration, out : StringBuilder) -> Unit {
  let short = self.listed <= 20
  let mode = if short { "frames" } else { "bands" }
  out.write_string(
    (
      $|<div class="timeline \{mode}" role="img" aria-label="按采集顺序，\{self.listed} 张中 \{self.matched} 张匹配，\{self.missing_runs.length()} 段缺口">
    ),
  )
  let mut next = 1
  for gap in self.missing_runs {
    frame_span(out, next, gap.first - 1, false, short)
    frame_span(out, gap.first, gap.last, true, short)
    next = gap.last + 1
  }
  frame_span(out, next, self.listed, false, short)
  out.write_string("</div>")
  if !short {
    out.write_string(
      (
        $|<div class="ends"><span>1</span><span>\{self.listed}</span></div>
      ),
    )
  }
}

///|
fn MissingRun::gap_row(self : MissingRun, threshold : Int32) -> String {
  let style = if self.length >= threshold { "flag" } else { "short" }
  let from = html_text(self.start_name)
  let (range, names) = if self.length == 1 {
    (self.first.to_string(), from)
  } else {
    let to = html_text(self.end_name)
    (
      "\{self.first}–\{self.last}",
      "\{from} <span aria-hidden=\"true\">→</span> \{to}",
    )
  }
  let note = if self.length >= threshold { " · 复查" } else { "" }
  (
    $|<li class="\{style}"><b>第 \{range} 张</b><code>\{names}</code><strong>缺 \{self.length} 张\{note}</strong></li>
  )
}

///|
fn Report::capture_panel(self : Report, out : StringBuilder) -> Unit {
  guard self.registration is Some(r) else {
    out.write_string(
      (
        #|<section class="panel unknown"><h2>注册率未知</h2>
        #|<p>没有采集清单，无法判断漏掉了哪些照片。用 <code>--manifest</code> 指定按拍摄顺序排列的文件名清单即可查看缺口。</p></section>
      ),
    )
    return
  }
  let tenth = (r.rate * 1000.0 + 0.5).to_int()
  let rate = "\{tenth / 10}.\{tenth % 10}%"
  let matched = percent(r.matched, r.listed)
  let lost = r.listed - r.matched
  out.write_string(
    (
      $|<section class="panel capture" aria-label="注册情况">
      $|<div class="circle" style="--matched:\{matched}%"><div><strong>\{rate}</strong>清单匹配率</div></div>
      $|<div class="sequence"><div class="row"><h2>采集顺序</h2>
      $|<div class="legend"><span>已匹配 <b>\{r.matched}</b></span><span>未注册 <b>\{lost}</b></span><em>共 \{r.listed} 张</em></div></div>
    ),
  )
  r.timeline(out)
  if r.missing_runs.is_empty() {
    out.write_string(
      "<p class=\"all\">清单中的全部照片都已注册。</p>",
    )
  } else {
    out.write_string("<ul class=\"gaps\" aria-label=\"缺口明细\">")
    for gap in r.missing_runs {
      out.write_string(gap.gap_row(self.min_gap))
    }
    out.write_string("</ul>")
  }
  if !r.extra.is_empty() {
    out.write_string(
      (
        $|<details><summary>另有 \{r.extra.length()} 张图像在清单外，未计入匹配率</summary><ul>
      ),
    )
    for path in r.extra {
      out.write_string("<li><code>\{html_text(path)}</code></li>")
    }
    out.write_string("</ul></details>")
  }
  out.write_string("</div></section>")
}

///|
fn Report::image_panel(self : Report, out : StringBuilder) -> Unit {
  let icon = html_icon("M3 20V4m0 16h18M8 16v-4m5 4V5m5 11V9")
  let lens = html_icon("M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0Zm-2 5 6 6")
  out.write_string(
    (
      $|<section class="panel images"><div class="row"><h2>\{icon}每图有效观测</h2>
    ),
  )
  if self.images.is_empty() {
    out.write_string(
      "</div><p>模型里没有注册图像，请检查模型目录。</p></section>",
    )
    return
  }
  let mut peak = 0
  for item in self.images {
    peak = peak.max(item.observations)
  }
  out.write_string(
    (
      $|<label class="search interactive">\{lens}<input type="search" id="filter" aria-label="搜索文件名或 ID" placeholder="搜索文件名或 ID"></label></div>
      #|<div class="tablebox"><table><thead><tr>
      #|<th scope="col" aria-sort="ascending"><button data-key="id">ID</button></th>
      #|<th scope="col"><button data-key="name">图像文件</button></th>
      #|<th scope="col"><button data-key="count">有效观测数</button></th></tr></thead><tbody>
    ),
  )
  for item in self.images {
    let width = percent(item.observations, peak)
    let name = html_text(item.name)
    out.write_string(
      (
        $|<tr><td>\{item.id}</td><td><code>\{name}</code></td><td><div class="bar"><i aria-hidden="true" style="--amount:\{width}%"></i><b>\{item.observations}</b></div></td></tr>
      ),
    )
  }
  out.write_string(
    (
      $|</tbody></table><p hidden id="empty">没有匹配的图像</p></div>
      $|<div class="tablefoot"><span id="total" role="status">共 \{self.images.length()} 张图像</span><span>最长条形代表 \{peak} 次观测</span></div></section>
    ),
  )
}

///|
fn Report::metrics_panel(self : Report, out : StringBuilder) -> Unit {
  let icon = html_icon("M12 3 3 8v9l9 5 9-5V8ZM3 8l9 5 9-5m-9 5v9")
  let c = self.counts
  let errors = self.error_px
  let length = measure(self.mean_track_length, "")
  let mean = measure(errors.mean, "")
  let p95 = measure(errors.p95, "")
  let unit = if errors.count == 0 { "" } else { "<small> px</small>" }
  let note = if c.points3d == 0 {
    "点云为空，请核对导出文件和三角化结果。"
  } else if errors.unset_count > 0 {
    "有 \{errors.unset_count} 个点未估计误差，已从均值和 P95 中排除。"
  } else {
    "按三维点等权统计，全部 \{errors.count} 个点有估计值。"
  }
  out.write_string(
    (
      $|<section class="panel metrics"><h2>\{icon}三维点与轨迹</h2>
      $|<div class="numbers"><div>三维点<strong>\{c.points3d}</strong></div><div>有效观测<strong>\{c.observations}</strong></div></div>
      $|<div class="track">平均轨迹长度<b>\{length}</b></div>
      $|<h3>点级重投影误差</h3><div class="numbers errors"><div>均值<strong>\{mean}\{unit}</strong></div><div>P95<strong>\{p95}\{unit}</strong></div></div>
      $|<p class="note">\{note}</p></section>
    ),
  )
}

///|
/// A self-contained report. A browser can display all results without
/// JavaScript. The static script only adds sorting, filtering and printing.
pub fn Report::render_html(self : Report) -> String {
  self.document(None)
}

///|
/// Render an offline report with a local image gallery. The primary audit,
/// its status and its per-image statistics are unchanged by other models.
pub fn Report::render_photo_html(self : Report, review : PhotoReview) -> String {
  self.document(Some(review))
}

///|
fn Report::document(self : Report, review : PhotoReview?) -> String {
  let (kind, status) = match self.status {
    Review => ("review", "需要复查")
    NoHit => ("ok", "未触发规则")
    Partial => ("partial", "仅模型统计")
  }
  let out = StringBuilder()
  match review {
    None => out.write_string(HTML_HEAD)
    Some(_) => out.write_string(photo_head())
  }
  let printer = html_icon("M6 9V3h12v6M6 17H3V9h18v8h-3M6 14h12v7H6ZM17 11.5h1")
  let rule = if self.strict_tracks {
    "严格轨迹检查"
  } else {
    "标准轨迹检查"
  }
  out.write_string(
    (
      $|<header><div class="wrap row"><div class="brand"><svg viewBox="0 0 36 36" aria-hidden="true"><path fill="#147f74" d="M18 1 34 10 18 19 2 10Z"/><path fill="#0d5755" d="M2 13 16.5 21V35L2 26.5Z"/><path fill="#25ac93" d="M19.5 21 34 13v13.5L19.5 35Z"/></svg>ColmapAudit</div>
      $|<button id="print" class="interactive">\{printer}打印报告</button></div></header>
      $|<main class="wrap">
    ),
  )
  let title = match review {
    Some(data) => {
      data.panel(out, self.registration is Some(_))
      if data.model_count > 1 {
        "主模型质量报告"
      } else {
        "稀疏重建质量报告"
      }
    }
    None => "稀疏重建质量报告"
  }
  out.write_string(
    (
      $|<div class="title"><h1>\{title}</h1><span class="badge \{kind}">\{status}</span>
      $|<div class="rules"><span>\{self.counts.cameras} 台相机</span><span>连续缺失 ≥ \{self.min_gap} 张提醒</span><span>\{rule}</span></div></div>
    ),
  )
  self.capture_panel(out)
  out.write_string("<div class=\"grid\">")
  self.image_panel(out)
  self.metrics_panel(out)
  out.write_string("</div></main>")
  out.write_string(HTML_END)
  out.to_string()
}
