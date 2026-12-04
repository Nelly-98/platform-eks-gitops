import json
import os
import signal

from app import kafka_client

running = True


def stop(*_):
    global running
    running = False


signal.signal(signal.SIGTERM, stop)   # arrêt propre lors d'un déploiement

c = kafka_client.consumer(os.getenv("KAFKA_GROUP", "orders-notifier"))
c.subscribe([kafka_client.TOPIC])
print("orders-notifier démarré", flush=True)

while running:
    msg = c.poll(1.0)
    if msg is None or msg.error():
        continue
    try:
        event = json.loads(msg.value())
        print(f"Notification : commande {event['order_id']} du client {event['customer_id']} "
              f"(partition {msg.partition()}, offset {msg.offset()})", flush=True)
    except (ValueError, KeyError):
        # Message illisible : on le signale et on passe au suivant au lieu de planter
        print(f"Message ignoré (format invalide) : partition {msg.partition()}, "
              f"offset {msg.offset()}, contenu={msg.value()!r}", flush=True)
    c.commit(message=msg)              # offset validé APRÈS traitement

c.close()                              # quitte le groupe proprement