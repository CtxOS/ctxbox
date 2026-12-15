# Docker development environment

This Compose project provides local MySQL and Redis services. It is separate
from `install.sh`; installation does not authenticate accounts or start
containers.

Generate local credentials once:

```bash
bash dev/setup-secrets.sh
```

The script creates random credentials under `dev/secrets/`, applies restrictive
permissions, and leaves existing credentials unchanged. That directory is
git-ignored. Do not commit or share its contents.

Start and wait for both services to become healthy:

```bash
docker compose -f dev/compose.yaml up -d --wait
```

MySQL is available on `127.0.0.1:3306` (database and user: `ctxbox_development`
and `ctxbox`). Redis is available on `127.0.0.1:6379`; its password is stored in
`dev/secrets/redis.conf`.

Stop the containers while preserving data:

```bash
docker compose -f dev/compose.yaml down
```

To delete the MySQL and Redis data volumes, run the following explicitly. This
is destructive and does not remove the local secret files:

```bash
docker compose -f dev/compose.yaml down --volumes
```

Validate the Compose configuration after generating secrets:

```bash
python3 dev/test-compose.py
```
