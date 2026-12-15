-- QDRandomizer configuration.
-- The gameplay scope (fixed Keys category, fixed Coin, fixed flow weapons and
-- the two multi-item flow bundles) is frozen by the Mod design.
--
-- RandomizeItems / RandomizeMonsters act as runtime switches for characters
-- that already have a generated layout. They do not re-roll a saved layout;
-- turning a switch back on restores the same frozen layout.
return {
    RandomizeItems = true,
    RandomizeMonsters = true,

    -- Print detailed hook and application diagnostics to UE4SS.log and the
    -- mod's state/qdr.log file.
    DebugLogging = false,

    -- Write each character's complete frozen layout under state/.
    -- Without this file the layout can still be regenerated from the seed as
    -- long as the data version matches.
    WriteLayoutFiles = true,

    -- Register the optional "qdr status" / "qdr apply" console commands.
    ConsoleCommands = true,
}
