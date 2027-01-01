# Cash+ — Design System

<!-- impeccable:design-schema 1 -->

## World

Neo-brutalism for a money tracker. Cream ground, solid colour blocks with thick black outlines and hard offset shadows. Every important number is printed on colour so totals, drafts, and due bills read from across the room. Rejected anti-references: flat white "receipt" pages where everything had equal weight, and dark glass cards that hid the numbers.

Mode: **Operate**. The user opens Cash+ several times a day for a few seconds: check the month total, confirm a draft, mark a bill paid. Structure, navigation, and interaction follow Material 3; the world supplies only type, palette, density, and one signature move.

## Tokens (`lib/ui/common.dart`)

| Token | Hex | Role |
|---|---|---|
| `kPaper` | `#F5F0E6` | Light ground, plain block fill |
| `kInk` | `#111111` | Outlines, shadows, text on coloured blocks, dark nav bar |
| `kMuted` | `#5B574D` | Secondary text on light ground |
| `kHighlight` | `#FFD23F` | Primary action, active tab/chip, hero block, myBCA source pill |
| `kDanger` | `#D7263D` | Expense amounts, destructive text |
| `kDangerDeep` | `#C81E36` | Large red fills that carry cream text (≥4.5:1) |
| `kIncome` | `#1E8E4E` | Income amounts, notification-active block, "Tandai lunas" (ink text) |
| `kSuccess` | `#2FBF71` | Success snackbar only |
| `kDraft` | `#4C8DFF` | Draft blocks and upcoming-due badges |
| `kBorder` | `3.0` | Outline width |
| `kShadowOffset` | `5.0` | Hard shadow offset, no blur |

Theme helpers (read the active `ColorScheme`): `outline(context)`, `groundText(context)`, `muted(context)`, `paper(context)`. `blockDecoration(color, context, {shadow})` is the single source of the outline + shadow treatment.

## Dark theme (`lib/main.dart` `_scheme(Brightness.dark)`)

Ground `#15151A`, ink and lines become cream `#F5F0E6`, secondary text `#B9B3A6`. Coloured blocks keep their fill and their black outline in both themes. Status bar icons flip via `AnnotatedRegion` in `HomeShell`; the system navigation bar is always ink.

## Components

- `Block` — outlined colour block with hard shadow (`shadow: false` inside another outlined group).
- `GradientButton` — yellow primary action, black outline, room reserved for the shadow.
- `ReceiptHead` — screen title on an ink slab, optional status line. Kept name for call sites.
- `SectionLabel` — ink tab with tracked uppercase cream text.
- `ReceiptLine` — label + sub-line left, bold amount right. Expenses red with `−`, income green with `+`; sign never relies on colour alone. `highlight` prints the row on `kDraft`.
- `ReceiptFoot` — full-width ink slab with the privacy caption.
- `ReceiptRule` — 2px solid rule.
- `SurfaceCard` — outlined plain block without shadow (forms, policy sections).
- `GlassChip` — square `ChoiceChip`; cream when idle, yellow when selected.
- `SourcePill` — small outlined tag; yellow for myBCA-sourced drafts.
- `EmptyState` — icon in a yellow block, bold title, muted message.
- `showSuccessSnack` — green `#2FBF71` block pinned near the top of the host Scaffold.

## Screen pattern

1. `ReceiptHead` (16dp side padding from the parent list).
2. Hero: one coloured block carrying the screen's most important number (yellow = spending total, red `kDangerDeep` = unpaid bills, blue = pending drafts with a black "Tinjau" button).
3. `SectionLabel` + `Block` per group; rows separated by `ReceiptLine` bottom rules.
4. Primary actions: yellow `GradientButton` or ink `FilledButton`; destructive actions red `kDangerDeep` with cream text; confirmations green `kIncome` with ink text.
5. `ReceiptFoot` closes every scroll.

Navigation: ink `NavigationBar` with a yellow top border; selected destination is a square yellow indicator with ink icon and yellow label. FAB: yellow, outlined, label "Catat" (Tinjau/Riwayat) or "Tambah" (Cicilan).

## Type

System font. Numerals w800 with tabular figures; hero numerals 38–40 with −1.2 tracking inside `FittedBox`. Titles w800, body 13.5–15, captions 11–12 never below 11. Labels tracked +0.6 to +1.0 only on slabs and tabs.

## Rules

- Square corners everywhere (`BorderRadius.zero`); no gradients, blur, glass, or rounded pills.
- Touch targets ≥48dp; text contrast ≥4.5:1 (red fills use `kDangerDeep` when text is cream; green fills use ink text).
- Amounts always carry a sign character.
- Success feedback is the only green snackbar and always appears at the top.
