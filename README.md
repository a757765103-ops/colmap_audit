# ColmapAudit

[下载离线演示](https://github.com/a757765103-ops/colmap_audit/raw/main/docs/lighthouse-demo.zip) · [Mooncakes 0.2.0](https://mooncakes.io/docs/a757765103-ops/colmap_audit@0.2.0) · [安装与调用](#从-mooncakes-安装) · [命令行示例](#从源码运行命令行) · [Windows 和 Linux CI](https://github.com/a757765103-ops/colmap_audit/actions/workflows/ci.yml)

跑完 COLMAP，8 张图里注册了 5 张。剩下的 3 张恰好是转过墙角的那一段，还是分散在整条路上？

ColmapAudit 用拍摄清单对照稀疏模型，列出没注册的照片、起止位置和文件名。它也会逐条核对图像特征和三维点轨迹，发现索引错位时给出文件名和行号。分析、匹配点处理和报告生成用 MoonBit 实现。命令行通过一个小型 C 接口读取可选的 SQLite 数据库。

## 试一试海角灯塔

**[下载海角灯塔演示包](https://github.com/a757765103-ops/colmap_audit/raw/main/docs/lighthouse-demo.zip)**（约 2.2 MiB）。完整解压后，用浏览器打开 `index.html`。无需联网或安装开发工具。

1. 看顶部的橙色区间。第 3～5 张都没进入模型，8 张里注册了 5 张，注册率为 62.5%。
2. 选第 3 张，点击两张图下方的 **15**。两侧的放大框会同时指向灯塔上层的窗户。按 Esc 解除固定。
3. 试着关掉“显示连线”，再点照片放大，用左右方向键翻页。

![海角灯塔合成演示，第 3 张与第 2 张的 15 号匹配点指向同一扇窗](docs/lighthouse.png)

这 8 张图用 Blender 从不同角度渲染。PyCOLMAP 4.2.1 对全部图片提取特征、匹配并做几何验证。为了演示连续缺口，增量重建时只传入第 1、2、6、7、8 张。因此第 3 张和第 2 张有 833 对通过验证的匹配点，第 3 张仍然不在这个模型里。

演示包还包含采集清单、模型 TXT 和只保留图片、相机、关键点与几何验证记录的 `matches.db`。它们足够复现本报告。用下面的命令在仓库根目录重新生成，并核对结果。Windows 上将 `python3` 换成 `python`，给程序路径加上 `.exe`。输出目录需使用新名称。

```sh
python3 tools/build_cli.py
python3 tools/check_demo.py --binary dist/colmap-audit --output-dir dist/lighthouse-review
```

打开 `dist/lighthouse-review/index.html` 即可查看。脚本只给命令行报告加上演示标题和数据说明，统计、连线和放大交互都来自 ColmapAudit。

## 从 Mooncakes 安装

安装 [MoonBit 工具链](https://www.moonbitlang.com/download) 后，在仓库外新建一个示例工程。已有 MoonBit 工程时，在工程根目录执行最后一行即可。下面的基础示例适用于 0.1.0 及以上版本。要在自己的工程里调用 `report.render_photo_html(review)` 生成带照片的报告，请使用 0.2.0 或更高版本。

```sh
moon new --user local audit_demo
cd audit_demo
moon add a757765103-ops/colmap_audit
```

### 在 MoonBit 里调用

下面用一份两行的清单验证安装。清单里有 `a.jpg` 和 `b.jpg`，模型里只有 `a.jpg`。把提醒阈值设为 1，报告就会指出缺失的 `b.jpg`。这个例子直接传入三段模型文本，无需安装 COLMAP 或准备照片。

在示例工程根目录的 `moon.pkg` 中加入测试依赖。

```text
import {
  "a757765103-ops/colmap_audit"
} for "test"
```

在同一目录新建 `usage_test.mbt`，写入以下内容。

```moonbit
///|
test "locate a missing capture" {
  let model : @colmap_audit.ModelText = {
    cameras: "7 PINHOLE 4 4 2 2 2 2",
    images: "9 1 0 0 0 0 0 0 7 a.jpg\n0 0 -1 1 1 456",
    points3d: "456 0 0 2 1 2 3 0.5 9 1",
  }
  let report = @colmap_audit.analyze(
    model, manifest="a.jpg\nb.jpg", min_gap=1,
  ).unwrap()
  println(report.render_text())
  assert_eq(report.counts.observations, 1)
  let gap = report.registration.unwrap().missing_runs[0]
  assert_eq(gap.start_name, "b.jpg")
  assert_eq(report.status.exit_code(), 1)
  assert_true(report.render_html().contains("b.jpg"))
}
```

在 `audit_demo` 目录运行以下命令。Native 后端需要本机 C 编译器，Windows 可用 Visual Studio 的 C++ 桌面开发工具，Linux 可用 GCC。

```sh
moon test --target native
```

测试通过时，报告中会出现这两行。

```text
Matched 1/2 (50.0%)
Missing 2: b.jpg
```

`REVIEW` 表示缺口达到了提醒阈值，测试本身应当通过。在业务代码中调用时，把 `"a757765103-ops/colmap_audit"` 加入调用方 `moon.pkg` 的常规 `import` 块，省去 `for "test"`。

处理外部输入时，匹配 `analyze` 返回的 `Ok(report)` 或 `Err(diagnostic)`。两者都提供 `render_text()` 和 `render_json()`。通过检查后还可以调用 `report.render_html()` 得到完整网页字符串。完整接口见 [pkg.generated.mbti](pkg.generated.mbti)。

## 从源码运行命令行

下面的命令使用仓库里的模型和采集清单。请在示例工程外打开终端，克隆仓库后进入 `colmap_audit` 目录。项目默认编译到 Native，CI 使用 `moonc 1.0.0-rc3+59b6157b9`。

```sh
git clone https://github.com/a757765103-ops/colmap_audit.git
cd colmap_audit
moon run cmd/main -- analyze fixtures/scattered --manifest fixtures/lists/all8.txt
```

```text
ColmapAudit  NO_HIT
Cameras: 1  Registered images: 5  3D points: 3  Observations: 7
Mean track length: 2.333
Point error: mean 0.75 px, P95 1.5 px, unset 0
Matched 5/8 (62.5%)
Missing 2: walk/0002.jpg
Missing 4: walk/0004.jpg
Missing 6: walk/0006.jpg
```

第 2、4、6 张没注册。默认连续缺 3 张才提醒复查，所以这里显示 `NO_HIT`。换成 [gap 模型](fixtures/gap/) 后，注册率和平均误差都一样，缺的却是第 3 到第 5 张。

## 用可执行文件查看缺口

在仓库根目录运行 `python3 tools/build_cli.py`，得到 `dist/colmap-audit`。Windows 请用 `python tools/build_cli.py`，生成的文件是 `dist/colmap-audit.exe`。构建脚本只用 Python 3.9+ 标准库，编译好的程序可以单独运行。

```sh
./dist/colmap-audit analyze fixtures/gap --manifest fixtures/lists/all8.txt
```

报告末尾会出现下面三行，程序以 `1` 退出，表示有一段画面值得回看。

```text
Matched 5/8 (62.5%)
Missing 3-5: walk/0003.jpg .. walk/0005.jpg
LONG_GAP: Review runs of 3 or more and check adjacent frames or other models.
```

加上 `--min-gap 4`，这段缺口仍会出现在 `registration.missing_runs`，只是不会触发 `LONG_GAP`。下面这条命令会输出一份 JSON，退出码为 `0`。

```sh
./dist/colmap-audit analyze fixtures/gap --manifest fixtures/lists/all8.txt --min-gap 4 --format json
```

## 生成一份离线报告

![ColmapAudit 离线报告，8 张图匹配 5 张，第 3 到第 5 张连续缺失](docs/report.png)

刚才那段连续缺失，在截图里对应三个橙色格子。在 Windows PowerShell 里运行下面两行，再打开生成的 `dist/gap.html`。

```powershell
python tools/build_cli.py
.\dist\colmap-audit.exe analyze fixtures/gap --manifest fixtures/lists/all8.txt --format html --output dist/gap.html
```

在 Linux 上运行下面两行。

```sh
python3 tools/build_cli.py
./dist/colmap-audit analyze fixtures/gap --manifest fixtures/lists/all8.txt --format html --output dist/gap.html
```

这个例子会触发 `LONG_GAP`，报告已生成，程序返回 `1`。再次运行时请换个新文件名，`--output` 会拒绝覆盖已有文件。省略 `--output` 时，HTML 直接写入标准输出。

报告可在浏览器里离线打开。短清单逐张显示，超过 20 张时按连续区间的长度绘制。点击表头排序，输入文件名或图像 ID 筛选。打印会列出所有图像。文件名会出现在报告中，分享前请确认这些名称可以公开。

### 查看原图和匹配连线

这项功能从 0.2.0 起提供。下面假设 `images/`、`manifest.txt`、`database.db` 和导出的 `audit_txt/` 在当前目录中。也可使用解压后的灯塔演示，把模型目录换成 `model`，数据库换成 `matches.db`。

```powershell
python tools/build_cli.py
.\dist\colmap-audit.exe analyze audit_txt --manifest manifest.txt --images images --database database.db --format html --output review.html
```

用浏览器打开本地 `review.html`。页面优先显示有匹配记录的未注册照片和相邻照片。点击色条、选择文件名或使用左右按钮切换。点击缩略图放大，按左右方向键翻页，按 Esc 返回。

**怎么看彩线？** 一条线的两端是 COLMAP 在两张照片里找到的同一处细节，比如窗角。颜色只用来区分点对。把鼠标移到线上或圆点上，两端会同时高亮并显示局部放大图。点击可固定，再点一次或按 Esc 解除。线挨得太近时，可以直接点图下方的编号。取消勾选“显示连线”可以看清原图。

- **只看原图**。省去 `--database` 即可。图片目录和清单共用同一层相对路径，例如清单中的 `walk/0003.jpg` 对应 `images/walk/0003.jpg`。没有清单时只能浏览主模型里已注册的照片，按图像 ID 排列。找不到的原图会显示占位提示，不影响注册统计。
- **核对匹配**。程序按文件名关联数据库和模型，从 [COLMAP 数据库](https://colmap.github.io/database.html) 的 `two_view_geometries` 选出与当前照片通过几何验证的匹配点最多的一张可用原图。总数按完整记录计算，从中等间隔抽取最多 16 对，用 `keypoints` 的像素坐标连线。即使两张图有匹配点，重建也可能没有算出其中一张的相机位姿。请使用提取特征时的原图，尺寸不符时会隐藏连线。
- **核对多个子模型**。假设同一次重建输出了三个模型，将它们分别导出成 TXT。可重复使用 `--also-model` 指定后两个目录。上方总览按清单中的相对路径去重，图例把重复照片计入最先出现的模型。下方的统计、缺口提醒和程序退出码都以第一个模型为准。

```sh
./dist/colmap-audit analyze txt-0 --also-model txt-1 --also-model txt-2 --manifest manifest.txt --images images --database database.db --format html --output combined.html
```

照片模式需要 `--format html` 和 `--output`。报告会保存相对路径和抽取的坐标，原图仍从本地目录读取。请把报告和照片放在同一磁盘，移动时保持相对位置。分享前先检查照片、路径和匹配数据。浏览照片需要启用 JavaScript，模型统计可以直接阅读。

只有 `--database` 会加载系统 SQLite。Windows 使用系统的 `winsqlite3.dll`，Linux 使用 `libsqlite3.so.0`。程序以只读方式打开数据库，无需安装 PyCOLMAP。没有数据库时仍能预览 JPEG、PNG、WebP、AVIF、GIF 和 BMP 等浏览器支持的图片。

## 换成自己的模型

`analyze` 每次读取同一个目录下的 `cameras.txt`、`images.txt` 和 `points3D.txt`。如果手上只有 `sparse/0` 下的二进制模型，先用 [COLMAP](https://colmap.github.io/format.html) 导出到一个新目录。

```sh
mkdir audit_txt
colmap model_converter --input_path sparse/0 --output_path audit_txt --output_type TXT
./dist/colmap-audit analyze audit_txt --manifest manifest.txt
```

`manifest.txt` 是本次送去重建的照片清单，用 UTF-8 保存。每行一个相对路径，按采集顺序排列，路径根与 `images.txt` 一致。例如视频每隔三帧抽一张，清单可以这样写。

```text
walk/0001.jpg
walk/0004.jpg
walk/0007.jpg
```

这三张照片在清单里相邻。工具按清单有效行从 1 开始编号，不会把跳过的文件编号算进缺口。清单会忽略空行，去掉首尾空白和开头的 `./`，将反斜杠转为正斜杠。路径区分大小写，保留子目录和名称内部的空格。重复路径、绝对路径和 `..` 会报错。

- 没有采集清单时，直接运行 `./dist/colmap-audit analyze audit_txt --format json`。报告保留模型统计，`registration` 为 `null`。如果指定了空清单或文件不存在，程序会报错。
- 只有两份文件名清单时，可以运行 `moon run cmd/main -- gaps fixtures/lists/all8.txt fixtures/lists/registered.txt`。第二份只列注册成功的路径，顺序任意，也可以为空。`gaps` 比对完成返回 `0`，输入有误返回 `2`。
- 缺口只代表照片没出现在所选模型里。多航带拍摄建议分开核对，还要检查照片是否进了别的子模型。默认分析无需原图。程序不执行重建，也不校验 `rigs.txt` 和 `frames.txt`。

## 脚本如何处理结果

```text
colmap-audit analyze MODEL_DIR [--manifest FILE] [--min-gap K] [--strict-tracks] [--format text|json|html] [--output FILE] [--images DIR [--database FILE] [--also-model DIR]...]
```

默认输出文本。脚本请直接调用编译好的程序，按退出码读取对应的输出流。加 `--format json` 后，该流只包含一份 JSON 文档。指定 `--output FILE` 时，正常报告改写到新文件，stdout 留空。分析失败时不会创建报告。创建文件失败会返回 `2` 和 `WRITE_FAILED`。HTML 模式下，错误以纯文本写入 stderr。

| 退出码 | 状态 | 含义 | 输出 |
| --- | --- | --- | --- |
| 0 | `no_hit` | 有清单，未触发复查规则，仍可能有短缺口 | stdout |
| 1 | `review` | 清单外图像、连续缺失、空模型或未估计误差等需要复查 | stdout |
| 2 | `error` | 参数、文件格式或跨文件引用有误，只给诊断 | stderr |
| 3 | `partial` | 模型可读，未提供采集清单，无法计算注册率 | stdout |

[10 组用例](fixtures/README.md)列出了参数、预期字段和故障位置。读报告时注意以下几点。

- `registration.rate` 是清单命中数除以清单长度。[T05](expected/T05_extra.json) 里清单上的 4 张都在模型里，第 5 张单列在 `extra`，注册率为 100%。
- `images` 按图像 ID 数值升序列出名称和有效观测数，ID 用十进制字符串表示。`mean_track_length` 等于有效观测数除以三维点数。点云为空时这个值是 `null`。
- `error_px` 直接使用三维点记录里的像素误差，每点权重相同。`-1` 只计入 `unset_count`。P95 取有效值升序排列后的第 `ceil(0.95 × n)` 项，没有可用值时均值和 P95 都是 `null`。
- 检查轨迹时，未关联三维点的特征仍占一个位置。程序按图像 ID 和从 0 开始的特征索引核对双向引用，重复使用同一位置会报错。加 `--strict-tracks` 后，同一个三维点在一张图里最多只能关联一个特征。

试试故意改错索引的 [T08](fixtures/broken_track/points3D.txt#L2)。观测总数没变，点 101 却指向了图像 11 里没有关联三维点的位置。

```sh
./dist/colmap-audit analyze fixtures/broken_track --format json
```

```json
{"schema_version":"1.0","status":"error","code":"TRACK_MISMATCH","file":"points3D.txt","line":2,"message":"Point 101 references image 11 at index 0, which contains -1."}
```

## 本地验证

在 `colmap_audit` 仓库根目录运行以下命令。

```sh
moon fmt --check
moon check --target native --deny-warn
moon build --target native --deny-warn
moon test --target native --deny-warn
python3 tools/test_gaps_cli.py
python3 tools/test_analyze_cli.py
python3 tools/test_photos.py
python3 tools/check_demo.py --binary dist/colmap-audit
python3 tools/verify_cli.py --binary dist/colmap-audit
python3 tools/test_package.py
```

Windows 上把 `python3` 换成 `python`，给 `--binary` 后的路径加上 `.exe`。`test_analyze_cli.py` 会构建原生程序。`test_package.py` 会检查本地归档，在另一个 MoonBit 模块里编译并运行上面的示例，无需发布。用 PyCOLMAP 独立复核的步骤和 South Building 的实测结果见[样例说明](fixtures/README.md)。

GitHub Actions 在 Ubuntu 和 Windows 上跑同一套检查。另有两个可单独运行的工具。

- [性能测试](fixtures/README.md#性能复测)记录了 128 张图像、326,515 次观测的 South Building 实测。在这台 Windows 测试机上，生成 HTML 的 5 次中位耗时为 1.94 秒，峰值工作集约 145 MiB。
- [浏览器检查](tools/check_browser.py)在离线浏览器里打开合成样例，检查手机和桌面宽度、筛选、排序、打印、文件名转义、原图翻页和匹配点坐标。需要额外安装 Python 的 `playwright` 包。下面的命令使用已安装的 Chrome，将新截图写到 `dist` 目录。也可以将 `chrome` 换成 `msedge`。

```powershell
python -m pip install playwright
python tools/check_browser.py --binary dist/colmap-audit.exe --channel chrome --screenshot dist/report.png
```

## 许可与参考

本项目采用 [Apache-2.0](LICENSE)。模型解析参考 [COLMAP](https://github.com/colmap/colmap)（BSD-3-Clause）的[文本格式说明](https://colmap.github.io/format.html)。[PyCOLMAP 4.2.1](https://pypi.org/project/pycolmap/4.2.1/)（BSD-3-Clause）用于准备灯塔示例和独立验证。灯塔场景和图片均为本项目制作，使用同一许可证。

如果需要读写相机内参，可参考 [moonbit_camera_models](https://mooncakes.io/docs/cxh04/moonbit_camera_models)（Apache-2.0）。ColmapAudit 自行解析核对引用所需的字段，未依赖该库。
