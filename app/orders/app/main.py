import uuid
from fastapi import FastAPI
from pydantic import BaseModel, Field

app = FastAPI(title="orders-api")
ORDERS: list[dict] = []          # stockage temporaire en mémoire


class OrderIn(BaseModel):
    customer_id: str = Field(min_length=1)
    amount: float = Field(gt=0)  # refuse les montants négatifs


@app.get("/health/live")
def live():
    return {"status": "ok"}


@app.get("/health/ready")
def ready():
    return {"status": "ready"}


@app.post("/orders", status_code=201)
def create_order(order: OrderIn):
    order_id = str(uuid.uuid4())
    ORDERS.append({"id": order_id, **order.model_dump()})
    return {"order_id": order_id}


@app.get("/orders")
def list_orders():
    return ORDERS