"""ctxos-core command line interface."""

from __future__ import annotations

import argparse
import getpass
import json
import os
import shutil
import subprocess
import sys

from . import agents, hw_probe, migrate, monitors, paths, provision, theme


def _cmd_hw_probe(args) -> int:
    info = hw_probe.probe()
    if args.output:
        from .hw_probe import write_hardware_file
        target = write_hardware_file(info)
        print(target)
    elif args.json:
        print(json.dumps(info, indent=2))
    else:
        sys.stdout.write(hw_probe.render_toml(info))
    return 0


def _cmd_hw_monitors(args) -> int:
    found = monitors.detect_monitors()
    if args.output:
        target = monitors.write_monitors_file(force=args.force)
        print(target or "(unchanged)")
    elif args.json:
        print(json.dumps(found, indent=2))
    else:
        sys.stdout.write(monitors.render_monitors_conf(found))
    return 0


def _cmd_theme(args) -> int:
    if args.theme_action == "list":
        for name in theme.list_themes():
            print(name)
        return 0
    if args.theme_action == "compile":
        theme.compile_theme(args.name)
        return 0
    if args.theme_action == "current":
        print(theme._current_theme_name())
        return 0
    return 2


def _cmd_migrate(args) -> int:
    applied = migrate.run_migrations(dry_run=args.dry_run)
    if args.json:
        print(json.dumps({"applied": applied, "dry_run": args.dry_run}))
    else:
        for number in applied:
            verb = "would apply" if args.dry_run else "applied"
            print(f"{verb} migration {number:04d}")
        if not applied:
            print("no pending migrations")
    return 0


def _cmd_recompile(args) -> int:
    hw_probe.write_hardware_file()
    theme.compile_theme()
    try:
        agents.refresh_generated()
    except (OSError, ValueError):
        pass
    print(paths.generated_dir())
    return 0


def _cmd_agent(args) -> int:
    action = args.agent_action
    if action == "list":
        if args.json:
            print(json.dumps(agents.list_status(), indent=2))
        else:
            for status in agents.list_status():
                mark = "*" if status["default"] else " "
                state = "installed" if status["installed"] else "missing"
                key = ""
                if status["env_key"]:
                    key = " [keyring: set]" if status["key_set"] else " [keyring: unset]"
                print(f"{mark} {status['id']:<14} {status['display_name']:<14} "
                      f"{state}{key}  {status['version']}")
        return 0
    if action == "use":
        agents.set_default(args.name)
        agents.refresh_generated()
        print(f"default agent: {args.name}")
        return 0
    if action == "run":
        argv, env = agents.launch_command(args.name)
        os.execvpe(argv[0], argv, env)
        return 127  # unreachable
    if action == "launch":
        # Detached launch for the shell panel: run inside a terminal.
        argv, env = agents.launch_command(args.name)
        term = _detect_terminal()
        subprocess.run([*term, "-e", *argv], env=env, check=False)
        return 0
    if action == "doctor":
        ok = True
        for status in agents.list_status():
            problems = []
            if not status["installed"]:
                problems.append(f"cli '{status['cli']}' not found — {status['install_hint']}")
            if status["env_key"] and not status["key_set"]:
                problems.append(f"{status['env_key']} not in keyring "
                                f"(ctxos agent auth {status['id']})")
            if problems:
                ok = False
                for problem in problems:
                    print(f"{status['id']}: {problem}")
        print("agent doctor: " + ("ok" if ok else "issues found"))
        return 0 if ok else 1
    if action == "auth":
        adapter = agents.get_adapter(args.name)
        if adapter is None:
            print(f"unknown agent: {args.name}", file=sys.stderr)
            return 2
        env_key = adapter.get("env_key") or ""
        if not env_key:
            print(f"{args.name} declares no env_key — nothing to store")
            return 0
        if args.clear:
            agents.secret_delete(env_key)
            print(f"cleared {env_key} from keyring")
            return 0
        token = args.token
        if token is None:
            token = getpass.getpass(f"{env_key} for {args.name}: ")
        if not token:
            print("empty token — aborted", file=sys.stderr)
            return 1
        if agents.secret_store(env_key, token):
            print(f"stored {env_key} in Secret Service (service=ctxos)")
        else:
            print("secret-tool unavailable — install a Secret Service "
                  "provider (e.g. gnome-keyring) or export the var manually",
                  file=sys.stderr)
            return 1
        return 0
    if action == "sync-instructions":
        try:
            written = agents.sync_instructions(args.name)
        except FileNotFoundError as exc:
            print(str(exc), file=sys.stderr)
            return 1
        for path in written:
            print(f"linked {path}")
        if not written:
            print("no instruction targets updated")
        return 0
    if action == "diagnose":
        try:
            bundle = agents.diagnose(args.name)
        except KeyError as exc:
            print(str(exc), file=sys.stderr)
            return 2
        print(bundle)
        return 0
    if action == "refresh":
        print(agents.refresh_generated())
        return 0
    return 2


def _detect_terminal() -> list[str]:
    for candidate in ("foot", "alacritty", "kitty", "ghostty"):
        if shutil.which(candidate):
            return [candidate]
    return ["uwsm", "app", "--"] if shutil.which("uwsm") else ["sh", "-c"]


def _cmd_ai(args) -> int:
    if args.ai_action == "local":
        return _ai_local(args)
    if args.ai_action == "remote":
        return _ai_remote(args)
    return 2


def _ai_local(args) -> int:
    """Local model provider status + sizing check."""
    providers = agents.list_providers()
    for provider in providers:
        pid = provider["id"]
        service = provider.get("service", "")
        print(f"provider: {provider.get('display_name', pid)} ({pid})")
        if service:
            try:
                active = subprocess.run(
                    ["systemctl", "is-active", "--quiet", service],
                ).returncode == 0
            except OSError:
                active = False
            print(f"  service {service}: {'active' if active else 'inactive'}")
        ram_gb = hw_probe.probe().get("ram_mb", 0) // 1024
        print(f"  RAM: {ram_gb} GiB")
        for quant in ("q4", "q8"):
            need = provider.get(f"min_vram_{quant}_gb")
            if need:
                verdict = "fits" if ram_gb >= int(need) else "tight — use smaller quant or remote offload"
                print(f"  {quant} models need ~{need} GiB: {verdict}")
    if args.json:
        print(json.dumps({"providers": providers}, indent=2))
    return 0


def _ai_remote(args) -> int:
    """Remote inference endpoint config -> local/ai-remote.conf."""
    conf = paths.local_dir() / "ai-remote.conf"
    if args.ai_remote_action == "set":
        url = args.url
        if not url.startswith(("http://", "https://", "tailscale://")):
            print("endpoint must be a URL (http(s):// or tailscale://)",
                  file=sys.stderr)
            return 2
        conf.write_text(
            "# Remote inference endpoint — machine-local, never synced.\n"
            f'endpoint = "{url}"\n'
        )
        print(f"remote endpoint set -> {conf}")
        return 0
    if args.ai_remote_action == "clear":
        conf.unlink(missing_ok=True)
        print("remote endpoint cleared")
        return 0
    # show
    try:
        print(conf.read_text().strip() or "(no remote endpoint configured)")
    except OSError:
        print("(no remote endpoint configured)")
    return 0


def _cmd_provision_user(args) -> int:
    result = provision.provision_user(force=args.force)
    if args.json:
        print(json.dumps(result, indent=2))
    else:
        print(f"provisioned {paths.config_root()}")
        print(f"schema_version={result['schema_version']}")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="ctxos-core",
        description="CtxOS structured state engine",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    hw = sub.add_parser("hw", help="hardware probe").add_subparsers(
        dest="hw_action", required=True)
    probe = hw.add_parser("probe", help="detect hardware -> hardware.toml")
    probe.add_argument("--output", "-o", action="store_true",
                       help="write local/hardware.toml instead of stdout")
    probe.add_argument("--json", action="store_true")
    probe.set_defaults(func=_cmd_hw_probe)
    monitors_p = hw.add_parser(
        "monitors", help="detect displays -> local/monitors.conf")
    monitors_p.add_argument("--output", "-o", action="store_true",
                            help="write local/monitors.conf instead of stdout")
    monitors_p.add_argument("--force", action="store_true",
                            help="overwrite an existing monitors.conf")
    monitors_p.add_argument("--json", action="store_true")
    monitors_p.set_defaults(func=_cmd_hw_monitors)

    th = sub.add_parser("theme", help="theme compilation").add_subparsers(
        dest="theme_action", required=True)
    th.add_parser("list", help="list available themes").set_defaults(func=_cmd_theme)
    compile_p = th.add_parser("compile", help="compile a theme to generated/")
    compile_p.add_argument("name", nargs="?", default=None)
    compile_p.set_defaults(func=_cmd_theme)
    th.add_parser("current", help="show active theme").set_defaults(func=_cmd_theme)

    mig = sub.add_parser("migrate", help="run pending migrations")
    mig.add_argument("--dry-run", action="store_true")
    mig.add_argument("--json", action="store_true")
    mig.set_defaults(func=_cmd_migrate)

    rec = sub.add_parser("recompile", help="recompile generated/ artifacts")
    rec.set_defaults(func=_cmd_recompile)

    prov = sub.add_parser("provision-user",
                          help="first-login provisioning (ctxos-provision-user)")
    prov.add_argument("--force", action="store_true",
                      help="regenerate local/ hardware files")
    prov.add_argument("--json", action="store_true")
    prov.set_defaults(func=_cmd_provision_user)

    ag = sub.add_parser("agent", help="AI coding agent adapters").add_subparsers(
        dest="agent_action", required=True)
    ag_list = ag.add_parser("list", help="list adapters and install status")
    ag_list.add_argument("--json", action="store_true")
    ag_list.set_defaults(func=_cmd_agent)
    ag_use = ag.add_parser("use", help="set the default agent")
    ag_use.add_argument("name")
    ag_use.set_defaults(func=_cmd_agent)
    ag_run = ag.add_parser("run", help="launch an agent in this terminal")
    ag_run.add_argument("name", nargs="?", default=None)
    ag_run.set_defaults(func=_cmd_agent)
    ag_launch = ag.add_parser(
        "launch", help="launch an agent detached (used by the shell panel)")
    ag_launch.add_argument("name", nargs="?", default=None)
    ag_launch.set_defaults(func=_cmd_agent)
    ag.add_parser("doctor", help="check CLIs, versions, keyring").set_defaults(
        func=_cmd_agent)
    ag_auth = ag.add_parser(
        "auth", help="store/clear an agent token in Secret Service")
    ag_auth.add_argument("name")
    ag_auth.add_argument("token", nargs="?", default=None)
    ag_auth.add_argument("--clear", action="store_true")
    ag_auth.set_defaults(func=_cmd_agent)
    ag_sync = ag.add_parser(
        "sync-instructions",
        help="project portable/AGENTS.md into each agent's config path")
    ag_sync.add_argument("name", nargs="?", default=None)
    ag_sync.set_defaults(func=_cmd_agent)
    ag_diag = ag.add_parser(
        "diagnose", help="collect a crash-diagnosis bundle for an agent")
    ag_diag.add_argument("name")
    ag_diag.set_defaults(func=_cmd_agent)
    ag.add_parser("refresh", help="rewrite generated/agents.json").set_defaults(
        func=_cmd_agent)

    ai = sub.add_parser("ai", help="local/remote inference helpers").add_subparsers(
        dest="ai_action", required=True)
    ai_local = ai.add_parser(
        "local", help="local model provider status + memory sizing")
    ai_local.add_argument("--json", action="store_true")
    ai_local.set_defaults(func=_cmd_ai)
    ai_remote = ai.add_parser(
        "remote", help="remote inference endpoint (local/ai-remote.conf)")
    ai_remote_sub = ai_remote.add_subparsers(dest="ai_remote_action")
    ai_remote_show = ai_remote_sub.add_parser("show")
    ai_remote_set = ai_remote_sub.add_parser("set")
    ai_remote_set.add_argument("url")
    ai_remote_clear = ai_remote_sub.add_parser("clear")
    for p in (ai_remote_show, ai_remote_set, ai_remote_clear):
        p.set_defaults(func=_cmd_ai)
    ai_remote.set_defaults(func=_cmd_ai, ai_remote_action="show")

    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
