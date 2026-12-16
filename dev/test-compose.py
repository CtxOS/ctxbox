#!/usr/bin/env python3
import json
import subprocess
from pathlib import Path


compose_file = Path(__file__).with_name("compose.yaml")
result = subprocess.run(
    ["docker", "compose", "-f", str(compose_file), "config", "--format", "json"],
    check=True,
    capture_output=True,
    text=True,
)
config = json.loads(result.stdout)
services = config.get("services", {})

for name in ("mysql", "redis"):
    service = services.get(name)
    if service is None:
        raise SystemExit(f"Missing Compose service: {name}")
    if not service.get("healthcheck", {}).get("test"):
        raise SystemExit(f"Missing health check: {name}")
    ports = service.get("ports", [])
    if not ports or any(port.get("host_ip") != "127.0.0.1" for port in ports):
        raise SystemExit(f"Service ports must bind to localhost only: {name}")

mysql_environment = services["mysql"].get("environment", {})
for variable in ("MYSQL_ROOT_PASSWORD_FILE", "MYSQL_PASSWORD_FILE"):
    if not mysql_environment.get(variable, "").startswith("/run/secrets/"):
        raise SystemExit(f"MySQL must read credentials from mounted secrets: {variable}")

if not {"mysql-data", "redis-data"}.issubset(config.get("volumes", {})):
    raise SystemExit("Both services must use persistent named volumes")

print("Docker Compose development environment checks passed.")
