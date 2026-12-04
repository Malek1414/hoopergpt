"""Build HooperGPT_Capital_Model.xlsx: assumptions, two 60-month scenarios, summary, VC return check.

Every number the model uses lives on the Assumptions sheet with a source or an 'ASSUMPTION - test' note.
Run:  python3 build_model.py  then recalc with the xlsx skill's scripts/recalc.py.
"""
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils import get_column_letter as L
from openpyxl.comments import Comment

OUT = "/Users/malekhassan/Desktop/Projects/hoopergpt/pitch/capital-model/HooperGPT_Capital_Model.xlsx"
MONTHS = 60
F = "Arial"
BLUE = Font(name=F, color="0000FF")
BLACK = Font(name=F)
GREEN = Font(name=F, color="008000")
BOLD = Font(name=F, bold=True)
HEAD = Font(name=F, bold=True, color="FFFFFF")
HEADFILL = PatternFill("solid", fgColor="0B0D12")
ACCENT = PatternFill("solid", fgColor="F0761E")
YELLOW = PatternFill("solid", fgColor="FFFF00")
SUB = PatternFill("solid", fgColor="F2F2F2")
EUR = '€#,##0;(€#,##0);-'
EUR2 = '€#,##0.00;(€#,##0.00);-'
NUM = '#,##0;(#,##0);-'
NUM1 = '#,##0.0;(#,##0.0);-'
PCT = '0.0%;(0.0%);-'
MULT = '0.0"x"'
thin = Side(style="thin", color="BBBBBB")

wb = Workbook()

# ---------------------------------------------------------------- Assumptions
A = wb.active
A.title = "Assumptions"
A.column_dimensions["A"].width = 46
A.column_dimensions["B"].width = 16
A.column_dimensions["C"].width = 16
A.column_dimensions["D"].width = 90
A["A1"] = "HooperGPT capital model: assumptions"
A["A1"].font = Font(name=F, bold=True, size=14)
A["A2"] = ("Legend: blue = input you can change · yellow = assumption we have not tested yet (replace with pilot data) · "
           "black = formula · green = link to another sheet. Prices are monthly, in EUR.")
A["A2"].font = Font(name=F, italic=True, size=9)
A.merge_cells("A2:D2")
for c, t in zip("ABCD", ["Input", "Profit-first", "VC path", "Source / note"]):
    A[f"{c}4"] = t
    A[f"{c}4"].font = HEAD
    A[f"{c}4"].fill = HEADFILL

# name, profit-first, vc, fmt, source, tested?
rows = [
    ("PRICING", None, None, None, None, None),
    ("Player / family plan price (gross, incl. VAT)", 19.99, 19.99, EUR2,
     "Set at €19.99 (Dec 2026, was €12.99): between GameChanger Premium $14.99 and Premium Family $24.99/mo. Was mid of €9.99–14.99 range. Anchors: HomeCourt+ $69.99/yr (drills only), GameChanger $100–180/yr (manual stats). docs/research/competitors_pricing.md", True),
    ("Team plan price (net, B2B)", 250, 250, EUR2,
     "Set at €250 (Dec 2026, was €100): above Veo Team (~$199/mo, video only, plus €899 camera + €249 tripod); Veo Club is ~$239/mo for 10 teams, so test in pilots. docs/research/competitors_pricing.md", True),
    ("League / Landesverband plan price (net)", 2499, 2499, EUR,
     "Set at €2,499 (Dec 2026, was €899): keeps a league at ~10 teams' worth of the €250 team plan. Check against Veo school packages ($2,499–5,498/yr). docs/research/competitors_pricing.md", True),
    ("German VAT on consumer plans", 0.19, 0.19, PCT, "German standard VAT rate (UStG §12). Consumer prices include it.", False),
    ("CUSTOMERS PER TEAM", None, None, None, None, None),
    ("Players per team (roster)", 10, 10, NUM, "ASSUMPTION - typical basketball roster 10–12; check DBB league rules.", True),
    ("Share of players/families who buy the player plan", 0.25, 0.25, PCT, "ASSUMPTION - test: pre-order link to 3 teams, count paid sign-ups.", True),
    ("Share of active teams that pay the team plan", 1.0, 1.0, PCT, "ASSUMPTION - no free tier: every team pays after a free 4-week trial (Dec 2026, was 60%). Test: count trial conversions.", True),
    ("Monthly team churn", 0.03, 0.03, PCT, "ASSUMPTION - teams play full seasons; consumer health/fitness apps churn 7–15%/mo (RevenueCat 2026 via appsops.store), team tools should be lower. Test in pilots.", True),
    ("GROWTH", None, None, None, None, None),
    ("Launch month (first paying teams)", 4, 4, NUM, "After a 3-month pilot phase (EXIST / design partners).", False),
    ("Germany: new teams in launch month", 3, 5, NUM, "ASSUMPTION - founder-led sales to Berlin clubs/leagues (23 clubs listed in Pain Atlas).", True),
    ("Germany: monthly growth of new teams", 0.08, 0.12, PCT, "ASSUMPTION - scenario lever.", True),
    ("Germany: cap on new teams per month", 35, 150, NUM, "Reach limit: ~2,000 DBB clubs (DBB 2023). docs/research/customer_segments.md", False),
    ("US: launch month (AAU / travel teams)", 999, 18, NUM, "Profit-first never enters the US (999 = off). VC path after the seed.", False),
    ("US: new teams in launch month", 0, 10, NUM, "ASSUMPTION - needs a US sales motion.", True),
    ("US: monthly growth of new teams", 0, 0.12, PCT, "ASSUMPTION - scenario lever.", True),
    ("US: cap on new teams per month", 0, 400, NUM, "US: 36,677 NFHS high-school basketball teams (2023-24) + AAU (count unverified). docs/research/customer_segments.md", False),
    ("League deals: first month", 12, 9, NUM, "After a Landesverband/league pilot.", True),
    ("League deals: new per month", 1/6, 0.5, NUM1, "ASSUMPTION - Pixellot reportedly sells to Landesverbände (to verify).", True),
    ("Monthly league churn", 0.01, 0.01, PCT, "ASSUMPTION - annual federation contracts.", True),
    ("UNIT COSTS", None, None, None, None, None),
    ("App Store fee on in-app plans", 0.15, 0.15, PCT, "Apple Small Business Program: 15% under $1M proceeds/yr (adapty.io, 2026).", False),
    ("Payment fees on team/league plans (web)", 0.03, 0.03, PCT, "Card fees for EU web billing, ~1.5% + €0.25; 3% rounded up with buffer.", False),
    ("Infra cost per active team per month", 6, 6, EUR2,
     "4 games × ~3.6 GB (1 h @ 8 Mbps) kept 3 months ≈ 43 GB × $0.015 (Cloudflare R2) + replay delivery ~4,300 min × $1/1,000 (Cloudflare Stream) ≈ €5; +20% buffer. Live to YouTube is free.", False),
    ("CAC per new team", 150, 250, EUR, "ASSUMPTION - test: founder-led (profit-first) vs paid sales + events (VC). Must stay < 1/3 of team LTV.", True),
    ("CAC per new league deal", 3000, 3000, EUR, "ASSUMPTION - travel, demos, pilot hardware.", True),
    ("TEAM & OVERHEAD", None, None, None, None, None),
    ("Founders", 2, 2, NUM, "Malek Hassan + Sami Magdouli.", False),
    ("Founder gross salary per month (each)", 3000, 3500, EUR, "ASSUMPTION - modest Berlin founder salary.", False),
    ("Founder salary starts in month", 13, 5, NUM, "Profit-first: EXIST stipend pays founders privately for 12 months. VC: salaries after the pre-seed.", False),
    ("Employer cost factor (German social security)", 1.21, 1.21, '0.00', "Employer share ~21% of gross (pension, health, unemployment, care, accident).", False),
    ("Loaded cost per hire per year", 70000, 70000, EUR, "ASSUMPTION - Berlin engineer/sales ~€58k gross × 1.21.", False),
    ("Hires in year 1", 0, 0, NUM, "Headcount added beyond the founders, by year.", False),
    ("Hires in year 2", 0, 3, NUM, "", False),
    ("Hires in year 3", 0, 8, NUM, "", False),
    ("Hires in year 4", 1, 15, NUM, "", False),
    ("Hires in year 5", 1, 22, NUM, "", False),
    ("Base overhead per month (tools, legal, tax advisor)", 1000, 1500, EUR, "ASSUMPTION - accounting, GmbH costs, software.", False),
    ("Overhead per employee per month", 500, 500, EUR, "ASSUMPTION - laptop, tools, office share.", False),
    ("FUNDING", None, None, None, None, None),
    ("Starting cash", 0, 0, EUR, "", False),
    ("Round 1 amount (EXIST material costs)", 20000, 20000, EUR, "EXIST-Gründungsstipendium material costs €10–30k (exist.de). Stipends go to founders privately.", False),
    ("Round 1 month", 1, 1, NUM, "", False),
    ("Round 2 amount (pre-seed)", 100000, 100000, EUR, "CODE Capital first cheques €50–100k (code.berlin press release, Jul 2026).", False),
    ("Round 2 month", 7, 4, NUM, "", False),
    ("Round 3 amount (seed)", 0, 1500000, EUR, "ASSUMPTION - European seed; median Europe pre-money ~€6M (PitchBook via causo.ai, 2026).", False),
    ("Round 3 month", 999, 12, NUM, "999 = no round.", False),
    ("Round 4 amount (Series A)", 0, 6000000, EUR, "ASSUMPTION - Series A €3–15M in Europe (Köhn, Venture Finance script, ch. 1.3).", False),
    ("Round 4 month", 999, 33, NUM, "999 = no round.", False),
]

name_row = {}
r = 5
for name, pf, vc, fmt, src, untested in rows:
    if pf is None:
        A[f"A{r}"] = name
        A[f"A{r}"].font = BOLD
        for c in "ABCD":
            A[f"{c}{r}"].fill = SUB
        r += 1
        continue
    A[f"A{r}"] = name
    A[f"A{r}"].font = BLACK
    for col, v in (("B", pf), ("C", vc)):
        cell = A[f"{col}{r}"]
        cell.value = v
        cell.font = BLUE
        cell.number_format = fmt
        if untested:
            cell.fill = YELLOW
    A[f"D{r}"] = src
    A[f"D{r}"].font = Font(name=F, size=9)
    A[f"D{r}"].alignment = Alignment(wrap_text=True, vertical="top")
    name_row[name] = r
    r += 1


def ref(name, scen):
    col = "B" if scen == 0 else "C"
    return f"Assumptions!${col}${name_row[name]}"


# ---------------------------------------------------------------- Scenario sheets
LINES = [
    "Month", "Year",
    "DE new teams", "US new teams", "New teams (total)", "Active teams",
    "New league deals", "Active leagues",
    "Paying players/families",
    "Player plan revenue (net of VAT)", "Team plan revenue", "League revenue", "Total revenue",
    "App Store fees", "Payment fees", "Infra", "Contribution margin",
    "Headcount (hires)", "Founder salaries", "Staff cost", "Overhead", "Customer acquisition", "Total opex",
    "EBITDA", "Funding in", "Cash balance", "MRR", "ARR",
]


def build_scenario(title, scen):
    ws = wb.create_sheet(title)
    ws.column_dimensions["A"].width = 34
    ws["A1"] = f"{title}: 60-month model (EUR)"
    ws["A1"].font = Font(name=F, bold=True, size=13)
    row = {n: i + 3 for i, n in enumerate(LINES)}
    for n, i in row.items():
        ws[f"A{i}"] = n
        ws[f"A{i}"].font = BOLD if n in ("Total revenue", "Contribution margin", "Total opex", "EBITDA", "Cash balance", "ARR") else BLACK
    a = lambda n: ref(n, scen)
    for m in range(1, MONTHS + 1):
        c = L(m + 1)
        p = L(m)  # previous column
        first = m == 1
        def R(n):
            return f"{c}{row[n]}"
        def P(n):
            return f"{p}{row[n]}"
        ws[R("Month")] = m
        ws[R("Year")] = f"=ROUNDUP({R('Month')}/12,0)"
        launch = a("Launch month (first paying teams)")
        ws[R("DE new teams")] = (f"=IF({R('Month')}>={launch},MIN({a('Germany: cap on new teams per month')},"
                                f"{a('Germany: new teams in launch month')}*(1+{a('Germany: monthly growth of new teams')})^({R('Month')}-{launch})),0)")
        usl = a("US: launch month (AAU / travel teams)")
        ws[R("US new teams")] = (f"=IF({R('Month')}>={usl},MIN({a('US: cap on new teams per month')},"
                                f"{a('US: new teams in launch month')}*(1+{a('US: monthly growth of new teams')})^({R('Month')}-{usl})),0)")
        ws[R("New teams (total)")] = f"={R('DE new teams')}+{R('US new teams')}"
        prev_active = "0" if first else P("Active teams")
        ws[R("Active teams")] = f"={prev_active}*(1-{a('Monthly team churn')})+{R('New teams (total)')}"
        ws[R("New league deals")] = f"=IF({R('Month')}>={a('League deals: first month')},{a('League deals: new per month')},0)"
        prev_l = "0" if first else P("Active leagues")
        ws[R("Active leagues")] = f"={prev_l}*(1-{a('Monthly league churn')})+{R('New league deals')}"
        ws[R("Paying players/families")] = (f"={R('Active teams')}*{a('Players per team (roster)')}"
                                           f"*{a('Share of players/families who buy the player plan')}")
        ws[R("Player plan revenue (net of VAT)")] = (f"={R('Paying players/families')}*{a('Player / family plan price (gross, incl. VAT)')}"
                                                    f"/(1+{a('German VAT on consumer plans')})")
        ws[R("Team plan revenue")] = f"={R('Active teams')}*{a('Share of active teams that pay the team plan')}*{a('Team plan price (net, B2B)')}"
        ws[R("League revenue")] = f"={R('Active leagues')}*{a('League / Landesverband plan price (net)')}"
        ws[R("Total revenue")] = f"={R('Player plan revenue (net of VAT)')}+{R('Team plan revenue')}+{R('League revenue')}"
        ws[R("App Store fees")] = f"={R('Player plan revenue (net of VAT)')}*{a('App Store fee on in-app plans')}"
        ws[R("Payment fees")] = f"=({R('Team plan revenue')}+{R('League revenue')})*{a('Payment fees on team/league plans (web)')}"
        ws[R("Infra")] = f"={R('Active teams')}*{a('Infra cost per active team per month')}"
        ws[R("Contribution margin")] = f"={R('Total revenue')}-{R('App Store fees')}-{R('Payment fees')}-{R('Infra')}"
        hires = (f"=CHOOSE({R('Year')},{a('Hires in year 1')},{a('Hires in year 1')}+{a('Hires in year 2')},"
                 f"{a('Hires in year 1')}+{a('Hires in year 2')}+{a('Hires in year 3')},"
                 f"{a('Hires in year 1')}+{a('Hires in year 2')}+{a('Hires in year 3')}+{a('Hires in year 4')},"
                 f"{a('Hires in year 1')}+{a('Hires in year 2')}+{a('Hires in year 3')}+{a('Hires in year 4')}+{a('Hires in year 5')})")
        ws[R("Headcount (hires)")] = hires
        ws[R("Founder salaries")] = (f"=IF({R('Month')}>={a('Founder salary starts in month')},{a('Founders')}"
                                    f"*{a('Founder gross salary per month (each)')}*{a('Employer cost factor (German social security)')},0)")
        ws[R("Staff cost")] = f"={R('Headcount (hires)')}*{a('Loaded cost per hire per year')}/12"
        ws[R("Overhead")] = (f"={a('Base overhead per month (tools, legal, tax advisor)')}+({R('Headcount (hires)')}+{a('Founders')})"
                            f"*{a('Overhead per employee per month')}")
        ws[R("Customer acquisition")] = (f"={R('New teams (total)')}*{a('CAC per new team')}+{R('New league deals')}"
                                        f"*{a('CAC per new league deal')}")
        ws[R("Total opex")] = f"={R('Founder salaries')}+{R('Staff cost')}+{R('Overhead')}+{R('Customer acquisition')}"
        ws[R("EBITDA")] = f"={R('Contribution margin')}-{R('Total opex')}"
        fund = "+".join(f"IF({R('Month')}={a(f'Round {k} month')},{a(f'Round {k} amount ' + lbl)},0)"
                        for k, lbl in ((1, "(EXIST material costs)"), (2, "(pre-seed)"), (3, "(seed)"), (4, "(Series A)")))
        ws[R("Funding in")] = "=" + fund
        prev_cash = a("Starting cash") if first else P("Cash balance")
        ws[R("Cash balance")] = f"={prev_cash}+{R('Funding in')}+{R('EBITDA')}"
        ws[R("MRR")] = f"={R('Total revenue')}"
        ws[R("ARR")] = f"={R('MRR')}*12"
        ws.column_dimensions[c].width = 11
    # formats
    for n, i in row.items():
        fmt = NUM if n in ("Month", "Year", "DE new teams", "US new teams", "New teams (total)", "Active teams",
                           "Headcount (hires)", "Paying players/families") else (NUM1 if "league" in n.lower() and "revenue" not in n.lower() else EUR)
        for m in range(1, MONTHS + 1):
            cell = ws[f"{L(m+1)}{i}"]
            cell.number_format = fmt
            cell.font = BOLD if n in ("Total revenue", "Contribution margin", "EBITDA", "Cash balance", "ARR") else BLACK
    for m in range(1, MONTHS + 1):
        for i in (row["Month"],):
            ws[f"{L(m+1)}{i}"].font = HEAD
            ws[f"{L(m+1)}{i}"].fill = HEADFILL
    ws[f"A{row['Month']}"].font = HEAD
    ws[f"A{row['Month']}"].fill = HEADFILL
    ws.freeze_panes = "B4"
    return row


ROW = build_scenario("Profit-first", 0)
build_scenario("VC path", 1)

# ---------------------------------------------------------------- Summary
S = wb.create_sheet("Summary", 0)
S.column_dimensions["A"].width = 44
for c in "BCDEFGHIJKL":
    S.column_dimensions[c].width = 14
S["A1"] = "HooperGPT: how much money until profit, and is it a 10× VC case?"
S["A1"].font = Font(name=F, bold=True, size=14)
S["A2"] = "All numbers flow from the Assumptions sheet. Yellow inputs there are untested; replace them with pilot data before quoting."
S["A2"].font = Font(name=F, italic=True, size=9)
LAST = L(MONTHS + 1)


def rng(sheet, n):
    return f"'{sheet}'!$B${ROW[n]}:${LAST}${ROW[n]}"


r = 4
for scen_i, sheet in enumerate(("Profit-first", "VC path")):
    S[f"A{r}"] = sheet
    S[f"A{r}"].font = HEAD
    S[f"A{r}"].fill = ACCENT if scen_i else HEADFILL
    for k, y in enumerate(range(1, 6)):
        S[f"{L(k+2)}{r}"] = f"Year {y}"
        S[f"{L(k+2)}{r}"].font = HEAD
        S[f"{L(k+2)}{r}"].fill = ACCENT if scen_i else HEADFILL
    lines = [("Revenue", "Total revenue", "sum"), ("EBITDA", "EBITDA", "sum"), ("Year-end ARR", "ARR", "end"),
             ("Year-end active teams", "Active teams", "end"), ("Year-end cash", "Cash balance", "end"),
             ("Year-end headcount incl. founders", "Headcount (hires)", "endhc")]
    for j, (lab, key, mode) in enumerate(lines):
        rr = r + 1 + j
        S[f"A{rr}"] = lab
        S[f"A{rr}"].font = BLACK
        for k in range(5):
            c0 = L(2 + k * 12)
            c1 = L(1 + (k + 1) * 12)
            if mode == "sum":
                f = f"=SUM('{sheet}'!{c0}{ROW[key]}:{c1}{ROW[key]})"
            elif mode == "end":
                f = f"='{sheet}'!{c1}{ROW[key]}"
            else:
                f = f"='{sheet}'!{c1}{ROW[key]}+{ref('Founders', scen_i)}"
            S[f"{L(k+2)}{rr}"] = f
            S[f"{L(k+2)}{rr}"].font = GREEN
            S[f"{L(k+2)}{rr}"].number_format = NUM if "teams" in lab or "headcount" in lab else EUR
    rr = r + 1 + len(lines) + 1
    kp = [
        ("Total money raised (all rounds)", f"=SUM({rng(sheet,'Funding in')})", EUR),
        ("Lowest cash balance (must stay above 0)", f"=MIN({rng(sheet,'Cash balance')})", EUR),
        ("Month of lowest cash", f"=MATCH(MIN({rng(sheet,'Cash balance')}),{rng(sheet,'Cash balance')},0)", NUM),
        ("First month with positive EBITDA", f"=IFERROR(MATCH(TRUE,INDEX({rng(sheet,'EBITDA')}>0,0),0),\"not in 60 months\")", NUM),
        ("Total money needed (raised + any cash shortfall)", f"=SUM({rng(sheet,'Funding in')})-MIN(0,MIN({rng(sheet,'Cash balance')}))", EUR),
        ("Month-60 ARR", f"='{sheet}'!{LAST}{ROW['ARR']}", EUR),
        ("Month-60 monthly EBITDA", f"='{sheet}'!{LAST}{ROW['EBITDA']}", EUR),
    ]
    for lab, f, fmt in kp:
        S[f"A{rr}"] = lab
        S[f"A{rr}"].font = BOLD
        S[f"B{rr}"] = f
        S[f"B{rr}"].number_format = fmt
        S[f"B{rr}"].font = GREEN
        rr += 1
    r = rr + 2

# ---------------------------------------------------------------- VC return check
V = wb.create_sheet("VC 10x check")
V.column_dimensions["A"].width = 58
V.column_dimensions["B"].width = 18
V.column_dimensions["C"].width = 70
V["A1"] = "Does HooperGPT return 10× to a pre-seed investor?"
V["A1"].font = Font(name=F, bold=True, size=14)
V["A2"] = "Power law: one company must return the fund (Köhn, Venture Finance script ch. 6.1). Blue = input."
V["A2"].font = Font(name=F, italic=True, size=9)
vrows = [
    ("Pre-seed cheque (CODE Capital)", "=Assumptions!$C$" + str(name_row["Round 2 amount (pre-seed)"]), EUR, "Link to VC path pre-seed.", False),
    ("Pre-seed post-money valuation (cap)", 2000000, EUR, "ASSUMPTION - Europe pre-seed median ~$3.5M (Equidam Q1 2026); student pre-seed lower.", True),
    ("Investor ownership after pre-seed", "=B4/B5", PCT, "", False),
    ("Dilution at seed", 0.2, PCT, "Typical priced seed dilution ~20% (Carta State of Seed 2025).", False),
    ("Dilution at Series A", 0.2, PCT, "ASSUMPTION - typical.", False),
    ("Dilution at later rounds (B, C combined)", 0.3, PCT, "ASSUMPTION.", False),
    ("Investor ownership at exit", "=B6*(1-B7)*(1-B8)*(1-B9)", PCT, "", False),
    ("Target multiple", 10, MULT, "The 10× bar for a venture position.", False),
    ("Exit value needed for 10× on this cheque", "=B10*B4/B10*B11/B10", EUR, "", False),
    ("Exit multiple on ARR (vertical SaaS / sports-tech)", 6, MULT, "ASSUMPTION - private vertical SaaS exits often 4–8× ARR; test against Hudl/Veo deal comps.", True),
    ("ARR needed at exit", "=B12/B13", EUR, "", False),
    ("VC path ARR in month 60", "='VC path'!" + LAST + str(ROW["ARR"]), EUR, "From the VC path sheet.", False),
    ("Profit-first ARR in month 60", "='Profit-first'!" + LAST + str(ROW["ARR"]), EUR, "From the Profit-first sheet.", False),
    ("VC path reaches the 10× ARR by month 60?", '=IF(B15>=B14,"YES","NO - needs more growth or time")', None, "", False),
    ("Years of growth after month 60 needed at 50%/yr (VC path)", "=IF(B15>=B14,0,LN(B14/B15)/LN(1.5))", NUM1, "ASSUMPTION - 50% annual ARR growth after year 5.", False),
]
for i, (lab, v, fmt, note, untested) in enumerate(vrows):
    rr = 4 + i
    V[f"A{rr}"] = lab
    V[f"A{rr}"].font = BOLD if "needed" in lab or "reaches" in lab else BLACK
    V[f"B{rr}"] = v
    is_input = not (isinstance(v, str) and v.startswith("="))
    V[f"B{rr}"].font = BLUE if is_input else (GREEN if "!" in str(v) else BLACK)
    if fmt:
        V[f"B{rr}"].number_format = fmt
    if untested:
        V[f"B{rr}"].fill = YELLOW
    V[f"C{rr}"] = note
    V[f"C{rr}"].font = Font(name=F, size=9)
# fix exit value formula: target × cheque ÷ ownership at exit
V["B12"] = "=B11*B4/B10"

for ws in wb.worksheets:
    ws.sheet_view.showGridLines = False
wb.save(OUT)
print("saved", OUT)
