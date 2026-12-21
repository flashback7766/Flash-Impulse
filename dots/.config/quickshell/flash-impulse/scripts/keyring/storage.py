"""Secret Service bridge. Only the pipes to the owning client carry values."""
import fcntl
import json
import os
import subprocess
import sys

APP = {"application": "flash-impulse"}
LEGACY = {"application": "illogical-impulse"}
# Attribute values identify records. A translated label must never be an ID.
CURRENT = dict(APP, purpose="credentials-v1")
LABEL = "Flash-Impulse Safe Storage"


class StorageError(Exception):
    pass


def decode(text):
    try:
        data = json.loads(text)
    except (ValueError, TypeError):
        raise StorageError("invalid") from None
    if not isinstance(data, dict) or not isinstance(data.get("apiKeys", {}), dict):
        raise StorageError("invalid")
    return data


def merge(records):
    """Prefer the newest value per slot, including explicit empty strings."""
    result = {}
    keys = {}
    for record in records:
        result.update(record)
        keys.update(record.get("apiKeys", {}))
    if keys:
        result["apiKeys"] = keys
    return result


def apply(data, changes):
    for change in changes:
        section, slot = change["path"]
        if not isinstance(slot, str) or not slot or slot in {"__proto__", "prototype", "constructor"}:
            raise StorageError("invalid")
        if section == "apiKeys" and isinstance(change["value"], str):
            data.setdefault(section, {})[slot] = change["value"]
        elif section == "googleCloud" and slot == "serviceAccountKey":
            data.setdefault(section, {})[slot] = change["value"]
        else:
            raise StorageError("invalid")
    return data


def read_service(secret, service, unlock=False):
    flags = secret.SearchFlags.ALL | secret.SearchFlags.LOAD_SECRETS
    if unlock:
        flags |= secret.SearchFlags.UNLOCK
    for attrs in (CURRENT, APP, LEGACY):
        items = service.search_sync(None, attrs, flags, None)
        if not items:
            continue
        items.sort(key=lambda item: (item.get_modified(), item.get_created(), item.get_object_path()))
        if attrs == CURRENT:
            items = items[-1:]
        # Never turn a locked collection or a damaged blob into an empty save.
        if any(item.get_locked() or not item.get_secret() for item in items):
            raise StorageError("locked")
        return merge(decode(item.get_secret().get_text()) for item in items)
    return {}


def use_service(secret, changes, unlock):
    service = secret.Service.get_sync(secret.ServiceFlags.OPEN_SESSION, None)
    data = read_service(secret, service, unlock)
    if not changes:
        return data
    apply(data, changes)
    if not secret.password_store_sync(None, CURRENT, secret.COLLECTION_DEFAULT, LABEL, json.dumps(data), None):
        raise StorageError("write")
    if read_service(secret, service) != data:
        raise StorageError("write")
    return data


def use_cli(changes):
    # Compatibility for installations with secret-tool but no PyGObject.
    def call(cmd, attrs, text=None):
        args = [word for pair in attrs.items() for word in pair]
        result = subprocess.run(["secret-tool", *cmd, *args], input=text, capture_output=True,
                                text=True, timeout=10)
        if result.returncode and (result.returncode != 1 or result.stderr or text is not None):
            raise StorageError("unavailable")
        return result.stdout

    data = {}
    for attrs in (CURRENT, APP, LEGACY):
        raw = call(["lookup"], attrs)
        if raw:
            data = decode(raw)
            break
    if changes:
        apply(data, changes)
        call(["store", "--label=" + LABEL], CURRENT, json.dumps(data))
        if decode(call(["lookup"], CURRENT)) != data:
            raise StorageError("write")
    return data


def exchange(request):
    changes = request.get("changes", [])
    if not isinstance(changes, list):
        raise StorageError("invalid")
    try:
        import gi
        gi.require_version("Secret", "1")
        from gi.repository import Secret
    except (ImportError, ValueError):
        return use_cli(changes)
    return use_service(Secret, changes, request.get("unlock") is True)


def main():
    lookup = sys.argv[1:] == ["--lookup"]
    try:
        request = {} if lookup else json.load(sys.stdin)
        # Keep independent settings and shell processes from losing changes
        # between reading and replacing the record. This file stays empty.
        runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
        fd = os.open(os.path.join(runtime, "flash-impulse-keyring.lock"),
                     os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW, 0o600)
        with os.fdopen(fd, "r+b"):
            fcntl.flock(fd, fcntl.LOCK_EX)
            data = exchange(request)
        if lookup:
            if not data:
                return 1
            print(json.dumps(data))
        else:
            print(json.dumps({"status": "ok", "data": data}))
        return 0
    except StorageError as error:
        status = str(error)
    except Exception:
        status = "unavailable"
    if lookup:
        return 2
    print(json.dumps({"status": status}))
    return 1


if __name__ == "__main__":
    sys.exit(main())
