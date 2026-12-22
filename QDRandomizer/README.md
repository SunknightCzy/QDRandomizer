# QDRandomizer — Queen's Domain 随机 Mod

版本：1.4.0-ui-exp.5（ESC 选项菜单实验分支）  
数据版本：12  
运行环境：Queen's Domain（Steam / UE4.27）+ UE4SS 4.0.0 或更新版本。

## 安装

1.  backup 存档（建议，尽管本 Mod 对旧角色只做“不加标记、不改内容”的处理）。
2.  将整个 `QDRandomizer` 文件夹放到：
    `...\QueensDomain\Binaries\Win64\ue4ss\Mods\QDRandomizer`
3.  保留文件夹内的 `enabled.txt`。
4.  重启游戏。UE4SS 日志中应出现：
    `[QDRandomizer] Loaded v1.4.0-ui-exp.5 (data 12)`。

如果需要临时关闭：删除或重命名 `enabled.txt` 后重启游戏。已生成的角色布局不会因此被删除；重新启用后仍使用原布局。

### ESC 选项菜单依赖（实验分支）

本实验分支的 `随机MOD` / `QDRandomizer` 选项页面依赖 **Vanilla UI Library 1.0.4**（Nexus Mods #118）。请将它的 `VanillaUILibrary` 文件夹解压到同一个 `ue4ss/Mods/` 目录，并保留其中的 `enabled.txt`。启动日志应同时出现 `[VanillaUILibrary] API 1 ready (release 1.0.4)` 和 `Loaded v1.4.0-ui-exp.5 (data 12)`。

如果未安装或未启用 Vanilla UI Library，随机 Mod 本体仍可正常加载，只会在日志中提示 ESC 选项不可用。打开 ESC → 选项，左侧列表会有 `随机MOD`（英文客户端为 `QDRandomizer`）；页面中的布尔选项写入 `config.lua`，**重启游戏后生效**。关闭/开启随机化仍只切换运行开关；更改两个敌人分池选项时，下一次读档/新建角色会按该角色原种子仅重建敌人目标，物品目标、发放列表和 starter 不变。

选项界面跟随游戏真实语言：简体中文下 Mod 名为 **随机MOD**（根选项 `随机MOD`、标题 `随机MOD 设置`、全部选项/状态/提示中文）；其他语言界面使用英文 `QDRandomizer` / `QDRandomizer Settings` / 全部英文。运行时优先读取 `FS_GameInstance_C.ActiveSystemSave.LanguageCode`（FString 经 `ToString()` 转字符串）；该对象是原生语言选择器即时更新的权威值，不再依赖可能滞后的 `GameUserSettings.ini` Culture。打开 OptionsMenu 时检测，并用其原生 Tick 节流轮询当前语言：在原生界面切换语言后根选项标题立即跟随；关闭并重新打开/或直接进入本 Mod 页面时，所有新显示文字均为当前语言，无需重启游戏。启动早期 ActiveSystemSave 尚未加载时才回退到引擎 API/配置文件。

当前选项以三列排布。玩法列：`随机化物品`（开）、`随机化怪物`（开）。分区随机化列：`精英怪分区随机化`（关）、`眼类分区随机化`（关）；仅在怪物模式1显示并生效。开启后按与普通怪相同的四个分区（`100_GR` starter 与1/2/3档）随机，保留地面/飞行/水生隔离与类别隔离；眼类四分区22/19/25/5，精英地面3/9/14/7，精英飞行 BigBat 属第2档单成员、水生 Fisher 属第1档单成员；只有精英槽的 `120_GR_goldenroom` 归 starter、`310_LIB_exterior` 归第3档。高级列：`怪物模式`三档（默认 `1 · 替换`；`2 · 全随机` 与 `3 · 全随机` 当前等价）与 `诊断日志（高级）`（关）。怪物模式2/3为有放回独立抽取：对现有除皇家卫士外的1653个可随机槽位，每个槽位从自己的隔离类别中去重的148−3=145种非Boss、非皇家卫士物种内均匀抽取（允许槽位间重复）：地面普通+精英共用117种（1271槽）、飞行普通+精英共用13种（174槽）、水生普通+精英共用6种（113槽）、眼类仅7种（71槽）、藤壶仅2种（24槽）。眼类、藤壶、飞行、水生不与普通地面或彼此混合；皇家卫士3槽排除并保持原版。Boss本体、Boss机制绑定守卫/增援、测试或非生成EnemyData不在任何候选池内。模式1保持原池内置换；模式2/3忽略并保存两个分区开关，同时选项页把整个“分区随机化”列及提示折叠隐藏，切回档位1会立即恢复显示。布局保存 `monsterRandomMode`；dataVersion仍为12；旧布局缺字段按1处理。配置变化时用原种子重建敌人目标并保留全部物品 targets/grants/starter。

## 已实现范围（推荐口径）

### 1. 哪些物品参与随机

除 Food 料理池外，物品随机以**游戏自身的 `ItemCategory`** 为边界，所有来源进入同一个类别池，**类别之间不混合**。6 个带 `ItemTags.Food` 的料理在游戏数据中仍属 Keys，但随机器把它们单独组成 **Food 池**，只在这 6 个料理之间置换，不与其它 Keys 或 Consumables 混合。下表的 `Keys（非料理）` 与 `Food` 是内部池的拆分。替换时以槽位/物品条目为单位做全局置换；价格、库存、掉落概率、数量、任务进度条件、解锁条件等**槽位属性保持不变**。

| 类型 | 物品定义 | 地图拾取（直接+宝箱） | 商店库存 | 敌人掉落 | 任务奖励 | 合计源槽位 |
|---|---:|---:|---:|---:|---:|---:|
| Weapons（武器，含近战与枪械） | 106 | 45（20+25） | 21 | 1 | 2 | 69 |
| Daggers（投掷武器） | 25 | 45（12+33） | 18 | 0 | 1 | 64 |
| Consumables | 30 | 677（633+44） | 19 | 188 | 1 | 885 |
| Accessories | 41 | 17（2+15） | 7 | 0 | 7 | 31 |
| Treasure | 67 | 475（427+48） | 0 | 74 | 2 | 551 |
| Keys（非料理） | 95 | 192（181+11） | 9 | 1 | 15 | 217 |
| Food（料理内部池） | 6 | 104（104+0） | 0 | 0 | 9 | 113 |
| **合计** | **370** | **1555** | **74** | **264** | **37** | **1930** |

固定规则：

- **非料理 Keys 固定**（217 个槽位；Keys 类别共 330 个槽位，其中 113 个 Food 槽位单独随机）。Keys 类别包含实际钥匙、升级宝石、书籍、纪念品、透镜、商店解锁道具等。
- **Food 料理池随机**（113 个槽位：地图直接拾取/基座 104 + 任务奖励 9）。6 个物品是 `Roasted Poultry`（`upgrade_health`）、`Steamed Clams`（`upgrade_energyrate`）、`Grilled Fish`（`upgrade_attackspeed`）、`Baked Lobster`（`upgrade_ultracharge`）、`Broiled Meat`（`upgrade_damage`）、`Supreme Pizza`（`upgrade_healing`）。只在池内置换，不与其他 Keys 交换。
- **Coin（Ancient Coin）固定**，视为货币而不是 Treasure 收集品；共 493 个槽位（地图 428、敌人掉落 64、任务奖励 1）。
- **流程武器固定**：飞剑系列（Holy Sword Endu / Soul Bound Endu / True Holy Sword Akunra）与 Azure Torch（苍焰火炬）。
- **投掷物商店条目固定**：Daggers 类别的 18 个商店库存条目全部保持原版、不参与置换，以保留“获得投掷物后该投掷物上架”的关系、原解锁条件以及原库存上限。
- **`FlyingSwordPedestal` 整包固定**（Holy Sword Endu + Wind Gem）。
- **`Knifebelt_Pickup` 部分随机**：只随机其中的投掷匕首条目并保留数量 ×3；Dagger Belt 由 Keys 规则固定保留。
- **额外能力保护固定**：只保留带 `RuneVisionCharm` 标签的 Mask of Second Sight。Fossilized Anemone 原先因 `ItemTags.PitImmunity` 被当成流程能力道具固定；它只是防危险水域/坑伤害的保险饰品，并非通关必需，v1.3.7 已解除固定，回到 Accessory 随机池。
- 最终**随机布局位置共 1,198 个**（普通物品槽位 1,197 + 初始武器槽 1）；固定的源槽位共 732 个（非料理 Keys 217 + Coin 493 + 流程武器 3 + 额外能力饰品 1 + 投掷物商店条目 18）。

**商店投掷物例外（主商店 `Shop`）：**

- `Ring of Wind`（`trw_wind`，原始库存上限 1）← 获得 `Puwema's Wind Dancer`（`wep_puwema_rapier`，武器）时解锁。
- `Solid Stone Block`（`trw_shop_stone_block`，原始库存上限 8）← 获得 `Wodaso's Power Cube`（`trw_super_block`，投掷物）时解锁。

其余 16 个商店投掷物都由获得同名投掷物解锁。另有 7 种 Dagger 定义没有商店库存条目（Mystical Nut of the White Tree、Ring of Fire、Spiked Ball、Strange Stone Block、Wodaso's Power Cube、Mr Quackers、Vineshroom）；原版也不会因为它们进入商店出售。

固定源槽位：
- 地图像素/宝箱中排除 49 个只消耗钥匙而不产生物品的插槽（钥匙插座、献祭点、书/纪念品台座等）。
- 宝箱的 176 个物品条目已经包含在地图 1,555 条内，独占显示只是“直接拾取 vs 宝箱”。
- 商店的 93 个 `ShopTreasureActor` 是卖出宝物的展示，不是商店进货槽，不参与随机。

### 2. 初始武器

初始武器池为 **7 把 Rusted 武器**：

`Rusted Short Sword`、`Rusted Spear`、`Rusted Greatsword`、`Rusted Greataxe`、`Rusted Great Morning Star`、`Rusted Leaf Blade`、`Rusted Longhammer`。

- 每名新角色从 7 把里抽 1 把作为初始武器，**等概率**。
- 抽中的那把从通用武器池中移除；其余 6 把作为普通武器令牌留在通用武器池。
- 初始短剑原版来源 `Knight_RustySwordPickup_C` 的奖励与外观会被替换为抽中的武器。
- **v1.3.11 修复初始武器重复出现**：原版 `Knight_RustySwordPickup_C` 只在自己背包已有原版 `RustySword_Item` 或进化版 `RustedSwordEvolved_Item` 时自毁；Mod 把奖励换成其他初始武器后，原版检查一直失败，回营地重新加载地图时会再触发一次拾取（例如拿到锈蚀长柄锤后打完第一个 Boss 回营地，地上又出现一把）。现在也会查询背包是否已有抽中的初始武器或其 `_evo` 进化形态；已有则移除重生的重复拾取物，首次领取不受影响。只改 `main.lua`，数据版本仍为 12，旧角色与旧布局无需迁移。
- **v1.3.12 修复领取时卡死**：v1.3.11 把“已拥有就销毁 Actor”同时挂在了 `Pickup` 回调上；真正的领取流程完成后该回调会看到背包已有武器，从而在动画仍锁定玩家输入时销毁拾取 Actor，导致无法行动。v1.3.12 只在 `ReceiveBeginPlay`（重新进营地生成重复拾取物、尚未进入领取动画时）做重复检查并移除；`Pickup` 钩子恢复为只重映射、不销毁 Actor。
- **v1.3.13 修复领取后再次出现的初始武器模型**：领取成功后游戏还会调用 `Pickup` / `HideToWaitForActivation` / 状态刷新等后置回调；这些回调原先仍会把随机初始武器的配置、位置、网格和材质重新写回已经领取的 `Knight_RustySwordPickup_C`，导致营地重置时原地又显示一把。现在抽中的初始武器已拥有时，这些领取后的回调直接跳过重映射，让原版隐藏/停用流程正常完成；只在 `ReceiveBeginPlay` 和领取前的重扫中应用映射。
- **v1.3.14 补齐 `QuestStateInterface` 钩子**：`Knight_RustySwordPickup_C` 还实现了 `SetQuestStateActive` / `SetQuestStateInactive`，进度/营地恢复会直接调用它们，不经过 `ReceiveBeginPlay`，也不会重新扫到拾取物。因此 v1.3.13 的日志里领取后没有任何 `Starter pickup` 重映射或重复 Actor 清理记录，但武器模型仍会再次显示。v1.3.14 为这两个函数注册后置钩子：已拥有随机初始武器时，在原版回调之后再次隐藏 Actor 并关闭碰撞；不销毁 Actor，避免影响领取动画。
- Shop 版锈蚀武器变体、进化形态（如 Soul Bound Endu、Jigeki's Serpent Thrust）是不同物品定义，不纳入初始池。

### 3. 敌人随机

- **v1.3.0 起不再按单张地图限制普通怪池。** 按之前的 1～26 综合强度排名把地图分成三档，每档的地面怪、飞行怪和水生怪分别合成跨地图大池：
  - 第一池（1～9）：`610_Castle_Ext`、`700_SZ_GR`、`790_SG`、`780_SZ_Depths`、`760_Dekanima`、`710_SZ_AQ`、`760_SZ_AUT`、`600_Castle`、`740_SZ_Prison`；
  - 第二池（10～18）：`750_SZ_MAUS2`、`770_SZ_Swamp`、`775_JigekiTemple`、`500_AUT`、`510_AUT_droptunnel`、`720_SZ_LIB`、`130_GR_outerisles`、`400_MAUS_entrance`、`450_MAUS_darkmaze`；
  - 第三池（19～26）：`420_MAUS_mid`、`320_LIB_basement`、`200_AQ`、`300_LIB`、`125_GR_CubeHall`、`210_AQ_underground`、`110_GR_dungeon`。
- **新手图独立池（v1.3.9 起）**：第一张新手图 `100_GR` 的 116 个普通怪槽位从第三档移出，单独组成自己的随机池（地面 82、飞行 18、水生 16），只在 `100_GR` 原地图池内置换，仍保留地面/飞行/水生隔离，避免出生区域刷到后期地图强怪。
- 三个名次组各自内部跨地图随机，组与组不混；并且始终保留**地面 / 飞行 / 水生**隔离：地面槽只从同组地面怪取目标，飞行槽只从同组飞行怪取目标，水生槽只从同组水生怪取目标。鱼人（Fishmaner 等）、FishWifeEvil 是地面，`FlyingManta` 是飞行。
- 普通怪共有 **1,523 个**可随机槽位（地面 1,238、飞行 173、水生 112）。其中包含 36 个 Potion Lizer（星蜥类，7 个变体，17 张地图）普通地面槽；`140_GR_ShopIsleOnly` 归入第三池。v1.3.2 起，所有非 Boss 眼类（Looker 家族，含两种凝视者和两种森林之眼）移出普通三档池；v1.3.3 起两种藤壶也从普通池移到藤壶专属池；v1.3.10 起下文的 8 个 Boss 关联增援点固定在普通池之外。每个池保留原版 EnemyData 的多重集，组内总数量守恒，单张地图的怪物种类和数量不再固定。
- **唯一精英池**：全地图共一个池，按最终确认名单收 **35 个槽位 / 34 种**（原先 36 槽/35 类中把 `Looker_Rotted_Data` 移入眼类池）；移动类型仍隔离（地面 33、飞行 1、水生 1）。“巨型腐烂蝙蝠”（飞行）和“幽灵腔棘鱼”（水生）各自是所属移动精英池的唯一成员；其余 33 个地面精英互相置换。
- **眼类普通池**：跨全地图的独立普通池，共 **71 槽 / 7 个 EnemyData**：`Looker_Default_Data`（森林之眼普通型 17）、`Looker_Trap_Data`（森林之眼陷阱/伪装型 7）、`Looker_Sticky_Data`（墓地之眼 8）、`Looker_Autumn_Default_Data`（猩红凝视者 18）、`Looker_Dekanima_Data`（白银之眼 12）、`Looker_SZ_Data`（神秘凝视者 8）、`Looker_Rotted_Data`（腐烂之眼 1，原精英）。全部是地面怪；`Necronomicon_Eye_Data`（死灵巴罗尔之眼，Boss）不纳入。
- **藤壶专属池**：跨全地图的独立普通池，共 **24 槽 / 2 个 EnemyData**：`Barnacle_Default_Data`（藤壶怪 18 槽，原 `200_AQ` 5 + `210_AQ_underground` 13）和 `Barnacle_Disease_Data`（幽冥藤壶怪 6 槽，原 `750_SZ_MAUS2`）。两种都是地面怪，池内互相置换，不再出现在三档普通池、精英池或眼类池。
- **皇家奥贝瓦卫士专用池**：耶波 `Cocker_Boss_00`、厄达 `Fishmaner_Boss_00_Data`、瓦米 `Ribber_Boss_00` 共 3 个槽位，全部位于 `210_AQ_underground` 瀑布房（`EnemySpawner2`、`FishManerSpawner17`、`EnemySpawner`）。这三个槽位之间做一一置换，每场仍各出现一只；它们不进入精英池或普通池。
- **BOSS/守卫与 Boss 关联增援固定**。构建器排除 35 个槽位：27 个 Boss 标志槽、`巨型海奴`（攻略视为 Boss）、仪式之血潜伏者/牛足兽（正式 Boss 战双体）、不参与随机的 `乌吉的复生尸` 1 槽和 `活石半鱼人` 4 槽；此外 `Guardian_Fishman_Data` 的 **全部 12 个槽位**固定（`200_AQ` ×6、`775_JigekiTemple` ×6），不再参与任何池。`fixedBossAddSpawners` 另有 **8 个**：古代断帚者的 `500_AUT` `LargeRobotAddSpawner1/2/3`（古代神盾之翼），以及血天使姐妹团的 `780_SZ_Depths` 四名血天使骑士刷怪器（`JosamiKnight_Axe_Des_Spawner`、`JosamiKnight_Gun_Des_Spawner`、`JosamiKnight_mace_Des_Spawner`、`JosamiKnight_Spear_Des_Spawner`）和 `Des_FlyingManta_Blood_Spawner`（仪式之血彩鳐）。这些槽位由 Boss 控制器激活并登记，不参与普通、精英、眼类、藤壶或皇家池，保持原版怪物类与死亡结算。
- 精英池范围按数据版本 7 的最终确认名单：原先内部名带 Miniboss 但确认为 Boss 的（钻探机X型、断帚者专业版、奥贝达公爵、乌巴尔女公爵、骷髅刽子手、仪式之血潜伏者、仪式之血牛足兽）不进池；`乌吉的复生尸`、`活石半鱼人`也不进池；`巨型海奴`按 Boss 处理；`堕落的焦黑血肉`留在普通池。原先被排除的非 Boss 精英中最终进池 28 类/28 槽，加上原先普通池移入的 7 类/8 槽，共 35 类/36 槽。
- 已使用**地图实例上的 EnemyData 覆盖**；脚本按 `data/map_actors3.tsv` 逐实例解析。除原始 1,610 个常规可随机槽位外，最终额外纳入 28 个原先被排除的精英槽、2 个通用 `EnemySpawner_C` 皇家卫士槽（耶波、瓦米）和 36 个 Potion Lizer 子怪槽；12 个 `Guardian_Fishman_Data` 槽从可随机目标中移除并保持原版，v1.3.10 再移除 8 个 Boss 关联增援点。
- 地图中固定的非刷怪器动物/环境生物（Rat、Lizard、Crab、Crow 等）仍不随机。

### 4. 各来源的修改方式

- **地图直接拾取与宝箱内拾取**：在 `ItemPickup_Base` 的 `ReceiveBeginPlay`、`Activate`、`SetState`、`RefreshFullState`、`RestoreGrantedItemsFromSave`、`Restore State From Save Data`、`HideToWaitForActivation`、`Interact`、`Pickup` 返回后重新应用槽位映射。其中 v1.2.1 新增的 `Interact`/`Pickup` 钩子是在实际拾取入口再次写入目标（UE4SS 的 Blueprint 钩子是 post-hook，不能像直接修改蓝图那样在原 `Pickup` 之前插入）。将拾取 Actor 的 `ItemsToGrant` 替换为目标物品（Knifebelt 保留 ×3 数量与 Dagger Belt），并把 `PickupConfigOverride` 同步为替换物品；v1.2.6 加载并设置目标拾取类继承链上的真实 `StaticMesh` 资源与 `OverrideMaterials` 材质资源（当时也设置完整 rest transform；后续 transform 规则见下面 v1.3.0 条）。
- **子类 override 覆盖**：UE4SS 只钩到定义函数的类；子类 override 后基类钩子不会触发。v1.2.1 为可随机拾取类的 override 补齐钩子：`TreasurePickup_Base`（`ReceiveBeginPlay`/`Activate`/`HideToWaitForActivation`/`Interact`/`Pickup`，涉及 49 个可随机地图槽位）、`Food_Pickup_Base` 与 `Food_Pedestal_Base`（`Restore State From Save Data`、`Interact`、`Pickup`，基座另有 `HideToWaitForActivation`）、`GoldCrab_Pickup`（`HideToWaitForActivation`/`Interact`/`Pickup`）以及初始短剑 `Knight_RustySwordPickup`（`ReceiveBeginPlay`、`Pickup`）。Food 基座交互时会读取自身 `ItemsToGrant` 来决定生成的料理拾取物，所以料理基座的实际发放也会随目标改变。
- **运行时 Actor 名后缀**：放好的 Actor 在运行时可能带实例后缀，例如地图数据是 `WoodClub_Pickup`、`PandoraBlade_Pickup`、`Knifebelt_Pickup`，实际 Actor 是 `WoodClub_Pickup_4`、`PandoraBlade_Pickup_2`、`Knifebelt_Pickup_2`。v1.2.2 先按完整名字查槽位；查不到时去掉末尾的 `_<数字>` 再查一次。修复了宝箱武器、石头里的潘多拉之刃、初始地图的 Knifebelt、料理基座和多种宝箱/拾取物未套用布局的问题。数据中不存在“带 `_数字` 的名字与去掉后缀的名字同时都是槽位”的冲突，精确匹配优先。
- **视觉同步（v1.2.6 修正 / v1.2.7 姿态保持）**：`IsValid()` 对 CDO 上的 `PickupGraphics` 组件模板返回 false，v1.2.1 及之前因此跳过视觉同步；v1.2.2 直接写 struct userdata 崩溃。v1.2.3→v1.2.5 仍从 CDO 组件模板读取 `StaticMesh` 属性再传给 `SetStaticMesh`：UE4SS 的 pcall 不报错，但这个模板属性代理并不是可用的网格资产，`SetStaticMesh` 返回 false 并把 `PickupGraphics.StaticMesh` 清成 `None`，所以替换后的模型始终消失。v1.2.6 在构建数据时解析目标 pickup 类/父类组件模板中的真实资源路径：`StaticMesh` 与 `OverrideMaterials`（例如 `/Game/Items/Consumables/Panacea/Panacea_00.Panacea_00`、`.../Herb/HealingHerbs_02_MI.HealingHerbs_02_MI`）；运行时用 `loadObject` 加载真实网格后 `SetStaticMesh`，并通过 `SetMaterial` 应用目标的材质覆盖、清除源物品的旧覆盖。202 个目标有常规 `PickupGraphics` 网格路径；Occult Knife、Bipoum the Raging、Rabios the Witness 三个使用自定义视觉组件的目标没有常规 StaticMesh 路径，会保留源模型作为 fallback。材质资源若加载失败会在日志中给出 WARNING。
- **v1.3.8 拾取物 Transform 校验/回滚与地图加载重扫**：拾取物 Transform 写入前用 `Scripts/qdr_visual.lua` 保存 B 根组件缩放及 `PickupGraphics` 的 location/rotation/scale 快照；根缩放归一、子组件位置/旋转和最终世界缩放写入后读回校验（向量容差 0.002、缩放 0.01、角度按 360° 绕回后 0.05°）。发现数值不一致时恢复原快照和源 StaticMesh 并记录 warning；读回 API 不可用的旧 UE4SS 环境仅视为未验证，不误回滚。地图加载/ClientRestart 后除立即扫描外，还会在游戏线程延迟 500ms、1500ms、4000ms 再扫 3 次，仅处理当前本地玩家世界的 Actor，跳过其他世界/预加载关卡，并用 token 取消旧地图的定时扫描。
- **v1.3.6 拾取物 Transform（B 根缩放归一实验）**：地图/木箱随机拾取物先把 B 的 Actor 根组件 `DefaultSceneRoot.RelativeScale3D` 强制设为 `(1,1,1)`（失败再用 `SetActorScale3D(1,1,1)`）；然后以 B 根组件位置/旋转为摆放锚点，目标 A 使用自己的 `PickupGraphics` rest location/rotation/scale。根缩放归一后子组件缩放就是 `A.visual.scale`；A 无缩放数据取 `(1,1,1)`。不再需要读取 B 根实际缩放做除法；地图/木箱旋转不额外加任何偏移，starter 不归一其根缩放并使用目标完整 rest pose。
- **v1.2.8 投掷物统一池（取代 v1.2.7 的临时特殊规则）**：所有非商店投掷物来源进入同一个 Dagger 随机池：地图直接拾取、宝箱奖励（已包含在地图 Actor 中）、任务奖励（如 Epha Dagger）、敌人掉落（数据中 Dagger 掉落为 0）等；18 个 Dagger 商店库存仍保持原版。生成布局时每个来源槽位按 `quantity` 贡献等量 token：45 个普通地图槽各 1，Knifebelt 贡献原版的 3 个 Throwing Dagger token（不是 1 个），任务槽 1 个，总池 48 单位；洗牌后每个槽位按自己的 quantity 顺序取 token。Knifebelt 的 3 个发放位置可得到任意三个池内投掷物（可重复），所有投掷物的最终获取单位数与原版完全一致：Throwing Dagger 6、Strange Stone Block 1、Epha Dagger 1、Spiked Ball 5 等；Dagger Belt 仍固定 ×1。布局新增 `grants[slotId]` 记录多件发放表（仅 quantity>1 的槽位），`targets[slotId]` 为首个 target 兼主视觉/兼容字段。旧的 v4 布局加载时只重新随机 Dagger 目标并写入 grants；新角色直接使用 v5。
- **目标 pickup 类元数据**：修正 5 个物品的 `pickupClass` 误指向视觉类或错误拾取类的问题：Pandora Blade、Wave Gun、Epha Sword、Daji the Grasping、Epha Dagger 改用实际发放该物品的拾取 Actor 类（`PandoraBlade_Pickup_C`、`Shotgun_Pickup_C`、`MagicIceSword_Pickup_C`、`OtherWorldSpear_Pickup_C`、`Ice_Dagger_Pickup_C`）。
- **商店**：修改 `ShopConfigData.Stock` 中对应库存条目的 `DisplayItem` 与 `ItemsToGrant`；保持库存键、价格、BaseStock、无限库存标记、解锁条件不变。购买时游戏直接从修改后的 `ItemsToGrant` 发放。Daggers 类别的 18 个库存条目不做任何修改，保留原版动态解锁和库存上限。
- **敌人掉落**：修改每个 `EnemyData.Drop` 的 Item / Item2 软引用（字段名保留游戏实际带 GUID 后缀的 FName）；Chance、CoinCount 等保持不变。
- **任务奖励**：非 Key（且非 Food）的奖励仍通过 `GameplayStatics.BeginDeferredActorSpawnFromClass` 将原拾取类替换为目标物品的拾取类。Food 奖励则按索引直接修改 NPC 的 `RewardList[Index].ItemPickup`：加载角色、打开地图和 NPC `ReceiveBeginPlay` 返回时都会将 Chef、Fishwife 实例/类默认的料理奖励字段改为目标 Food 的拾取类。这样可区分 Chef 原本共用 `Pizza_Upgrade_Pickup_C` 的 6 个料理奖励。`RewardList` 的 AmountNeeded、索引顺序和其他非料理奖励条目保持不变。
- **怪物**：在 `GameplayStatics.BeginDeferredActorSpawnFromClass` 被调用时（刷怪器实际生成敌人的路径），把刷怪器的 `EnemyData` 换成目标 EnemyData，并把传入的 ActorClass 换成目标 EnemyData 的 `EnemyBP`。`SetChildActorClass` 只用于编辑器构造期的预览，不是实际刷怪路径。

### 5. 持久化与旧角色

- 新角色第一次创建时，把随机种子写入该存档的 `NamedSaveData`：
  - `QDRandomizerSeed`（32 位正整数）
  - `QDRandomizerDataVersion`
- 同时把完整布局写入 `state/char_<seed>.lua`。
  - 布局包含 1,197 个普通物品槽位、单独的 `starterItem`、以及 **1,656 个**可随机刷怪槽位目标：普通怪 1,523、精英 35、眼类 71、藤壶 24、皇家卫士 3。12 个固定的 `Guardian_Fishman_Data` 槽位（`200_AQ` ×6、`775_JigekiTemple` ×6）和 8 个固定的 Boss 关联增援槽位不在布局中，按原版生成。
  - 如果布局文件丢失但数据版本一致，会由种子确定性重建，不会重新随机。
- 休息、传送、读档、重启都不重新抽取布局。
- **旧角色**：没有上述种子标记，保持原版内容。旧角色加载时不会补写随机标记。
- 启用 Mod 后新建的角色才有随机布局；在 Mod 关闭时建立的角色没有标记，之后启用也是旧角色。
- 该判定依赖游戏在“新游戏/载入槽位”时调用 `ForceLoadNewSlot` 以及 `InitSave` / `SetActiveSave` 的时机；标题界面启动时创建的空白存档对象在没有进入正式新游戏前不会写入随机标记。
- **数据版本 12 / v1.3.10 兼容性**：继续保留 `100_GR` 的 starter 池，并把古代断帚者与血天使姐妹团的 8 个 Boss 关联增援点移出随机池；普通怪由 1,531 降至 1,523，其他池、物品槽位和物品目标不变。旧布局迁移：dataVersion<3 补 113 Food；<5 重建 Dagger 分配并写 `grants`；<10 补齐新增的 Item 槽位；**<12 重建全部敌人目标**（同时包含 starter 池和本次 Boss 增援修复），保留全部物品 targets、grants 与 starter。新角色直接按数据版本 12 生成。极旧 v1 布局仍含已淘汰物品槽位，保持旧版本，不重新生成。

## 配置

编辑 Mod 根目录 `config.lua`（重启游戏后生效）：

```lua
return {
    RandomizeItems = true,      -- 运行期开关；不改变已保存的布局
    RandomizeMonsters = true,
    DebugLogging = false,       -- true 时在 state/qdr.log 输出逐项替换日志
    WriteLayoutFiles = true,    -- 在 state/ 保存完整布局
    ConsoleCommands = true,     -- 注册 qdr 控制台命令
}
```

说明：
- `RandomizeItems` / `RandomizeMonsters` 关闭不会删除角色布局；重新打开后恢复同一布局。
- 关闭 `RandomizeItems` 时，地图拾取、商店、掉落、任务奖励的修改都不会应用；回到原版引用。
- 关闭 `RandomizeMonsters` 时，刷怪器种类不替换。

## 控制台命令

在游戏控制台（需启用的 ConsoleCommandsMod）输入：

- `qdr status` — 当前角色是 legacy 还是带种子，种子值、初始武器、布局条目数。
- `qdr apply` — 重新应用当前角色的物品/掉落/商店状态并重扫地图拾取物。
- `qdr verify` — 用当前数据表校验已加载的布局。

`state/qdr.log` 记录加载、钩子安装、生成新布局、应用计划与错误信息。

## 验证记录与已知限制

已经完成的离线/游戏内 API 级验证：
- 使用 Lua 5.4 测试运行器验证 109 个种子（v1.3.10 / 数据版本 12）：1,197 个普通物品槽位 + starter；普通怪 1,523 槽（地面 1,238、飞行 173、水生 112），精英 35 槽（地面 33、飞行 1、水生 1），眼类 71 槽（7 个 EnemyData，全地面），藤壶 24 槽（Barnacle_Default 18 + Barnacle_Disease 6，全地面），皇家卫士 3 槽，固定 Guardian 12 槽，固定 Boss 关联增援 8 槽。三档普通池、精英池、眼类池、藤壶池、皇家池按各自 token 集合一一置换；眼类和藤壶不再出现在普通三档池/精英池；旧版→v9、v10、v11 敌人迁移通过校验。其余投掷物、Food、Potion Lizer、Potion Lizer 真实名称、Guardian 固定等计数测试保持通过。
- 以当前角色 seed 1367823839 的 v1 布局做只读迁移测试：保留原有全部 1,100 个目标，仅新增 113 个 Food 目标（共 1,213 个）；再次迁移无变化。另测从 v3 布局删去 Food 后迁移，非 Food 目标逐一保持不变，且同种子迁移结果一致。
- 在游戏标题界面运行 UE4SS 探针：确认全部钩子 UFunction 路径存在，蓝图层钩子在启动后重试可以成功安装；确认 `LoadAsset` 必须优先使用完整 `/Package/Object` 路径；确认地图/任务/掉落/商店相关数据结构、CDO 组件模板、`ItemsToGrant` TMap、`NamedSaveData` 读写和商店 Stock 改写 API 可用。
- 已确认标题界面启动时创建空白存档对象不会立刻写入种子（推荐口径改为：只在用户真正加载/新建槽位时写入）。
- 使用只读标题界面探针确认 UE4SS 4.0.0 的 Blueprint `RegisterHook` 单回调是 post-hook：回调中读到的是原函数修改后的状态。因此地图拾取在 `ReceiveBeginPlay` / `Activate` / `SetState` / `RefreshFullState` / `RestoreGrantedItemsFromSave` / `Restore State From Save Data` / `HideToWaitForActivation` / `Interact` / `Pickup` 返回后重新应用映射；并对 `TreasurePickup_Base`、`Food_Pickup_Base`、`Food_Pedestal_Base`、`GoldCrab_Pickup` 和初始短剑的 override 分别挂钩。
- 新增 `tests/pickup_hook_coverage.py` 静态覆盖检查：遍历布局数据中的 172 个可随机拾取来源类（地图、任务、初始武器）的继承链，确认每个 override 的拾取生命周期函数都有对应的 `installBlueprintHook`。该检查发现了原先的覆盖缺口并已修复：`TreasurePickup_Base` 的 49 个槽位、`GoldCrab_Pickup`、Food 基类的 `Pickup`/`Interact`、`ItemPickup_Base.HideToWaitForActivation` 等。
- v1.2.1 以只读标题界面探针实际加载了 `ItemPickup_Base`、`TreasurePickup_Base`、`GoldCrab_Pickup`、`Food_Pickup_Base`、`Food_Pedestal_Base`、`Knight_RustySwordPickup` 类；日志确认全部 29 个 Blueprint 钩子注册安装成功（26 个拾取生命周期钩子 + 3 个 GameInstance 钩子）且没有 WARNING，其中 GoldCrab 的 3 个钩子在类由探针加载后通过 NotifyOnNewObject 安装成功。
- v1.2.2 对用户实际运行日志做回放分析：在已访问地图的 338 个可随机槽位中，323 个可通过精确名或去掉末尾 `_<数字>` 后缀匹配；日志中 203 个独立的 `slot=false` 身份可由此归一化到已有槽位。43 个不同目标曾报 `Target pickup has no PickupGraphics component`，原因是 CDO 组件模板被 `IsValid()` 判为无效。另核对全部 205 个目标物品的 pickup 类元数据，修正 5 个指向视觉类或错误拾取类的问题。修复后的完整实机视觉和宝箱流程仍需重启游戏验收。
- v1.2.2 的首次实机运行在第一次 `SetStaticMesh` 成功后崩溃（`EXCEPTION_ACCESS_VIOLATION`，发生在后续相对变换/材质数组写入阶段）。v1.2.3 已移除这些危险写入，只保留 `SetStaticMesh`。用一次性新档（seed `1951466912`）验证：创建角色后进入地图并运行至 10:34:39，共完成 67 个不同目标的网格同步，无崩溃、无 `PickupGraphics`/设置网格警告。测试后已关闭测试进程，恢复测试前的 SaveGames 与 `state`，并删除测试布局。
- v1.2.6 实机诊断（一次性新档，normal launch，跳过开场进入 100_GR 等活动地图）：修复前自动映射后的活动拾取物 `PickupGraphics.StaticMesh=nil`、`numMats=0`（setter 静默失败导致模型消失）。v1.2.6 替换后，活动地图拾取物的 `StaticMesh` 为真实目标资源，例如 `BerserkFruit_Pickup_Bp2 -> CrystalFragment_00_SM`、`Herb_Item_BP20 -> WXP_Potion_SM`、`Herb_Item_BP18_2 -> HealthPotion_3_SM`、`BerserkPotion_Item_BP4_2 -> Panacea_00`；`numMats=1`，`mat0` 为目标 MaterialInstanceConstant（如 `CrystalFragment_MI`、`Panacea_00_MI`、`HealingHerbs_02_MI`），rest 变换回读正确，进程存活。修复前的同场景诊断还确认未映射的 `JIgeki_Key_1_BP_C` 仍保留原网格。
- v1.2.8 实机走查（新随机角色，dataVersion 5，seed 2007601513）：布局 `grants["M|100_GR|Knifebelt_Pickup"] = {trw_basic_dagger, trw_basic_dagger, trw_tech_dagger}`；通过游戏内拾取入口拾取腰带后，Status & Inventory 实际显示 **Throwing Dagger ×2、High Performance Blade ×1、Dagger Belt ×1**，正好对应 Knifebelt 的 3 个 Dagger token + 固定腰带，而不是 3 个同一目标。同场 PickupGraphics 的缩放仍为 Knifebelt 原模板的 `1.463313`（不是目标模板值），确认位置姿态保持。此前的 v1.2.7 临时规则已被取代。
- 离线 Lua 测试补充：`Layout.pickupGrantPlan` 对 `trw_stone_block` 返回 `{stone×1, basic_dagger×2}`（合计 3）；对普通目标（如 `trw_homing_dagger`）仍返回原目标 ×3；单个 Stone Block 拾取计划仍为 ×1。测试同时覆盖真实 `StaticMesh` 路径与材质覆盖字段。
- v1.2.4 水生池迁移在现有全部 3 个 v3 布局上离线验证通过：物品目标 0 改动、飞行目标 0 改动，每个布局平均只重排了 83–87 个错位的水生/地面刷怪槽位并全部通过新版校验；v1 旧布局含已淘汰旧商店槽位，仍保持旧版本与旧物品目标，不重新生成。
- 在标题界面（游戏线程）验证 `Chef_NPC_BP_C` 的类默认 `RewardList` 可按 1-based 索引读取 struct，直接给带后缀的 `ItemPickup_...` 字段赋目标拾取类并回读成功；这是逐索引料理任务奖励映射的底层 API 验证。完整 NPC 实例与游戏内流程仍见下方验收步骤。

**v1.3.3 离线构建、109 个种子和迁移测试通过；拾取物缩放/角度修复、眼类池与藤壶池尚待实机复核**。v1.3.3 将两种藤壶（18 + 6 = 24 槽）从三档普通池移入跨地图藤壶专属池。
1. 备份存档后启用 Mod，进入标题界面。
2. 新建一个角色（保证 Mod 此前已启用），在 `state/qdr.log` 中应看到类似：
   `Generated new frozen layout for seed <数字> (ForceLoadNewSlot)`
3. 进入游戏后执行 `qdr status`，确认显示 random、种子和 starter 武器。
4. 检查：Knight 初始武器、地图直接拾取、宝箱、商店、敌人掉落、任务奖励（含 Chef/Fishwife 的 Food 奖励）、Food 料理基座、敌人种类替换是否符合预期。需要逐项日志时把 `DebugLogging` 设为 true。
5. 保存 → 退出 → 重启 → 载入同一角色，种子保持不变。
6. 载入已有旧角色，确认 `qdr status` 显示 legacy 且没有发生物品/怪物替换。
7. 载入旧随机角色（v1/v2 布局）：日志应出现 `Added Food pool placements to existing layout; other targets unchanged`，布局目标数只增加 113，其他目标应保持不变。

已知限制：
- Food 基座的 `Food_Pedestal_SM`、盖子、粒子等基座专属组件不会被复制；映射同步 `ItemsToGrant`、拾取配置与通用 `PickupGraphics`，并保持基座原有外形与吃食物动画。个别基座/动画中的料理外观可能仍像原料理，但实际发放的目标料理已按布局改变。
- 地图地面/宝箱拾取物的可见模型采用目标拾取类组件模板继承链上的真实 `StaticMesh` 资源路径（202 个目标）与同链上的 `OverrideMaterials` 材质资源路径；v1.3.0 替换时 `RelativeLocation`/`RelativeRotation` 保留原摆放物 B，`RelativeScale3D` 使用目标物 A 的缩放，A 无缩放则 `(1,1,1)`。仅 starter 的 Knight 拾取物使用目标武器自身的完整 rest transform（数值仍保存在 `qdr_data.lua` 的 `visual` 中）。Occult Knife、Bipoum the Raging、Rabios the Witness 三个使用自定义视觉组件的目标没有常规 PickupGraphics StaticMesh 路径，保持源模型作为 fallback。额外自定义组件/特效不会复制；物品 DataAsset 的 `Pickup3DConfig` 只用于屏幕上的拾取动画，不能用于世界里的模型摆放。
- v1.3.0 的精英名单、BOSS 排除、三个皇家卫士槽和 775 固定守卫，以及 v1.3.10 的 8 个 Boss 关联增援点，均按已确认的数据清单硬编码在构建脚本里；游戏更新增加新怪或新召唤点时需同步更新名单。
- 怪物随机仍保留地面 / 飞行 / 水生隔离。精英池也隔离：当前飞行精英只有“巨型腐烂蝙蝠”，水生精英只有“幽灵腔棘鱼”，因此这两个特殊移动池内各自只有 1 个成员，置换后仍留在原槽；其余 34 个地面精英才互相置换。若以后要放宽精英池的移动隔离，需要另行确认。
- 敌人掉落/商店映射依赖在角色载入与地图切换后重应用；如果未来游戏在运行中重新加载这些数据资产，需在下一张地图或重新载入角色后才会恢复最新映射。正常流程下在进入地图时已应用。
- 本 Mod 不提供“重抽”命令，避免破坏已冻结布局。
- 旧角色不会获得随机布局；关闭 Mod 时创建的角色在之后启用时也不会获得。

## 数据修正说明（相对上一份勘察报告）

实现阶段补充了之前未纳入的来源：

- 敌人掉落从 174 个 EnemyData / 243 条，修正为 **191 个 EnemyData / 264 条**：
  - 补上了 15 个此前未转换的 EnemyData；
  - 补上了 2 个 `EnemySpawner_C` 首领实例的 EnemyData 掉落（Silver Conch Necklace、Silver Scallop Tiara）；
  - 59 个刷怪器实例存在实例级 EnemyData 覆盖，数据表已使用实例实际值。
- 实际敌方刷怪器实例为 1,675 个（此前 1,673 个把 2 个 `EnemySpawner_C` 首领当成“未配置”排除了）；最终 1,610 个参与随机、65 个排除。
- 游戏更新后的源数据为：地图拾取 **1,555**（其中 Treasure 475；Coin 428）、商店 74、掉落 264、任务 37；总源槽位 **1,930**、物品定义 **370**。
- v1.1.0 将 Dagger 类别的 18 个商店条目移出随机池、将 Knifebelt 的投掷匕首加入随机池，可随机位置曾为 1,084。
- v1.2.0 将 6 个 Food 料理（113 个源槽位：地图 104、任务 9）从固定 Keys 中抽成内部 Food 池，只在彼此之间随机。v1.2.4 当前可随机布局位置仍为 **1,197**（普通物品槽位 1,196 + 初始武器槽 1），固定源槽位 733（非料理 Keys 217 + Coin 493 + 流程武器 3 + 额外能力饰品 2 + Dagger 商店 18）；数据版本为 5。
- v1.2.1 不改变数据版本、槽位数或布局内容；修复拾取映射的钩子覆盖缺口：补齐 `TreasurePickup_Base`、`GoldCrab_Pickup`、Food 基类、初始短剑的 override 生命周期钩子以及 `ItemPickup_Base.HideToWaitForActivation`，并在 `Interact` / `Pickup` 入口重新应用映射。
- v1.2.2 不改变数据版本、槽位数或任何现有布局目标；修复运行时 Actor 名 `_<数字>` 后缀导致的槽位漏配，修复拾取物 `PickupGraphics` 组件模板被 `IsValid()` 误判导致的外观不更新，并修正 5 个目标物品的 pickup 类元数据。已验证当时实际武器抽到的是锈蚀巨斧；Starter 的发放本来就正确，此版本修复其地面模型。
- v1.2.3 是 v1.2.2 视觉同步崩溃的紧急修复：不再对活组件写入相对变换或材质数组属性，只保留已经验证不会崩溃的 `SetStaticMesh`。数据版本、槽位数、布局和 5 个 pickup 类元数据修正均不变。
- v1.2.4 将数据版本提升到 **4**：敌人随机新增独立的 Fisher 科水生池（112 个槽位）。物品槽位仍是 1,196 个 + starter，布局目标令牌不变；旧 v3 布局会迁移水生/地面错位刷怪槽位、保留全部物品与飞行目标。
- v1.2.5 修正 v1.2.4 的视觉数据来源：不再使用屏幕动画用的 ItemData.Pickup3DConfig，而是用目标拾取类 `PickupGraphics` 组件模板沿继承链合并后的 rest 位置/旋转/缩放；数据版本仍为 4，未改动任何布局或敌人池。
- v1.2.6 修复 v1.2.3–v1.2.5 模型消失的根因：不再把 CDO 组件模板的 `StaticMesh` 属性代理传给 `SetStaticMesh`（会静默清空为 None），而是在构建时解析真实 `StaticMesh` 与 `OverrideMaterials` 的 `/Game/...` 资源路径，运行时加载真实网格/材质并设置；数据版本仍为 4，未改动任何布局、敌人池或物品目标。
- v1.2.7 两项修正：① 地图/宝箱随机外观只替换目标网格/材质，保留原拾取 Actor 的位置、旋转、缩放（只有 starter 使用目标武器自己的姿态）；② Knifebelt 随机到唯一投掷物 `trw_stone_block` 时按 1 个 Strange Stone Block + 2 个原版 Throwing Dagger 发放，其余目标仍 ×3、Dagger Belt 仍另加 ×1。该特殊规则已由 v1.2.8 的统一单位 token 池取代。
- v1.2.8 投掷物统一池与数量守恒：所有非商店 Dagger 来源（45个地图/宝箱Actor槽 + 1个任务槽，Knifebelt按3件计）形成48个物理单位 token；每个槽位按 quantity 领取洗牌后的 token，Knifebelt 可得到任意3个池内投掷物，所有投掷物最终数量与原版逐项相同。布局新增 grants 发放表；dataVersion 升至5。旧 v4 布局迁移时仅重排 Dagger 目标，其余物品和敌人目标不变。
- v1.3.0 怪物池重构与拾取缩放规则：普通怪改为按综合强度 1～9、10～18、19～26 三个跨地图大池（地面/飞行/水生隔离）；唯一精英合并为全地图精英池（36 槽 / 35 类，内部一一置换，移动类型仍隔离；`乌吉的复生尸`、`活石半鱼人`不参与随机，`巨型海奴`按 Boss 排除，`堕落的焦黑血肉`留普通池）；耶波/厄达/瓦米三个皇家奥贝瓦卫士成为独立三槽一一置换池，其中原先被跳过的 `EnemySpawner`/`EnemySpawner2` 也被纳入；`775_JigekiTemple` 的 6 个女祭司守卫固定原版，`200_AQ` 的 6 个普通半鱼人祭司继续在普通池。物品 A 替换 B 时坐标、角度沿用 B，缩放改用 A（无缩放数据取 1,1,1）；starter 仍使用目标完整 rest pose。数据版本升至 6；旧 v5/v4/v3 布局迁移会重建全部敌人目标但保留所有物品 targets/grants。
- v1.3.1 修复刷怪遗漏：① `Guardian_Fishman_Data` 全部 12 个槽位固定（此前只固定 775 的 6 个，200_AQ 的 6 个仍会随机到外面并复活）；② 补入 36 个 `Potion_Lizer` 普通地面槽（`Potion_Lizer_XX_C` 父类不含 `"Spawner"`，是构建器第一层筛选漏掉的 EnemyBase 子怪）；③ 敌人生成钩子增加与拾取物相同的 `_<数字>` 运行时 Actor 名别名回退，修复大量普通刷怪器因运行时名称后缀未匹配而从未替换的根因；`Potion_Lizer` 同名槽位改用地图 UObject 真实名称做唯一 key。数据版本升至 7；普通槽由 1,595 增至 1,625，可随机刷怪目标总数 1,664。
- v1.3.2 修正拾取物 Transform 与眼类池：① 地图/宝箱拾取物 A 替换 B 时，B 根 Actor 做位置/角度锚点，A 使用自己的 `PickupGraphics` rest location/rotation；最终缩放为 A 的 `visual.scale`，子组件按 `A.scale / B根世界缩放` 补偿（A 无缩放数据取 1,1,1），修复“魔法书→干草药”尺寸和 Pandora Blade 朝向问题；starter 继续用目标完整 rest pose 并同样补偿。② 新增跨地图眼类普通池：7 个非 Boss Looker EnemyData 共 71 槽（含两种 Forest Eye、猩红凝视者、神秘凝视者、墓地之眼、白银之眼，以及从精英池移入的腐烂之眼 1 槽），全部为地面怪；`Necronomicon_Eye_Data`（Boss）排除。普通池由1,625→1,555，精英池36→35，总可随机刷怪目标仍为1,664。数据版本升至8。
- v1.3.3 新增跨地图藤壶专属正常池：藤壶怪 `Barnacle_Default_Data` 18 槽与幽冥藤壶怪 `Barnacle_Disease_Data` 6 槽，共24槽；从普通三档池移出，池内一一置换；普通怪槽位由1,555降至1,531，总可随机刷怪目标仍为1,664（普通1,531 + 精英35 + 眼类71 + 藤壶24 + 皇家卫士3）。数据版本升至9。
- v1.3.5 回滚 v1.3.4 的缩放与木箱旋转修改：缩放恢复为 A 自身 `visual.scale`（按 B 根世界缩放补偿），取消统一世界缩放1；旋转取消所有 `fromChest` 的 Yaw −90° 本地修正，地图/木箱都只使用 B 根摆放锚点 + A 的 rest rotation；同时移除构建数据中的 `fromChest` 标记。模组版本 1.3.5，dataVersion 仍为 9，布局结构与目标不变。
- v1.3.6 实验：把所有随机地图/木箱拾取物的 B 根组件世界缩放定为1（`DefaultSceneRoot.RelativeScale3D=(1,1,1)`，失败回退 `SetActorScale3D(1,1,1)`）；子组件缩放直接使用 A 的 `visual.scale`。旋转不新增木箱偏移。dataVersion 仍为9，模组版本1.3.6。
- v1.3.4 曾尝试将地图/木箱随机物品最终世界缩放统一为1，并给木箱来源槽位加 Yaw −90° 修正；v1.3.5 已按反馈全部回滚。
- v1.3.7 解除 Fossilized Anemone 固定并放回 Accessory 随机池：它的唯一来源槽位 `Q|SecretSkullDoor_NPC_BP|3`（Strange Voices 的 40 个 Strange Silver Etched Skulls 任务奖励）从固定名单转入 `questSlots`；补充 `AnemoneFossil_Pickup_C` 拾取视觉/生命周期元数据。普通物品槽位由 1,196 增至 1,197（加 starter 共 1,198 个随机布局位置），固定源槽位由 733 降至 732。数据版本升至 10；新增 `Layout.migrateAddedItemSlots` 迁移，旧随机布局保留全部已有物品目标，仅给新增槽补发当前池剩余 token（旧布局该槽保持 Anemone）。可随机拾取来源类由 171 增至 172。
- v1.3.8 运行稳定性改进（dataVersion 仍为10）：新增 `qdr_visual.lua`，对拾取物根缩放/位置/旋转的写入做快照、读回校验和失败回滚（恢复原 Transform 与源 StaticMesh）；地图加载或 ClientRestart 后的拾取物补扫改为只扫描当前活动玩家世界，并在游戏线程延迟 500/1500/4000ms 重试 3 次。另补充 `tests/visual_test.lua` 离线覆盖角度绕回、向量容差与回滚。
- v1.3.9 新手图独立普通怪池：`100_GR` 的 116 个普通怪槽位从第三档随机池移出，单独组成 `starter` 池（地面82 / 飞行18 / 水生16），只在本图池内置换并继续隔离地面/飞行/水生，以降低出生区域难度。普通怪总数仍为1,531，其他随机池不变。数据版本升至11；dataVersion<11 的旧布局加载时重建全部敌人目标，物品目标/grants/starter保持不变。
- v1.3.10 固定 Boss 关联增援刷怪器：古代断帚者的 `LargeRobotAddSpawner1/2/3` 与血天使姐妹团的四名血天使骑士刷怪器、`Des_FlyingManta_Blood_Spawner` 共 8 槽不再随机，修复 Boss 召唤物死亡后不计入 Boss 血条/战点的问题。普通怪由 1,531 降至 1,523（地面 1,238、飞行 173、水生 112），总可随机刷怪目标由 1,664 降至 1,656；其他池与物品槽位不变。数据版本升至 12；dataVersion<12 的旧布局加载时重建全部敌人目标，物品目标/grants/starter 保持不变。
- v1.3.11 修复随机初始武器在营地反复出现：v1.3.0 起 `Knight_RustySwordPickup_C` 的奖励会被换成抽中的初始武器，但原版蓝图的防重复逻辑只检查 `RustySword_Item` / `RustedSwordEvolved_Item`。如果抽到的是其他武器（如 `wep_rusted_hammer`），玩家拿到后原版检查仍认为“没有初始剑”，每次重新进入营地都会再次触发拾取动画，地上就多出一把。v1.3.11 在初始拾取物的 `ReceiveBeginPlay` / `Pickup` 后置钩子中查询原版存档工具的背包数量，检查抽中的武器及其 `_evo` 进化形态；已拥有时销毁这次重生的重复 Actor，未拥有时照常映射和领取。原版短剑仍交给原版自带检查；新增 `GrantItemsAndActivate` 钩子记录领取标记，作为查询接口不可用时的兜底。只改 `main.lua` 和版本号，数据版本仍为 **12**，无需重随机或迁移。
- v1.3.12 修复 v1.3.11 的领取卡死：v1.3.11 的 `Pickup` 后置钩子也会在“已拥有初始武器”时销毁 Actor。实际领取时 `GrantItemsAndActivate` 先写入背包并设置标记，随后 `Pickup` 回调检测到已拥有，直接把仍处于拾取动画、持有输入锁的 Actor 销毁，导致玩家无法行动。v1.3.12 只在 `ReceiveBeginPlay` 检查并移除重新生成的重复拾取物；`Pickup` 钩子保持单纯重映射，不销毁正在完成领取流程的 Actor。只改 `main.lua` 和版本号，数据版本仍为 **12**，无需重新随机或迁移。
- v1.3.13 修复 v1.3.12 领取后仍出现第二把初始武器：日志显示 v1.3.12 领取时 `Starter claimed marker saved` 后仍有两次 `Starter pickup -> wep_rusted_greataxe`，但返回营地时没有新的 `Starter pickup` 日志，说明重复外观来自同一个已领取 Actor 的领取后回调被我们反复重映射，而不是重新领取。v1.3.13 让 `remapPickupCallback` 在检测到随机初始武器已拥有时直接跳过重映射（仅记录 `post-grant remap skipped` 调试日志），不再写配置、网格、材质或 Transform，原版隐藏/停用 Actor 的流程得以正常结束；首次领取前的映射、`ReceiveBeginPlay` 重复 Actor 清理和 `GrantItemsAndActivate` 领取标记均保留。只改 `main.lua` 和版本号，数据版本仍为 **12**，无需重随机或迁移。
- v1.3.14 修复 v1.3.13 仍未消除的营地重复初始武器：v1.3.13 日志确认领取后两次 `post-grant remap skipped`，但之后没有新的 `Starter pickup` / `ReceiveBeginPlay` 记录，说明模型由 `Knight_RustySwordPickup_C` 自己的 `QuestStateInterface` 回调重新显示，而我们此前没有挂这两个钩子。v1.3.14 注册 `SetQuestStateActive` / `SetQuestStateInactive` 后置钩子；检测到已拥有抽中的初始武器时不重映射，并在原版回调返回后 `SetActorHiddenInGame(true)`、`SetActorEnableCollision(false)`，仅隐藏不销毁 Actor。日志新增 `post-grant remap skipped and kept hidden`。数据版本仍为 **12**，无需重随机或迁移。
- v1.4.0-ui-exp.1（ESC 选项菜单实验分支，从 v1.3.14 新建）新增 `Scripts/qdr_options.lua`，通过 **Vanilla UI Library 1.0.4** 在 ESC → 选项列表追加 `QDRandomizer 选项` 页面。当前选项清单：`随机化物品`、`随机化怪物`、`诊断日志（高级）` 三个布尔开关，以及 `恢复默认（重新开启随机）`。点击后只把对应布尔值写回 `config.lua` 并保留原注释和其他配置，重启游戏后生效；不会重掷已有布局。缺少 Vanilla UI Library 时只记录一条警告，不影响随机本体。数据版本仍为 **12**。
- v1.4.0-ui-exp.1 中英文界面：中文 Mod 名设为 **随机MOD**（根选项列表 `随机MOD`、标题 `随机MOD 设置`），英文使用 `QDRandomizer` / `QDRandomizer Settings`；三个选项、On/Off、保存/恢复默认/失败/当前状态提示全部提供独立中英文文字。当前语言从 UE `KismetInternationalizationLibrary` 查询，若启动时该类尚未构造，则读取 `%LOCALAPPDATA%\QueensDomain\Saved\Config\WindowsNoEditor\GameUserSettings.ini` 中游戏自己保存的 `[Internationalization] Culture`；每次打开 OptionsMenu 再检测一次。自动测试覆盖 `zh-CN`/`zh-Hans` → 中文、`en-US`/未知语言 → 英文以及全部显示字符串；实机在 `zh-Hans` 下确认根选项 `随机MOD` 与完整中文页面显示正确。数据版本仍为 **12**。
- v1.4.0-ui-exp.2：① 修复根选项 `随机MOD` 在鼠标移入前偶发不绘字：`ui:rootAction` 创建后立即及 100ms 后重新设置标题、可见性/渲染透明度并调用 `InvalidateLayoutAndVolatility()`，不再依赖悬停触发 Slate 重绘。② 新增 `SplitElitePools`（精英怪四池随机化）与 `SplitEyePools`（眼类四池随机化）两个玩家选项，默认关闭。关闭时保持原来的单池、相同种子目标逐项不变；开启后精英/眼类各自分为 `100_GR` starter + 1/2/3档 四个与普通怪相同的地理难度池，仍保留类别、移动类型隔离。眼类四池为22/19/25/5；精英怪地面为3/9/14/7，飞行的 BigBat（2档）与水生的 Fisher（1档）为单成员池。仅含精英刷怪点的 `120_GR_goldenroom` 归 starter、`310_LIB_exterior` 归第3档。配置文件自动补全新键；布局保存 `splitElitePools`/`splitEyePools` 快照，配置变化时仅用原种子重建敌人目标，物品 targets/grants/starter 保持冻结。数据版本仍为 **12**。
- v1.4.0-ui-exp.2 界面的面板高度与行距已调整，五个选项、状态、恢复默认和返回按钮在 2560×1440 实测界面中全部完整显示。
- 早期版本曾额外固定 Mask of Second Sight、Fossilized Anemone 两个能力饰品；v1.3.7 起只保留 Mask of Second Sight 固定，Fossilized Anemone 已回到 Accessory 池。

以上修正均已写入最新 `Scripts/qdr_data.lua` 与 `build_report.txt`，以实现阶段数据为准。
- v1.4.0-ui-exp.3：① 选项页改为三列紧凑布局：玩法（随机化物品/怪物）、分区随机化（精英/眼类）、高级（怪物模式/诊断日志），恢复默认与返回并排；页面不再纵向堆叠七个大按钮。② “四池随机化”中文表述改为“分区随机化”，英文改用 `zone randomization`。③ 高级列新增三档 `MonsterRandomMode`（默认1）：档位1为现有的池内置换；档位2、3暂为相同效果的全随机，即对1656个现有随机槽位逐槽从148种去重非Boss种类中有放回均匀独立抽取（非交换），允许重复且不保留原池的多重集、移动类型或类别。Boss本体、Boss绑定守卫/增援和测试数据排除。模式2/3忽略分区开关但保存它们；切换模式只重建敌人目标。配置旧文件自动补 `MonsterRandomMode = 1`，选项界面点击档位按钮按1→2→3→1循环并显示当前档位。
- v1.4.0-ui-exp.4：全随机模式口径收紧——皇家卫士排除并保持原版；普通地面+精英地面共用117种、飞行13种、水生6种、眼类7种、藤壶2种的各自隔离池，各槽位在所属池内有放回均匀抽取，不跨类别、不跨移动类型。档位2/3仍等价并忽略分区开关；UI在档位2/3自动折叠隐藏整个“分区随机化”列（含说明），切回1立即恢复。只重建敌人目标，物品数据不变。
- v1.4.0-ui-exp.5：修复游戏内切英文后 Mod 选项仍中文。原检测读取的 `GameUserSettings.ini [Internationalization] Culture` 在原生语言切换后仍是旧值。现优先读取实时 `FS_GameInstance.ActiveSystemSave.LanguageCode`（`FString:ToString()`），并在 OptionsMenu Tick 轮询比对，语言改变时即时重设根条目文本/失效重绘；实机中文→日语→其他语言→英文切换后根条目立即变为 `QDRandomizer`，进入页面标题、三列标题、六项标签、说明/状态和按钮全部为英文。英文高级列标签去掉冗余 `(advanced)` 并略增其列权重/页面宽度防止截字。
