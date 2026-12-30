///|
test "missing manifest, empty model and missing point errors remain distinct" {
  let empty = @colmap_audit.analyze({ cameras: "", images: "", points3d: "", }).unwrap()
  let html = empty.render_html()
  assert_true(html.contains("注册率未知"))
  assert_true(html.contains("模型里没有注册图像"))
  assert_true(html.contains("点云为空"))
  assert_false(html.contains("class=\"circle\""))
  assert_false(html.contains("NaN"))
  let one = example_model()
  let unset = @colmap_audit.analyze(
      { ..one, points3d: "101 0 0 5 0 0 0 -1 11 1 7 0", },
      manifest="a.jpg\ne.jpg",
    )
    .unwrap()
    .render_html()
  assert_true(unset.contains("100.0%"))
  assert_true(unset.contains("1 个点未估计误差"))
  assert_true(unset.contains("P95<strong>n/a</strong>"))
}

///|
test "escaping applies to extra images, table rows and both gap endpoints" {
  let m = example_model()
  let html = @colmap_audit.analyze(
      {
        ..m,
        images: m.images.replace_all(
          old="e.jpg",
          new="<img onerror='bad()'>&.jpg",
        ),
      },
      manifest="a.jpg\n<script>.jpg\n&\n\"end\".jpg",
    )
    .unwrap()
    .render_html()
  assert_true(html.contains("&lt;img onerror=&#39;bad()&#39;&gt;&amp;.jpg"))
  assert_false(html.contains("<img"))
  assert_true(html.contains("&lt;script&gt;.jpg"))
  assert_true(html.contains("&quot;end&quot;.jpg"))
  assert_true(html.contains("另有 1 张图像在清单外"))
  assert_true(html.contains("25.0%"))
}

///|
test "long lists have one proportional band per run even below the threshold" {
  let names = ["a.jpg"]
  for i in 0..<999 {
    names.push("p\{i}")
  }
  names.push("e.jpg")
  let html = @colmap_audit.analyze(
      example_model(),
      manifest=names.join("\n"),
      min_gap=1000,
      strict_tracks=true,
    )
    .unwrap()
    .render_html()
  assert_true(html.contains("严格轨迹检查"))
  assert_true(html.contains("未触发规则"))
  assert_true(html.contains("timeline bands"))
  assert_true(html.contains("flex-grow:999"))
  assert_true(html.contains("第 2–1000 张"))
  assert_true(html.contains("class=\"short\""))
  assert_false(html.contains("class=\"flag\""))
}

///|
test "photo data cannot close its script or change the normal offline report" {
  let report = @colmap_audit.analyze(example_model()).unwrap()
  let normal = report.render_html()
  let html = report.render_photo_html({
    folder: "images",
    model_count: 1,
    database: false,
    photos: [
      {
        name: "</script><img src=x onerror='bad()'>.jpg",
        available: false,
        models: [],
        size: None,
        keypoints: None,
        best: None,
      },
    ],
  })
  assert_true(html.contains("img-src file:"))
  assert_false(html.contains("</script><img"))
  assert_false(html.contains("unsafe-eval"))
  assert_true(html.contains("注册率未知"))
  assert_false(normal.contains("photo-data"))
  assert_false(normal.contains("img-src"))
  assert_eq(normal, report.render_html())
}
