# JBL DSP Software macOS 原生客户端

[English](README.md) | 简体中文

面向 **JBL DSP** 车载功放的原生 macOS（Swift / SwiftUI）调音与控制软件，专为 **Apple Silicon**（`arm64`）与 **macOS 14.0+**（兼容 macOS 27）打造，通过系统内置的 `AppleUSBCHCOM.dext` DriverKit 驱动直接与 CH340 / CH341 USB 转串口通信。

---

## 支持机型

| 型号 | 声道数 | 支持状态 |
| :--- | :--- | :--- |
| **JBL DSP 4086** | 8 声道 | 已支持（默认） |
| **JBL DSP 2544** | 6 声道 | 已支持 |
| **JBL DSP 4425** | 6 声道 | 已支持 |
| **MSDP** | 6 声道 | 已支持 |

> **离线演示模式**：未连接功放硬件时，可在软件菜单 **设置 / 驱动 → 离线机型** 中自由切换以上四种机型进行界面与调音参数预览。

---

## 核心功能

- **31 段图示 / 参量均衡器（GEQ / PEQ）**
  - 交互式对数频响曲线（`20 Hz – 20 kHz`，`-20 dB` 至 `+10 dB`）
  - 支持逐段调整中心频率（`20–20000 Hz`）、增益与 Q 值
  - 支持单声道 EQ **直通（Bypass）/ 恢复** 与 **归零重置**
- **电子分频器（高通 / 低通）**
  - 每声道独立高通（HPF）与低通（LPF）滤波器
  - 可在频响图上直接拖动分频点控制手柄
  - 可选斜率：`OFF`、`6 dB/Oct` 至 `48 dB/Oct`
- **输出声道条、延时对齐与左右联调**
  - 喇叭位置分配（`FL/FR/RL/RR` 全频 / 高音 TW / 中音 MR / 低音 WF、`CENTER1/2`、`SUB1/2`）
  - **车内声场示意图**实时显示各声道喇叭分布
  - 单声道增益（`-60.0` 至 `+6.0 dB`）、静音、180° 反相与削波（Clip）指示
  - 支持以 `ms`（`0–10 ms`）、`cm` 或 `inch` 为单位设置延时对齐
  - 支持成对声道 **左右联调（L & R Link）**（支持左→右或右→左复制并绑定）
- **输入混音矩阵（Input Mixer Matrix）**
  - 可视化配置每个输入声道（`IN 1–6`）到各输出声道（`CH 1–6` / `CH 1–8`）的混合比例（`0–100%`）
- **主控、预设与场景文件**
  - 主音量 / 主静音、低音（SUB）音量调节，以及功放实时状态遥测（电压、温度、输出功率）
  - 同步显示功放机身上的 **HI/LOW** 输入电平物理开关状态，并提供一键 **恢复模拟音源**
  - 10 组机内音效预设槽位（`P1–P10`）：支持加载、命名保存（最多 10 个 ASCII 字符）与删除
  - 支持导入 / 导出 **`.bin` 场景文件**，兼容原厂 Windows 版 JBL DSP Software
  - 支持设置 **开关机延时**（`0–25 秒`）与 **恢复出厂设置**
- **内置 USB 驱动与串口诊断**
  - 自动检测 `AppleUSBCHCOM.dext`、第三方 WCH 系统扩展、IORegistry USB 串口设备及 `/dev/cu.*` 端口节点
  - 支持自动探测连接（`115200` 波特率）或手动指定串口连接
- **中英双语界面**
  - 软件内支持一键切换 **简体中文 / English**（**设置 / 驱动 → 切换语言**）

---

## 运行与编译环境要求

- **macOS 14.0 及以上**（Apple Silicon `arm64`）
- **Swift 5.9+**（Xcode 或 Apple Command Line Tools）
- 通过 **USB 数据线**连接兼容的 JBL DSP 功放（通常内置 WCH CH340/CH341 USB 转串口芯片，VID `0x1A86`）

---

## 编译与运行

### 方式一：打包为 `.app` 应用（推荐）

```bash
./macOS/build_app.sh
open "JBL DSP Software.app"
```

`build_app.sh` 会通过 SwiftPM 编译 `arm64` Release 可执行文件，在仓库根目录生成包含 `AppIcon.icns` 与图片资源的 `JBL DSP Software.app`，写入 `Info.plist` 并执行本地 ad-hoc 签名（`codesign --force --deep --sign -`）。

> **Command Line Tools 说明**：若当前使用的 `MacOSX27.0.sdk` 缺少 `SwiftUIMacros.StateMacro`，`build_app.sh` 会自动尝试回退到本机已安装的 `MacOSX15.2.sdk` 或 `MacOSX26.5.sdk`。

### 方式二：通过 Swift Package Manager 直接运行

```bash
cd macOS
swift run JBLDSPSoftware
```

---

## macOS USB 驱动说明（CH340 / CH341）

与 Windows 需要单独安装 CH340 驱动不同，较新版本的 macOS 已内置 Apple 官方 DriverKit 驱动扩展：

```text
/System/Library/DriverExtensions/com.apple.DriverKit-AppleUSBCHCOM.dext
```

如果插入功放后未识别到串口，可按以下步骤排查：

1. 在终端运行（或在访达中双击）根目录下的诊断脚本：
   ```bash
   ./"Check USB Driver (macOS).command"
   ```
2. 或在软件中打开 **设置 / 驱动 → USB 驱动与串口诊断...**。
3. 如系统在 **系统设置 → 隐私与安全性** 中弹出允许 USB 配件或 DriverKit 扩展的提示，请点击 **允许** 后重新插拔 USB 线。

---

## 目录结构

```text
.
├── Check USB Driver (macOS).command   # 独立的 macOS CH340/CH341 驱动与串口诊断脚本
├── README.md                          # 英文说明文档
├── README.zh-CN.md                    # 中文说明文档
└── macOS/
    ├── AppIcon.icns                   # macOS 应用图标
    ├── Package.swift                  # SwiftPM 清单（macOS 14+, Swift 5.9）
    ├── build_app.sh                   # 编译与 .app 打包脚本
    └── Sources/JBLDSPSoftware/
        ├── App.swift                  # 应用入口与 NSApplicationDelegate
        ├── Driver/
        │   └── DriverDiagnostics.swift
        ├── Models/
        │   ├── DSPState.swift
        │   ├── EQMath.swift
        │   └── SceneFileCodec.swift
        ├── Resources/                 # 界面 PNG 图标与车辆示意图资源
        ├── Serial/
        │   ├── DSPProtocol.swift
        │   └── SerialPortManager.swift
        └── Views/
            ├── AdjustableControls.swift
            ├── CarDiagramView.swift
            ├── ChannelStripView.swift
            ├── ContentView.swift
            ├── DriverSetupView.swift
            ├── EQChartView.swift
            ├── MixVolumeView.swift
            ├── ResourceLoader.swift
            └── SettingsDialogs.swift
```

---

## 免责声明

本项目为社区开发的独立 macOS 第三方控制客户端，旨在兼容 JBL DSP 系列功放协议，与 Harman International 或 JBL 官方无任何从属或授权关系。调整分频、增益与 EQ 参数时请注意音量与扬声器保护，使用风险自负。
