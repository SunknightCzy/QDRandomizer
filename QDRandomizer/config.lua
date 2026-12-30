-- QDRandomizer configuration.
-- The gameplay scope (fixed Keys category, fixed Coin, fixed flow weapons and
-- the two multi-item flow bundles) is frozen by the Mod design.
--
-- RandomizeItems / RandomizeMonsters act as runtime switches for characters
-- that already have a generated layout. They do not re-roll a saved layout;
-- turning a switch back on restores the same frozen layout.
return {
    RandomizeItems = true,
    -- In the ESC settings page the RandomizeMonsters switch and
    -- MonsterRandomMode below are merged into one cycle:
    --   怪物随机：关闭 / 替换 / 全随机
    -- RandomizeMonsters=false means Off; when true, mode 1 is Replacement
    -- and mode 2 is the single Full random mode. Older configs with mode 3
    -- are still accepted as an alias of Full random. Both keys are kept for
    -- compatibility.
    RandomizeMonsters = true,

    -- Optional finer randomizer pools for the next newly generated layout.
    -- false keeps the original single elite/eye pool. true splits that
    -- category into the same four bands as ordinary monsters (100_GR starter,
    -- then rank 1/2/3, still isolated by movement type). Changing these two
    -- switches rebuilds only enemy targets on the next load; item targets are
    -- preserved.
    SplitElitePools = false,
    SplitEyePools = false,

    -- Advanced monster randomization mode (restart required; existing layouts
    -- rebuild only their enemy targets when this changes):
    --   1 = pool replacement, preserve each pool's original monster multiset
    --   2 = full random except bosses and royal guards: every randomizable
    --       spawner slot picks independently with replacement from the unique
    --       species of its isolation class (ground, flying, aquatic, eye or
    --       barnacle; ordinary and elite are mixed inside a movement class).
    --       Eyes, barnacles, flying and aquatic stay isolated; elite/eye zone
    --       split switches are ignored (and hidden in the options page).
    --   3 = reserved third gear; currently identical to mode 2
    MonsterRandomMode = 1,

    -- "Easier Experience" keeps only the optional battery assist.
    -- Energy weapon -> Small Energy Cell stock unlocks early (no new stock row).
    EaseEnergyBatteryShop = false,

    -- Print detailed hook and application diagnostics to UE4SS.log and the
    -- mod's state/qdr.log file.
    DebugLogging = false,
    -- Critical item randomization. Default false keeps Shock Rifle, Okubujo's
    -- Judgement, Memento Mirror and regular Trident fixed, guarantees one
    -- original Throwing Dagger from the Knifebelt, and keeps Azure Torch,
    -- True Holy Sword Akunra and Unok's Remains out of the pools.
    -- Set true to let those items join ordinary pools and disable the dagger
    -- guarantee. Old EaseBeltBasicDagger / EaseShopTrident keys are ignored.
    RandomizeCriticalItems = false,

    -- Write each character's complete frozen layout under state/.
    -- Without this file the layout can still be regenerated from the seed as
    -- long as the data version matches.
    WriteLayoutFiles = true,

    -- Register the optional "qdr status" / "qdr apply" console commands.
    ConsoleCommands = true,
}
