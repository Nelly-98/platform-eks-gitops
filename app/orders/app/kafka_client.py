import os
from confluent_kafka import Consumer, Producer

BOOTSTRAP = os.getenv("KAFKA_BOOTSTRAP", "localhost:9092")
TOPIC = os.getenv("KAFKA_TOPIC", "orders")

_producer = None


def publish(key: str, value: str):
    global _producer
    if _producer is None:
        # acks=all : le broker confirme seulement quand le message est bien répliqué
        _producer = Producer({"bootstrap.servers": BOOTSTRAP,
                              "acks": "all", "enable.idempotence": True})
    _producer.produce(TOPIC, key=key, value=value)
    _producer.flush(5)


def consumer(group: str) -> Consumer:
    return Consumer({"bootstrap.servers": BOOTSTRAP, "group.id": group,
                     "auto.offset.reset": "earliest",
                     "enable.auto.commit": False})  # on commit après traitement