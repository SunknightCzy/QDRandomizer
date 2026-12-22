<div align="center">

# 🎲 QDRandomizer

**给《Queen's Domain》的随机化 Mod —— 让每一次开荒，都成为新的冒险。**

[![正式版](https://img.shields.io/badge/正式版-v1.3.14-6d28d9?style=for-the-badge)](QDRandomizer-1.3.14.zip)
[![数据版本](https://img.shields.io/badge/数据版本-12-f59e0b?style=for-the-badge)](#-说明)
[![平台](https://img.shields.io/badge/Queen's%20Domain-UE4.27-ec4899?style=for-the-badge)]()
[![运行环境](https://img.shields.io/badge/UE4SS-4.0.0%2B-16a34a?style=for-the-badge)](https://github.com/UE4SS-RE/RE-UE4SS/releases)
[![依赖](https://img.shields.io/badge/额外依赖-无需-0ea5e9?style=for-the-badge)](#-安装)

### [⬇️ 下载正式版 v1.3.14](QDRandomizer-1.3.14.zip) · [📘 完整技术说明](docs/DETAILS.md)

</div>

---

## ✨ 这个 Mod 能做什么？

| | 功能 | 简单来说 |
|---|---|---|
| 🎒 | **物品随机** | 地图拾取、宝箱、商店、敌人掉落和任务奖励不再千篇一律；同类物品之间随机替换，价格、数量、掉落概率和解锁条件等槽位规则保持原样。 |
| ⚔️ | **随机初始武器** | 新角色从 7 把 Rusted 初始武器中等概率抽取 1 把，抽中的武器从通用武器池移除。 |
| 👾 | **怪物随机** | 普通怪按区域组成大型随机池，精英、眼类、藤壶和皇家卫士各有独立池；地面、飞行、水生保持隔离。Boss 和 Boss 机制相关的守卫/增援保持原版。 |
| 💾 | **固定种子布局** | 每个新角色生成一份布局；读档、休息、传送和重启游戏都不会重新抽取，同一角色体验始终一致。 |
| 🛡️ | **旧存档友好** | Mod 启用前已存在的角色保持原版内容，不会突然被修改。 |

> 正式版专注稳定的随机化本体，**不需要 Vanilla UI Library**。

## 📦 安装

1. **备份存档**（建议）。
2. 安装 [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS/releases) **4.0.0 或更新版本**。
3. 下载 [QDRandomizer v1.3.14](QDRandomizer-1.3.14.zip)，将压缩包内的 `QDRandomizer` 文件夹解压到：
   ```text
   ...\QueensDomain\Binaries\Win64\ue4ss\Mods\QDRandomizer
   ```
4. 确认文件夹中存在 `enabled.txt`，然后重启游戏。
5. 查看 `UE4SS.log`，出现下面的日志即表示加载成功：
   ```text
   [QDRandomizer] Loaded v1.3.14 (data 12)
   ```

> [!TIP]
> 临时停用：删除或重命名 `enabled.txt` 后重启游戏即可。已生成的角色布局不会被删除，重新启用后仍会沿用。

## 🚀 快速上手

- 🆕 **随机化只对新角色生效**。请在启用 Mod 后创建新角色开始冒险。
- 🔁 想换一种体验：创建另一个新角色即可；每个角色都有自己的随机种子。
- ⚙️ 想调整开关：编辑 `QDRandomizer/config.lua`，重启游戏后生效。关闭随机化不会删除已有布局。
- 🧰 高级状态检查：`qdr status`、`qdr apply`、`qdr verify`（需要可用的游戏控制台）。

<details>
<summary>📝 <b>正式版都保留了什么？点开看简要规则</b></summary>

- **物品按类别随机**：Weapons、Daggers、Consumables、Accessories、Treasure、Keys、Food 在各自池内置换，不跨类别混搭；非料理 Keys、Coin、流程武器和投掷物商店条目等保持固定。
- **普通怪物**：按区域分档后跨地图随机，保留地面 / 飞行 / 水生隔离；`100_GR` 新手区有独立池。
- **特殊敌人**：精英、眼类、藤壶、皇家卫士各自独立随机；Boss、Boss 关联增援以及指定守卫固定。
- **稳定性**：v1.3.14 继续修复随机初始武器在营地重新出现、读取旧状态后重复或领取卡住的问题。

</details>

## 🧪 想尝鲜？

实验分支正在开发 **ESC → 随机MOD / QDRandomizer 设置页**、中英文界面、分区随机化和三档怪物模式等新功能。

👉 [前往实验分支查看并下载测试版](https://github.com/SunknightCzy/QDRandomizer/tree/experiment/esc-options-ui)

> [!WARNING]
> 测试版包含尚未进入正式版的新功能，也需要额外依赖 **[Vanilla UI Library 1.0.4](https://www.nexusmods.com/queensdomain/mods/118)**。追求稳定通关请使用正式版 v1.3.14。

## 📚 文档

- 📘 [完整技术说明](docs/DETAILS.md)：数据统计、随机池清单、各项修复、持久化机制、配置与验证记录。
- 🐛 [提交 Issue](https://github.com/SunknightCzy/QDRandomizer/issues)：遇到问题时请附上 `state/qdr.log` 与 `UE4SS.log` 的相关片段，方便定位。

---

<div align="center">

**🎲 愿你的下一把初始武器，不是同一个套路。**  
Made with ❤️ for the Queen's Domain community.

</div>
