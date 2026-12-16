# hardware/arm64/snapdragon — Qualcomm Snapdragon X Elite
#
# Status: experimental. Mainline kernel support is improving but audio,
# some GPU features, and suspend are still rough.
#
# Quirks:
#   - GPU: Freedreno (Turnip Vulkan) — Hyprland OK on recent kernels.
#   - NPU: not exposed to userspace; ignore.
#   - Wi-Fi: ath11k — needs linux-firmware + board-specific NVM files.
#   - Thermals: laptop-skin / pwm drivers may need out-of-tree bits.
#
# Package set: ctxos-profile-core + ctxos-profile-dev only.
