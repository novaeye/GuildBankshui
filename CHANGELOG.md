# Changelog

All notable changes to this addon are listed here. Versions follow [Semantic Versioning](https://semver.org/).

## [1.0.18] - 2026-12-21

### Fixed
- Log view tab highlight is now applied on first open (pfUI skin is loaded after the log frame is created).

## [1.0.17] - 2026-12-21

### Changed
- Removed the log window scroll bar; mouse-wheel scrolling is restored.
- Item tooltips now use `GameTooltip_SetDefaultAnchor` for the global default position.

## [1.0.16] - 2026-12-21

### Fixed
- Closing the log window via its X button now clears the entry button's highlight.
- Restored the log scroll bar and wheel scrolling (Vanilla uses a Slider, not a ScrollBar frame).
- Restored item tooltips on hover.
- Timestamps are now wrapped in square brackets instead of parentheses.

## [1.0.15] - 2026-12-21

### Fixed
- Added a visible vertical scroll bar to the log window, synchronized with mouse-wheel scrolling.

## [1.0.14] - 2026-12-21

### Changed
- Log timestamps now use `YYYY-MM-DD HH:mm:ss`.
- Item log tab buttons use bank tab icons and match the main window's tab style; only unlocked tabs are shown.
- Selected log view and the open log window's entry button show pfUI's class-colored highlight border.
- Item tooltips use the global default anchor instead of following the cursor; clicking a link is disabled.

## [1.0.13] - 2026-12-21

### Changed
- Log entry button moved to the footer next to the money buttons, with the text "操作日志".
- Log window narrowed to three quarters of its previous width.

### Fixed
- Log text no longer fades out; scroll wheel works; item links are clickable with tooltips.
- Log item names use the client's localized name instead of the server's.

## [1.0.12] - 2026-12-21

### Added
- Item and money log window, docked to the right of the main window at the same height. Shows Turtle's own logs per bank tab and the guild money log.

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
