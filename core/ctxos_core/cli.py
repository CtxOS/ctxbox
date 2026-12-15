"""ctxos-core command line interface."""

from __future__ import annotations

import argparse
import json
import sys

from . import hw_probe, migrate, monitors, paths, provision, theme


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
    print(paths.generated_dir())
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

    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
