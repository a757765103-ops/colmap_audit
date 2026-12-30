# 合成测试数据

这些微型模型按 [COLMAP 文本格式](https://colmap.github.io/format.html) 构造。图像名只是相对路径，运行示例无需下载照片。模型中的位姿、轨迹、像素坐标和误差都是测试输入，不能用来评价实际拍摄质量。

## 两个全局指标相同的模型

按 [原始清单](lists/all8.txt) 从 1 开始编号，分别与 [gap](gap/images.txt) 和 [scattered](scattered/images.txt) 的图像名比对。下表的 ● 表示已注册，○ 表示在当前模型中找不到该图。

| 模型 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 最长连续缺失 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| T02 · gap | ● | ● | ○ | ○ | ○ | ● | ● | ● | 3 |
| T03 · scattered | ● | ○ | ● | ○ | ● | ○ | ● | ● | 1 |

两组都匹配 5/8。三维点的轨迹长度为 3、2、2，共 7 次有效观测。逐点等权的平均误差为 `(0.25 + 0.50 + 1.50) / 3 = 0.75 px`。图像 ID 稀疏，清单中的位置由文件顺序决定。

## 用例索引

[cases.json](../cases.json) 记录每次执行 `analyze` 的参数和退出码，[expected](../expected/) 保存需要逐项比对的 JSON 字段。

| 编号 | 需要检查的行为 |
| --- | --- |
| T01 | 清单和已注册图像完全匹配 |
| T02、T03 | 同样的注册率下，连续三帧缺失与三处单帧缺失的区别 |
| T04 | 缺少清单时无法确定注册率 |
| T05 | 4 张清单内图像全部命中，另有 1 张清单外图像 |
| T06 | 五个图像头各跟一行空观测，最后一个空行也必须保留 |
| T07 | 一个点的误差为 -1，仅用另外两个点计算均值 0.375 px |
| T08 | 故意把点 101 在图像 11 中的特征索引从 1 改成 0，该位置实际未关联三维点 |
| T09 | 故意在清单第 2 行重复第一项 |
| T10 | 将最小告警长度改为 4，仍保留长度为 3 的缺口 |

在仓库根目录运行 `python tools/build_cli.py`，然后运行 `python tools/verify_cli.py --binary dist/colmap-audit`。Windows 请在程序路径末尾加 `.exe`。脚本会启动程序 10 次，分别核对退出码、输出流和 JSON 内容。`--data-only` 只检查样例是否齐全。

## 可选的独立复核

[参考脚本](../tools/check_reference.py) 用 [PyCOLMAP](https://pypi.org/project/pycolmap/4.2.1/) 读取 8 组合法场景，核对模型统计，并在两组主样例上重新投影。脚本对 T08 和 T09 直接检查构造的错误。PyCOLMAP 只用于测试，建议使用单独的虚拟环境。

在 Windows PowerShell 中运行以下命令。

```powershell
py -3.11 -m venv .reference-env
.\.reference-env\Scripts\python.exe -m pip install pycolmap==4.2.1
.\.reference-env\Scripts\python.exe tools/check_reference.py
```

在 Linux 或 macOS 上可使用以下命令。

```sh
python3 -m venv .reference-env
.reference-env/bin/python -m pip install pycolmap==4.2.1
.reference-env/bin/python tools/check_reference.py
```

正常结果有 8 行 `REFERENCE OK` 和 2 行 `FAULT INJECTION OK`。

### 用自己的 TXT 模型复核

先用 `python tools/build_cli.py` 构建本机程序。下面的命令让 PyCOLMAP 和 ColmapAudit 分别读同一个目录，核对相机数、图像数、每张图的观测数、三维点数、总观测数、平均轨迹长度和误差统计。用你自己的模型目录替换 `fixtures/gap` 即可。这里只读模型，不传采集清单，因而不会验证注册率。

```powershell
.\.reference-env\Scripts\python.exe tools/check_reference.py --binary dist/colmap-audit.exe --model-dir fixtures/gap
```

```sh
.reference-env/bin/python tools/check_reference.py --binary dist/colmap-audit --model-dir fixtures/gap
```

我用 [COLMAP 数据集页面](https://colmap.github.io/datasets.html)列出的 South Building 模型做过一次复核。数据由 Christopher Zach 提供，取自 [COLMAP 3.11.1 的下载包](https://github.com/colmap/colmap/releases/download/3.11.1/south-building.zip)。两个程序读出的 128 张图像逐张对得上。下表只记录这次运行的统计，仓库不包含原始数据。

| 相机 | 注册图像 | 三维点 | 有效观测 | 平均轨迹长度 | 点级均值 | P95 | 未估计 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 128 | 61,514 | 326,515 | 5.307979 | 0.497032 px | 1.101790 px | 0 |

这个模型里有 1,471 个三维点在同一张图里对应多个不同特征。以点 30785 为例，图像 124 的特征 1962 和 7693 都指向它。默认按图像 ID 和特征索引成对检查，两个位置可以同时保留。加上 `--strict-tracks` 后，每个点在同一张图里只能出现一次，因而这份模型会触发 `DUPLICATE_TRACK`。

## 性能复测

实测使用上面的 South Building 文本模型，三个 TXT 文件共 33,449,806 字节。没有提供拍摄清单，程序会返回 `3` 并输出模型统计。以下结果来自 2026-12-30 的一次本地测试，Windows 10 x64、Intel Core i5-13600KF、32 GiB 内存，使用 `moonc 1.0.0-rc3+59b6157b9` 的 Native Release 构建（`d6d1cb2`）。

| 格式 | 5 次耗时（毫秒） | 中位数 | 峰值工作集 | 报告字节数 |
| --- | --- | --- | --- | --- |
| JSON | 1938.82 / 1972.29 / 1949.78 / 1972.62 / 2008.63 | 1972.29 ms | 144.56 MiB | 7,258 |
| HTML | 1923.65 / 1942.05 / 1931.13 / 1943.77 / 1938.46 | 1938.46 ms | 144.54 MiB | 32,707 |

两种格式的时间范围有重叠。这组数据只能说明在这台机器上分析这份模型大约需要 2 秒。

[性能脚本](../tools/benchmark.py)只需要 Python 3.9+ 标准库。每种格式先预热 1 次，随后每次启动新进程，从进程启动前计时到读完标准输出、进程退出。计时包含读取模型、解析、核对轨迹和生成报告。下载、编译、浏览器渲染和输出比对都在计时之外。峰值取预热和正式测量中原生进程的最大驻留内存。退出码或报告内容变化时脚本会报错。

在仓库根目录运行 `python tools/build_cli.py`。解压 South Building 后，将含三个 TXT 文件的目录作为 `--model-dir` 传入。下例假定它们就在 `audit_txt` 中。

```powershell
python tools/benchmark.py --binary dist/colmap-audit.exe --model-dir audit_txt --format json
python tools/benchmark.py --binary dist/colmap-audit.exe --model-dir audit_txt --format html
```

Linux 上把 `python` 换成 `python3`，程序路径去掉 `.exe`。也可以用随仓库提供的微型样例验证脚本和清单匹配流程。下面的样例会命中连续缺失规则，脚本把预期的退出码 `1` 视为有效结果。

```sh
python3 tools/benchmark.py --binary dist/colmap-audit --model-dir fixtures/gap --manifest fixtures/lists/all8.txt --format html --repeat 3
```
