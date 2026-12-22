<div align="center">

# 🧪 QDRandomizer · 测试版

**《Queen's Domain》随机化 Mod 的实验分支 —— 新的随机规则，新的设置界面。**

[![测试版](https://img.shields.io/badge/测试版-v1.4.0--ui--exp.5-f59e0b?style=for-the-badge)](QDRandomizer-1.4.0-ui-exp.5.zip)
[![基于正式版](https://img.shields.io/badge/基于-v1.3.14-6d28d9?style=for-the-badge)](https://github.com/SunknightCzy/QDRandomizer/tree/main)
[![数据版本](https://img.shields.io/badge/数据版本-12-0ea5e9?style=for-the-badge)](#-说明)
[![必需依赖](https://img.shields.io/badge/必需依赖-Vanilla%20UI%20Library%201.0.4-dc2626?style=for-the-badge)](#-安装测试版)

### [⬇️ 下载测试版 v1.4.0-ui-exp.5](QDRandomizer-1.4.0-ui-exp.5.zip) · [📘 完整技术说明](docs/DETAILS.md) · [🏠 正式版](https://github.com/SunknightCzy/QDRandomizer/tree/main)

</div>

---

> [!IMPORTANT]
> 🧩 **测试版的 ESC 设置页面需要额外安装依赖 Mod：[Vanilla UI Library 1.0.4](https://www.nexusmods.com/queensdomain/mods/118)**（Nexus Mods #118，作者 Geckostya）。
>
> 只安装 UE4SS 不够。缺少这个依赖时，随机本体仍能运行，但 `随机MOD / QDRandomizer` 设置页不可用，日志会给出提示。

## 🧩 依赖与下载

| 需要什么 | 版本 | 说明 |
|---|---|---|
| 🎮 Queen's Domain | Steam / UE4.27 | 游戏本体 |
| ⚙️ UE4SS | 4.0.0+（含 Lua） | 运行 Mod 的基础框架 |
| 🎨 **Vanilla UI Library** | **1.0.4** | **测试版必需依赖**；提供游戏原生风格的 ESC 设置界面。从 [Nexus Mods #118](https://www.nexusmods.com/queensdomain/mods/118) 下载 |
| 🎲 QDRandomizer 测试版 | v1.4.0-ui-exp.5 | [下载压缩包](QDRandomizer-1.4.0-ui-exp.5.zip) |

## 📥 安装测试版

1. **备份存档**，并确认已安装 **UE4SS 4.0.0+**。
2. 安装 **[Vanilla UI Library 1.0.4](https://www.nexusmods.com/queensdomain/mods/118)**：
   - **Vortex**：安装并启用主文件，然后执行 **Deploy Mods**；或
   - **手动**：把压缩包里的 `VanillaUILibrary` 文件夹解压到：
     ```text
     ...\QueensDomain\Binaries\Win64\ue4ss\Mods\VanillaUILibrary
     ```
   - 确认 `VanillaUILibrary` 内的 `enabled.txt` 存在，然后重启游戏。
3. 下载 [QDRandomizer 测试版](QDRandomizer-1.4.0-ui-exp.5.zip)，将压缩包内的 `QDRandomizer` 文件夹解压到：
   ```text
   ...\QueensDomain\Binaries\Win64\ue4ss\Mods\QDRandomizer
   ```
4. 确认 `QDRandomizer\enabled.txt` 存在，然后重启游戏。
5. 检查日志中出现以下内容：
   ```text
   [VanillaUILibrary] API 1 ready (release 1.0.4)
   [QDRandomizer] Loaded v1.4.0-ui-exp.5 (data 12)
   ```

<details>
<summary>🩺 <b>没看到设置页？检查这几项</b></summary>

- 游戏内打开 **Options / 选项**，列表末尾应出现 `随机MOD`（简体中文）或 `QDRandomizer`（其他语言）。
- 确认安装的不是旧版依赖：日志应显示 `release 1.0.4`。
- 确认 `VanillaUILibrary\enabled.txt` 与 `QDRandomizer\enabled.txt` 都存在。
- 缺少 UI 库时不会破坏存档或随机本体；补装后重启即可。

</details>

## 🆕 测试版新增了什么？

### 🖥️ 原生风格 ESC 设置页

- 入口：**Options / 选项 → 随机MOD / QDRandomizer**。
- 三列紧凑布局：**玩法**、**分区随机化**、**高级**；不再是一长串铺满屏幕的大按钮。
- 中英文自动跟随游戏语言：简体中文显示 `随机MOD` 和中文设置页；其他语言显示 `QDRandomizer` 和英文设置页。
- 在原生语言菜单切换语言后，Mod 入口名称立即跟随更新，无需重启。
- 修复入口 `随机MOD` 偶尔要鼠标移入才显示文字的问题。

### 🗺️ 分区随机化（精英 / 眼类各一个开关）

| 选项 | 默认 | 开启后 |
|---|---|---|
| 精英怪分区随机化 | 关 | 精英怪不再挤在一个跨地图大池里，而是像普通怪一样按 `100_GR` starter 与 1 / 2 / 3 难度分区随机。 |
| 眼类分区随机化 | 关 | 眼类同样拆成 starter 与 1 / 2 / 3 分区。 |

- 关闭时保持原来的单一随机池。
- 开启后仍然不会把飞行、水生、地面混在一起，也不会把眼类和其他怪物混在一起。
- 两个选项只在 **怪物模式 1（替换）** 下生效；切换到全随机时整列选项会自动隐藏，切回模式 1 自动恢复。

### 🎚️ 高级：三档怪物模式

| 档位 | 效果 |
|---|---|
| **1 · 替换** | 原来的池内替换：同一随机池保留原有怪物数量，只在池内互换。可配合上面的分区随机化使用。 |
| **2 · 全随机** | 每个可随机槽位在自己的隔离类别内独立抽取，可以重复，不再只是互换；见下方规则。 |
| **3 · 全随机** | 暂与档位 2 相同；预留给之后的更高难度规则。 |

**档位 2 / 3 的“全随机”边界：**

- ✅ 普通与精英在相同移动类型内合并候选：地面 **117 种**、飞行 **13 种**、水生 **6 种**。
- ✅ 眼类仅从 7 种眼类中抽，藤壶仅从 2 种藤壶中抽，彼此不混合。
- ❌ 皇家奥贝瓦卫士 3 个槽位不参与全随机，保持原版。
- ❌ Boss 本体、Boss 绑定守卫 / 增援和测试数据都不参与。
- 🎲 每个槽位独立有放回抽取，所以同一个怪物可以出现多次。
- 🔒 切入 / 切出全随机只重建敌人目标；物品目标、发放列表和初始武器保持不变。

### ⚙️ 其余设置

- **随机化物品 / 随机化怪物**：运行开关；关闭不会删除已经生成的随机布局。
- **诊断日志（高级）**：向 `state/qdr.log` 输出更详细的替换日志。

> [!NOTE]
> 设置会写入 `config.lua`，**重启游戏后生效**。已有角色更改模式时会用原种子重建敌人目标，物品随机结果保持不变。

## 🎁 测试版包含的正式版内容

测试版基于正式版 **v1.3.14**，因此同样包含：

- 🎒 分类物品随机：地图拾取、宝箱、商店、掉落和任务奖励。
- ⚔️ 7 把 Rusted 初始武器随机，以及重复出现 / 领取卡住相关修复。
- 👾 正式版的普通怪跨区域随机、精英/眼类/藤壶/皇家卫士独立池与 Boss 保护。
- 💾 固定种子布局与旧角色保护。

## 📚 更多

- 📘 [完整技术说明](docs/DETAILS.md)：池大小、区域归类、迁移规则、验证记录、配置字段等。
- 🐛 [反馈测试版问题](https://github.com/SunknightCzy/QDRandomizer/issues)：请注明测试版版本，并附上 `state/qdr.log` 与 `UE4SS.log` 的相关片段。
- 🏠 [返回正式版分支](https://github.com/SunknightCzy/QDRandomizer/tree/main)：只需要稳定体验时请使用 v1.3.14；正式版不需要 Vanilla UI Library。

---

<div align="center">

**🧪 实验有风险，开荒请备份。祝你在全随机模式下抽到最离谱的阵容！🎲**

</div>
