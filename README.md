# CloudBench 1.0

CloudBench 是一款中文 macOS CPU 跑分工具，独立实现了 CPU-Z Bench 17.01.64 的二维噪声工作负载与计分方法。它与 CPUID 无隶属关系，无法向 CPU-Z 官方排行榜提交成绩。

## 下载与使用

[下载 macOS 通用版](https://github.com/RivYayoi/CloudBench/releases/latest/download/CloudBench-macOS.zip) · [查看版本说明](https://github.com/RivYayoi/CloudBench/releases/latest)

在 macOS 13 或更高版本中双击 CloudBench.app。程序包含 x86_64 和 arm64 两种原生可执行文件，支持 Intel 架构和 Apple 芯片。本机构建使用临时签名，没有 Apple Developer ID 签名或公证。应用不需要管理员权限、联网或后台服务。说明窗口里的资料链接仅在点击时由浏览器打开。

- 完整测试先跑多线程 10 秒，再跑单线程 10 秒。单项测试需要 10 秒。
- 用 ⌘R 启动，按 Esc、⌘. 或点“停止测试”取消。中止的测试不入库。
- 测试结束后，把指针移到曲线上可以查看每个 0.2 秒区间的得分。大号数字显示本阶段总平均值。倍率为同一次完整测试中多线程得分除以单线程得分。
- 按 ⌘C 复制结果，⌘Y 查看本机最近 30 次记录，⌘I 打开说明。点击历史记录可恢复该次数据和曲线。记录位于应用自己的 macOS 偏好设置中。
- 为了比较机器，建议使用同一版 CloudBench、相同电源模式、相近温度和后台负载。完整跑三次，取各项的中位数。虚拟机结果会受到宿主负载和虚拟 CPU 配置影响。

## 计算与差异

测量单位是每毫秒完成的像素数。每一行包含 1024 个像素，整幅图为 1024 × 1024 的 RGBA8 缓冲区。下一帧沿两个坐标轴各向前采样一个像素。每个像素执行 10 + 10 + 7 + 7 次二维单纯形噪声计算。两组场控制云量和细节。窗口顶部展示了同一算法渲染的第一帧的一部分。

所有工作线程先在起跑条件变量处等待。多线程使用系统报告的可用逻辑处理器数，单线程仅使用一个工作线程。线程通过原子计数器逐行领取工作，由 macOS 调度。计时使用 CLOCK_UPTIME_RAW，排除初始化、线程创建和退出。每个阶段只统计结束时间在 10 秒窗口内的完整行。得分为总行数 × 1024 ÷ 10000，无人工倍率。多线程和单线程分别计时，间隔约 10 毫秒。

参考项目描述的 Windows 实现使用不同的任务分派与处理器亲和策略。编译器、指令选择、调度和电源管理也会影响吞吐量。即使逐像素一致，分数也不能视为原版 CPU-Z 的实测分数。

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
