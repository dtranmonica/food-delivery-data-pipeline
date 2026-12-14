import os
import logging
import yaml
from pathlib import Path
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine

# Configure standard logging to track pipeline execution and errors
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(levelname)s - %(message)s"
)
logger = logging.getLogger(__name__)

# Resolve the root directory of the project (food_delivery_sql)
BASE_DIR = Path(__file__).resolve().parent.parent

# Load environment variables from the .env file
load_dotenv(BASE_DIR / ".env")

def load_config() -> dict:
    """Load analytics and pipeline parameters from config/settings.yaml."""
    config_path = BASE_DIR / "config" / "settings.yaml"
    with open(config_path, "r", encoding="utf-8") as f:
        return yaml.safe_load(f)

def get_db_engine() -> Engine:
    """Create and return a SQLAlchemy Engine connected to PostgreSQL."""
    user = os.getenv("DB_USER")
    password = os.getenv("DB_PASSWORD", "")
    host = os.getenv("DB_HOST", "localhost")
    port = os.getenv("DB_PORT", "5432")
    dbname = os.getenv("DB_NAME")

    if not all([user, dbname]):
        logger.error("Missing DB_USER or DB_NAME in the .env file.")
        raise ValueError("Missing required database credentials in .env file.")

    # Format authentication string depending on whether a password is provided
    auth = f"{user}:{password}" if password else user
    connection_url = f"postgresql+psycopg2://{auth}@{host}:{port}/{dbname}"

    engine = create_engine(connection_url)
    return engine

def get_raw_connection():
    """Return a raw psycopg2 connection from the SQLAlchemy engine."""
    engine = get_db_engine()
    return engine.raw_connection()

if __name__ == "__main__":
    try:
        config = load_config()
        logger.info(f"Configuration loaded successfully: {config}")

        engine = get_db_engine()
        with engine.connect() as conn:
            db_version = conn.execute(text("SELECT version();")).scalar()
            logger.info(f"Connected to PostgreSQL successfully! Version: {db_version}")
    except Exception as e:
        logger.error(f"Database connection check failed: {e}")
