# hardware/arm64/nvidia-arm — NVIDIA ARM (e.g. DGX Spark / Grace-Blackwell)
#
# Status: experimental, server-class rather than desktop. Included so the
# platform matrix is explicit; not a daily-driver target.
#
# Quirks:
#   - GPU: proprietary nvidia-open ARM64 driver; CUDA-first workload.
#   - Desktop use is possible via Hyprland + nvidia env module, but expect
#     rough edges; this profile is really for headless/AI-offload nodes.
#
# Package set: ctxos-profile-core + ctxos-profile-ai.
