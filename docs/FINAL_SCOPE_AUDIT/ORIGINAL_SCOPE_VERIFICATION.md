# 01 — Original Scope & Responsibility Verification

> **Audit Date:** 2026-12-24
> **Repository:** `https://github.com/hothayfa12/SCWMS`
> **Audited Branch / Commits:** Local `feature/flutter-frontend` (`HEAD: 88c4c441f1bd0f7f579b361a09dcd0f462614835` + uncommitted local audit fixes) vs. `origin/main` (`989c6cb9a689febd2745bf756e21e6c41bbcf384`) and `origin/feature/backend-integration` (`f2e0dea7e969dffbf59b11cfc6babf59a8acbcc0`).

---

## 1. Source of Truth Document Availability Check

| Document Requested | Status | Exact Verified Location |
|---|---|---|
| `SCWMS_PRD_SRS_v1.0.pdf` (Original PRD/SRS PDF) | **FOUND** | `SCWMS_DESIGN_HANDOFF/docs/SCWMS_PRD_SRS_v1.0.pdf` (10 pages, read in full) |
| `BRD.md` | **FOUND** | Workspace root `BRD.md` (71 lines) |
| `SRS.md` | **FOUND** | Workspace root `SRS.md` (123 lines) |
| `API_CONTRACT.md` | **FOUND** | Workspace root `API_CONTRACT.md` (175 lines) |
| `DATA_MODEL.md` | **FOUND** | Workspace root `DATA_MODEL.md` (53 lines) |
| `agent.md` | **FOUND** | `SCWMS_DESIGN_HANDOFF/docs/agent.md` (485 lines) |
| `SCREEN_MANIFEST.json` | **FOUND** | `SCWMS_DESIGN_HANDOFF/SCREEN_MANIFEST.json` (35 approved screens) |
| `SCWMS_DESIGN_HANDOFF` | **FOUND** | Workspace folder `SCWMS_DESIGN_HANDOFF/` (35 HTML + 35 PNGs + responsive previews) |
| `PROGRESS.md` | **FOUND** | `SCWMS/PROGRESS.md` *(Note: stale `2026-12-22` status)*, `SCWMS_DESIGN_HANDOFF/docs/PROGRESS.md`, `UIUX/PROGRESS.md` |
| `README.md` | **FOUND** | `SCWMS/README.md`, `SCWMS/frontend/README.md` |
| `REQUIREMENTS_COVERAGE_MATRIX.md` | **FOUND** | `SCWMS/docs/REQUIREMENTS_COVERAGE_MATRIX.md` *(Note: stale `2026-12-22` status)* |
| `DEMO_WORKFLOW.md` | **FOUND** | `SCWMS/docs/DEMO_WORKFLOW.md` |
| `TEAM_INTEGRATION_GAPS.md` | **FOUND** | `SCWMS/docs/TEAM_INTEGRATION_GAPS.md` |
| **`DECISIONS_AND_TESTS.md`** | **MISSING** | **Explicitly absent** from both workspace root and Git repository (`SCWMS/`). Referenced in `BRD.md:71` (`"انظر DECISIONS_AND_TESTS.md لحسم البنود المختلف عليها"`), meaning no formal signed decision log exists to officially drop PRD items. |

---

## 2. Documentary Answers to Scope Questions

### Q1. Was the original scope ADMIN only, or all four roles?
- **Verdict: ALL FOUR ROLES (`ADMIN`, `PO`, `WO`, `SO`) in ONE unified Flutter Web application — NEVER ADMIN-only.**
- **Documentary Evidence:**
  - `SCWMS_PRD_SRS_v1.0.pdf`, Page 1 (`02 | المستخدمون ومسؤولياتهم`): Defines all 4 roles (`Administrator`, `Procurement Officer`, `Warehouse Officer`, `Sales Officer`).
  - `SCWMS_PRD_SRS_v1.0.pdf`, Page 3 (`قواعد تجربة المستخدم`): *"واجهة موحدة للموظفين تتغير قوائمها وإجراءاتها حسب الصالحيات، بدلاً من أربع واجهات مستقلة."*
  - `agent.md:91–93`: *"One shared application, app shell and page component library. Role and warehouse scope control what is visible and actionable; do not create four separate applications. Roles: Administrator (Admin), Procurement Officer (PO), Warehouse Officer (WO), Sales Officer (SO)."*
  - `BRD.md:64`: *"تشغيل أربعة حسابات بأدوار مختلفة وإظهار الوظائف الملائمة لكل دور، ورفض الوصول المحظور من الخادم."*
  - `SCREEN_MANIFEST.json`: Includes 4 dedicated Dashboard variants (`S02`, `S02-PO`, `S02-WO`, `S02-SO`) plus operational screens across all 4 roles (`S01`–`S25`).
  - *(Note: The only place "Admin Dashboard only" appeared was `agent.md:473–483` `# Initial Assignment — G01 Foundation only`, which was merely the **first Stitch design checkpoint** before proceeding to Groups `G02`–`G12`!)*

### Q2. Was the responsibility UI design only, or complete Flutter Frontend development?
- **Verdict: COMPLETE Flutter Web Frontend development (UI Design + Flutter/Dart Implementation + Frontend Testing + REST API Integration).**
- **Documentary Evidence:**
  - `SCWMS_PRD_SRS_v1.0.pdf`, Page 8 (`أدوات وبيئة التطوير`): Assigns `Frontend C` to `Flutter SDK + Dart`, `VS Code / IntelliJ`, `Chrome / Edge`, `Docker` (for full testing), and `Postman / Bruno`.
  - `agent.md:29`: *"Project owner: UX/UI, Google Stitch design, Flutter Web development, frontend testing and REST API integration."*
  - `BRD.md:18`: *"Frontend: UX/UI وFlutter Web واختبارات الواجهة والربط عبر API."*
  - `agent.md:442`: Full roadmap ends at `11 Flutter architecture → 12 Flutter UI with mock data → 13 REST API integration → 14 Testing`.

### Q3. Was live Backend API integration included?
- **Verdict: YES — mandatory.**
- **Documentary Evidence:**
  - `SCWMS_PRD_SRS_v1.0.pdf`, Page 9: *"وواجهة Flutter Web مستقلة تتواصل معه عبر REST/JSON."*
  - `agent.md:29,46`: *"REST API integration"* and *"Do not connect Flutter directly to either database."*
  - `BRD.md:65`: *"عرض دورة شراء واعتماد واستلام ثم بيع وحجز وإرسال وتسليم لمنتج واحد عبر واجهات حقيقية وبيانات مشتركة."*

### Q4. Were frontend tests included?
- **Verdict: YES — mandatory.**
- **Documentary Evidence:**
  - `agent.md:29` (*"frontend testing"*), `BRD.md:18` (*"واختبارات الواجهة"*), `SRS.md NFR-08` (*"Unit/Integration/Security tests"*).

### Q5. Which features were MANDATORY vs. CONDITIONAL / DEFERRED / OUT OF SCOPE?
- **Mandatory Core Features (`SRS §2 FR-A01..FR-U02`, `BRD §3 Core`, `agent.md §02`):**
  1. Authentication, Session/CSRF, Forced Password Change, My Account (`S01`, `S01-Force`, `S25`, `S25-Dialog`) — `FR-A01`, `FR-A02`.
  2. Role-Specific Live Dashboards (`S02`, `S02-PO`, `S02-WO`, `S02-SO`) — `FR-D01`.
  3. Products, Categories, Units CRUD + Search/Filter/Sort/Pagination (`S03`, `S03-Dialog`, `S04`) — `FR-P01`, `FR-P02`.
  4. Suppliers & Supplier-Product Offers (`S05`, `S05-Dialog`, `S06`, `S06-Dialog`) — `FR-SU01`, `FR-SU02`.
  5. Purchase Orders lifecycle: Create, **Edit/Revise + Re-Approval on Post-Approval Change**, Submit, Non-Creator Admin Approve/Reject, Supplier Confirm + ETA, Mark In Transit, Cancel, Goods Receiving (Accepted + Damaged), Payment Status (`S07`, `S08`, `S09`, `S09-Dialog`, `S12`) — `FR-PO01`–`FR-PO05`.
  6. Warehouses CRUD & Employee Assignment (`S10`, `S10-Dialog`, `S11`, `S11-Dialog`) — `FR-W01`.
  7. Read-Only Inventory Balances & Append-Only Stock Movements (`S13`, `S14`) — `FR-I01`, `FR-I02`.
  8. Customers & Delivery Addresses (`S15`, `S15-Dialog`, `S16`) — `FR-C01`.
  9. Sales Orders, Atomic Stock Reservation & Pre-Dispatch Cancel (`S17`, `S18`, `S19`) — `FR-SO01`, `FR-SO02`.
  10. Shipments (`Prepare → Dispatch → Deliver`, no double deduction) (`S20`, `S21`) — `FR-SH01`, `FR-SH02`.
  11. Role-Scoped Reports (`Inventory`, `Sales`, `Procurement`) & CSV Export (`S22`) — `FR-R01`.
  12. Admin Employee Management & Read-Only Audit Log (`S23`, `S23-Dialog`, `S24`) — `FR-U01`, `FR-U02`.
  13. University Rubric Additions (confirmed in user instructions): `>= 7` nav pages, Dashboard charts from real data, responsive design across desktop/tablet/mobile, form validation, and `>= 3` working Settings customizations (`Theme`, `Page Size`, `Table Density`).
- **Conditional / Deferred PRD Features (`SRS §6 FR-X01..FR-X09`, `agent.md §02`):**
  - `FR-X01`: Auto PDF generation, Gmail OAuth dispatch, inbound reply polling (Email log tab implemented; PDF & inbound replies not in backend).
  - `FR-X02`: Multi-currency exchange rate comparison (Backend `GET /exchange-rates` implemented; UI deferred in `agent.md:72`).
  - `FR-X03`: Partial receiving (**implemented**) vs. Purchase returns (**not implemented in backend**, deferred in `agent.md:73`).
  - `FR-X04`–`FR-X07`: Sales returns, inter-warehouse transfers, stocktaking/adjustments, automated replenishment (**not implemented in backend**, explicitly marked *"وظائف متقدمة"* in `PRD Page 5` and deferred in `agent.md:74–77`).
  - `FR-X08`: Bulk CSV Product Import (**backend implemented**, UI deferred in `agent.md:71`) vs. Report CSV Export (**implemented**).
  - `FR-X09`: User Preferences (`Theme`, `Page Size` **implemented in MongoDB**) vs. In-App Notifications (**no backend endpoint**, MongoDB collection seeded only).
- **Explicitly Out of Original v1 Scope (`SCWMS_PRD_SRS_v1.0.pdf` Page 6, `agent.md:85`, `BRD.md:39`):**
  - Customer/supplier self-service portals, real bank/online payments, full accounting, live GPS/fleet tracking, shelf/bin capacity management, barcodes/serial numbers, advanced AI demand forecasting, multi-company/multilingual UI, general-purpose email client, automated NLP reply interpretation.

### Q6. Were any original requirements officially removed by the team?
- **Verdict: NO formal written removal approval exists in the repository.**
- **Documentary Evidence:**
  - `BRD.md:71`: *"لم يُعتمد تقليص PRD من المدرس أو فريق Backend في المواد التي اطلعنا عليها... انظر DECISIONS_AND_TESTS.md لحسم البنود المختلف عليها."*
  - `DECISIONS_AND_TESTS.md` is **MISSING**.
  - However, `backend/docs/INTEGRATION.md:6` (committed by the Backend teammate on `origin/main`) documents an explicit technical scope decision on the backend side: *"Keep existing endpoints, session security, transactional inventory and outbox. No new notification, import-history or FX-cache feature."* — proving practical MVP alignment between Backend and Frontend on core modules while leaving formal professor/team sign-off undocumented.
