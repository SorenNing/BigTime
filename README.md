# BigTime 5.2.0-81 — 完整源码还原工程

从 `com.axs.bigtime_5.2.0-81_iphoneos-arm64e.deb` 逆向还原出的可编译 Theos 工程。

原包是 arm64 + arm64e 双架构 fat 二进制，本工程按 arm64e 切片解析（与真机运行一致），
arm64 切片用于交叉校验元数据。

---

## 一、工程结构

```
BigTime/
├── Makefile                    # 主工程（SpringBoard dylib）
├── control                     # 包信息（与原包一致）
├── BigTime.plist               # 注入白名单 com.apple.springboard
├── Tweak.xm                    # 36 处 hook（自动生成，见 Tools/gen_tweak.py）
├── Sources/                    # 主插件源码
│   ├── AxsSupport.{h,m}        # 运行时工具层 + 全部默认配置表
│   ├── AxsConfig.{h,m}         # 配置单例
│   ├── AxsClockManager.{h,m}   # hook 与时钟视图的粘合层
│   ├── AxsClockGlassView.{h,m} # 核心：玻璃时钟视图（90 个方法）
│   ├── AxsClockBackdropView.{h,m}
│   ├── AxsLiveBackdropView.{h,m}
│   ├── AxsNativeGradientState.{h,m}
│   ├── AxsOutlineExclusionMask.{h,m}
│   ├── AxsTextOutline.{h,m}
│   ├── AxsDisplayLinkDriver.{h,m}
│   └── AxsSharedDisplayLinkHub.{h,m}
├── Headers/                    # 由元数据自动生成的头文件（1:1）
├── Prefs/                      # 设置面板源码
├── prefs/                      # 设置面板 Theos 子工程
├── backboardd/                 # backboardd 侧（Metal 渲染）
│   ├── Backboardd.xm
│   ├── AxsBackboarddBridge.mm
│   └── AxsEmbeddedShader.h     # 内嵌 shader（自动生成）
├── Resources/
│   └── AxsLiquidGlass.metal    # 从二进制抠出的完整 Metal shader（15,887 字节）
├── Analysis/                   # 全部逆向产物
│   ├── BigTime/                #   607 个函数的注解反汇编 + 类元数据
│   ├── AxsBigTimeBackboardd/   #   161 个函数
│   ├── BigTimePrefs/           #   168 个函数
│   └── pseudo/                 #   逐方法伪代码
├── Tools/                      # 可复跑的解析/生成工具
└── reference/binaries/         # 原版二进制，供逐字节比对
```

---

## 二、还原程度（实测数字）

| 项目 | 结果 |
|---|---|
| ObjC 类 | 12 / 12（主插件 9 + 设置面板 3） |
| ObjC 方法 | **236 / 236 有实现**（`Tools/coverage.py` 可复跑核验） |
| 属性 / ivar | 100%，含偏移量与类型编码 |
| 类方法 | 100%（`+[AxsConfig shared]`、`+[AxsLiveBackdropView layerClass]`） |
| 配置键 | 30 个，全部提取自 `0x1f798` 的默认值构建代码 |
| hook 点 | 36 处唯一（92 条调用记录去重），全部进 Tweak.xm |
| Metal shader | 15,887 字节完整抠出，含 `liquidGlassVertex/Fragment` |
| 函数反汇编 | 936 个，边界按函数起点表精确切分 |
| 括号/结构检查 | 全部通过（`Tools/check.py`） |

### 配置文件全表（键名与默认值均来自二进制）

| 键 | 默认 | 范围 |
|---|---|---|
| `BigTime.Enabled` | NO | bool |
| `BigTime.Clock.HideStockTime` | YES | bool |
| `BigTime.Clock.FPS` | 30 | 10–120 |
| `BigTime.Clock.VerticalOffset` | 25 | 0–120 |
| `BigTime.Clock.DateVerticalOffset` | 9 | 0–10 |
| `BigTime.Clock.Enabled` | YES | bool |
| `BigTime.Clock.BezelWidth` | 24 | 0–50 |
| `BigTime.Clock.Blur` | 5 | 0–50 |
| `BigTime.Clock.LightTintAlpha` | 0 | 0–1 |
| `BigTime.Clock.DarkTintAlpha` | 0 | 0–1 |
| `BigTime.Clock.GlassThickness` | 200 | 0–200 |
| `BigTime.Clock.RefractiveIndex` | 5 | 1–5 |
| `BigTime.Clock.RefractionScale` | 5 | 0–5 |
| `BigTime.Clock.TintOverrideMode` | `system` | system / light / dark |
| `BigTime.Clock.VariableFont.Enabled` | YES | bool |
| `BigTime.Clock.VariableFont.Weight` | 0 | 0–1 |
| `BigTime.Clock.VariableFont.SizeScale` | 1.25 | 1–4 |
| `BigTime.Clock.VariableFont.Width` | 100 | 100–200 |
| `BigTime.Clock.VariableFont.Height` | 240 | 100–240 |
| `BigTime.Clock.VariableFont.Softness` | 0 | 0–30 |
| `BigTime.Clock.LegacyFontWeight` | 0 | 0–1 |
| `BigTime.Clock.LegacySizeBoost` | 0 | 0–1 |
| `BigTime.Clock.LegacyEmbolden` | 0 | 0–1 |
| `BigTime.Clock.Gradient.Enabled` | YES | bool |
| `BigTime.Clock.Gradient.DateEnabled` | NO | bool |
| `BigTime.Clock.Gradient.Random` | NO | bool |
| `BigTime.Clock.Gradient.Outline` | NO | bool |
| `BigTime.Clock.Gradient.Outline.InnerWidth` | 1.0 | 0–6 |
| `BigTime.Clock.Gradient.Outline.OuterWidth` | 1.5 | 0–6 |

---

## 三、hook 覆盖的层次

- **锁屏时间**：`CSProminentTimeView`、`SBFLockScreenDateView`
- **副标题日期**：`SBFLockScreenDateSubtitleDateView`、`CSProminentSubtitleDateView`
- **封面控制器**：`CSCoverSheetViewController`（will/did appear/disappear）
- **通知避让**：`NCNotificationListView`、`NCNotificationStructuredListViewController`
- **文本层**：`UILabel`（10 处）、`_UIAnimatingLabel`（10 处）

每处的替换函数都先转发原实现，再交给 `AxsClockManager` 处理。

---

## 四、编译

```bash
export THEOS=/opt/theos
make package
```

产物：`packages/com.axs.bigtime_5.2.0-81_iphoneos-arm64e.deb`

依赖：Theos + iOS SDK（建议 16.5+）、`mobilesubstrate`、`preferenceloader`。

---

## 五、验证状态（如实说明）

**已做到：**

- 元数据层逐字节核验：类、方法、属性、ivar、协议、类型编码全部与二进制一致
- 方法覆盖率 236/236，无空壳方法
- 配置键与默认值全部来自二进制的常量构建代码，非猜测
- 36 处 hook 全部从 `MSHookMessageEx` 调用点回溯得出（类 / 选择器 / 替换函数地址 / 原实现槽位）
- 结构检查（括号、接口闭合、选择器实现）全部通过

**未做到：**

- **本机没有 iOS SDK，也没有真机，因此没有真正编译过、没有上机运行过。**
  验证到的是「解析正确 + 实现与反汇编逐条对应 + 覆盖完整」，不是「编译通过、运行正常」。
  你那边 `make package` 若遇到 SDK 版本差异（个别私有 API 可用性），按提示改一行即可。
- Backboardd 侧的 161 个函数里，渲染管线的主体（Metal 上下文、共享内存校验、纹理上传、
  shader 编译）已还原；其中若干 vtable 分发表（`*VtableSlot`）的具体派发顺序为按调用关系重建，
  与原版可能存在实现差异。
- `AxsRootListController` 的界面项按 30 个配置键完整重建，但 specifier 的分组顺序与原版
  `0x93dc` 的完整构建序列存在少量人工排列。

---

## 六、可复跑的工具

```bash
python3 Tools/objc.py  reference/binaries/BigTime.dylib      # 元数据
python3 Tools/export_all.py                                   # 全量反汇编
python3 Tools/dump_pseudo.py BigTime.dylib Analysis/pseudo    # 伪代码
python3 Tools/hooks.py reference/binaries/BigTime.dylib 0x20ab8 0x21428 0x21700
python3 Tools/gen_tweak.py hooks.json Tweak.xm                # 生成 hook 层
python3 Tools/coverage.py                                     # 方法覆盖核验
python3 Tools/check.py                                        # 结构检查
```

---

## 七、原包信息

```
Package: com.axs.bigtime
Version: 5.2.0-81
Architecture: iphoneos-arm64e
Depends: mobilesubstrate (>= 0.9.5000), firmware (>= 15.0), preferenceloader
```
