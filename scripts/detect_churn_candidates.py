"""
Churn Risk Detection Pipeline
==============================
Reads credit utilization data (from mart_credit_utilization or simulated CSV),
identifies companies with utilization < 30%, enriches with risk context,
and outputs a structured file ready for CRM/alerting consumption.

Usage:
    python scripts/detect_churn_candidates.py \
        --input data/credit_utilization.csv \
        --output data/churn_candidates.json \
        --threshold 0.30

Author: Dyegho — Analytics Engineering, Woba
"""

import argparse
import json
import logging
import sys
from datetime import datetime
from pathlib import Path

import pandas as pd

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

DEFAULT_THRESHOLD = 0.30
REQUIRED_COLUMNS = [
    "company_id",
    "company_name",
    "plan_type",
    "reference_month",
    "credit_utilization_rate",
    "credits_consumed_total",
    "credits_available_total",
]


def generate_sample_data() -> pd.DataFrame:
    """Generate simulated credit utilization data for demonstration."""

    data = [
        {
            "company_id": 1001,
            "company_name": "TechNova Ltda",
            "industry": "technology",
            "company_size_segment": "medium",
            "plan_id": 10,
            "plan_name": "Business 200",
            "plan_type": "business",
            "reference_month": "2025-01",
            "credits_consumed_total": 45,
            "credits_available_total": 200,
            "credit_utilization_rate": 0.225,
            "booking_count": 12,
            "active_users_count": 3,
        },
        {
            "company_id": 1002,
            "company_name": "Advocacia Silva & Souza",
            "industry": "legal",
            "company_size_segment": "small",
            "plan_id": 5,
            "plan_name": "Starter 50",
            "plan_type": "starter",
            "reference_month": "2025-01",
            "credits_consumed_total": 48,
            "credits_available_total": 50,
            "credit_utilization_rate": 0.96,
            "booking_count": 22,
            "active_users_count": 5,
        },
        {
            "company_id": 1003,
            "company_name": "Global Finance S.A.",
            "industry": "finance",
            "company_size_segment": "large",
            "plan_id": 20,
            "plan_name": "Enterprise 1000",
            "plan_type": "enterprise",
            "reference_month": "2025-01",
            "credits_consumed_total": 150,
            "credits_available_total": 1000,
            "credit_utilization_rate": 0.15,
            "booking_count": 30,
            "active_users_count": 8,
        },
        {
            "company_id": 1004,
            "company_name": "Startup Conecta",
            "industry": "technology",
            "company_size_segment": "micro",
            "plan_id": 5,
            "plan_name": "Starter 50",
            "plan_type": "starter",
            "reference_month": "2025-01",
            "credits_consumed_total": 10,
            "credits_available_total": 50,
            "credit_utilization_rate": 0.20,
            "booking_count": 4,
            "active_users_count": 2,
        },
        {
            "company_id": 1005,
            "company_name": "Construtora Horizonte",
            "industry": "construction",
            "company_size_segment": "medium",
            "plan_id": 10,
            "plan_name": "Business 200",
            "plan_type": "business",
            "reference_month": "2025-01",
            "credits_consumed_total": 180,
            "credits_available_total": 200,
            "credit_utilization_rate": 0.90,
            "booking_count": 55,
            "active_users_count": 15,
        },
        {
            "company_id": 1006,
            "company_name": "Educação Aberta EIRELI",
            "industry": "education",
            "company_size_segment": "small",
            "plan_id": 10,
            "plan_name": "Business 200",
            "plan_type": "business",
            "reference_month": "2025-01",
            "credits_consumed_total": 25,
            "credits_available_total": 200,
            "credit_utilization_rate": 0.125,
            "booking_count": 6,
            "active_users_count": 2,
        },
    ]
    return pd.DataFrame(data)


# ---------------------------------------------------------------------------
# Core Logic
# ---------------------------------------------------------------------------


def validate_input(df: pd.DataFrame) -> None:
    """Validate that the DataFrame contains all required columns."""
    missing = set(REQUIRED_COLUMNS) - set(df.columns)
    if missing:
        raise ValueError(f"Missing required columns: {missing}")
    logger.info(f"Input validated: {len(df)} rows, {len(df.columns)} columns.")


def identify_churn_candidates(
    df: pd.DataFrame,
    threshold: float = DEFAULT_THRESHOLD,
) -> pd.DataFrame:
    """
    Filter companies whose credit utilization rate falls below the threshold.
    Enrich with risk classification and wasted credit metrics.
    """

    candidates = df[df["credit_utilization_rate"] < threshold].copy()

    if candidates.empty:
        logger.info("No churn candidates found below threshold %.0f%%.", threshold * 100)
        return candidates

    # Enrich with derived risk columns
    candidates["credits_wasted"] = (
        candidates["credits_available_total"] - candidates["credits_consumed_total"]
    )

    candidates["wasted_pct"] = (
        candidates["credits_wasted"] / candidates["credits_available_total"]
    ).round(4)

    candidates["risk_tier"] = candidates["credit_utilization_rate"].apply(
        lambda rate: "critical" if rate < 0.10 else ("high" if rate < 0.20 else "medium")
    )

    candidates["recommended_action"] = candidates["risk_tier"].map(
        {
            "critical": "Immediate CSM outreach — schedule executive review",
            "high": "CSM check-in within 48h — propose plan adjustment",
            "medium": "Automated nurture campaign — usage tips & space suggestions",
        }
    )

    candidates = candidates.sort_values("credit_utilization_rate", ascending=True)

    logger.info(
        "Identified %d churn candidates (threshold: %.0f%%).",
        len(candidates),
        threshold * 100,
    )

    return candidates


def build_output_payload(candidates: pd.DataFrame, threshold: float) -> dict:
    """Build a structured JSON payload for downstream consumption."""

    return {
        "metadata": {
            "generated_at": datetime.utcnow().isoformat() + "Z",
            "pipeline": "churn_detection",
            "version": "1.0.0",
            "threshold": threshold,
            "total_candidates": len(candidates),
            "risk_distribution": candidates["risk_tier"].value_counts().to_dict()
            if not candidates.empty
            else {},
        },
        "candidates": candidates.to_dict(orient="records"),
    }


# ---------------------------------------------------------------------------
# I/O
# ---------------------------------------------------------------------------


def load_input(path: str | None) -> pd.DataFrame:
    """Load data from CSV/JSON file, or generate sample data if no path given."""
    if path is None:
        logger.info("No input file specified. Using simulated sample data.")
        return generate_sample_data()

    file_path = Path(path)
    if not file_path.exists():
        raise FileNotFoundError(f"Input file not found: {file_path}")

    if file_path.suffix == ".csv":
        return pd.read_csv(file_path)
    elif file_path.suffix == ".json":
        return pd.read_json(file_path)
    else:
        raise ValueError(f"Unsupported file format: {file_path.suffix}")


def save_output(payload: dict, path: str, fmt: str = "json") -> None:
    """Save the output payload to a file."""
    output_path = Path(path)
    output_path.parent.mkdir(parents=True, exist_ok=True)

    if fmt == "json":
        with open(output_path, "w", encoding="utf-8") as f:
            json.dump(payload, f, indent=2, ensure_ascii=False, default=str)
    elif fmt == "csv":
        pd.DataFrame(payload["candidates"]).to_csv(output_path, index=False)
    else:
        raise ValueError(f"Unsupported output format: {fmt}")

    logger.info(f"Output saved to {output_path} ({fmt}).")


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Identify churn-risk companies based on credit utilization."
    )
    parser.add_argument(
        "--input",
        type=str,
        default=None,
        help="Path to input CSV/JSON (default: simulated data).",
    )
    parser.add_argument(
        "--output",
        type=str,
        default="data/churn_candidates.json",
        help="Path to output file (default: data/churn_candidates.json).",
    )
    parser.add_argument(
        "--threshold",
        type=float,
        default=DEFAULT_THRESHOLD,
        help="Utilization threshold for churn risk (default: 0.30).",
    )
    parser.add_argument(
        "--format",
        type=str,
        choices=["json", "csv"],
        default="json",
        help="Output format (default: json).",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()

    logger.info("=== Churn Detection Pipeline Started ===")
    logger.info(f"Threshold: {args.threshold:.0%}")

    df = load_input(args.input)
    validate_input(df)

    candidates = identify_churn_candidates(df, threshold=args.threshold)
    payload = build_output_payload(candidates, threshold=args.threshold)

    save_output(payload, args.output, fmt=args.format)

    # Summary
    logger.info("--- Summary ---")
    logger.info(f"Total companies analyzed: {len(df)}")
    logger.info(f"Churn candidates: {len(candidates)}")
    if not candidates.empty:
        for tier in ["critical", "high", "medium"]:
            count = len(candidates[candidates["risk_tier"] == tier])
            if count > 0:
                logger.info(f"  {tier.upper()}: {count}")

    logger.info("=== Pipeline Complete ===")


if __name__ == "__main__":
    main()
