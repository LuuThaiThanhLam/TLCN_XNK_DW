from __future__ import annotations

import py_compile
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[1]
REPORT_PATH = PROJECT_ROOT / "results" / "offline_verification_report.md"

FORBIDDEN_PATTERNS = [
    (r"\bSSAS\b", "Legacy SSAS reference"),
    (r"SQLEXPRESS", "Legacy SQL Server instance reference"),
    (r"Power BI", "Legacy Power BI reference"),
    (r"\bTRY_CONVERT\b", "T-SQL TRY_CONVERT syntax"),
    (r"\bTRY_CAST\b", "T-SQL TRY_CAST syntax"),
    (r"\bNVARCHAR\b", "T-SQL NVARCHAR type"),
    (r"\bdbo\.", "T-SQL dbo schema prefix"),
    (r"\bCREATE OR ALTER\b", "T-SQL CREATE OR ALTER syntax"),
    (r"\bOUTER APPLY\b", "T-SQL OUTER APPLY syntax"),
    (r"\bMSSQLSERVER1\b", "Legacy SSAS instance reference"),
    (r"Effectively Handled", "Incorrect tariff term (use Effectively Applied AHS)"),
    (r"khóa luận", "Wrong document type (use tiểu luận)"),
    (r"Data Mart vật lý", "Imprecise terminology (use Summary Table / Materialized View)"),
    (r"semi-additive", "Incorrect tariff additivity term (use Non-additive)"),
]


def check_python_compile() -> list[str]:
    errors = []
    for folder in ("ingestion", "mining", "airflow/dags", "scripts"):
        base = PROJECT_ROOT / folder
        if not base.exists():
            continue
        for py_file in sorted(base.rglob("*.py")):
            try:
                py_compile.compile(str(py_file), doraise=True)
            except py_compile.PyCompileError as exc:
                errors.append(f"{py_file}: {exc}")
    return errors


def check_yaml_structure() -> list[str]:
    errors = []
    dbt_root = PROJECT_ROOT / "dbt_project"
    yml_files = [PROJECT_ROOT / "docker-compose.yml"] + sorted(
        yf
        for yf in dbt_root.rglob("*.yml")
        if yf.is_file() and not any(part in ("target", "dbt_packages") for part in yf.relative_to(dbt_root).parts)
    )
    for yf in yml_files:
        text = yf.read_text(encoding="utf-8")
        if "\t" in text:
            errors.append(f"{yf}: contains tab character(s)")
        if not text.strip():
            errors.append(f"{yf}: empty YAML file")
    dc_text = (PROJECT_ROOT / "docker-compose.yml").read_text(encoding="utf-8")
    for req in ("services:", "postgres:", "minio:", "clickhouse:", "airflow-webserver:", "airflow-scheduler:", "metabase:"):
        if req not in dc_text:
            errors.append(f"docker-compose.yml missing '{req}'")
    return errors


def check_cleanliness() -> list[str]:
    findings = []
    scan_exts = {".sql", ".yml", ".py", ".md"}
    skip_rel = {
        "results/offline_verification_report.md",
        "docs/02_terminology_glossary.md",
        "docs/04_report_outline.md",
        "scripts/verify_offline.py",
    }
    for path in sorted(PROJECT_ROOT.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in scan_exts:
            continue
        rel = path.relative_to(PROJECT_ROOT).as_posix()
        if (
            rel in skip_rel
            or rel.startswith("data/")
            or rel.startswith("dbt_project/target/")
            or rel.startswith("airflow/logs/")
            or "__pycache__" in rel
        ):
            continue
        content = path.read_text(encoding="utf-8", errors="replace")
        for pat, desc in FORBIDDEN_PATTERNS:
            if re.search(pat, content, flags=re.IGNORECASE):
                findings.append(f"{rel}: {desc} ({pat})")
    return findings


def check_cli_selftests() -> list[str]:
    errors = []
    scripts = [
        "ingestion/extract/extract_comtrade_vn.py",
        "ingestion/extract/extract_comtrade_mirror.py",
        "ingestion/extract/extract_wits_tariff.py",
        "ingestion/extract/extract_wb_macro.py",
        "ingestion/extract/extract_wb_pinksheet.py",
    ]
    for s in scripts:
        res = subprocess.run(
            [sys.executable, str(PROJECT_ROOT / s), "--selftest"],
            capture_output=True,
            text=True,
        )
        if res.returncode != 0:
            errors.append(f"{s} --selftest failed: {res.stderr.strip()}")
    return errors


def check_structure_counts() -> list[dict]:
    dbt_root = PROJECT_ROOT / "dbt_project"
    dims = list((dbt_root / "models" / "core_dwh" / "dimensions").glob("*.sql"))
    bridges = list((dbt_root / "models" / "core_dwh" / "bridges").glob("*.sql"))
    facts = list((dbt_root / "models" / "core_dwh" / "facts").glob("*.sql")) + list(
        (dbt_root / "models" / "mining").glob("*.sql")
    )
    marts = list((dbt_root / "models" / "marts").glob("*.sql"))
    staging = list((dbt_root / "models" / "staging").glob("*.sql"))
    seeds = list((dbt_root / "seeds").glob("*.csv"))
    dags = list((PROJECT_ROOT / "airflow" / "dags").glob("dag_*.py"))

    checks = [
        ("S1_DIMS", "Số bảng chiều trong core_dwh/dimensions", 13, len(dims)),
        ("S2_BRIDGES", "Số bảng cầu nối trong core_dwh/bridges", 1, len(bridges)),
        ("S3_FACTS", "Số bảng sự kiện (core_dwh/facts + mining)", 5, len(facts)),
        ("S4_MARTS", "Số bảng Mart trong models/marts", 10, len(marts)),
        ("S5_STAGING", "Số view Staging trong models/staging", 7, len(staging)),
        ("S6_SEEDS", "Số tập dữ liệu tham chiếu (seeds)", 9, len(seeds)),
        ("S7_DAGS", "Số Airflow DAG điều phối", 4, len(dags)),
    ]
    return [
        {
            "id": cid,
            "desc": desc,
            "expected": exp,
            "actual": act,
            "status": "PASS" if exp == act else "FAIL",
        }
        for cid, desc, exp, act in checks
    ]


def main() -> int:
    py_errs = check_python_compile()
    yml_errs = check_yaml_structure()
    clean_errs = check_cleanliness()
    cli_errs = check_cli_selftests()
    struct_tests = check_structure_counts()

    all_struct_pass = all(t["status"] == "PASS" for t in struct_tests)
    overall_ok = not (py_errs or yml_errs or clean_errs or cli_errs) and all_struct_pass

    lines = [
        "# Báo cáo Kiểm chứng Hệ thống — TLCN_DW_XNK (v2.0 — Đề cương P0)",
        "",
        f"- Thời điểm chạy: `{datetime.now(timezone.utc).isoformat(timespec='seconds')}`",
        f"- Kết luận tổng thể: **{'100% PASS' if overall_ok else 'FAIL'}**",
        "",
        "## 1. Kiểm tra Tĩnh (Syntax, YAML, Thuật ngữ & Selftest)",
        f"- Python `py_compile`: **{'PASS' if not py_errs else 'FAIL'}** ({len(py_errs)} lỗi)",
        f"- YAML / Docker Compose: **{'PASS' if not yml_errs else 'FAIL'}** ({len(yml_errs)} lỗi)",
        f"- Quét sạch T-SQL / MSBI / lỗi thuật ngữ: **{'PASS' if not clean_errs else 'FAIL'}** ({len(clean_errs)} phát hiện)",
        f"- CLI Extractors `--selftest`: **{'PASS' if not cli_errs else 'FAIL'}** ({len(cli_errs)} lỗi)",
        "",
        "## 2. Kiểm tra Cấu trúc Thành phần Hệ thống (5 Fact · 13 Dim · 1 Bridge · 10 Mart · 4 DAG)",
        "| Mã | Hạng mục | Kỳ vọng | Thực tế | Kết quả |",
        "|---|---|---:|---:|:---:|",
    ]
    for t in struct_tests:
        lines.append(f"| `{t['id']}` | {t['desc']} | {t['expected']} | {t['actual']} | **{t['status']}** |")

    REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    REPORT_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print(f"Python compile errors : {len(py_errs)}")
    print(f"YAML structure errors : {len(yml_errs)}")
    print(f"Cleanliness findings  : {len(clean_errs)}")
    print(f"CLI selftest errors   : {len(cli_errs)}")
    print(f"Structure checks      : {sum(1 for t in struct_tests if t['status'] == 'PASS')}/{len(struct_tests)} PASS")
    if clean_errs:
        for e in clean_errs[:10]:
            print("  CLEANLINESS:", e)
    return 0 if overall_ok else 1


if __name__ == "__main__":
    sys.exit(main())
