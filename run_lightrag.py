"""Start the LightRAG API server with OpenCode Go session headers.

LightRAG 1.5.8 does not expose a setting for default OpenAI client headers.
OpenCode Go requires ``x-opencode-session`` on API requests (and rejects the
default Python User-Agent), so this small launcher injects those headers into
LightRAG's OpenAI client before starting the unchanged LightRAG server.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
os.chdir(ROOT)
os.environ.setdefault("LOG_DIR", str(ROOT / "logs"))


def _load_opencode_api_key() -> None:
    """Use LLM_BINDING_API_KEY from the environment, or read Pi's stored key."""
    if os.environ.get("LLM_BINDING_API_KEY", "").strip():
        return
    auth_path = Path.home() / ".pi" / "agent" / "auth.json"
    if not auth_path.is_file():
        return
    try:
        auth = json.loads(auth_path.read_text(encoding="utf-8"))
        key = (auth.get("opencode-go") or {}).get("key", "")
        if key:
            os.environ["LLM_BINDING_API_KEY"] = key
    except Exception as exc:  # keep server startup errors readable
        print(f"Warning: could not read OpenCode key from {auth_path}: {exc}", file=sys.stderr)


_load_opencode_api_key()

from lightrag.llm import openai as lightrag_openai  # noqa: E402

_original_create_client = lightrag_openai.create_openai_async_client


def _create_opencode_compatible_client(*args, **kwargs):
    """Add headers required by OpenCode Go only for opencode.ai endpoints."""
    base_url = str(kwargs.get("base_url") or "").lower()
    if "opencode.ai" in base_url:
        client_configs = dict(kwargs.get("client_configs") or {})
        headers = dict(client_configs.get("default_headers") or {})
        headers.setdefault(
            "User-Agent", os.environ.get("OPENCODE_USER_AGENT", "opencode/1.0")
        )
        headers.setdefault(
            "x-opencode-session",
            os.environ.get("OPENCODE_SESSION_ID", "lightrag-local"),
        )
        client_configs["default_headers"] = headers
        kwargs["client_configs"] = client_configs
    return _original_create_client(*args, **kwargs)


lightrag_openai.create_openai_async_client = _create_opencode_compatible_client

from lightrag.api.lightrag_server import main  # noqa: E402

if __name__ == "__main__":
    main()
