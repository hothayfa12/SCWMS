# 05 — Live Chrome Browser & Responsive Verification Results (`2026-12-24`)

> **Execution Tool:** Python Playwright driving real local Google Chrome (`headless=True`) against production Flutter Web (`http://localhost:8072`, `USE_FIXTURES=false`) connected to live Spring Boot `4.0.10` (`http://localhost:8070`) + Docker MySQL `8.4` + Docker MongoDB `8.0`.
> **Raw Sanitized Evidence:** `evidence/live_browser_results_20261224.json`, `evidence/live_browser_deep_20261224.json`, `screenshots/*.png` (`20` fresh screenshots).

---

## 1. Runtime Health Summary (Combined Suite A + Suite B)

| Metric | Suite A (`phase2_playwright_live_qa.py`) | Suite B (`phase2_playwright_deep_verify.py`) | Verdict |
|---|---:|---:|---|
| **JavaScript / Flutter `pageErrors`** | `0` | `0` | **PASS** |
| **Unexpected HTTP `>= 400` Responses** | `0` | `0` | **PASS** |
| **Flutter `RenderFlex overflowed` Warnings** | `0` | `0` | **PASS** |
| **Expected Initial Unauth `/me` `401` Checks** | `4` (1 per fresh browser context) | `2` (1 per fresh context) | Expected behavior |
| **Fresh Screenshots Captured** | `15` (`01`–`15`) | `5` (`16`–`20`) | **20 PNGs verified** |

---

## 2. Responsive Viewport Matrix (All 7 Required Widths)

| Viewport (`W × H`) | Sidebar Mode (`DESIGN.md`) | Dashboard Overflow (`px`) | Purchase Orders Overflow (`px`) | Screenshot | Status |
|---|---|---:|---:|---|---|
| `1920 × 1080` | Expanded desktop (`248px`) | `0` | `0` | `08_responsive_1920px.png` | **PASS** |
| `1440 × 900` | Expanded desktop (`248px`) | `0` | `0` | `01_admin_dashboard_1440.png` | **PASS** |
| `1280 × 800` | Compact desktop (`216px`) | `0` | `0` | Checked live | **PASS** |
| `1024 × 768` | Compact desktop (`216px`) | `0` | `0` | `08_responsive_1024px.png` | **PASS** |
| `768 × 1024` | Collapsed icon rail (`72px`) | `0` | `0` | `08_responsive_768px.png` | **PASS** |
| `390 × 844` | Mobile slide-out `Drawer` | `0` | `0` | Checked live | **PASS** |
| `360 × 800` | Mobile slide-out `Drawer` | `0` | `0` | `08_responsive_360px.png` | **PASS** |

---

## 3. Verified Real Chrome End-to-End Interactive Flows

1. **FE-01 Draft Purchase Order Create → `S09 Edit Order` → `S08 Edit Mode` → Save → Reload Persistence:**
   - PO created `PO #15` (`#/purchase-orders/15`) via `S08 Save Draft`, saw `Edit Order` on `S09` (`11_s09_draft_with_edit_order_btn.png`), opened prefilled `S08 Edit Mode` (`12_s08_edit_po_mode_prefilled.png`), clicked `Save Changes`, reloaded the browser, and confirmed persistence!
2. **FE-01 Approved Purchase Order Edit → Amber Re-Approval Warning → Reset to `DRAFT`:**
   - PO opened approved `PO #11` (`AWAITING_CONFIRMATION`), clicked `Edit Order`, saw amber warning banner (`17_s08_edit_approved_po_warning.png`), clicked `Save Changes`, and landed back on `S09` showing status `Draft`, Stepper `1. Draft`, `Submit for Approval`, and confirmation SnackBar (`18_s09_post_edit_reset_to_draft.png`)!
3. **Forced First-Login Password Change (`S01-Force`) → Relogin → Profile Edit → Dark Mode Reload Persistence → Sign Out:**
   - Newly created temp user logged in via `S01` → automatically redirected to `#/force-password-change` (`19_s01_force_password_change.png`) → updated password → returned to `#/login` → logged in with new password → edited Full Name on `S25` (`Profile updated successfully.`) → switched to `Security` tab → saved Dark Mode (`Preferences saved.`) → reloaded browser → confirmed persisted name (`20_s25_dark_mode_and_profile_persisted.png`) → clicked `Sign Out` → returned cleanly to `#/login`!
4. **Role-Based Direct URL Blocking:**
   - `ADMIN` → `#/purchase-orders/9/edit` → `#/forbidden` (`02_admin_forbidden_po_edit.png`)
   - `PO` → `#/employees` → `#/forbidden`
   - `WO` → `#/suppliers` and `#/purchase-orders/9/edit` → `#/forbidden`
   - `SO` → `#/purchase-orders` → `#/forbidden`
5. **Visual Defect Caught & Fixed During Browser QA (`FE-UI-01`):**
   - Screenshot `09_po_dashboard_1440.png` revealed slight right-edge clipping of `Awaiting Confirmation` in `S02-PO` `Open Purchase Orders`. Fixed in `dashboard_screen.dart` and re-verified cleanly in `16_s02_po_fixed_table_1440.png`.
