#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SECRETS_DIR="$SCRIPT_DIR/secrets"
temporary_file=''

cleanup() {
	if [[ -n "$temporary_file" ]]; then
		rm -f -- "$temporary_file"
	fi
}
trap cleanup EXIT

if ! command -v openssl >/dev/null 2>&1; then
	printf 'openssl is required to generate development credentials.\n' >&2
	exit 1
fi

if [[ -L "$SECRETS_DIR" ]]; then
	printf 'Refusing to use a symlink as the secrets directory: %s\n' "$SECRETS_DIR" >&2
	exit 1
fi

umask 077
mkdir -p -- "$SECRETS_DIR"
chmod 700 "$SECRETS_DIR"

create_password_file() {
	local destination="$SECRETS_DIR/$1"

	if [[ -e "$destination" || -L "$destination" ]]; then
		if [[ ! -f "$destination" || -L "$destination" || ! -s "$destination" ]]; then
			printf 'Expected a non-empty regular secret file: %s\n' "$destination" >&2
			return 1
		fi
		chmod 600 "$destination"
		return
	fi

	temporary_file="$(mktemp "$SECRETS_DIR/.secret.XXXXXX")"
	openssl rand -base64 32 | tr -d '\n' > "$temporary_file"
	chmod 600 "$temporary_file"
	mv -- "$temporary_file" "$destination"
	temporary_file=''
}

create_redis_config() {
	local destination="$SECRETS_DIR/redis.conf"
	local password

	if [[ -e "$destination" || -L "$destination" ]]; then
		if [[ ! -f "$destination" || -L "$destination" ]] ||
			! grep -Eq '^requirepass[[:space:]]+[^[:space:]]+$' "$destination"; then
			printf 'Redis config must be a regular file with a non-empty requirepass: %s\n' "$destination" >&2
			return 1
		fi
		chmod 600 "$destination"
		return
	fi

	password="$(openssl rand -base64 32 | tr -d '\n')"
	temporary_file="$(mktemp "$SECRETS_DIR/.secret.XXXXXX")"
	printf 'requirepass %s\nappendonly yes\n' "$password" > "$temporary_file"
	unset password
	chmod 600 "$temporary_file"
	mv -- "$temporary_file" "$destination"
	temporary_file=''
}

create_password_file mysql_root_password
create_password_file mysql_app_password
create_redis_config
printf 'Generated local development secrets in %s\n' "$SECRETS_DIR"
