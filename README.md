# CloudBench

用 20 秒测出 Mac 的 CPU 单线程和多线程性能。CloudBench 参考 CPU-Z Bench 17.01.64 的云层渲染算法，实时绘制得分曲线，并在本机保存最近 30 次测试。

**[下载 macOS 通用版（ZIP）](https://github.com/RivYayoi/CloudBench/releases/latest/download/CloudBench-macOS.zip)**　·　[版本说明与校验值](https://github.com/RivYayoi/CloudBench/releases/latest)　·　[所有版本](https://github.com/RivYayoi/CloudBench/releases)

适用于 macOS 13 及以上版本，原生支持 Apple 芯片和 Intel 处理器。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/benchmark-dark.png">
    <img src="docs/benchmark-light.png" width="800" alt="CloudBench 完整测试结果，左侧是单线程得分和曲线，右侧是多线程得分、曲线和倍率">
  </picture>
</p>

上图中，单线程得分为 767.1，多线程得分为 14741.9。右侧的 **19.22×** 表示在这次测试中，32 个工作线程每毫秒完成的像素数约为单线程的 19.22 倍。

## 第一次测试

1. 解压 `CloudBench-macOS.zip`，将 `CloudBench.app` 拖到“应用程序”文件夹并打开。
2. 关闭其他高负载应用，选择“完整测试”，点击“开始测试”或按 `⌘R`。程序先测多线程，再测单线程，各 10 秒。也可以单独选择一项。
3. 测试结束后，将指针移到曲线上，查看每个 0.2 秒区间的得分。按 `⌘C` 可复制本次成绩和机器配置。

> **首次打开**　v1.0 使用临时签名，未经 Apple Developer ID 签名或公证，macOS 可能会拦截启动。可在 [v1.0 发布页](https://github.com/RivYayoi/CloudBench/releases/tag/v1.0) 核对压缩包的 SHA-256，或按下方说明从源码构建。

| 操作 | 快捷键 |
| --- | --- |
| 开始或重新测试 | `⌘R` |
| 停止测试，不保存本次成绩 | `Esc` 或 `⌘.` |
| 复制结果 | `⌘C` |
| 打开历史记录，点击某次成绩可恢复曲线 | `⌘Y` |
| 查看测试说明 | `⌘I` |

测试无需联网、管理员权限或后台服务。历史记录只保存在本机的 macOS 偏好设置中，可在“历史记录”窗口清空。

## 如何比较成绩

**1 分代表每毫秒完成 1 个像素。** 大号数字是整个测试阶段的平均得分。两张图各自按峰值缩放，比较单线程和多线程时请看分数和倍率，曲线用来观察每个阶段内的波动。

建议用同一版本的 CloudBench，在相同电源模式、相近温度和后台负载下完整测试三次，分别取单线程和多线程的中位数。虚拟机的成绩还会受宿主机负载和虚拟 CPU 配置影响。

CloudBench 是独立实现，与 CPUID 无隶属关系。编译器、指令选择、线程调度和电源管理都会影响结果。成绩不宜与 Windows 版 CPU-Z 直接比较，也无法提交到 CPU-Z 官方排行榜。

<details>
<summary>展开查看云层渲染算法与计时细节</summary>

窗口顶部的云层取自测试算法渲染的第一帧。每帧是一幅 1024 × 1024 的 RGBA8 图像，下一帧沿两个坐标轴各向前采样一个像素。每个像素执行 10 + 10 + 7 + 7 次二维单纯形噪声计算，分别控制云量和细节。

多线程阶段按系统报告的可用逻辑处理器数创建工作线程，单线程阶段只使用一个线程。各线程等待统一的起跑信号，通过原子计数器逐行领取任务，由 macOS 调度。

程序用 `CLOCK_UPTIME_RAW` 计时，排除初始化、线程创建和退出的时间。每个阶段只统计在 10 秒内完成的整行，得分为 **完成行数 × 1024 ÷ 10000**。两阶段分别计时，间隔约 10 毫秒。

</details>

## 本地构建与校验

需要 macOS、Apple 命令行开发工具以及支持 SwiftUI 和 macOS 13 目标的 SDK。应用采用 SwiftUI、AppKit 和 C11，无需第三方软件包。在源码目录中运行以下命令。

```sh
bash build.sh
bash test.sh
```

构建结果在 `build/CloudBench.app`。脚本会分别编译并合并两个架构，使用本机临时签名并验证签名。可运行 `bash test.sh --pixels` 只检查图像。完整测试另外检查停止、重复请求、两种单项模式及完整流程，运行约 45 秒。测试仅执行主机当前架构。

- `Sources/Cloud.c` 实现标量噪声和颜色混合。禁用浮点融合、快速数学和自动矢量化。x86_64 显式使用标量截断，arm64 使用原生浮点转整数运算。
- `Sources/Runner.c` 实现工作线程、计时、取消和取样。
- `Sources/Model.swift` 负责分数、曲线数据与本机历史。
- `Tools/Sky.c` 和 `Tools/MakeIcon.sh` 分别生成应用头图与图标。删除相应生成资源后执行构建脚本即可重建。
- `Tests` 包含跨帧抽样、单帧导出与计时测试。测试用的 RGBA8 原始字节摘要来自第三方参考实现的第 0、1、20 帧以及 18 条抽样扫描线。比较对象为公开的数学复现，未直接运行 Windows 版 CPU-Z 做校准。

## 资料与致谢

- [CPUID 对 2017.01 算法和指令集的说明](https://www.cpuid.com/news/51-cpu-z-1-79-new-benchmark-new-scores.html)
- [lebowitz 的 cpuz-clouds 数学说明及数值验证参考](https://github.com/lebowitz/cpuz-clouds)
- [CPU-Z 官方软件页面](https://www.cpuid.com/softwares/cpu-z.html)

CPU-Z 名称及相关权利属于 CPUID。应用内没有捆绑原版 CPU-Z、驱动或参考项目的源文件。
