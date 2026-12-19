# Changelog

All notable changes to this addon are listed here. Versions follow [Semantic Versioning](https://semver.org/).

## [1.1.4] - 2026-12-19

### Changed
- Item slots now follow Bagshui's pfUI-style rendering: inset icon and background texcoords, 1px solid borders, subtle default borders on common/empty slots, flat quality glow, outlined count text and denser spacing.
- Main window background is opaque like Bagshui's.

[1.1.4]: https://github.com/novaeye/GuildBankshui/releases/tag/v1.1.4

## [1.1.3] - 2026-12-19

### Fixed
- Handoff now detects any off-screen Turtle window position by checking real screen bounds, not just the addon's own sentinel coordinates, and restores the default centered anchor.

[1.1.3]: https://github.com/novaeye/GuildBankshui/releases/tag/v1.1.3

## [1.1.2] - 2026-12-19

### Fixed
- Handing over to Turtle's bank window now restores the default centered anchor when saved positions are missing or still off screen, so the original window is visible again.
- Item slots and group frames keep their Bagshui-style appearance under pfUI; only the surrounding frames and controls are skinned.

[1.1.2]: https://github.com/novaeye/GuildBankshui/releases/tag/v1.1.2

## [1.1.1] - 2026-12-19

### Changed
- Temporarily disabled the in-window item and money log buttons and `/gbshui log` while the log design is revisited. Logs remain available in Turtle's own window.
- The close button now uses pfUI's close-button skin when pfUI is loaded.

### Fixed
- Switching to Turtle's bank window now explicitly shows it and no longer closes the bank during the handoff.

[1.1.1]: https://github.com/novaeye/GuildBankshui/releases/tag/v1.1.1

## [1.1.0] - 2026-12-19

### Added
- Chinese interface for every player-visible string, including category names, tooltips and slash command feedback; zhCN item types and tooltip text are normalized so the existing category rules still apply.
- Item log and money log views inside the GuildBankshui window, reading Turtle's `GuildBank.log` / `GuildBank.moneyLog` without extra server requests; all-tabs item log is sorted newest first.
- Automatic pfUI styling when pfUI is loaded; original Bagshui-style appearance otherwise.
- `/gbshui log items|item|money` and `/gbshui skin auto|bagshui`.

[1.1.0]: https://github.com/novaeye/GuildBankshui/releases/tag/v1.1.0

## [1.0.0] - 2026-12-04

### Added
- Bagshui-style window for the Turtle WoW guild bank, replacing Turtle's window while the bank is open.
- Items sorted into Bagshui's default category groups, best quality first, then by name.
- One-tab and all-tabs views, with tab buttons that also pick the deposit target.
- Search that fades items that don't match.
- Free slots stacked into one Empty slot with a count.
- Quality borders, red tint for items your character can't use, gray for tabs you can't withdraw from.
- Withdraw (right-click, or pick up and click a bag slot), deposit (drop on the window or right-click in bags), shift-click to link or split, ctrl-click to preview.
- Bank money with Deposit and Withdraw buttons, and remaining weekly withdrawals.
- Button to switch to Turtle's window for logs, tab settings and buying tabs, and back.
- `/gbshui` for on/off, columns, slot size, view and position reset.
- Offline test suite and screenshot renderer in `tools`.

[1.0.0]: https://github.com/medarrow/GuildBankshui/releases/tag/v1.0.0
