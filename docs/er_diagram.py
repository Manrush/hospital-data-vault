# -*- coding: utf-8 -*-
"""Даталогические модели (ER-диаграммы) для ЛР №2.

Диаграммы строятся в масштабе, близком к печатному (единица данных ≈ 1 см,
ширина рисунка ≈ 16,5 см), поэтому подписи остаются читаемыми на бумаге.
Связи рисуются ПОД прямоугольниками (прямоугольники залиты белым), поэтому
линии визуально проходят «за» таблицами.

После построения выполняется объективная проверка: реальные габариты каждой
надписи (get_window_extent) сравниваются с границами её таблицы, а также
проверяется отсутствие наложений таблиц друг на друга.
"""
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch
from matplotlib.lines import Line2D

SCR = r"C:\Users\NoVa\study\bd\screens"
plt.rcParams["font.family"] = "DejaVu Sans"

HUB_COLOR = "#DCE6F1"
LINK_COLOR = "#FCE4D6"
SAT_COLOR = "#E2EFDA"
REF_COLOR = "#EDE7F6"
FACT_COLOR = "#FFF2CC"

HEADER_BASE = 0.26
TITLE_LINE = 0.32
ROW_H = 0.42
PAD = 0.18


def wrap(name, limit):
    if len(name) <= limit:
        return [name]
    parts, lines, cur = name.split("_"), [], ""
    for p in parts:
        cand = (cur + "_" + p) if cur else p
        if len(cand) <= limit:
            cur = cand
        else:
            if cur:
                lines.append(cur)
            cur = p
    if cur:
        lines.append(cur)
    return lines


class Table:
    def __init__(self, name, fields, color, pos, width, title_limit=14):
        self.name = name
        self.fields = fields
        self.color = color
        self.x, self.y = pos
        self.width = width
        self.title = wrap(name, title_limit)
        self.header_h = HEADER_BASE + TITLE_LINE * len(self.title)
        self.h = self.header_h + ROW_H * len(fields) + PAD
        self.cx = self.x + width / 2.0
        self.cy = self.y + self.h / 2.0


def boxes(ax, tables, fs_name, fs_field):
    texts = []
    for t in tables:
        ax.add_patch(FancyBboxPatch((t.x, t.y), t.width, t.h,
                                    boxstyle="round,pad=0,rounding_size=0.08",
                                    linewidth=0.7, edgecolor="#44546A",
                                    facecolor="white", zorder=3))
        ax.add_patch(FancyBboxPatch((t.x, t.y + t.h - t.header_h), t.width,
                                    t.header_h,
                                    boxstyle="round,pad=0,rounding_size=0.08",
                                    linewidth=0.7, edgecolor="#44546A",
                                    facecolor=t.color, zorder=4))
        top = t.y + t.h - HEADER_BASE / 2.0 - TITLE_LINE / 2.0
        for i, line in enumerate(t.title):
            texts.append((ax.text(t.cx, top - i * TITLE_LINE, line,
                                  ha="center", va="center", fontsize=fs_name,
                                  fontweight="bold", color="#20313F", zorder=6), t))
        if t.fields:
            first = t.y + t.h - t.header_h - PAD / 2.0 - ROW_H / 2.0
            for i, (fname, kind) in enumerate(t.fields):
                mark = {"PK": " (PK)", "FK": " (FK)", "": ""}[kind]
                texts.append((ax.text(t.x + 0.12, first - i * ROW_H,
                                      fname + mark, ha="left", va="center",
                                      fontsize=fs_field, color="#1F2933",
                                      zorder=6), t))
    return texts


def finish(fig, ax, path, tables, texts, title, legend=None, dpi=300):
    ax.set_title(title, fontsize=8.6, fontweight="bold", pad=6, color="#20313F")
    if legend:
        handles = [FancyBboxPatch((0, 0), 1, 1,
                                  boxstyle="round,pad=0,rounding_size=0.08",
                                  facecolor=col, edgecolor="#44546A",
                                  linewidth=0.5, label=lab)
                   for lab, col in legend]
        ax.legend(handles=handles, loc="lower center",
                  bbox_to_anchor=(0.5, -0.01), ncol=len(legend),
                  fontsize=6.4, frameon=False, handlelength=1.1,
                  columnspacing=1.2, handletextpad=0.5)
    fig.subplots_adjust(left=0.005, right=0.995, top=0.945, bottom=0.045)
    fig.canvas.draw()
    renderer = fig.canvas.get_renderer()
    inv = ax.transData.inverted()

    problems = []
    for txt, t in texts:
        bb = txt.get_window_extent(renderer=renderer)
        x0, y0 = inv.transform((bb.x0, bb.y0))
        x1, y1 = inv.transform((bb.x1, bb.y1))
        if x0 < t.x + 0.03 or x1 > t.x + t.width - 0.03:
            problems.append(("text-width", t.name, round(x0 - t.x, 2),
                             round(x1 - (t.x + t.width), 2)))
        if y0 < t.y + 0.02 or y1 > t.y + t.h - 0.02:
            problems.append(("text-height", t.name, round(y0 - t.y, 2),
                             round(y1 - (t.y + t.h), 2)))
    for i, a in enumerate(tables):
        for b in tables[i + 1:]:
            ox = min(a.x + a.width, b.x + b.width) - max(a.x, b.x)
            oy = min(a.y + a.h, b.y + b.h) - max(a.y, b.y)
            if ox > 0.02 and oy > 0.02:
                problems.append(("overlap", a.name, b.name,
                                 round(ox, 2), round(oy, 2)))
    fig.savefig(path, dpi=dpi, facecolor="white")
    plt.close(fig)
    print("  %-28s объекты: %2d, проблем: %d" % (path.split("\\")[-1],
                                                 len(tables), len(problems)))
    for p in problems:
        print("     !", p)
    return problems


# =====================================================================
#  Рисунок 1. Модель 3NF — 12 таблиц
# =====================================================================
def schema_3nf():
    fs_name, fs_field = 7.0, 6.2
    W, G = 3.7, 4.05
    t = [
        Table("icd10", [("icd_code", "PK"), ("icd_name", ""), ("chapter", "")],
              REF_COLOR, (0.2, 13.4), W, 12),
        Table("patient", [("patient_id", "PK"), ("snils", ""), ("last_name", ""),
                          ("birth_date", ""), ("phone", "")],
              REF_COLOR, (0.2 + G, 13.4), W, 12),
        Table("department", [("department_id", "PK"), ("dept_name", ""),
                             ("building", ""), ("floor", "")],
              REF_COLOR, (0.2 + 2 * G, 13.4), W, 12),
        Table("staff", [("staff_id", "PK"), ("last_name", ""), ("position", ""),
                        ("hired_at", "")], REF_COLOR, (0.2 + 3 * G, 13.4), W, 12),
        Table("referral", [("referral_id", "PK"), ("patient_id", "FK"),
                           ("icd_code", "FK"), ("urgency", "")],
              REF_COLOR, (0.2, 8.5), W, 12),
        Table("admission", [("admission_id", "PK"), ("patient_id", "FK"),
                            ("referral_id", "FK"), ("department_id", "FK"),
                            ("bed_id", "FK"), ("doctor_id", "FK"),
                            ("icd_code", "FK"), ("admission_type", "")],
              FACT_COLOR, (0.2 + G, 8.4), W, 12),
        Table("service", [("service_id", "PK"), ("service_code", ""),
                          ("service_name", ""), ("base_price", "")],
              REF_COLOR, (0.2 + 3 * G, 8.5), W, 12),
        Table("ward", [("ward_id", "PK"), ("department_id", "FK"),
                       ("ward_number", ""), ("capacity", "")],
              REF_COLOR, (0.2, 3.9), W, 12),
        Table("bed", [("bed_id", "PK"), ("ward_id", "FK"), ("bed_number", ""),
                      ("bed_status", "")], REF_COLOR, (0.2 + G, 3.9), W, 12),
        Table("service_provided", [("provided_id", "PK"), ("admission_id", "FK"),
                                   ("service_id", "FK"), ("staff_id", "FK"),
                                   ("amount", "")], FACT_COLOR, (0.2 + 2 * G, 3.9), W, 14),
        Table("lab_test", [("lab_id", "PK"), ("admission_id", "FK"),
                           ("staff_id", "FK"), ("result_value", "")],
              FACT_COLOR, (0.2 + 3 * G, 3.9), W, 12),
        Table("vital_sign", [("vital_id", "PK"), ("admission_id", "FK"),
                             ("staff_id", "FK"), ("measured_at", ""),
                             ("pulse", "")], FACT_COLOR, (0.2 + G, -1.1), W, 12),
    ]
    fks = [("referral", "icd10"), ("referral", "patient"),
           ("ward", "department"), ("bed", "ward"),
           ("admission", "patient"), ("admission", "referral"),
           ("admission", "department"), ("admission", "bed"),
           ("admission", "staff"), ("admission", "icd10"),
           ("service_provided", "admission"), ("service_provided", "service"),
           ("service_provided", "staff"),
           ("lab_test", "admission"), ("lab_test", "staff"),
           ("vital_sign", "admission"), ("vital_sign", "staff")]

    fig, ax = plt.subplots(figsize=(6.9, 8.2), dpi=300)
    ax.set_xlim(0.0, 16.4)
    ax.set_ylim(-0.6, 16.9)
    ax.axis("off")
    by = {x.name: x for x in t}
    for child, parent in fks:
        c, p = by[child], by[parent]
        ym = (c.cy + p.cy) / 2.0
        ax.add_line(Line2D([c.cx, c.cx, p.cx, p.cx], [c.cy, ym, ym, p.cy],
                           color="#5A6B7C", lw=0.7, zorder=1))
    texts = boxes(ax, t, fs_name, fs_field)
    finish(fig, ax, SCR + r"\lab2_03_er_3nf.png", t, texts,
           "Даталогическая модель предметной области «Приёмный покой» (3NF)",
           legend=[("справочники", REF_COLOR), ("факты и события", FACT_COLOR)])


# =====================================================================
#  Рисунок 2. Data Vault: хабы и связи
# =====================================================================
def schema_dv_hl():
    fs_name, fs_field = 6.8, 6.0
    hubs = ["hub_patient", "hub_staff", "hub_department", "hub_ward",
            "hub_bed", "hub_icd", "hub_service", "hub_referral"]
    W, G, Y1 = 1.92, 2.0, 5.6
    t = []
    for i, h in enumerate(hubs):
        t.append(Table(h, [("hk", "PK"), ("bk", "")], HUB_COLOR,
                       (0.15 + i * G, Y1), W, 11))
    links = [("link_admission",
              [("link_admission_hk", "PK"), ("hub_patient_hk", "FK"),
               ("hub_department_hk", "FK"), ("hub_staff_hk", "FK"),
               ("hub_bed_hk", "FK"), ("hub_referral_hk", "FK")]),
             ("link_service_provided",
              [("link_sp_hk", "PK"), ("link_admission_hk", "FK"),
               ("hub_service_hk", "FK"), ("hub_staff_hk", "FK")]),
             ("link_vital",
              [("link_vital_hk", "PK"), ("link_admission_hk", "FK"),
               ("hub_staff_hk", "FK")]),
             ("link_lab_test",
              [("link_lab_hk", "PK"), ("link_admission_hk", "FK"),
               ("hub_staff_hk", "FK")])]
    widths = [3.9, 3.9, 3.4, 3.4]
    xs = [0.2, 4.35, 8.6, 12.15]
    for (name, fields), w, x in zip(links, widths, xs):
        t.append(Table(name, fields, LINK_COLOR, (x, 0.7), w, 12))

    fig, ax = plt.subplots(figsize=(6.9, 3.6), dpi=300)
    ax.set_xlim(0.0, 16.2)
    ax.set_ylim(0.2, 8.4)
    ax.axis("off")
    by = {x.name: x for x in t}
    pairs = [("link_admission", "hub_patient"), ("link_admission", "hub_referral"),
             ("link_admission", "hub_department"), ("link_admission", "hub_bed"),
             ("link_admission", "hub_staff"),
             ("link_service_provided", "hub_service"),
             ("link_service_provided", "hub_staff"),
             ("link_service_provided", "link_admission"),
             ("link_vital", "link_admission"), ("link_vital", "hub_staff"),
             ("link_lab_test", "link_admission"), ("link_lab_test", "hub_staff")]
    # связи рисуем от нижней границы хаба к верхней границе связи
    for child, parent in pairs:
        c, p = by[child], by[parent]
        y_from = p.y if p.y > c.y else p.y + p.h
        y_to = c.y + c.h if c.y < p.y else c.y
        ax.add_line(Line2D([c.cx, c.cx, p.cx, p.cx],
                           [y_to, (y_to + y_from) / 2.0, (y_to + y_from) / 2.0, y_from],
                           color="#5A6B7C", lw=0.6, zorder=1))
    texts = boxes(ax, t, fs_name, fs_field)
    finish(fig, ax, SCR + r"\lab2_04_er_dv.png", t, texts,
           "Модель Data Vault 2.0: хабы (Hub) и связи (Link)",
           legend=[("хабы (Hub)", HUB_COLOR), ("связи (Link)", LINK_COLOR)])


# =====================================================================
#  Рисунок 3. Data Vault: спутники и их родительские объекты
# =====================================================================
def schema_dv_sat():
    fs_name, fs_field = 6.6, 5.8
    pairs = [
        ("hub_patient", "sat_patient_details", [("last_name", "")]),
        ("hub_staff", "sat_staff_details", [("position", "")]),
        ("hub_department", "sat_department_details", [("floor", "")]),
        ("hub_ward", "sat_ward_details", [("capacity", "")]),
        ("hub_bed", "sat_bed_details", [("bed_status", "")]),
        ("hub_icd", "sat_icd_details", [("icd_name", "")]),
        ("hub_service", "sat_service_details", [("base_price", "")]),
        ("hub_referral", "sat_referral_details", [("urgency", "")]),
        ("link_admission", "sat_admission_details", [("admission_type", "")]),
        ("link_service_provided", "sat_service_provided_details", [("amount", "")]),
        ("link_vital", "sat_vital_details", [("pulse", "")]),
        ("link_lab_test", "sat_lab_test_details", [("result_value", "")]),
    ]
    PY, PW, SY, SW = 13.9, 2.15, 3.05, 4.3
    RH = 2.55
    t = []
    for i, (parent, sat, fields) in enumerate(pairs):
        col, row = divmod(i, 6)
        x0 = 0.15 + col * 8.0
        y = PY - row * RH
        sc = SAT_COLOR
        pc = HUB_COLOR if parent.startswith("hub_") else LINK_COLOR
        sat_t = Table(sat, [("hashdiff", "")] + fields, sc,
                      (x0 + 2.55, y), SW, 13)
        parent_t = Table(parent, [], pc, (x0, 0.0), PW, 13)
        parent_t.y = y + (sat_t.h - parent_t.h) / 2.0
        parent_t.cy = parent_t.y + parent_t.h / 2.0
        t.append(parent_t)
        t.append(sat_t)

    fig, ax = plt.subplots(figsize=(6.9, 6.9), dpi=300)
    ax.set_xlim(0.0, 16.2)
    ax.set_ylim(0.4, 16.6)
    ax.axis("off")
    by = {x.name: x for x in t}
    for parent, sat, _f in pairs:
        p, s = by[parent], by[sat]
        y = p.y + p.h / 2.0
        ax.annotate("", xy=(s.x, y), xytext=(p.x + p.width, y),
                    arrowprops=dict(arrowstyle="-|>", color="#5A6B7C",
                                    lw=0.7, shrinkA=0, shrinkB=0), zorder=2)
    texts = boxes(ax, t, fs_name, fs_field)
    finish(fig, ax, SCR + r"\lab2_05_er_dv_sat.png", t, texts,
           "Модель Data Vault 2.0: спутники (Satellite) и их родительские объекты",
           legend=[("хабы (Hub)", HUB_COLOR), ("связи (Link)", LINK_COLOR),
                   ("спутники (Satellite)", SAT_COLOR)])


if __name__ == "__main__":
    print("Построение даталогических моделей:")
    schema_3nf()
    schema_dv_hl()
    schema_dv_sat()
