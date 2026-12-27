#!/usr/bin/env python3
"""Generates database/demo-data.sql.

Replays 1 Jul - 15 Dec 2026 in time order so balances, movements and
reservations always agree (verify.sql checks this).

    pip install bcrypt
    python3 database/tools/generate_demo_data.py > database/demo-data.sql

Seeded, so the data is the same on every run (only the bcrypt salt changes).
"""

import json
import random
from datetime import date, datetime, timedelta
from decimal import Decimal, ROUND_HALF_UP

import bcrypt

random.seed(3308)

DEMO_PASSWORD = "Scwms@2026"
START = datetime(2026, 7, 1, 8, 0, 0)
END = datetime(2026, 12, 15, 17, 0, 0)

USD_RATES = {"USD": Decimal("1"), "EUR": Decimal("0.92"), "ILS": Decimal("3.65")}  # 1 USD = x


def d2(x):
    return Decimal(x).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def d3(x):
    return Decimal(x).quantize(Decimal("0.001"), rounding=ROUND_HALF_UP)


def d4(x):
    return Decimal(x).quantize(Decimal("0.0001"), rounding=ROUND_HALF_UP)


def d10(x):
    return Decimal(x).quantize(Decimal("0.0000000001"), rounding=ROUND_HALF_UP)


def sql(v):
    if v is None:
        return "NULL"
    if isinstance(v, bool):
        return "TRUE" if v else "FALSE"
    if isinstance(v, (int, Decimal)):
        return str(v)
    if isinstance(v, datetime):
        return "'" + v.strftime("%Y-%m-%d %H:%M:%S.000") + "'"
    if isinstance(v, date):
        return "'" + v.isoformat() + "'"
    if isinstance(v, (dict, list)):
        v = json.dumps(v, ensure_ascii=False)
    return "'" + str(v).replace("\\", "\\\\").replace("'", "''") + "'"


class Table:
    def __init__(self, name, cols):
        self.name, self.cols, self.rows = name, cols, []

    def add(self, **kw):
        self.rows.append([kw.get(c) for c in self.cols])
        return kw

    def render(self, chunk=50):
        out = []
        for i in range(0, len(self.rows), chunk):
            part = self.rows[i:i + chunk]
            out.append(f"INSERT INTO {self.name} ({', '.join(self.cols)}) VALUES\n"
                       + ",\n".join("  (" + ", ".join(sql(v) for v in r) + ")" for r in part) + ";")
        return "\n".join(out)


# Master data

T = {}
def table(name, cols):
    T[name] = Table(name, cols.split())
    return T[name]

warehouses = table("warehouses", "id code name city address latitude longitude status created_at")
employees = table("employees", "id full_name email password_hash role status phone job_title must_change_password last_password_changed_at last_login_at created_at")
emp_wh = table("employee_warehouses", "id employee_id warehouse_id assigned_by assigned_at")
products = table("products", "id sku name description category_id unit_id sale_price currency low_stock_threshold status created_by created_at")
suppliers = table("suppliers", "id code name contact_person email phone address country default_currency status created_at")
sup_prod = table("supplier_products", "id supplier_id product_id unit_price currency lead_time_days min_order_qty is_preferred")
customers = table("customers", "id code name contact_person email phone notes status created_at")
cust_addr = table("customer_addresses", "id customer_id label line1 city country is_default")
pos = table("purchase_orders", "id order_number supplier_id warehouse_id order_date status currency subtotal total total_usd expected_arrival supplier_reference payment_status email_send_status email_sent_at notes created_by submitted_at approved_by approved_at rejection_reason supplier_confirmed_at received_at cancelled_at created_at updated_at")
po_items = table("purchase_order_items", "id purchase_order_id product_id quantity unit_price received_qty damaged_qty offer_currency offer_unit_price exchange_rate exchange_rate_at exchange_rate_source")
po_events = table("purchase_order_events", "id purchase_order_id actor_id event_type from_status to_status reason created_at")
emails = table("purchase_email_dispatches", "id order_id supplier_id recipient subject content status message_id thread_id created_at attempted_at sent_at mongo_synced")
receipts = table("receipts", "id receipt_number purchase_order_id warehouse_id received_by received_at notes")
receipt_items = table("receipt_items", "id receipt_id purchase_order_item_id product_id accepted_qty damaged_qty notes")
balances = table("inventory_balances", "id product_id warehouse_id usable_physical reserved damaged")
movements = table("stock_movements", "id balance_id product_id warehouse_id movement_type quantity usable_delta reserved_delta damaged_delta usable_after source_type source_id source_line_id event_key actor_id note occurred_at")
sos = table("sales_orders", "id order_number customer_id warehouse_id status currency subtotal discount total delivery_address_snapshot contact_name_snapshot contact_phone_snapshot notes created_by cancelled_by cancelled_at cancel_reason created_at updated_at")
so_items = table("sales_order_items", "id sales_order_id product_id quantity unit_price")
reservations = table("stock_reservations", "id sales_order_item_id product_id warehouse_id quantity status created_at closed_at")
shipments = table("shipments", "id shipment_number sales_order_id warehouse_id status carrier prepared_by prepared_at dispatched_by dispatched_at delivered_by delivered_at created_at updated_at")
audit = table("audit_events", "id actor_id action entity_type entity_id reference warehouse_id details created_at")

WH = [
    (1, "WH-CEN", "Central Warehouse", "Gaza", "Industrial Zone, Salah Al-Din St", Decimal("31.501700"), Decimal("34.466800")),
    (2, "WH-NTH", "North Warehouse", "Jabalia", "Al-Quds St, Block 4", Decimal("31.528000"), Decimal("34.483000")),
    (3, "WH-STH", "South Warehouse", "Khan Younis", "Al-Bahr St, Depot 2", Decimal("31.346000"), Decimal("34.306000")),
]
for w in WH:
    warehouses.add(id=w[0], code=w[1], name=w[2], city=w[3], address=w[4], latitude=w[5], longitude=w[6],
                   status="ACTIVE", created_at=START - timedelta(days=30))

pw_hash = bcrypt.hashpw(DEMO_PASSWORD.encode(), bcrypt.gensalt(10, prefix=b"2a")).decode()
EMP = [
    # id, name, email, role, status, title, warehouses
    (1, "Sara Admin", "admin@scwms.demo", "ADMIN", "ACTIVE", "System Administrator", []),
    (2, "Lina Procurement", "procurement@scwms.demo", "PO", "ACTIVE", "Procurement Officer", [1, 2, 3]),
    (3, "Omar Haddad", "procurement.manager@scwms.demo", "PO", "ACTIVE", "Procurement Manager", [1, 2, 3]),
    (4, "Khaled Warehouse", "warehouse@scwms.demo", "WO", "ACTIVE", "Warehouse Officer", [1, 2]),
    (5, "Rami Store", "warehouse.south@scwms.demo", "WO", "ACTIVE", "Warehouse Officer", [3]),
    (6, "Mona Sales", "sales@scwms.demo", "SO", "ACTIVE", "Sales Officer", [1, 2, 3]),
    (7, "Yousef Former", "former.employee@scwms.demo", "SO", "INACTIVE", "Sales Officer", []),
]
for e in EMP:
    employees.add(id=e[0], full_name=e[1], email=e[2], password_hash=pw_hash, role=e[3], status=e[4],
                  phone=f"+970-59-000-00{e[0]:02d}", job_title=e[5],
                  # demo accounts must change the shared demo password at first sign-in
                  must_change_password=True, last_password_changed_at=START - timedelta(days=30),
                  last_login_at=END if e[4] == "ACTIVE" else START + timedelta(days=40),
                  created_at=START - timedelta(days=30))
    for wid in e[6]:
        emp_wh.add(id=len(emp_wh.rows) + 1, employee_id=e[0], warehouse_id=wid, assigned_by=1,
                   assigned_at=START - timedelta(days=29))

WAREHOUSE_STAFF = {1: 4, 2: 4, 3: 5}
SALES_EMP = 6
ADMIN = 1

# sku, name, category, unit, sale price USD, threshold
PROD = [
    ("ELC-001", "USB-C Charger 65W", 1, 1, "29.00", 15),
    ("ELC-002", "HDMI Cable 2m", 1, 1, "8.50", 30),
    ("ELC-003", "Wireless Mouse", 1, 1, "14.00", 20),
    ("ELC-004", "LED Bulb 12W", 1, 2, "18.00", 10),
    ("OFF-001", "A4 Paper 80g (500 sheets)", 2, 6, "6.20", 40),
    ("OFF-002", "Ballpoint Pens (box of 50)", 2, 2, "9.00", 15),
    ("OFF-003", "Stapler Heavy Duty", 2, 1, "12.50", 8),
    ("OFF-004", "Archive Box", 2, 1, "3.40", 25),
    ("CLN-001", "Hand Soap", 3, 4, "2.10", 60),
    ("CLN-002", "Floor Cleaner", 3, 4, "3.80", 40),
    ("CLN-003", "Disinfectant Wipes", 3, 6, "4.50", 30),
    ("FOD-001", "Rice (Basmati)", 4, 3, "1.90", 150),
    ("FOD-002", "Sunflower Oil", 4, 4, "2.60", 100),
    ("FOD-003", "Bottled Water 1.5L (pack of 6)", 4, 6, "2.40", 80),
    ("FOD-004", "Lentils", 4, 3, "1.70", 120),
    ("HRD-001", "Cordless Drill 18V", 5, 1, "79.00", 5),
    ("HRD-002", "Electrical Wire 2.5mm", 5, 5, "0.90", 200),
    ("HRD-003", "Screw Set (box)", 5, 2, "6.80", 20),
    ("MED-001", "First Aid Kit", 6, 1, "24.00", 10),
    ("MED-002", "Surgical Masks (box of 50)", 6, 2, "5.50", 30),
]
PRODUCT = {}
for i, p in enumerate(PROD, start=1):
    products.add(id=i, sku=p[0], name=p[1], description=None, category_id=p[2], unit_id=p[3],
                 sale_price=d4(p[4]), currency="USD", low_stock_threshold=d3(p[5]), status="ACTIVE",
                 created_by=ADMIN, created_at=START - timedelta(days=20))
    PRODUCT[i] = {"sku": p[0], "price": Decimal(p[4]), "threshold": Decimal(p[5]), "unit": p[3]}
# one discontinued product (no stock, inactive) to show filtering
products.add(id=21, sku="ELC-099", name="VGA Cable (discontinued)", description="Kept for order history",
             category_id=1, unit_id=1, sale_price=d4("4.00"), currency="USD", low_stock_threshold=d3(0),
             status="INACTIVE", created_by=ADMIN, created_at=START - timedelta(days=20))

SUP = [
    (1, "SUP-GLB", "Global Tech Trading", "Ahmad Nasser", "orders@globaltech.example", "USD", "Jordan"),
    (2, "SUP-EUR", "EuroSupply GmbH", "Anna Weber", "sales@eurosupply.example", "EUR", "Germany"),
    (3, "SUP-LOC", "Local Wholesale Co.", "Mahmoud Saleh", "info@localwholesale.example", "ILS", "Palestine"),
]
for s in SUP:
    suppliers.add(id=s[0], code=s[1], name=s[2], contact_person=s[3], email=s[4], phone=None,
                  address=None, country=s[6], default_currency=s[5], status="ACTIVE",
                  created_at=START - timedelta(days=25))
SUPPLIER = {s[0]: {"currency": s[5], "code": s[1], "email": s[4], "name": s[2]} for s in SUP}

# supplier offers: cost price is ~55-75% of sale price, converted to supplier currency
OFFERS = {}  # (supplier, product) -> (unit_price, currency, lead)
sp_id = 0
for pid, p in PRODUCT.items():
    cat = PROD[pid - 1][2]
    candidates = {1: [1, 2], 2: [2, 3], 3: [3, 2], 4: [3], 5: [1, 2], 6: [2, 3]}[cat]
    for k, sid in enumerate(candidates):
        cur = SUPPLIER[sid]["currency"]
        cost_usd = p["price"] * Decimal(str(random.uniform(0.55, 0.75)))
        price = d2(cost_usd * USD_RATES[cur])
        lead = {1: 10, 2: 14, 3: 3}[sid]
        sp_id += 1
        sup_prod.add(id=sp_id, supplier_id=sid, product_id=pid, unit_price=d4(price), currency=cur,
                     lead_time_days=lead, min_order_qty=d3(1), is_preferred=(k == 0))
        OFFERS[(sid, pid)] = (price, cur, lead)

CUST = [
    ("CUS-001", "Al-Shifa Clinic", "Dr. Hani Ali", "Gaza"),
    ("CUS-002", "Bright Future School", "Nour Khalil", "Gaza"),
    ("CUS-003", "Al-Amal Supermarket", "Fadi Odeh", "Jabalia"),
    ("CUS-004", "Sunrise Office Services", "Reem Saad", "Gaza"),
    ("CUS-005", "Khan Younis Builders", "Tamer Issa", "Khan Younis"),
    ("CUS-006", "Green Valley Restaurant", "Hiba Yassin", "Khan Younis"),
    ("CUS-007", "City Hardware Store", "Sami Barakat", "Jabalia"),
    ("CUS-008", "Hope Charity Kitchen", "Layla Darwish", "Gaza"),
]
for i, c in enumerate(CUST, start=1):
    customers.add(id=i, code=c[0], name=c[1], contact_person=c[2],
                  email=c[0].lower() + "@customer.example", phone=f"+970-59-100-00{i:02d}",
                  notes=None, status="ACTIVE", created_at=START - timedelta(days=10))
    cust_addr.add(id=i, customer_id=i, label="Main", line1=f"Building {10 + i}, Main Street",
                  city=c[3], country="Palestine", is_default=True)
CUSTOMER_CITY = {i: c[3] for i, c in enumerate(CUST, start=1)}
CUSTOMER_CONTACT = {i: (c[2], f"+970-59-100-00{i:02d}") for i, c in enumerate(CUST, start=1)}
CITY_WH = {"Gaza": 1, "Jabalia": 2, "Khan Younis": 3}

# Simulation state

bal = {}  # (pid, wid) -> usable, reserved, damaged
ids = {k: 0 for k in ["mov", "aud", "po", "poi", "poe", "gr", "gri", "so", "soi", "res", "shp"]}


def nid(k):
    ids[k] += 1
    return ids[k]


def B(pid, wid):
    return bal.setdefault((pid, wid), {"usable": Decimal(0), "reserved": Decimal(0), "damaged": Decimal(0)})


def move(pid, wid, mtype, usable, reserved, damaged, src_type, src_id, line_id, event_key, actor, at, note=None):
    """One ledger row, as the backend writes it: deltas per bucket, quantity = first non-zero delta."""
    b = B(pid, wid)
    usable, reserved, damaged = d3(usable), d3(reserved), d3(damaged)
    b["usable"] += usable
    b["reserved"] += reserved
    b["damaged"] += damaged
    assert b["usable"] >= 0 and 0 <= b["reserved"] <= b["usable"] and b["damaged"] >= 0, (pid, wid, mtype)
    qty = usable if usable != 0 else reserved if reserved != 0 else damaged
    movements.add(id=nid("mov"), balance_id=(pid, wid), product_id=pid, warehouse_id=wid, movement_type=mtype,
                  quantity=qty, usable_delta=usable, reserved_delta=reserved, damaged_delta=damaged,
                  usable_after=d3(b["usable"]), source_type=src_type, source_id=src_id, source_line_id=line_id,
                  event_key=event_key, actor_id=actor, note=note, occurred_at=at)


def log(actor, action, etype, eid, ref, wid, details, at):
    # The backend stores audit details as {"message": "..."}.
    if isinstance(details, dict):
        details = {"message": ", ".join(f"{k}: {v}" for k, v in details.items())}
    audit.add(id=nid("aud"), actor_id=actor, action=action, entity_type=etype, entity_id=eid,
              reference=ref, warehouse_id=wid, details=details, created_at=at)


# Opening stock on 1 July, one OPENING movement per balance row
opening_id = 0
for pid, p in PRODUCT.items():
    for wid in (1, 2, 3):
        base = p["threshold"] * Decimal(random.choice([3, 4, 5]))
        if wid != 1:
            base = (base * Decimal("0.8")).to_integral_value()
        opening_id += 1
        move(pid, wid, "OPENING", base, 0, 0, "OPENING", opening_id, opening_id, f"opening:{pid}:{wid}",
             ADMIN, START, "Opening balance")
log(ADMIN, "OPENING_BALANCES_LOADED", "Warehouse", None, None, None, {"rows": opening_id}, START)

# Events

events = []  # (datetime, order, callable)


def at_work_hours(day, hour=None):
    return datetime(day.year, day.month, day.day, hour if hour is not None else random.randint(8, 16),
                    random.randint(0, 59), random.randint(0, 59))


def plan_purchase(created, supplier_id, wid, lines, final_status, damaged=None, overdue=False):
    """lines: list of (product id, qty)."""
    po_id = nid("po")
    cur = SUPPLIER[supplier_id]["currency"]
    number = f"PO-2026-{po_id:04d}"
    # Orders are in USD. Each line keeps the supplier offer and the rate used (1 offer unit = rate USD).
    rate = d10(Decimal(1) / USD_RATES[cur])
    items = []
    for pid, qty in lines:
        offer = OFFERS[(supplier_id, pid)][0]
        items.append({"id": nid("poi"), "pid": pid, "qty": d3(qty), "price": d4(offer * rate), "offer": d4(offer),
                      "received": Decimal(0), "damaged": Decimal(0)})
    subtotal = d4(sum(d4(i["qty"] * i["price"]) for i in items))
    creator, approver = 2, ADMIN  # only an admin approves (SRS 4.1)
    lead = OFFERS[(supplier_id, lines[0][0])][2]
    t_sub = created + timedelta(hours=random.randint(1, 5))
    t_app = t_sub + timedelta(hours=random.randint(3, 30))
    t_mail = t_app + timedelta(minutes=random.randint(2, 30))
    t_conf = t_mail + timedelta(hours=random.randint(10, 40))
    eta = (t_conf + timedelta(days=lead)).date()
    if overdue:
        eta = date(2026, 12, 9)
    t_transit = t_conf + timedelta(days=max(1, lead // 2))
    t_recv = at_work_hours(eta + timedelta(days=random.choice([-1, 0, 0, 1, 2])))
    po = {"id": po_id, "number": number, "supplier": supplier_id, "wid": wid, "cur": cur, "items": items,
          "subtotal": subtotal, "rate": rate, "creator": creator, "approver": approver,
          "status": "DRAFT", "created": created, "updated": created, "eta": None, "email": "NOT_SENT",
          "email_at": None, "submitted": None, "approved_at": None, "approved_by": None,
          "reject": None, "confirmed": None, "received": None, "cancelled": None,
          "payment": "UNPAID", "notes": None, "reference": None}
    PO_LIST.append(po)

    def ev(fr, to, typ, actor, at, reason=None):
        po_events.add(id=nid("poe"), purchase_order_id=po_id, actor_id=actor, event_type=typ,
                      from_status=fr, to_status=to, reason=reason, created_at=at)
        po["status"], po["updated"] = to, at

    def created_ev():
        ev(None, "DRAFT", "CREATED", creator, created)
        log(creator, "PO_CREATED", "PurchaseOrder", po_id, number, wid, {"total": str(subtotal), "currency": "USD"}, created)
    events.append((created, 1, created_ev))
    if final_status == "DRAFT":
        return

    def submit():
        ev("DRAFT", "PENDING_APPROVAL", "SUBMITTED", creator, t_sub)
        po["submitted"] = t_sub
    events.append((t_sub, 1, submit))
    if final_status == "PENDING_APPROVAL":
        return

    if final_status == "REJECTED":
        def reject():
            reason = "Price is higher than the local supplier's offer; please compare again."
            ev("PENDING_APPROVAL", "REJECTED", "REJECTED", approver, t_app, reason)
            po["reject"] = reason
            log(approver, "PO_REJECTED", "PurchaseOrder", po_id, number, wid, {"reason": reason}, t_app)
        events.append((t_app, 1, reject))
        return

    def approve():
        ev("PENDING_APPROVAL", "AWAITING_CONFIRMATION", "APPROVED", approver, t_app)
        po["approved_at"], po["approved_by"] = t_app, approver
        log(approver, "PO_APPROVED", "PurchaseOrder", po_id, number, wid, None, t_app)
    events.append((t_app, 1, approve))

    def mail():
        po["email"], po["email_at"] = "SENT", t_mail
        s = SUPPLIER[supplier_id]
        emails.add(id=len(emails.rows) + 1, order_id=po_id, supplier_id=supplier_id, recipient=s["email"],
                   subject="Purchase order " + number,
                   content=f"Purchase order {number}\nSupplier: {s['name']}\nOrder date: {created.date()}\n"
                           + "".join(f"{PRODUCT[i['pid']]['sku']} | {i['qty']} | USD {i['price']}\n" for i in items)
                           + f"Total USD: {subtotal}\nPlease confirm availability and expected delivery.",
                   status="SENT", message_id=f"<{number.lower()}.1@scwms.demo>", thread_id=number.lower(),
                   created_at=t_app, attempted_at=t_mail, sent_at=t_mail, mongo_synced=True)
        log(None, "PO_EMAIL_SENT", "PurchaseOrder", po_id, number, wid, {"provider": "smtp"}, t_mail)
    events.append((t_mail, 1, mail))

    if final_status == "CANCELLED":
        t_c = t_mail + timedelta(hours=6)
        def cancel():
            ev("AWAITING_CONFIRMATION", "CANCELLED", "CANCELLED", creator, t_c, "Supplier could not deliver this month.")
            po["cancelled"] = t_c
            log(creator, "PO_CANCELLED", "PurchaseOrder", po_id, number, wid, None, t_c)
        events.append((t_c, 1, cancel))
        return
    if final_status == "AWAITING_CONFIRMATION":
        return

    def confirm():
        ev("AWAITING_CONFIRMATION", "CONFIRMED", "SUPPLIER_CONFIRMED", creator, t_conf)
        po["confirmed"], po["eta"] = t_conf, eta
        po["reference"] = f"{SUPPLIER[supplier_id]['code']}-{po_id:04d}"
    events.append((t_conf, 1, confirm))
    if final_status == "CONFIRMED":
        return

    def transit():
        ev("CONFIRMED", "IN_TRANSIT", "IN_TRANSIT", creator, t_transit)
    events.append((t_transit, 1, transit))
    if final_status == "IN_TRANSIT":
        return

    def receive():
        staff = WAREHOUSE_STAFF[wid]
        gr_id = nid("gr")
        receipts.add(id=gr_id, receipt_number=f"RC-2026-{gr_id:04d}", purchase_order_id=po_id, warehouse_id=wid,
                     received_by=staff, received_at=t_recv, notes=None)
        for it in po["items"]:
            dmg = d3((damaged or {}).get(it["pid"], 0))
            acc = it["qty"] - dmg
            gri = nid("gri")
            receipt_items.add(id=gri, receipt_id=gr_id, purchase_order_item_id=it["id"], product_id=it["pid"],
                              accepted_qty=d3(acc), damaged_qty=dmg,
                              notes="Broken packaging" if dmg else None)
            move(it["pid"], wid, "PURCHASE_RECEIPT", acc, 0, dmg, "RECEIPT", gr_id, gri,
                 f"receipt:{gr_id}:{it['id']}", staff, t_recv, number)
            it["received"], it["damaged"] = d3(acc), dmg
        ev("IN_TRANSIT", "RECEIVED", "RECEIVED", staff, t_recv)
        po["received"] = t_recv
        log(staff, "GOODS_RECEIVED", "PurchaseOrder", po_id, number, wid,
            {"receipt": f"RC-2026-{gr_id:04d}", "damaged_lines": len(damaged or {})}, t_recv)
        if t_recv < datetime(2026, 11, 20):
            t_pay = t_recv + timedelta(days=5)
            po["payment"] = "PAID"
            events.append((t_pay, 2, lambda: ev("RECEIVED", "RECEIVED", "PAYMENT_UPDATED", creator, t_pay, "Paid")))
    events.append((t_recv, 1, receive))


PO_LIST = []

# Restock orders, roughly every two weeks, ending in every PO state.
po_plan = [
    (date(2026, 7, 6), 1, 1, [(1, 40), (2, 80), (3, 50)], "RECEIVED", {2: 4}),
    (date(2026, 7, 14), 3, 1, [(12, 600), (13, 300), (15, 400)], "RECEIVED", None),
    (date(2026, 7, 27), 2, 2, [(5, 150), (6, 40), (19, 30)], "RECEIVED", {19: 2}),
    (date(2026, 8, 10), 3, 3, [(9, 200), (10, 120), (14, 250)], "RECEIVED", None),
    (date(2026, 8, 24), 1, 1, [(16, 12), (18, 60), (17, 800)], "RECEIVED", {16: 1}),
    (date(2026, 9, 7), 3, 2, [(12, 400), (15, 300), (13, 200)], "RECEIVED", None),
    (date(2026, 9, 21), 2, 3, [(20, 100), (11, 90), (7, 20)], "RECEIVED", None),
    (date(2026, 10, 5), 1, 1, [(1, 30), (4, 30), (3, 40)], "RECEIVED", None),
    (date(2026, 10, 19), 3, 1, [(14, 300), (9, 200)], "RECEIVED", {14: 6}),
    (date(2026, 11, 2), 2, 2, [(5, 200), (8, 80), (6, 30)], "RECEIVED", None),
    (date(2026, 11, 16), 3, 3, [(12, 300), (13, 150)], "RECEIVED", None),
    (date(2026, 11, 20), 2, 1, [(19, 25), (20, 60)], "IN_TRANSIT", None),           # overdue
    (date(2026, 11, 25), 1, 2, [(2, 60), (3, 30)], "CANCELLED", None),
    (date(2026, 12, 1), 2, 3, [(16, 10), (18, 40)], "REJECTED", None),
    (date(2026, 12, 3), 1, 1, [(1, 25), (4, 20)], "IN_TRANSIT", None),
    (date(2026, 12, 7), 3, 2, [(9, 150), (10, 100), (11, 60)], "CONFIRMED", None),
    (date(2026, 12, 10), 3, 3, [(15, 250), (12, 200)], "AWAITING_CONFIRMATION", None),
    (date(2026, 12, 12), 2, 1, [(7, 15), (5, 120)], "PENDING_APPROVAL", None),
    (date(2026, 12, 14), 1, 3, [(3, 20), (2, 40)], "DRAFT", None),
]
for day, sid, wid, lines, status, dmg in po_plan:
    plan_purchase(at_work_hours(day, 9), sid, wid, lines, status, dmg, overdue=(day == date(2026, 11, 20)))

# Sales orders: a few a week, each from the customer's nearest warehouse.
SO_LIST = []


def plan_sale(created, cust, final_status):
    wid = CITY_WH[CUSTOMER_CITY[cust]]
    so = {"cust": cust, "wid": wid, "created": created, "final": final_status}

    def create():
        so_id = nid("so")
        so["id"], so["number"] = so_id, f"SO-2026-{so_id:04d}"
        # pick 1-3 products that have available stock
        avail = [pid for pid in PRODUCT
                 if B(pid, wid)["usable"] - B(pid, wid)["reserved"] > PRODUCT[pid]["threshold"] * Decimal("0.5")]
        random.shuffle(avail)
        lines = []
        for pid in avail[:random.randint(1, 3)]:
            free = B(pid, wid)["usable"] - B(pid, wid)["reserved"]
            qty = d3(max(1, min(int(free * Decimal("0.35")), random.randint(2, 40))))
            lines.append((pid, qty))
        if not lines:
            so["skip"] = True
            return
        so["items"] = []
        for pid, qty in lines:
            soi = nid("soi")
            res = nid("res")
            move(pid, wid, "RESERVE", 0, qty, 0, "SALES_ORDER", so_id, soi, f"reserve:{soi}", SALES_EMP, created,
                 so["number"])
            so["items"].append({"id": soi, "pid": pid, "qty": qty, "price": d4(PRODUCT[pid]["price"]), "res": res})
        so["subtotal"] = d4(sum(d4(i["qty"] * i["price"]) for i in so["items"]))
        so["discount"] = Decimal("0.0000")  # the backend's create API has no discount
        so["shipment"] = nid("shp")  # created with the order (SRS 4.3)
        so["status"], so["updated"] = "RESERVED", created
        SO_LIST.append(so)
        log(SALES_EMP, "SO_CREATED", "SalesOrder", so_id, so["number"], wid,
            {"lines": len(lines), "total": str(so["subtotal"] - so["discount"])}, created)
    events.append((created, 3, create))
    if final_status == "RESERVED":
        return

    if final_status == "CANCELLED":
        t_c = created + timedelta(hours=random.randint(4, 48))
        def cancel():
            if so.get("skip"):
                return
            for it in so["items"]:
                move(it["pid"], wid, "RELEASE", 0, -it["qty"], 0, "SALES_ORDER", so["id"], it["id"],
                     f"release:{it['id']}", SALES_EMP, t_c, so["number"])
            so["status"], so["updated"], so["cancelled"] = "CANCELLED", t_c, t_c
            log(SALES_EMP, "SO_CANCELLED", "SalesOrder", so["id"], so["number"], wid,
                {"reason": "Customer changed the order"}, t_c)
        events.append((t_c, 2, cancel))
        return

    t_prep = created + timedelta(hours=random.randint(2, 20))
    def prepare():
        if so.get("skip"):
            return
        so["status"], so["updated"], so["prepared"] = "PREPARING", t_prep, t_prep
    events.append((t_prep, 2, prepare))
    if final_status == "PREPARING":
        return

    t_disp = t_prep + timedelta(hours=random.randint(2, 24))
    def dispatch():
        if so.get("skip"):
            return
        staff = WAREHOUSE_STAFF[wid]
        for it in so["items"]:
            move(it["pid"], wid, "SALE_DISPATCH", -it["qty"], -it["qty"], 0, "SALES_ORDER", so["id"], it["id"],
                 f"dispatch:{it['id']}", staff, t_disp, so["number"])
        so["status"], so["updated"], so["dispatched"] = "IN_TRANSIT", t_disp, t_disp
        log(staff, "SHIPMENT_DISPATCHED", "SalesOrder", so["id"], so["number"], wid, None, t_disp)
    events.append((t_disp, 2, dispatch))
    if final_status == "IN_TRANSIT":
        return

    t_del = t_disp + timedelta(hours=random.randint(3, 30))
    def deliver():
        if so.get("skip"):
            return
        so["status"], so["updated"], so["delivered"] = "COMPLETED", t_del, t_del
    events.append((t_del, 2, deliver))


day = START.date()
LAST_RANDOM_DAY = date(2026, 12, 10)
while day <= LAST_RANDOM_DAY:
    if day.weekday() != 4:  # Friday off
        n = random.choice([0, 0, 1, 1, 1, 2])
        for _ in range(n):
            age = (END.date() - day).days
            if age > 6:
                status = random.choices(["COMPLETED", "CANCELLED"], [92, 8])[0]
            elif age > 3:
                status = random.choice(["COMPLETED", "IN_TRANSIT", "PREPARING"])
            else:
                status = random.choice(["RESERVED", "PREPARING", "RESERVED", "CANCELLED"])
            plan_sale(at_work_hours(day), random.randint(1, len(CUST)), status)
    day += timedelta(days=1)

# The last few days are fixed so every open state appears in the demo.
for when, cust, status in [
    (datetime(2026, 12, 12, 10, 15), 1, "COMPLETED"),
    (datetime(2026, 12, 13, 9, 40), 5, "IN_TRANSIT"),
    (datetime(2026, 12, 13, 13, 5), 3, "IN_TRANSIT"),
    (datetime(2026, 12, 14, 11, 20), 2, "PREPARING"),
    (datetime(2026, 12, 13, 8, 30), 6, "CANCELLED"),
    (datetime(2026, 12, 15, 9, 10), 4, "RESERVED"),
    (datetime(2026, 12, 15, 10, 30), 7, "RESERVED"),
    (datetime(2026, 12, 15, 12, 0), 8, "RESERVED"),
]:
    plan_sale(when, cust, status)

# Two stock adjustments found during cycle counts.
adj_events = [
    (datetime(2026, 9, 15, 15, 30), 11, 2, Decimal(-3), "Cycle count: 3 packs missing"),
    (datetime(2026, 11, 10, 14, 10), 17, 1, Decimal(-25), "Cycle count: cable roll shorter than recorded"),
]
for at, pid, wid, qty, note in adj_events:
    def adj(at=at, pid=pid, wid=wid, qty=qty, note=note):
        aid = 100 + len([m for m in movements.rows if m[movements.cols.index("movement_type")] == "ADJUSTMENT"]) + 1
        q = max(qty, -(B(pid, wid)["usable"] - B(pid, wid)["reserved"]))
        if q < 0:
            move(pid, wid, "ADJUSTMENT", q, 0, 0, "ADJUSTMENT", aid, aid, f"adjustment:{aid}",
                 WAREHOUSE_STAFF[wid], at, note)
            log(WAREHOUSE_STAFF[wid], "STOCK_ADJUSTED", "InventoryBalance", None, PRODUCT[pid]["sku"], wid,
                {"quantity": str(q), "note": note}, at)
    events.append((at, 2, adj))

# Admin housekeeping
events.append((datetime(2026, 8, 10, 10, 0), 0, lambda: log(ADMIN, "EMPLOYEE_DEACTIVATED", "Employee", 7, None, None,
                                                            {"reason": "Left the company"}, datetime(2026, 8, 10, 10, 0))))

# Run every event in time order. Events may schedule later events (e.g. payment after receipt).
done = 0
while done < len(events):
    events[done:] = sorted(events[done:], key=lambda e: (e[0], e[1]))
    events[done][2]()
    done += 1

# Materialise rows

for po in PO_LIST:
    total = po["subtotal"]
    is_live = po["status"] not in ("DRAFT", "PENDING_APPROVAL", "REJECTED")
    pos.add(id=po["id"], order_number=po["number"], supplier_id=po["supplier"], warehouse_id=po["wid"],
            order_date=po["created"].date(), status=po["status"], currency="USD", subtotal=po["subtotal"],
            total=total, total_usd=total, expected_arrival=po["eta"], supplier_reference=po["reference"],
            payment_status=po["payment"], email_send_status=po["email"] if is_live else "NOT_SENT",
            email_sent_at=po["email_at"], notes=po["notes"], created_by=po["creator"],
            submitted_at=po["submitted"], approved_by=po["approved_by"], approved_at=po["approved_at"],
            rejection_reason=po["reject"], supplier_confirmed_at=po["confirmed"], received_at=po["received"],
            cancelled_at=po["cancelled"], created_at=po["created"], updated_at=po["updated"])
    for it in po["items"]:
        po_items.add(id=it["id"], purchase_order_id=po["id"], product_id=it["pid"], quantity=it["qty"],
                     unit_price=it["price"], received_qty=it["received"], damaged_qty=it["damaged"],
                     offer_currency=po["cur"], offer_unit_price=it["offer"], exchange_rate=po["rate"],
                     exchange_rate_at=po["created"] - timedelta(minutes=5),
                     exchange_rate_source="IDENTITY" if po["cur"] == "USD" else "DEMO_RATE")

SHIPMENT_STATUS = {"RESERVED": "PENDING_PREPARATION", "PREPARING": "PREPARING", "IN_TRANSIT": "IN_TRANSIT",
                   "COMPLETED": "DELIVERED", "CANCELLED": "CANCELLED"}

for so in SO_LIST:
    wid = so["wid"]
    addr = {"address": f"Building {10 + so['cust']}, Main Street, {CUSTOMER_CITY[so['cust']]}, Palestine"}
    sos.add(id=so["id"], order_number=so["number"], customer_id=so["cust"], warehouse_id=wid, status=so["status"],
            currency="USD", subtotal=so["subtotal"], discount=so["discount"],
            total=so["subtotal"] - so["discount"], delivery_address_snapshot=addr,
            contact_name_snapshot=CUSTOMER_CONTACT[so["cust"]][0], contact_phone_snapshot=CUSTOMER_CONTACT[so["cust"]][1],
            notes=None, created_by=SALES_EMP,
            cancelled_by=SALES_EMP if so["status"] == "CANCELLED" else None, cancelled_at=so.get("cancelled"),
            cancel_reason="Customer changed the order" if so["status"] == "CANCELLED" else None,
            created_at=so["created"], updated_at=so["updated"])
    res_status = {"RESERVED": "ACTIVE", "PREPARING": "ACTIVE", "CANCELLED": "RELEASED",
                  "IN_TRANSIT": "CONSUMED", "COMPLETED": "CONSUMED"}[so["status"]]
    closed = so.get("cancelled") or so.get("dispatched")
    for it in so["items"]:
        so_items.add(id=it["id"], sales_order_id=so["id"], product_id=it["pid"], quantity=it["qty"], unit_price=it["price"])
        reservations.add(id=it["res"], sales_order_item_id=it["id"], product_id=it["pid"], warehouse_id=wid,
                         quantity=it["qty"], status=res_status, created_at=so["created"],
                         closed_at=closed if res_status != "ACTIVE" else None)
    staff = WAREHOUSE_STAFF[wid]
    prepared = so.get("prepared")
    shipments.add(id=so["shipment"], shipment_number=f"SH-2026-{so['shipment']:04d}", sales_order_id=so["id"],
                  warehouse_id=wid, status=SHIPMENT_STATUS[so["status"]],
                  carrier="Own fleet" if wid != 3 else "South Express",
                  prepared_by=staff if prepared else None, prepared_at=prepared,
                  dispatched_by=staff if so.get("dispatched") else None, dispatched_at=so.get("dispatched"),
                  delivered_by=staff if so.get("delivered") else None, delivered_at=so.get("delivered"), created_at=so["created"], updated_at=so["updated"])

BALANCE_ID = {}
for i, ((pid, wid), b) in enumerate(sorted(bal.items()), start=1):
    BALANCE_ID[(pid, wid)] = i
    balances.add(id=i, product_id=pid, warehouse_id=wid, usable_physical=d3(b["usable"]),
                 reserved=d3(b["reserved"]), damaged=d3(b["damaged"]))
col = movements.cols.index("balance_id")
for row in movements.rows:
    row[col] = BALANCE_ID[row[col]]

shipments.rows.sort(key=lambda r: r[0])

ORDER = ["warehouses", "employees", "employee_warehouses", "products", "suppliers", "supplier_products",
         "customers", "customer_addresses", "purchase_orders", "purchase_order_items", "purchase_order_events",
         "purchase_email_dispatches", "receipts", "receipt_items", "inventory_balances", "stock_movements", "sales_orders",
         "sales_order_items", "stock_reservations", "shipments", "audit_events"]

print("-- SCWMS demo data, generated by tools/generate_demo_data.py. Edit the generator, not this file.")
print("-- Development and demo only, never production.")
print(f"-- Demo accounts, all with password {DEMO_PASSWORD} (each must change it at first sign-in):")
for e in EMP:
    print(f"--   {e[3]:<6} {e[2]:<34} {e[4]}")
print()
print("SET NAMES utf8mb4;")
print("SET time_zone = '+00:00';")
print("START TRANSACTION;")
print()
for name in ORDER:
    t = T[name]
    if t.rows:
        print(f"-- {name}: {len(t.rows)} rows")
        print(t.render())
        print()
print("COMMIT;")
