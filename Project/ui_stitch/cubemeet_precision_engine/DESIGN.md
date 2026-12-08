---
name: CubeMeet Precision Engine
colors:
  surface: '#f8f9ff'
  surface-dim: '#cbdbf5'
  surface-bright: '#f8f9ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#eff4ff'
  surface-container: '#e5eeff'
  surface-container-high: '#dce9ff'
  surface-container-highest: '#d3e4fe'
  on-surface: '#0b1c30'
  on-surface-variant: '#434655'
  inverse-surface: '#213145'
  inverse-on-surface: '#eaf1ff'
  outline: '#737686'
  outline-variant: '#c3c6d7'
  surface-tint: '#0053db'
  primary: '#004ac6'
  on-primary: '#ffffff'
  primary-container: '#2563eb'
  on-primary-container: '#eeefff'
  inverse-primary: '#b4c5ff'
  secondary: '#712ae2'
  on-secondary: '#ffffff'
  secondary-container: '#8a4cfc'
  on-secondary-container: '#fffbff'
  tertiary: '#4d556b'
  on-tertiary: '#ffffff'
  tertiary-container: '#656d84'
  on-tertiary-container: '#eef0ff'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#dbe1ff'
  primary-fixed-dim: '#b4c5ff'
  on-primary-fixed: '#00174b'
  on-primary-fixed-variant: '#003ea8'
  secondary-fixed: '#eaddff'
  secondary-fixed-dim: '#d2bbff'
  on-secondary-fixed: '#25005a'
  on-secondary-fixed-variant: '#5a00c6'
  tertiary-fixed: '#dae2fd'
  tertiary-fixed-dim: '#bec6e0'
  on-tertiary-fixed: '#131b2e'
  on-tertiary-fixed-variant: '#3f465c'
  background: '#f8f9ff'
  on-background: '#0b1c30'
  surface-variant: '#d3e4fe'
typography:
  display-lg:
    fontFamily: Geist
    fontSize: 36px
    fontWeight: '700'
    lineHeight: 44px
    letterSpacing: -0.03em
  display-lg-mobile:
    fontFamily: Geist
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 36px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Geist
    fontSize: 28px
    fontWeight: '600'
    lineHeight: 36px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Geist
    fontSize: 22px
    fontWeight: '600'
    lineHeight: 28px
    letterSpacing: -0.015em
  headline-sm:
    fontFamily: Geist
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
    letterSpacing: -0.01em
  title-md:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '600'
    lineHeight: 22px
    letterSpacing: -0.01em
  body-lg:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
    letterSpacing: 0em
  body-md:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
    letterSpacing: 0em
  body-sm:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
    letterSpacing: 0em
  label-lg:
    fontFamily: Geist
    fontSize: 14px
    fontWeight: '500'
    lineHeight: 20px
    letterSpacing: -0.005em
  label-md:
    fontFamily: Geist
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.02em
  label-xs:
    fontFamily: Geist
    fontSize: 11px
    fontWeight: '600'
    lineHeight: 14px
    letterSpacing: 0.04em
  timer-display:
    fontFamily: Geist
    fontSize: 32px
    fontWeight: '700'
    lineHeight: 36px
    letterSpacing: -0.02em
  timer-table:
    fontFamily: Geist
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-desktop: 1.5rem
  margin: 1rem
  margin-tablet: 1.5rem
  margin-desktop: 2rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
  space-2xl: 3rem
---

## Brand & Style

This design system establishes a high-performance, tournament-grade digital operating environment for speedcubing organizers, delegates, judges, and competitors. The aesthetic rejects playful novelty in favor of athletic data density, stopwatch exactitude, and administrative clarity—merging the surgical utility of Linear with the institutional trust of financial dashboards.

### Emotional Architecture
- **Surgical Precision:** Every millisecond, penalty, and standing is presented with absolute visual integrity. Zero ambiguity in numerical data.
- **Calm Under Pressure:** High-throughput tournament venues are chaotic. The interface provides an unyielding, high-legibility anchor with low cognitive friction.
- **Disciplined Density:** Maximum functional surface area without visual clutter. Compact layouts respect tournament organizers who manage multi-stage brackets on laptop displays.

### Visual Foundations
The design language combines crisp 1px borders, subtle ambient surface lifts, and rigid tabular typography. Flat white structural planes sit atop a cool slate canvas (`#F8FAFC`), framing high-contrast data rows, micro-badges, and live tournament states.

## Colors

The palette establishes an uncompromising functional hierarchy. Systematic contrast ratios meet WCAG AAA standards across core data surfaces.

### Core Swatches
- **Primary Action (`#2563EB` / Hover `#1D4ED8`):** Authoritative royal blue reserved strictly for primary system triggers, final step confirmations, and primary selection states.
- **Recorder & Scramble Accent (`#7C3AED`):** Violet accent reserved exclusively for active live states: live timer data entry, active station management, and digital judge terminal actions.
- **Deep Slate Text (`#0F172A`):** Ultra-high contrast primary typography for competitor names, seed numbers, and time displays.
- **Subdued Slate (`#64748B`):** Secondary metadata, column headers, WCA IDs, and contextual guidance.
- **Structural Border (`#E2E8F0`):** Single-pixel perimeter definitions for cards, table dividers, input fields, and sidebars.
- **Canvas Base (`#F8FAFC`):** Low-strain, neutral cool background providing contrast for layered white cards.
- **Surface Pure (`#FFFFFF`):** High-clarity foreground panels, cards, data grids, and modals.

### Status & Verification Roles
- **Success (`#15803D` on `#F0FDF4`, border `#BBF7D0`):** Validated results, WCA-compliant times, and the `Schválena` status.
- **Warning (`#B45309` on `#FFFBEB`, border `#FDE68A`):** Penalties (`+2`), provisional results, schedule delays, and `Čeká na schválení`.
- **Destructive / Error (`#B91C1C` on `#FEF2F2`, border `#FECACA`):** Disqualifications (`DNF`), non-starts (`DNS`), inspection violations, and `Zamítnuta`.
- **Live / In Progress (`#7C3AED` on `#F5F3FF`, border `#DDD6FE`):** Currently running heats, active rounds, and `Probíhající`.
- **Neutral Closed (`#475569` on `#F1F5F9`, border `#CBD5E1`):** Concluded brackets and `Uzavřena`.

## Typography

The type stack is engineered for speed, scanning, and numerical comparison. It pairs **Geist** for headlines, badges, and all numerical/tabular readouts with **Inter** for contextual copy, micro-labels, and standard body text.

### Strict Tabular Rule
All timestamps (`ss.hh`, `m:ss.hh`), rankings (`#1`, `#124`), seed times, attempt columns (`Pokus 1`–`Pokus 5`), and delta calculations must mandate:
```css
font-variant-numeric: tabular-nums lining-nums;
font-feature-settings: "tnum" 1, "lnum" 1;
```
This guarantees strict vertical decimal point alignment in dense leaderboards without horizontal shifting during live entry.

### Language Localization (Czech)
All diacritics (`ě, š, č, ř, ž, ý, á, í, é, ú, ů, ť, ď, ň`) render natively within Geist and Inter without vertical line-height displacement or baseline distortion.

## Layout & Spacing

A disciplined **8-pixel grid** governs all spatial relationships. Every margin, padding, structural height, and gap is a direct multiple of 4px or 8px.

### Layout Blueprints
- **Organizer Admin Layout:**
  - Sidebar: Fixed width of `250px`, pinned left, 100vh height, full border right `1px solid #E2E8F0`.
  - Main Canvas: Fluid width with a max container ceiling of `1600px` for high-resolution monitors.
  - Sub-navigation Header: Height `56px`, sticky top, background `#FFFFFF` with low-opacity backdrop blur.
- **Public Results Portal:**
  - Header: Pinned top navigation, height `64px`, fixed content wrapper max-width `1280px`.
  - Content Zone: Centralized fixed-grid with horizontal page margin `2rem` (desktop) and `1rem` (mobile).

### Responsive Breakpoints & Adaptive Rules
- **Mobile (< 768px):** Sidebar collapses into a slide-over off-canvas drawer. Leaderboard tables scroll horizontally with sticky left columns for competitor rank and name. Action targets maintain a minimum interactive height of `44px`.
- **Tablet (768px – 1023px):** Admin sidebar collapses to a narrow icon-only `64px` rail or persists as a header secondary bar. Data grids drop secondary statistical columns (e.g., standard deviation).
- **Desktop (1024px+):** Full 250px structural sidebar, comprehensive multi-column attempt breakdown, live split-pane entry views.

## Elevation & Depth

This system avoids expressive drop shadows in favor of a low-elevation, perimeter-defined structural hierarchy inspired by modern developer consoles.

### Layer Architecture
- **Layer 0 (Canvas Base):** Surface color `#F8FAFC`. Zero elevation.
- **Layer 1 (Cards, Tables, Panels):** Surface `#FFFFFF`, wrapped in a crisp `1px solid #E2E8F0` border, backed by a micro-ambient shadow: `0 1px 2px 0 rgba(15, 23, 42, 0.04)`.
- **Layer 2 (Dropdowns, Flyouts, Popovers):** Surface `#FFFFFF`, border `1px solid #E2E8F0`, ambient lift: `0 4px 12px 0 rgba(15, 23, 42, 0.08)`.
- **Layer 3 (Modals & Dialogs):** Surface `#FFFFFF`, border `1px solid #CBD5E1`, heavy focus shadow: `0 12px 32px -4px rgba(15, 23, 42, 0.16)`. Accompanied by a canvas scrim backdrop: `rgba(15, 23, 42, 0.45)` with `backdrop-filter: blur(4px)`.
- **Interactive State Lift:** Hovered actionable table rows and interactive card surfaces avoid dramatic elevation leaps; they respond through crisp tint changes (`#F1F5F9`) and border focus rings.

## Shapes

The geometric framework balances humanized enterprise design with strict structural utility. 

### Geometric Rules
- **Base Components (Inputs, Buttons, Segmented Controls, Chips):** Radius is strictly **8px** (`rounded-md`). This creates compact visual cohesion across densely packed forms.
- **Containers & Surface Panels (Cards, Modals, Tables, Group Boxes):** Radius is strictly **12px** (`rounded-lg`). Provides distinct separation between content pods.
- **Discipline & Status Pills:** Full radius **9999px** (`rounded-full`) for high scan-rate micro-tags and indicator badges.
- **Data Table Cells:** Internal cell corners remain **0px**, with outer container boundaries clipped to **12px**.

## Components

### 1. Buttons & Action Triggers
- **Primary Action:** Background `#2563EB`, text `#FFFFFF`, height `40px` (desktop) / `44px` (mobile), horizontal padding `16px`, radius `8px`. Hover: `#1D4ED8`. Focus: `box-shadow: 0 0 0 2px #FFFFFF, 0 0 0 4px #2563EB`. Label example: `Uložit výsledek`.
- **Secondary Action:** Background `#FFFFFF`, border `1px solid #E2E8F0`, text `#0F172A`. Hover: `#F8FAFC`, border `#CBD5E1`. Label example: `Exportovat do WCA`.
- **Destructive Action:** Background `#FEF2F2`, border `1px solid #FECACA`, text `#B91C1C`. Hover: `#FEE2E2`. Label example: `Diskvalifikovat (DQ)`.
- **Compact Table Button:** Height `32px`, padding `8px 12px`, typography `label-md`.

### 2. Status Badges & Discipline Pills
- **Tournament Status Badges (`rounded-full`, font-size `11px`, font-weight `600`, padding `2px 8px`):**
  - `Čeká na schválení`: Background `#FFFBEB`, text `#B45309`, border `1px solid #FDE68A`.
  - `Schválena`: Background `#F0FDF4`, text `#15803D`, border `1px solid #BBF7D0`.
  - `Zamítnuta`: Background `#FEF2F2`, text `#B91C1C`, border `1px solid #FECACA`.
  - `Probíhající`: Background `#F5F3FF`, text `#7C3AED`, border `1px solid #DDD6FE`, with pulsing 6px dot indicator.
  - `Uzavřena`: Background `#F1F5F9`, text `#475569`, border `1px solid #CBD5E1`.
- **Discipline Selection Pills:**
  - Unselected: Background `#FFFFFF`, border `1px solid #E2E8F0`, text `#64748B`.
  - Active: Background `#0F172A`, border `1px solid #0F172A`, text `#FFFFFF`, weight `600`.
  - Labels: `3x3x3 Kostka`, `2x2x2 Kostka`, `4x4x4 Kostka`, `Pyraminx`, `Megaminx`, `3x3x3 Jednou rukou (OH)`.

### 3. Time Entry Inputs & Result Badges
- **Numeric Time Input Field:**
  - Height `40px`, tabular font family `Geist`, font size `16px`, text align `right`, padding `0 12px`.
  - Mask format: `00:00.00` or `00.00`.
- **Modifier Fast-Toggle Tags:** Segmented buttons attached to the time field for instantaneous penalty assignment:
  - `OK` (Default neutral: text `#64748B`)
  - `+2` (Active: Background `#FFFBEB`, border `#B45309`, text `#B45309`)
  - `DNF` (Did Not Finish — Active: Background `#FEF2F2`, border `#B91C1C`, text `#B91C1C`)
  - `DNS` (Did Not Start — Active: Background `#F1F5F9`, border `#475569`, text `#475569`)

### 4. Leaderboards & Data Tables
- Container: Surface `#FFFFFF`, border `1px solid #E2E8F0`, border-radius `12px`, overflow hidden.
- Table Header (`<thead>`): Height `36px`, background `#F8FAFC`, border-bottom `1px solid #E2E8F0`, typography `label-xs`, uppercase, tracking `0.04em`, text `#64748B`.
- Header Columns: `Pořadí`, `Soutěžící`, `WCA ID`, `Pokus 1`, `Pokus 2`, `Pokus 3`, `Pokus 4`, `Pokus 5`, `Průměr (Ao5)`, `Nejlepší`.
- Table Rows (`<tr>`): Height `48px`, border-bottom `1px solid #F1F5F9`. Alternating row hover: `#F8FAFC`.
- Trimmed Times Display: For Ao5 calculations, the fastest and slowest times discarded from the average are rendered in secondary slate with a strikethrough: `(~~11.42~~)`.

### 5. Stepper & Round Setup Indicator
- Horizontal track indicating competition stage progression:
  - Steps: `1. Registrace` -> `2. Rozlosování skupin` -> `3. Probíhá kolo` -> `4. Ověření výsledků` -> `5. Postupující`.
  - Active step marked with a `#2563EB` solid pip and bold label; completed steps feature a `#15803D` checkmark icon.

### 6. Confirmation & Penalty Modals
- Width `480px`, radius `12px`, padding `24px`.
- Distinct warning strip on upper border for critical actions (e.g., incident reviews, delegate interventions).
- Primary actions right-aligned: `Zrušit` (Secondary outlined) paired with `Potvrdit výsledek` (Primary Blue) or `Udělit penalizaci` (Destructive Red).