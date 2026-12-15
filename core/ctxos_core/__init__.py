"""ctxos-core: structured state engine for CtxOS.

Owns all non-trivial data operations: hardware probing, theme compilation,
numbered migrations, and first-login provisioning. Bash (`bin/ctxos`) only
routes; this package does the work. See ARCH.md sections 3-4 and
docs/architecture-contracts.md for the contracts this implements.
"""

__version__ = "0.1.0"
