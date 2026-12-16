import json
import os

from sqlalchemy import text
from sqlalchemy.orm import Session

from .models import User
from .security import hash_password


PRODUCTION = os.environ.get("EFETOV_ENV", "demo").strip().lower() == "production"


def validate_production_settings() -> None:
    if not os.environ.get("EFETOV_DATA_DIR", "").strip():
        raise RuntimeError("Set EFETOV_DATA_DIR to a separate data directory for production.")
    secret = os.environ.get("EFETOV_JWT_SECRET", "")
    if len(secret.strip().encode("utf-8")) < 32:
        raise RuntimeError("Set EFETOV_JWT_SECRET to at least 32 bytes for production.")


def initialize_production(db: Session) -> None:
    # Serialize the empty-database check with the first account insert.
    db.execute(text("BEGIN IMMEDIATE"))
    if db.query(User.id).first() is None:
        login = os.environ.get("EFETOV_LEADER_LOGIN", "").strip()
        name = os.environ.get("EFETOV_LEADER_NAME", "").strip()
        password = os.environ.get("EFETOV_LEADER_PASSWORD", "")
        if not login or not name or not password.strip():
            raise RuntimeError(
                "Set EFETOV_LEADER_LOGIN, EFETOV_LEADER_NAME and EFETOV_LEADER_PASSWORD "
                "for the first production startup."
            )
        db.add(
            User(
                id="U-001",
                login=login,
                password_hash=hash_password(password),
                role="leader",
                name=name,
                assigned_roles=json.dumps(["leader"]),
            )
        )
    db.commit()
