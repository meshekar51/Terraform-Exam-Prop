import json, os

TABLE = os.environ.get("TABLE_NAME")
FEATURE_FLAGS = json.loads(os.environ.get("FEATURE_FLAGS", "{}"))


def handler(event, context):
    processed = 0
    for record in event.get("Records", []):
        body = json.loads(record["body"])
        if FEATURE_FLAGS.get("strict_mode") and "payload" not in body:
            raise ValueError("strict_mode: malformed record")
        processed += 1
    return {"processed": processed, "table": TABLE}
