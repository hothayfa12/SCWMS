# SCWMS — UI/UX & Responsive Audit (`SCWMS_DESIGN_HANDOFF` Comparison)

- **Reference Source of Truth**: `SCWMS_DESIGN_HANDOFF` (35 approved designs + `DESIGN.md`)
- **Theme Alignment**: `Inter` typography, Primary `#2563EB`, Dark Sidebar `#0F172A`, Surface `#FFFFFF`, Canvas `#F8FAFC`, semantic status badges (`neutral`, `amber`, `green`, `red`, `purple`, `blue`, `indigo`).

---

## 1. Responsive Breakpoints Verified Live (`http://localhost:8072`)

| Viewport | Expected `DESIGN.md` Behavior | Observed Behavior | Status |
|---|---|---|---|
| **1440×1000** | Expanded `248px` dark sidebar, full multi-column KPI rows & data tables | Exact match; zero horizontal clipping on `S13`, `S16`, `S17`, `S19`, `S20`, `S21`, `S22`, `S23`, `S24` | **PASS** |
| **1280×900** | Compact `216px` sidebar, fluid cards & wrapped filter bars | Filter controls wrap cleanly; zero layout errors | **PASS** |
| **1024×900** | Compact `216px` sidebar, detail cards stack smoothly | Verified on `S21` & `S22`; action buttons wrap cleanly | **PASS** |
| **768×900** | Collapsed `72px` icon-only rail | Sidebar collapses cleanly to `72px` rail with tooltips | **PASS** |
| **390×844** | Mobile hamburger menu (`Open navigation`) + slide-out `Drawer` | Hamburger opens full `Navigation menu` Drawer (`My Account`, `Logout`, all role links) | **PASS** |

---

## 2. UI/UX Defects Found & Fixed During Audit

1. **KPI Card Overflow**: Fixed-height KPI cards replaced with `IntrinsicHeight` responsive rows across Dashboards & Reports (`S02`, `S22`).
2. **Table Right-Edge Clipping (`S20`, `S15`, `S17`)**: Reduced `columnSpacing` (`12px`), `horizontalMargin` (`12px`), and constrained long UUID order/shipment numbers with `TextOverflow.ellipsis` inside `EnterpriseTableContainer`.
3. **Missing `Damaged` Column (`S13`)**: Added `Damaged` numeric column to `InventoryScreen` so damaged stock (`2`) is directly visible alongside `Usable`, `Reserved`, `Available`, and `Incoming`.
4. **Detail Card Inner Padding (`S18`, `S19`, `S21`)**: Added `padding: const EdgeInsets.all(20)` to `SectionCard` instances containing key-value grids and forms.
5. **Dropdown Overflow**: Enforced `isExpanded: true` and `TextOverflow.ellipsis` across all `DropdownButtonFormField` controls.
6. **Stale Service Worker Cache**: Built with `--pwa-strategy=none` so updated bundles load immediately in Chrome.

---

## 3. Accessibility & UX States
- **Loading States**: Centered `CircularProgressIndicator` on all async views and inline button spinners on mutating submissions.
- **Empty States**: Consistent `EmptyStateBox` messages when filtered queries return 0 rows.
- **Error States**: Centralized `ErrorStateBanner` displaying backend error code, human-readable message, and `Retry` action.
- **Keyboard & Focus**: Standard Material focus rings, form validation on submit, and explicit confirmation dialogs before destructive/irreversible transitions (`Cancel`, `Reject`, `Disable`, `Dispatch`, `Deliver`).
