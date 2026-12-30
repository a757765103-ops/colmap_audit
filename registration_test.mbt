///|
test "the same registration rate can hide different missing runs" {
  let manifest = @colmap_audit.parse_manifest("a\nb\nc\nd\ne\nf\ng\nh").unwrap()
  let gap = manifest.check_registration("f\ng\nh\na\nb").unwrap()
  let scattered = manifest.check_registration("a\nc\ne\ng\nh").unwrap()
  assert_eq(gap.rate, 0.625)
  assert_eq(scattered.rate, gap.rate)
  assert_eq(gap.missing_runs.length(), 1)
  let run = gap.missing_runs[0]
  assert_eq((run.first, run.last, run.length), (3, 5, 3))
  assert_eq((run.start_name, run.end_name), ("c", "e"))
  assert_eq(scattered.missing_runs.map(r => (r.first, r.last)), [
    (2, 2),
    (4, 4),
    (6, 6),
  ])
}

///|
test "extra paths are sorted and cannot inflate the registration rate" {
  let manifest = @colmap_audit.parse_manifest("a/frame\nb/frame").unwrap()
  let report = manifest.check_registration("z\nb\\frame\n./a/frame\nc").unwrap()
  assert_eq(report.extra, ["c", "z"])
  assert_eq((report.listed, report.matched, report.rate), (2, 2, 1.0))
  assert_true(report.missing_runs.is_empty())
}

///|
test "empty registration and boundary gaps retain their original names" {
  let manifest = @colmap_audit.parse_manifest("b\n\na\nc").unwrap()
  let none = manifest.check_registration("").unwrap()
  assert_eq(none.rate, 0.0)
  assert_eq(none.missing_runs.length(), 1)
  assert_eq(none.missing_runs[0].length, 3)
  let bookends = manifest.check_registration("a").unwrap()
  assert_eq(bookends.missing_runs.map(r => (r.first, r.start_name)), [
    (1, "b"),
    (3, "c"),
  ])
}

///|
test "duplicates in the registered list are errors too" {
  let manifest = @colmap_audit.parse_manifest("a\nb").unwrap()
  assert_eq(manifest.check_registration("a\n\n./a"), Err(DuplicateName(3)))
}

///|
test "only the capture order determines adjacency across nonconsecutive frame names" {
  let seen = "run/8.jpg\n./run\\2.jpg"
  let first = @colmap_audit.parse_manifest(
    "run/2.jpg\nrun/4.jpg\nrun/6.jpg\nrun/8.jpg",
  ).unwrap()
  let second = @colmap_audit.parse_manifest(
    "run/4.jpg\nrun/2.jpg\nrun/6.jpg\nrun/8.jpg",
  ).unwrap()
  let a = first.check_registration(seen).unwrap()
  let b = second.check_registration(seen).unwrap()
  assert_eq(a.rate, b.rate)
  assert_eq(a.missing_runs.map(run => run.length), [2])
  assert_eq(b.missing_runs.map(run => run.length), [1, 1])
}

///|
test "all 256 subsets of eight captures account for every position exactly once" {
  let names = ["e", "b", "g", "c", "d", "h", "f", "a"]
  let manifest = @colmap_audit.parse_manifest(names.join("\n")).unwrap()
  for mask in 0..<(1 << names.length()) {
    let registered = ["outside/a", "outside/b"]
    let missing = []
    for i, name in names {
      if (mask & (1 << i)) != 0 {
        registered.push(name)
      } else {
        missing.push(i + 1)
      }
    }
    let report = manifest.check_registration(registered.join("\n")).unwrap()
    assert_eq(report.matched + report.extra.length(), registered.length())
    assert_eq(report.listed - report.matched, missing.length())
    let positions = []
    let mut last = -1
    for run in report.missing_runs {
      assert_true(run.first > last + 1)
      assert_eq(run.last - run.first + 1, run.length)
      assert_eq(run.start_name, names[run.first - 1])
      assert_eq(run.end_name, names[run.last - 1])
      for i in run.first..<=run.last {
        positions.push(i)
      }
      last = run.last
    }
    assert_eq(positions, missing)
  }
}
