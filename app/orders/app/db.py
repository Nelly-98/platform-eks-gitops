import os
import psycopg
from psycopg.rows import dict_row


def connect():
    # Toute la configuration vient des variables d'environnement
    return psycopg.connect(
        host=os.getenv("DB_HOST", "localhost"),
        dbname=os.getenv("DB_NAME", "orders"),
        user=os.getenv("DB_USER", "orders"),
        password=os.getenv("DB_PASSWORD", ""),
        connect_timeout=3,
        row_factory=dict_row,
    )


def init_schema():
    with connect() as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS orders (
                id UUID PRIMARY KEY,
                customer_id TEXT NOT NULL,
                amount NUMERIC(12,2) NOT NULL,
                created_at TIMESTAMPTZ NOT NULL DEFAULT now()
            )
        """)


def ping():
    try:
        with connect() as conn:
            conn.execute("SELECT 1")
        return True
    except psycopg.Error:
        return False