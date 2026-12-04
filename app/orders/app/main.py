import uuid
import json
from app import kafka_client
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

from app import db

app = FastAPI(title="orders-api")


class OrderIn(BaseModel):
    customer_id: str = Field(min_length=1)
    amount: float = Field(gt=0)


@app.on_event("startup")
def startup():
    db.init_schema()          # crée la table si elle n'existe pas


@app.get("/health/live")
def live():
    return {"status": "ok"}


@app.get("/health/ready")
def ready():
    if not db.ping():         # base KO -> 503 -> pod retiré du Service
        raise HTTPException(status_code=503, detail="database unavailable")
    return {"status": "ready"}


@app.post("/orders", status_code=201)
def create_order(order: OrderIn):
    order_id = str(uuid.uuid4())
    with db.connect() as conn:
        conn.execute(
            "INSERT INTO orders (id, customer_id, amount) VALUES (%s, %s, %s)",
            (order_id, order.customer_id, order.amount),
        )
        event = {"type": "order-created", "order_id": order_id, **order.model_dump()}
        kafka_client.publish(key=order.customer_id, value=json.dumps(event))
    return {"order_id": order_id}


@app.get("/orders")
def list_orders():
    with db.connect() as conn:
        return conn.execute(
            "SELECT id::text, customer_id, amount::float, created_at::text "
            "FROM orders ORDER BY created_at DESC LIMIT 20"
        ).fetchall()