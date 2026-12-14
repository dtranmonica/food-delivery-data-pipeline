# Orchestrator 
import argparse
from scripts.db_connector import logger
from scripts.seed_data import seed_database
from scripts.generate_daily_data import generate_next_day_data
from scripts.run_etl import run_incremental_etl

def main():
    parser = argparse.ArgumentParser(
        description="Food Delivery Data Engineering Pipeline Orchestrator"
    )
    parser.add_argument(
        "--mode",
        type=str,
        choices=["init", "daily"],
        default="daily",
        help="Pipeline execution mode: 'init' to seed fresh data and run initial ETL,"
              "'daily' to simulate next day and run incremental ETL."
    )
    args = parser.parse_args()

    logger.info(f"=== Starting Pipeline Execution (Mode: {args.mode.upper()}) ===")

    if args.mode == "init":
        seed_database()
        run_incremental_etl()
    elif args.mode == "daily":
        generate_next_day_data()
        run_incremental_etl()

    logger.info("=== Pipeline Execution Finished Successfully ===")


if __name__ == "__main__":
    main()