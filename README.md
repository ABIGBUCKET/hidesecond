# HideSecond（隐藏副卡）

适用于 **iOS 27.x** 的状态栏**副卡信号隐藏**工具（iPhone 双卡 / QPE 卡贴 eSIM 空信号场景）。基于 [Facet](https://github.com/huami1314/Facet)、[Erosion](https://github.com/jailbreakdotparty/Erosion)、[GestaltX](https://github.com/huamidev/GestaltX) 二次开发，GPL-3.0 发布。

## 原理

| 层 | 来源 | 作用 |
|---|---|---|
| 沙盒逃逸 | GestaltX 的 `worse_query`（forcequitOS 原作） | App Group 容器 `Library/Caches` 换成指向 `/var/mobile/Library/SpringBoard` 的软链接，向 containermanagerd 申请沙盒扩展令牌并消费，进程内即可 POSIX 读写 SpringBoard 目录 |
| 覆盖档案 | Facet 的 `StatusBarArchive`（iOS 27 `StatusBarOverrides.archive` 格式） | 写入只含 `secondaryCellularEntry = { enabled: true }`（其余字段缺省）的二进制 plist——SpringBoard 解码后整条副卡蜂窝项不再渲染；档案中未出现的条目全部保持实时数据透传（主卡信号、Wi-Fi、电量、时钟均不受影响） |
| 注销 | NeoSpring（rooootdev，经 GestaltX） | WebKit 技术触发 SpringBoard 重启；SpringBoard 只在启动序列读取一次覆盖档案 |

原档案写入前自动备份到 `/var/mobile/Library/SpringBoard/.hidesecond/`（**原位备份，卸载 App 也不丢**），一键还原；若此前没有覆盖档案则直接删除。

## 已知边界（iOS 27 机制性限制，来自 Prognosticate-X 实机研究）

- 副卡只能「整项隐藏」或「静态自定义」，没有字段级实时透传（`STStatusBarDataCellularEntry` 是原子对象整体替换）。
- 隐藏是静态的：飞行模式时不会自动变化。
- 隐藏后控制中心 / 通话界面的副卡状态一并弱化；社区实测隐藏后**副卡电话可能无法接听**。
- `worse_query` 在 iOS 27.3 beta 2（24C5049d+）已被 Apple 修补，**不要升级到该版本以上**；升级后已写入的档案仍在，但 App 将无法再写/还原。
- 修改 MobileGestalt 之外的系统文件有白苹果/恢复模式风险，动手前请整机备份。

## 安装

1. GitHub Actions 每次 push 自动打包 IPA（Actions → Build IPA → Artifacts），或从 Releases 下载。
2. 用 **SideStore / AltStore / Feather** 侧载重签。IPA 为 ad-hoc 签名并内嵌 App Group entitlements（`group.com.nightcat.hidesecond`），重签工具会读取并注册该 App Group——**必须保留，否则逃逸无法工作**。
3. 首次打开 → 确认「系统版本 / 沙盒逃逸」均可用 → 「隐藏副卡信号」→ 「注销」。

## 构建

- 本机 macOS：`scripts/build-ipa.sh`
- 云端：推送即自动构建。

## 项目结构

```
HideSecond/
  HideSecondApp.swift / ContentView.swift   SwiftUI 界面
  SecondStore.swift                          逃逸获取、备份、写入、还原、状态探测
  StatusBarArchive.swift                     iOS 27 隐藏档案构建与解码（源自 Facet）
  BinaryPlist.swift                          二进制 plist 写入器（源自 Facet）
  worse_query.{h,m}                          沙盒逃逸 PoC（forcequitOS / GestaltX）
  GXCacheDirectory.{h,m}                     Caches 临时软链接（GestaltX）
  GXEntitlementsReader.{h,m}                 运行时 App Group 探测（GestaltX）
  NeoSpringView.swift                        注销（NeoSpring / Ketamine，经 GestaltX）
```

## 致谢与许可

- [worse_query](https://github.com/forcequitOS) — Taj C (forcequit)，沙盒逃逸 PoC
- [GestaltX](https://github.com/huamidev/GestaltX) — huamidev，逃逸集成、安全写入、NeoSpring 集成
- [Facet](https://github.com/huami1314/Facet) — huami1314，iOS 27 StatusBarOverrides.archive 格式与二进制 plist 写入器
- [Erosion](https://github.com/jailbreakdotparty/Erosion) / Erosion-CN — 原位写入与安全层思路
- [NeoSpring](https://github.com/rooootdev/neospring) — rooootdev；注销技术：neonmodder123 / skadz108 / Nouvborne (Ketamine)
- [Prognosticate-X ios27-carrier-lockscreen-research](https://github.com/Prognosticate-X/ios27-carrier-lockscreen-research) — iOS 27 覆盖档案格式的实机验证结论
- [GoldenNugget](https://github.com/GoldensHQ/GoldenNugget) — archive 路线端到端验证

本项目及其依赖均为 **GPL-3.0**。

仅供安全研究与本人设备学习使用，修改前请备份数据，风险自负。
