FROM python:3.11-slim

WORKDIR /app

# Install system dependencies required by psycopg2 and git (for dbt)
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    libpq-dev \
    git \
    && rm -rf /var/lib/apt/lists/*

# Install Python & dbt dependencies
COPY requirements-docker.txt .
RUN pip install --no-cache-dir -r requirements-docker.txt

# Copy project files
COPY . .

# Default command runs daily pipeline and dbt build/test
CMD ["sh", "-c", "python main.py --mode daily && cd food_delivery_dbt && dbt run --profiles-dir . && dbt test --profiles-dir ."]