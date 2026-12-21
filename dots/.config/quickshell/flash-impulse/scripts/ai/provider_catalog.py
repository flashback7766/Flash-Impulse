"""Discover models on demand. The request, including any key, arrives on stdin."""

import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

LOCAL_HOSTS = ("localhost", "127.0.0.1", "::1")
MAX_BYTES = 12 * 1024 * 1024
MAX_PAGES = 12
MAX_MODELS = 5000
GO_BASE = "https://opencode.ai/inference/go/v1"
FORMATS = {"chat-completions": "openai", "messages": "anthropic",
           "generate-content": "gemini", "responses": "responses"}
EFFORTS = ("none", "minimal", "low", "medium", "high", "xhigh", "max")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def parse_models(body, protocol, *, opencode=False):
    rows = body.get("models" if protocol in ("gemini", "ollama") else "data")
    if not isinstance(rows, list):
        raise ValueError
    for item in rows:
        if not isinstance(item, dict):
            continue
        caps = item.get("capabilities")
        caps = caps if isinstance(caps, dict) else {}
        if (caps.get("completion_chat") is False or item.get("active") is False
                or item.get("type") in ("embedding", "decision", "video", "image", "audio", "transcription")
                or (opencode and item.get("type", "chat") != "chat")):
            continue
        if protocol == "gemini":
            methods = item.get("supportedGenerationMethods")
            if isinstance(methods, list) and "generateContent" not in methods:
                continue
            raw = item["name"].removeprefix("models/") if isinstance(item.get("name"), str) else ""
            name = item.get("displayName")
        elif protocol == "ollama":
            raw = item.get("model") or item.get("name")
            name = ""
        else:
            raw = item.get("id")
            name = item.get("display_name") or item.get("displayName") or item.get("name")
        if not isinstance(raw, str) or not raw.strip() or len(raw) > 1024 or not raw.isprintable():
            continue
        model = {"id": raw, "name": name[:256] if isinstance(name, str) and name != raw else ""}
        if opencode:
            api = item.get("api")
            if isinstance(api, dict) and api:
                preferred = item.get("recommended_api")
                if not isinstance(preferred, str) or preferred not in api or preferred not in FORMATS:
                    preferred = next((k for k in FORMATS if k in api), None)
                if not preferred:
                    continue
                model["apiFormat"] = FORMATS[preferred]
            reasoning = caps.get("reasoning")
            efforts = reasoning.get("effort") if isinstance(reasoning, dict) else None
            if isinstance(efforts, list):
                model["efforts"] = [level for level in EFFORTS if level in efforts]
            if caps.get("temperature") is False:
                model["temperature"] = False
        if (caps.get("function_calling") is False or
                (isinstance(caps.get("tools"), dict) and caps["tools"].get("supported") is False)):
            model["tools"] = False
        limits = item.get("limit")
        context = (item.get("inputTokenLimit") or item.get("context_length")
                   or item.get("max_input_tokens") or item.get("max_model_len")
                   or item.get("context_window") or item.get("max_context_length")
                   or (limits.get("context") if isinstance(limits, dict) else None))
        if isinstance(context, int) and 0 < context < 2**31:
            model["contextWindow"] = context
        yield model


def discover(config):
    protocol = config["format"]
    if protocol not in ("openai", "responses", "gemini", "anthropic", "ollama"):
        return {"error": "format"}
    url = config["baseUrl"].strip().rstrip("/")
    key = (config.get("key") or "").strip()
    parsed = urllib.parse.urlsplit(url)
    local = parsed.hostname in LOCAL_HOSTS
    if (parsed.scheme not in ("http", "https") or not parsed.hostname or parsed.port == 0
            or parsed.username is not None or parsed.query or parsed.fragment
            or re.search(r'[\s\\?#\x00-\x1f\x7f]', url)
            or (config.get("localOnly") and not local)):
        return {"error": "address"}
    if key and not re.fullmatch(r"[\x20-\x7e]+", key):
        return {"error": "key"}
    headers = {"Accept": "application/json", "User-Agent": "Flash-Impulse"}
    if protocol == "anthropic":
        headers["anthropic-version"] = "2023-06-01"
    if key:
        if protocol == "gemini":
            headers["x-goog-api-key"] = key
        elif protocol == "anthropic":
            headers["x-api-key"] = key
        else:
            headers["Authorization"] = "Bearer " + key
    # Never forward a provider key to a redirect target or proxy a local request.
    handlers = [NoRedirect()]
    if local:
        handlers.append(urllib.request.ProxyHandler({}))
    client = urllib.request.build_opener(*handlers)
    endpoint = url + ("/api/tags" if protocol == "ollama" else "/models")
    result = {}
    cursor = ""
    pages = set()
    budget = MAX_BYTES
    deadline = time.monotonic() + 18
    for _ in range(MAX_PAGES):
        if cursor in pages or len(result) >= MAX_MODELS:
            break
        pages.add(cursor)
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            return {"error": "timeout"}
        req = urllib.request.Request(endpoint + cursor, headers=headers)
        with client.open(req, timeout=min(remaining, 10)) as response:
            raw = response.read(budget + 1)
        budget -= len(raw)
        if budget < 0:
            return {"error": "large"}
        body = json.loads(raw)
        if not isinstance(body, dict):
            return {"error": "response"}
        if config.get("checkOnly"):
            # A login page or an unrelated 200 OK does not establish model access.
            next(parse_models(body, protocol), None)
            return {"status": 200}
        for row in parse_models(body, protocol, opencode=url == GO_BASE):
            result.setdefault(row["id"], row)
            if len(result) >= MAX_MODELS:
                break
        if protocol == "gemini" and body.get("nextPageToken"):
            cursor = "?" + urllib.parse.urlencode({"pageToken": body["nextPageToken"]})
        elif protocol == "anthropic" and body.get("has_more") and body.get("last_id"):
            cursor = "?" + urllib.parse.urlencode({"after_id": body["last_id"]})
        else:
            return {"models": list(result.values()), "truncated": len(result) == MAX_MODELS}
    return {"models": list(result.values()), "truncated": True}


def run(config):
    # Do not relay response bodies or exceptions. They can include credentials.
    try:
        return discover(config)
    except urllib.error.HTTPError as error:
        error.close()
        return {"error": "http", "status": error.code}
    except TimeoutError:
        return {"error": "timeout"}
    except (ValueError, KeyError, AttributeError, TypeError, RecursionError):
        return {"error": "response"}
    except OSError:
        return {"error": "network"}


if __name__ == "__main__":
    print(json.dumps(run(json.load(sys.stdin)), separators=(",", ":")))
