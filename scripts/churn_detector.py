"""
identifica empresas com taxa de utilizacao abaixo de 30%
"""

import argparse
import logging
import sys
from pathlib import Path

import pandas as pd

try:
    import duckdb
except ImportError:
    duckdb = None


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger(__name__)

BASE_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = BASE_DIR / "data" / "generated"
OUTPUT_DIR = BASE_DIR / "data" / "output"
DB_PATH = DATA_DIR / "woba_analytics.duckdb"

DEFAULT_THRESHOLD = 30.0


def read_from_duckdb(db_path: Path) -> pd.DataFrame:
    """Le mart_credit_utilization diretamente do DuckDB."""
    if duckdb is None:
        logger.error("duckdb nao instalado. Use: pip install duckdb")
        sys.exit(1)

    logger.info(f"Lendo dados do DuckDB: {db_path}")
    conn = duckdb.connect(str(db_path), read_only=True)

    try:
        df = conn.execute("""
            select
                comp_id_company,
                comp_no_company,
                comp_no_industry,
                comp_qt_employee,
                pln_no_type,
                dat_no_year_month,
                mcu_qt_credit_used,
                mcu_qt_booking,
                mcu_pc_utilization,
                mcu_pc_avg_general,
                mcu_pc_avg_plan_type,
                mcu_vl_diff_vs_general,
                mcu_in_churn_risk
            from main_gold.mart_credit_utilization
        """).fetchdf()

        logger.info(f"  {len(df)} registros lidos")
        return df

    finally:
        conn.close()


def read_from_csv(csv_path: Path) -> pd.DataFrame:
    """Le dados de um CSV exportado."""
    logger.info(f"Lendo dados do CSV: {csv_path}")
    df = pd.read_csv(csv_path)
    logger.info(f"  {len(df)} registros lidos")
    return df



def detect_churn_candidates(
    df: pd.DataFrame,
    threshold: float = DEFAULT_THRESHOLD,
) -> pd.DataFrame:
    """
    Identifica empresas com taxa de utilizacao abaixo do threshold.

    Args:
        df: DataFrame com dados de utilizacao de creditos
        threshold: percentual minimo de utilizacao (default: 30%)

    Returns:
        DataFrame filtrado com candidatas a churn, ordenado por utilizacao
    """
    logger.info(f"Filtrando empresas com utilizacao < {threshold}%...")

    churn_candidates = df[df["mcu_pc_utilization"] < threshold].copy()

    churn_candidates = churn_candidates.sort_values(
        by=["mcu_pc_utilization", "comp_no_company"],
        ascending=[True, True],
    )

    total_companies = df["comp_id_company"].nunique()
    churn_companies = churn_candidates["comp_id_company"].nunique()

    logger.info(f"  Total de empresas: {total_companies}")
    logger.info(f"  Candidatas a churn: {churn_companies}")
    logger.info(f"  Percentual em risco: {round(churn_companies / total_companies * 100, 1)}%")

    return churn_candidates


def generate_summary(df: pd.DataFrame, churn_df: pd.DataFrame) -> pd.DataFrame:
    """Gera resumo agregado por industria."""
    summary = churn_df.groupby("comp_no_industry").agg(
        qt_companies=("comp_id_company", "nunique"),
        avg_utilization=("mcu_pc_utilization", "mean"),
        total_credits_used=("mcu_qt_credit_used", "sum"),
        total_bookings=("mcu_qt_booking", "sum"),
    ).reset_index()

    summary["avg_utilization"] = summary["avg_utilization"].round(2)
    summary = summary.sort_values("qt_companies", ascending=False)

    return summary

def export_results(
    churn_df: pd.DataFrame,
    summary_df: pd.DataFrame,
    output_dir: Path,
    output_format: str = "csv",
) -> None:
    """Exporta resultados em CSV ou JSON."""
    output_dir.mkdir(parents=True, exist_ok=True)

    if output_format == "csv":
        churn_path = output_dir / "churn_candidates.csv"
        summary_path = output_dir / "churn_summary_by_industry.csv"
        churn_df.to_csv(churn_path, index=False)
        summary_df.to_csv(summary_path, index=False)
    elif output_format == "json":
        churn_path = output_dir / "churn_candidates.json"
        summary_path = output_dir / "churn_summary_by_industry.json"
        churn_df.to_json(churn_path, orient="records", indent=2)
        summary_df.to_json(summary_path, orient="records", indent=2)
    else:
        logger.error(f"Formato nao suportado: {output_format}")
        sys.exit(1)

    logger.info(f"  Candidatas exportadas: {churn_path}")
    logger.info(f"  Resumo exportado: {summary_path}")


def main() -> None:
    """Executa deteccao de churn."""
    parser = argparse.ArgumentParser(
        description="Detector de Churn",
    )
    parser.add_argument(
        "--source",
        choices=["duckdb", "csv"],
        default="duckdb",
        help="Fonte dos dados (default: duckdb)",
    )
    parser.add_argument(
        "--csv-path",
        type=Path,
        default=DATA_DIR / "mart_credit_utilization.csv",
        help="Caminho do CSV (se source=csv)",
    )
    parser.add_argument(
        "--threshold",
        type=float,
        default=DEFAULT_THRESHOLD,
        help=f"Threshold  para churn (default: {DEFAULT_THRESHOLD}%%)",
    )
    parser.add_argument(
        "--output-format",
        choices=["csv", "json"],
        default="csv",
        help="Formato de saida (default: csv)",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=OUTPUT_DIR,
        help=f"Diretorio de saida (default: {OUTPUT_DIR})",
    )

    args = parser.parse_args()

    logger.info("=" * 60)
    logger.info("Detector de Churn")
    logger.info("=" * 60)

    if args.source == "duckdb":
        df = read_from_duckdb(DB_PATH)
    else:
        df = read_from_csv(args.csv_path)

    if df.empty:
        logger.warning("Nenhum dado encontrado.")
        sys.exit(0)

    churn_candidates = detect_churn_candidates(df, threshold=args.threshold)
    summary = generate_summary(df, churn_candidates)

    export_results(
        churn_df=churn_candidates,
        summary_df=summary,
        output_dir=args.output_dir,
        output_format=args.output_format,
    )

    logger.info("")
    logger.info("Concluido")


if __name__ == "__main__":
    main()