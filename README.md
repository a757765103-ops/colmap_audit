# ColmapAudit

**在 COLMAP 重建之后，找出需要回看的那一段画面。**

ColmapAudit compares an ordered capture list with the images registered in a COLMAP model. Its MoonBit library and native CLI report missing runs and unexpected images.

8 帧照片中有 5 帧注册成功，注册率都是 62.5%。如果连续漏掉转弯时的 3 帧，采集人员会想先回看这一段。若漏掉的是 3 个不同位置的单帧，复查范围就不同了。

| 合成样例 | 已注册的位置 | 未注册的位置 | 最长连续缺失 |
| --- | --- | --- | --- |
| [T02](expected/T02_gap.json) | 1、2、6、7、8 | **3～5** | 3 帧 |
| [T03](expected/T03_scattered.json) | 1、3、5、7、8 | **2、4、6** | 1 帧 |

**当前进度**　可从源码运行 `gaps` 命令，比对两份文件名清单。直接读取 COLMAP 模型、检查三维点轨迹和输出 JSON 属于后续计划。尚未发布到 Mooncakes。

## 运行示例

安装 [MoonBit 工具链](https://www.moonbitlang.com/download) 和本机 C 编译器。Windows 可使用 Visual Studio 的 C++ 桌面开发工具，Linux 可使用 GCC。项目默认使用 Native 后端，CI 使用 `moonc 1.0.0-rc3+59b6157b9`。进入仓库根目录后即可运行，无需安装 COLMAP、Python 或下载照片。

```sh
moon run cmd/main -- gaps fixtures/lists/all8.txt fixtures/lists/registered.txt
```

```text
Matched 5/8 (62.5%)
Missing 3-5: walk/0003.jpg .. walk/0005.jpg
```

保持采集清单不变，换成另一组已注册图像。

```sh
moon run cmd/main -- gaps fixtures/lists/all8.txt fixtures/lists/scattered.txt
```

```text
Matched 5/8 (62.5%)
Missing 2: walk/0002.jpg
Missing 4: walk/0004.jpg
Missing 6: walk/0006.jpg
```

## 使用自己的清单

运行 `moon run cmd/main -- gaps MANIFEST REGISTERED`。两份文件都使用 UTF-8，每行写一个相对图像路径，例如 `walk/0003.jpg`。

| 参数 | 内容 | 顺序 |
| --- | --- | --- |
| `MANIFEST` | 实际送入重建的照片，至少一张 | 按采集顺序排列 |
| `REGISTERED` | 在选定子模型中注册成功的图像名，可为空 | 顺序任意 |

两份清单应使用相同的路径根。当前需要从模型导出或整理出纯文件名列表，不能直接把 `images.txt` 当作第二份清单。

- 工具忽略空行，去掉行首尾空白和开头的 `./`，将反斜杠转换为正斜杠，保留大小写、子目录和文件名内部的空格。路径重复或非法时会报告出错的文件角色和原始行号。
- 缺口序号从 1 开始，按采集清单的有效条目计算。注册率等于两份清单的交集大小除以采集清单长度。额外图像单独列在 `Outside manifest` 中。
- `gaps` 正常完成时退出码为 0，即使有缺口。参数或输入错误时退出码为 2，诊断写入标准错误。运行 `moon run cmd/main -- --help` 可查看帮助。

缺口仅表示该名称没有出现在选定子模型中。复查时还需核对路径、筛选规则和其他子模型。多航带或多机位的素材建议分开比对。

## 从 MoonBit 调用

在本模块的黑盒测试中可以直接使用 `@colmap_audit`。库只处理传入的文本，不读取磁盘。

```moonbit
test "find the missing capture" {
  let manifest = @colmap_audit.parse_manifest("a.jpg\nb.jpg\nc.jpg").unwrap()
  let report = manifest.check_registration("c.jpg\na.jpg").unwrap()
  assert_eq(report.matched, 2)
  assert_eq(report.missing_runs[0].start_name, "b.jpg")
}
```

## 验证

```sh
moon fmt --check
moon check --target native --deny-warn
moon build --target native --deny-warn
moon test --target native --deny-warn
```

以下两项检查需要 Python 3.9+，仅使用标准库。Windows 上可将 `python3` 换成 `python`。

```sh
python3 tools/test_gaps_cli.py -v
python3 tools/verify_cli.py --data-only
```

第一项构建并运行原生命令行，核对示例结果、退出码和输出流。第二项检查 10 组模型样例与预期数据是否齐全。可选的 PyCOLMAP 独立复核方法见[样例说明](fixtures/README.md)。

## 下一步

首版计划支持单个 COLMAP 文本模型。手机视频抽帧和无人机航拍可以用它定位需要回看的区间，批量 3DGS 训练任务可以据此在训练前发现输入错误。

1. 读取 `cameras.txt`、`images.txt`、`points3D.txt`，双向核对图像观测与三维点轨迹，定位到文件和行号。
2. 统计有效观测、轨迹长度和点级重投影误差，允许设置连续缺失的告警阈值。
3. 增加 `analyze` 命令、文本与 JSON 报告，以 [10 组场景](cases.json) 验证后发布 Mooncakes 包。

首版范围不包括二进制模型、图像像素分析、重建或自动修复。

## 许可与参考

本项目采用 [Apache-2.0](LICENSE)，核心逻辑用 MoonBit 实现。

- [COLMAP](https://github.com/colmap/colmap)（BSD-3-Clause）的[文本格式说明](https://colmap.github.io/format.html)用于设计合成样例和后续输入解析。[PyCOLMAP](https://pypi.org/project/pycolmap/4.2.1/)（BSD-3-Clause）仅用于独立核对测试数据。
- [moonbit_camera_models](https://mooncakes.io/docs/cxh04/moonbit_camera_models)（Apache-2.0）已提供相机模型和 `cameras.txt` 读写。ColmapAudit 关注采集清单、缺口定位和跨文件一致性，当前未依赖该库。
