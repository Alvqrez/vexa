# Vexa design system

**Liquid glass** (December 2026 redesign, references: Apple Wallet, Revolut,
Linear). Dark-first. Each screen has one deep backdrop lit by a single-hue
"aurora" of the accent, with translucent glass surfaces on top. Numbers are
the hero. The approved concept lives in a claude.ai Design canvas
(`Vexa — rediseño`), and this document is its native implementation.

## Principles

1. **One backdrop, glass on top.** `VxBackdrop` (via `VxPageBackground`)
   paints a blue-black gradient (`#0A0D18 → #07080C → #060608`) plus three
   soft ellipses of the accent. It never uses several hues. Inicio centres the
   main light; the other screens anchor it top-right. Surfaces are `VxGlass`:
   - a white fill fading from .09 to .035;
   - a 1 px rim that is bright at the top (the inset highlight);
   - a soft shadow;
   - a real backdrop blur, depending on *Calidad visual*.
2. **One accent.** Ion `#3F8CFF` marks interaction, selection and focus. It
   never encodes money. Green `#3DD68C` and red `#FF6363` are reserved for
   financial data and always come with a sign (+ / −). The primary button is
   white with black text, Revolut style.
3. **Never rely on colour alone.** Deltas always carry a sign and an arrow
   (`VxDelta`). Provenance badges carry words.
4. **Honest data states.** Every figure that might not be exact says so:
   - `Manual`: entered by the user.
   - `En vivo`: fetched just now.
   - `Estimado`: inferred.
   - `Desactualizado`: stale, shown with its age.
   - `Demo`: mock data, for development only.
   - `Sin datos`: nothing available.

   Unknown values show "—", never 0. No chart is drawn without real history.
5. **Meaningful motion, always optional.** Every animation jumps to its end
   state when the user turns animations off (`AppMotion.enabled` /
   `animationsEnabledProvider`):
   - springs for the tab bubble, segmented pills and the Wallet stack;
   - an odometer for hero amounts;
   - draw-in for sparklines;
   - fills for bars and rings;
   - one-time entrances.

   Haptics go through `Haptics`.

## Calidad visual (Perfil › Configuración › Apariencia)

| Level | Blur | Use |
|---|---|---|
| **Alto** (default) | Real blur on every glass surface | Recent phones |
| **Medio** | Blur only on chrome: tab capsule, "+" circle, sheets. Cards use a slightly more opaque simulated glass | Smooth scrolling on mid-range devices |
| **Bajo** | No blur; solid surfaces (`card` / `cardElevated`) | Older or low-power devices |

**Performance.** Every page has one `BackdropGroup` (`VxPageGroup`, set by
the route transitions and the tab shell). Glass cards and controls use
`BackdropFilter.grouped`, so the engine blurs once per page; chrome (tab
bar, sheets, dialogs) overlaps cards and keeps its own blur. During a route
or tab change only the incoming page animates, and the previous one stays
still beneath it. Offstage tabs have their tickers paused (`TickerMode`).
Photos are decoded near their display size (`cacheWidth` / `ResizeImage`).

The level is stored in LocalPrefs (`settings_visual_quality`), with a static
mirror in `AppVisual.quality`. `glassBlurs(quality, role)` decides; it is
unit-tested. A glass surface declares its role: `card`, `control` or `chrome`.

## Color (Perfil › Configuración › Apariencia › Color)

The accent and the backdrop light change together. The choices are Azul
(Ion, the default), Turquesa, Verde, Ámbar, Naranja, Rojo, Rosa and Gris
(`AccentChoice`, `core/theme/app_accent.dart`), or **De mi foto**: the main
colour of the Inicio cover photo. That colour comes from a 48 px thumbnail
decoded on the device (`accentFromPixels`, unit-tested). It is clamped to a
readable lightness and saturation; a grey photo stays grey, and without a
photo it falls back to Ion.

- Money green and red never change.
- `AppColors.accent*` and `emerald*` are getters over `AppAccent.current`.
  Like `AppMotion`, that static mirror is kept in sync by `accentProvider`
  and preloaded in `main` before the first frame. Because of this, accent
  colours cannot be `const`: optional colour parameters default to `null`
  and fall back to `AppColors.accent`.
- When the colour changes, `VexaApp` marks every element for rebuild, so
  navigation and state are kept.
- The dark backdrop's top stop is tinted with the accent.
- Stored in LocalPrefs: `appearance_accent_choice`, plus
  `appearance_accent_photo_argb`.

## Tokens

| Token | Value | File |
|---|---|---|
| background / surface / card / cardElevated | `#07080C` / `#0D0F15` / `#12141B` / `#191C25` | `core/theme/app_colors.dart` |
| accent (Ion), historical name `emerald*` | `#3F8CFF`; aliases `accent`, `accentSurface`, … | 〃 |
| positive / negative / warning | `#3DD68C` / `#FF6363` / `#F5B841` | 〃 |
| text primary / secondary / tertiary / muted | `#F4F4F5` / `#C2C6D2` / `#A6ABBA` / `#7C8191` | 〃 |
| dimmed cents | `#8E93A3` (`c.cents`) | 〃 |
| secondary data colour (`petroleum`) | cyan `#4FC6D4`, distinct from the accent | 〃 |
| chart series | `AppColors.series`: ion, cyan, amber, mint, clay, rose, slate | 〃 |
| spacing | 4-pt scale: xs 4 · sm 8 · md 12 · lg 16 · xl 20 · xxl 24 · xxxl 32 · huge 48 | `core/constants/app_spacing.dart` |
| radii | `AppRadii`: xs 6 · sm 10 · md 14 · lg 16 · xl 22 · pill; glass cards use 22 | 〃 |
| touch target | ≥ 44 | 〃 |

Use `context.colors` (`vexa_colors_ext.dart`) for anything that changes
between light and dark mode.

## Typography

- **Manrope** for everything: amounts, titles and text. It ships as static
  instances (400, 500, 600, 700 and 800) cut from the variable font.
  Display sizes are tracked at −0.03 em:
  - hero 46;
  - tab title (`titleL`) 34;
  - display 44/36/30;
  - sections 19.

  Text is body 15/14/13 and labels 13/12/11.
- **Geist Mono** for tickers and quantities.
- Both are bundled under the OFL licence (`assets/fonts/OFL*.txt`). Neither
  is downloaded at runtime.
- Every style uses **tabular figures** (Manrope has `tnum`).
- Large amounts render their cents at about 0.86 size in `cents` colour
  (`VxOdometer`, quick-add amount).

## Components

`lib/shared/design_system/`:
- `vx_components.dart`;
- `vx_glass.dart`, which `vx_components` re-exports;
- `vx_motion.dart`.

| Component | Use |
|---|---|
| `VxBackdrop` / `VxPageBackground` | Aurora backdrop. `anchor: center` on Inicio. |
| `VxGlass` | Glass material: role, radius or `borderRadius`, `strength`, circle shape. |
| `VxSurface` | Grouped glass card. Optional `onTap` with a press-scale. |
| `VxPressable` | Press-scale (0.97) + selection haptic for any tappable. |
| `VxSheetSurface` | Glass background for custom bottom sheets. |
| `VxGrain` | Generated film grain (cover, account cards). |
| `VxOdometer` | Hero money whose changed digits roll; plain text at rest. Respects "Ocultar montos". |
| `VxSparkline` | Line with soft fill and optional dashed reference, drawn in once. Fewer than 2 points draws nothing. |
| `VxPaceBar` | Animated progress bar with a white "today" marker; turns red when over 100%. |
| `VxRing`, `VxArcGauge` | Animated progress ring and 240° gauge. |
| `VxEntrance` | One-time fade-and-lift for the first sections of a screen. |
| `VxSegmented<T>` | Glass segmented control with a sliding pill. |
| `VxGlyph` | Tinted glass tile for every icon (rim gradient, tint, top sheen; no blur, so it is cheap in lists). `circle`, `size`, or a custom `child` (e.g. a currency symbol). |
| `VxPageHeader` | Secondary-screen header: glass back button, centred title, optional trailing action. |
| `VxCircleButton` | Round glass button with a semantic label (back, "+", "Ordenar", "Hoy", month arrows). |
| `VxSettingsSection` / `VxSettingsRow` | Titled glass group of rows (Apple Settings). Optional `trailingTitle` (a count) and `dividerIndent`. Used by Perfil, Ajustes and every action list in a detail sheet. |
| `VxInfoRow`, `VxRowDivider` | Label + value rows of a receipt or detail sheet. |
| `VxSummaryCard` | Screen-top summary: eyebrow, one big figure, caption, a strip of `VxSummaryStat`s and an optional footer row (the next charge). |
| `VxItemRow` | Money item in a grouped list (subscription, loan, recurring, scheduled event): glyph, name, one detail line, amount + caption, `dimmed` for paused/settled. Divider indent `kVxItemDividerIndent`. |
| `VxEmptyState` | Glass empty state with a glyph, text and an optional action pill. |
| `VxCarousel` | Swipeable row of glass cards with a "N de M" counter and dots (Retos, Educación; same behaviour as "Para ti"). |
| `VxPillButton` | Primary action pill: white on dark, ink on light; `busy`, `expand`, leading/trailing icon. Entry screens and every form sheet. |
| `VxLogoMark` | Glass tile with the Vexa check (login, lock, onboarding, splash). |
| `VxGlassField` | Text field drawn as a row of a glass group (icon, eye toggle, `fieldKey`, `onChanged`, `plain` for URLs/tokens). |
| `VxSectionHeader`, `VxAmount`, `VxDelta`, `VxMetric`, `VxProvenanceBadge`, `VxListRow`, `VxErrorState`, `VxNote`, `VxBar` | As before, restyled. |

### Forms (`vx_forms.dart`)

Every add/edit sheet is a glass form: the amount large on top, the fields
grouped like Ajustes, one pill pinned above the keyboard. Only the
essentials are visible; optional fields go in `VxMoreOptions`, and
explanations go behind a "?" (`VxHelp`), not in inline text.

| Component | Use |
|---|---|
| `showVxSheet` | Opens a transparent, scroll-controlled sheet for a glass form. |
| `VxFormSheet` | Handle, centred title (+ subtitle) with a close button, scrolling body, pinned `VxPillButton`, optional `footer` (destructive text button). Without `primaryLabel` a keypad confirms instead. |
| `VxFormSection` | A titled `VxSettingsSection` with form spacing and a footer note. |
| `VxAmountInput` | Large centred amount typed with the system keyboard (`signed` for balances that can be negative). |
| `VxAmountHero` | Large amount driven by `NumericKeypad` (subscriptions, loans, recurring). |
| `VxFormTextRow` | Label left, input right; `stacked` for notes; `errorText`. |
| `VxFormSwitchRow` | Switch row with a glyph. |
| `showVxOptions` / `VxOption` | Picker sheet for a value shown as a Settings row (account, type, frequency, category). |
| `VxHelp` / `VxHelpButton` / `showVxHelp` | A "?" that opens a short glass sheet with the explanation. Use `help:` on `VxFormSheet` (next to the title) or `VxFormSection` (header) instead of long subtitles, footers or notes. |
| `VxMoreOptions` | Folds optional fields behind one "Más opciones" row with a summary of what is inside (fee, note, icon, colour, linked account). `initiallyExpanded` when editing something that already uses them. |
| `VxTypeGrid<T>` | Equal glass tiles (icon + short name) that fill the width: 2 per row for 2 or 4 options, 3 otherwise. Movement type, institution, asset class. |
| `VxColorChoices`, `VxIconChoices` | Swatch and icon grids inside a section. An item's own colour or icon that is not in the list is shown first, so editing never replaces it silently. |

### Notices (`vx_dialogs.dart`)

`showVxNotice` is a centred glass window with a glyph, a title, a message and
optional detail rows. It is used instead of SnackBars and AlertDialogs for
anything that cannot be done or needs a warning.

- **Kinds.** `blocked`: an "Entendido" button. `warning`: a confirm pill plus
  "Cancelar", optionally `destructive`; it returns `true` only on confirm.
  `info`.
- **`showVxCannot`.** A shortcut for a blocked notice.
- **`ensureFunds`** (`home/presentation/widgets/funds_guard.dart`, on the
  pure `fundsShortfall` / `editOutflow` in `home/domain/funds_check.dart`).
  It blocks any movement that would take an account below zero and shows
  Disponible / Necesitas / Te faltan. It covers transfers, expenses (quick
  add and the full form, including edits), loan payments and loans lent,
  and investment moves out of Cartera.
- **What it does not block.** Automatic subscription and recurring charges
  run without a screen, so they are not blocked.

## Navigation

The navigation bar is a **floating glass capsule** with a sliding glass bubble
under the active tab. Next to it sits a separate glass **"+" circle**: quick
add, which pulses on save. The capsule widens into the circle's slot when the
circle hides (Plan › Metas). There are five tabs:
**Inicio · Cuentas · Invertir · Plan · Coach**.

- Profile and settings open from the avatar on Inicio, which also has a
  global search pill.
- Plan has three sections behind a `VxSegmented`: Presupuesto, Metas and
  Compromisos. Compromisos holds subscriptions, loans, recurring movements
  and the calendar.
- Cuentas holds the Wallet stack, transfers and tools: CSV import,
  categories, all movements and account management.
- Always navigate with the `AppTab` constants and `planSectionProvider`. To
  ask the shell for quick add or a transfer from another screen, use
  `requestShell(ref, ShellRequest.quickAdd | transfer)`.
- Scroll content ends with `NavBarClearance`. It covers the capsule
  (`bottomNavHeight` 68 + `navBarBottom`) and the system inset.
  `navTabCenterX` is the single source for tab positions (bar and tutorial).

## Screen patterns

- **Inicio** shows the "Para ti" carousel: this month's insights and the tip
  of the day as swipeable glass cards, with dots and an "N de M" counter. The
  wording lives in the widget; which cards apply is decided by
  `buildHomeInsights` (`home/domain/home_insights.dart`). "Mis cuentas" is
  hidden by default (home config v2).
- **Registro rápido** opens full screen (`QuickAddPage`, Apple Cash style):
  - a large centred amount;
  - a borderless keypad;
  - the account as a pill;
  - a row of category chips ordered by use (`orderByUse`), plus "Todas";
  - "⋯" for transfer, goal, subscription and the full form.

  Saving without a category opens the full category picker first.
- **Bell** opens a glass bottom sheet with "Hoy" and "Esta semana". It lists
  the month prediction, budgets at 80 % or more, and payments in the next
  7 days (`buildNotices`). Swipe left or tap "Limpiar" to dismiss. Dismissed
  ids are kept in LocalPrefs.
- **Perfil** follows Apple Settings:
  - a centred avatar with "Editar perfil";
  - three stat pills (racha, movimientos, ahorro; the savings rate shows "—"
    without income);
  - grouped lists with solid colour tiles;
  - a final group with "Cargar datos de ejemplo" and "Cerrar sesión".
- **Coach** is one scroll:
  - a large score ring with its level;
  - the four factors as labelled bars, plus the weakest-factor advice;
  - "Lo importante hoy";
  - "Herramientas" (Proyección, Time Machine);
  - "Tu mes en detalle".
- **Plan** shows budgets and goals as two-column grids of rings, with a "+"
  tile at the end. Each has a summary card on top: "Te quedan $X en
  <mes>" for budgets, "Ahorrado en metas" for goals.
- **Inicio** no longer shows budgets (home config v3); they live in Plan.
  "Más" (next to Importar) opens a glass sheet with a 3-column icon grid.
- **Recientes** groups movements by day (Revolut style): one glass card per
  day with the day's net in the header (`groupByDay`, `home/domain/day_groups.dart`).
  **Movimientos** (full list) has an always-visible search pill, Entró/Salió
  totals, category chips and pinned day headers.
- **Detalle de movimiento** is a glass receipt: large glyph and amount,
  then Categoría, Subcategoría, Cuenta, Fecha, Hora, Nota; Editar/Eliminar.
- **Racha**: a breathing gradient flame (respects reduced motion), the
  current streak (`currentStreakProvider`, 0 once a day is missed), and a
  month calendar of days with movements (`streak_calendar.dart`).
- **Suscripciones, Préstamos, Recurrentes** share one pattern, "Resumen +
  lista": a `VxSummaryCard` (al mes / balance neto / neto al mes, marked
  Estimado for recurring), then grouped lists (Próximos 7 días · Más
  adelante · En pausa; or Me deben · Debo · Saldados). A tap opens a glass
  detail sheet holding every action (pay, edit, pause, delete). Pure logic:
  `subscription_summary.dart`, `loan_list.dart`, `recurring_summary.dart`,
  `core/utils/due_label.dart`.
- **Calendario** is "Mes + agenda": a glass month grid (swipe or arrows;
  dots: income, expense, scheduled), month totals, then the selected day's
  agenda — "Programado" (subscriptions, recurring rules and loan due dates
  projected by `calendar/domain/scheduled_events.dart`, labelled as not yet
  movements) and the day's movements.
- **Categorías** is a 3-column grid of glass glyphs (Gastos / Ingresos). A
  tap opens a sheet with Editar/Eliminar and the subcategories (add, edit,
  delete, drag to reorder); "Ordenar" switches to a draggable list; the last
  cell creates a category.
- **Ajustes** and its sub-pages use `VxPageHeader` and `VxSettingsSection`
  like Perfil.
- **Detalle de cuenta**: the Wallet card (Hero), circle actions, "Este
  mes", "En qué se va" (exact per-category totals, `accounts/domain/account_breakdown.dart`)
  and movements grouped by day in glass cards, as in Recientes (transfers too).
- **Detalle de meta**: a large progress ring, "Ahorra al mes" (rounded up to
  the cent, `goals/domain/goal_plan.dart`; none once the deadline has
  passed), and "Aportes". The contribution history is recorded from this
  version on (LocalPrefs `goal_contributions_v1`, no schema change); savings
  already in a goal before that are shown as one line without detail.
- **Retos**: "En curso" as a `VxCarousel` of tall cards (check-in button,
  streak, completion, time bar), the month heatmap, then "Terminados" as a
  list. **Educación**: the tip of the day, then one carousel per topic.
- **Importar CSV**: glass header plus a numbered step bar (Archivo → Ajustes
  → Revisar) that fills as you advance; the start screen is one glass card
  with the two actions.

- **Time Machine**: amount card with suggestions (top expenses of the last
  90 days), a hero "En N años podrían ser" with an Estimado badge and the
  growth curve, then a vertical timeline of glass cards (Hoy, 1, 3, 5, 10,
  20 años; a tap selects the horizon). Math in `coach/domain/time_machine.dart`.
- **Detalle de inversión**: "Valor actual" hero with its provenance badge
  and metrics, then Posiciones, Rendimientos and Movimientos as Settings
  groups. Import / archive / delete live in an "Opciones" sheet; "Registrar"
  is a pill at the bottom.
- **Login, bloqueo, onboarding, splash**: the page background, a centred
  `VxLogoMark`, one glass group of `VxGlassField`s and a white
  `VxPillButton`. The PIN pad (lock screen and Seguridad) uses glass circle
  keys.
- **Form sheets** (metas, aporte, cuentas, corrección de saldo,
  transferencia, presupuesto, suscripciones, préstamos y abonos,
  recurrentes, retos, categorías, subcategorías, inversiones, PIN y
  contraseña, conexión del servicio, nota) follow the forms pattern above.

## Signature interactions

- **Wallet stack (Cuentas).**
  - Cards are 350:212 with a gradient skin derived from the account colour,
    a highlight, rings and grain. They are stacked 62 px apart.
  - Pulling the page down fans them apart with a rubber band
    (`walletFanFraction`), and they spring back with the page.
  - **Flip.** A tap turns the card in 3D to its back (`AccountCardBack`):
    this month's income and expenses (from `accountMonthSummary`,
    unit-tested), the last movement and a white "Ver cuenta" pill. Tapping
    the back turns it to the front. One card is flipped at a time.
  - "Ver cuenta" turns the card to its face, then the other cards drop and
    the card flies (Hero) into the account detail.
  - **Swipe.** Swiping a card sideways uncovers its actions on a glass band:
    left opens Transferir from that account, right opens Agregar in it.
    - The card follows the finger up to 88 px, then resists
      (`walletSwipeOffset`).
    - Crossing the threshold vibrates and fills the glyph with the accent.
    - Releasing past it opens the action through
      `requestShell(..., accountId:)`.
  - **Rolodex.** Scrolling the page flips through the cards. One card at a
    time opens whole in a window that stays still on screen
    (`walletRolodexFocus` / `walletRolodexTops`); a passed card tips back and
    shrinks a little. The stack's height is constant, so scrolling never
    jumps.
  - **Drag to reorder.** Long-press a card and drag it. The stack closes to
    62 px slots, the held card lifts with a shadow, and the others glide out
    of the way (`walletRankWhileDragging`). Release persists through
    `AccountsNotifier.reorder` (remove, then insert).
  - **Screen readers.** "Mover arriba" and "Mover abajo" custom actions do
    the same.
  - The old "Ordenar cuentas" sheet is gone. "Administrar cuentas" is the
    tune button in the Cuentas header.
- **Inicio cover.** Either generated accent light with grain, or the user's
  own photo, darkened. The photo is copied into the app's documents folder
  and never leaves the device. The cover moves with parallax and fades as
  the page scrolls.
- **Odometer.** Hero balances roll only the digits that change.

## Known gaps

- Invertir has no value-over-time chart and no 1M/3M/1A period chips: there
  is no stored portfolio history to draw honestly. Its hero, metrics,
  distribution and positions are restyled.
- Still migrated only mechanically (glass cards and new tokens, layout
  unchanged): Presupuesto and Metas internals, Coach details, the challenge
  detail and the Importar configure/review steps. The full add/edit
  transaction form (`add_transaction_page.dart`) keeps its own layout.
- Light mode uses a lighter aurora and white glass. It has had no full visual
  pass on a device.

## Theme-aware tints: `ink(alpha)`

`context.colors.ink(a)` gives a translucent foreground color: white on dark,
the light-theme text color on light. Use it for hairlines, chip fills,
dividers and pressed states instead of `Colors.white.withValues(alpha: a)`,
which disappears on light backgrounds. 59 such tints across 14 files were
migrated.

**Allowed exceptions** (`Colors.white` or `Colors.black` kept on purpose):
- content on a brand surface that is dark in both themes, such as the
  account cards, the `financial_card` gradient, or the white primary button
  (black label);
- the startup error screen in `main.dart`, drawn before the theme exists;
- black shadows and scrims;
- high-alpha white text or icons on brand-colored chips.

## Radii

Use `AppRadii`: xs 6 · sm 10 · md 14 · lg 16 · xl 22 · pill 100. 205
literals were snapped to the nearest token (5–8 → xs, 9–12 → sm, 13–15 → md,
16–18 → lg, 20–24 → xl).

**Allowed exceptions:**
- micro radii of 2–4 px on progress bars, dots and handles (about 51 uses),
  where a token would change their shape;
- the splash screen's decorative shapes.

## App icon and splash

- **Generator.** `tool/brand/make_icons.py` (PIL) draws the mark with the
  same geometry as `VxLogoMark`: a glass tile with radius 0.3 of its side,
  with the `VxCheckPainter` check in its centred half, on the Ion aurora.
- **Files.** Outputs go to `assets/icon/`:
  - `app_icon.png`: legacy and iOS, opaque;
  - `app_icon_background.png` and `app_icon_foreground.png`: the Android
    adaptive icon;
  - `splash_tile.png` (4x) and `splash_android12.png`.
- **Regenerating.** Rerun the script, then `dart run flutter_launcher_icons`
  and `dart run flutter_native_splash:create`.
- **Splash.** The native splash shows only the tile on `#09090F`
  (`AppColors.splashBase`). The app's splash continues it in place: the
  aurora of the chosen colour fades in, the check draws itself
  (`VxLogoMark.checkProgress`), then "Vexa" fades in while the tile rises.
  With reduced motion the finished mark appears at once.

## Palette

Product colors come from `AppColors` and `VexaColors`. The off-palette
indigo used by Loans (`#6366F1`, `#8183F4`) was replaced with `petroleum` and
`petroleumLight`. User-selectable color lists (account and category colors)
are user data and stay as they are. The swatch grid (`kVxPalette`,
`vx_forms.dart`) offers 26 colours with no violet, after each list's own
colours.
