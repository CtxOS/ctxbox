# hardware/arm64/asahi — Apple Silicon (Asahi Linux / m1n1)
#
# Status: experimental reference target. No x86 gaming profile.
# Kernel/bootloader: m1n1 + Asahi kernel packages from the Asahi repos —
# the stock Arch ARM kernel will NOT boot Apple Silicon.
#
# Quirks handled here (when the arm64 installer lands):
#   - GPU: Apple AGX (open kernel driver); no Vulkan — Hyprland runs on GL.
#   - Audio: no upstream driver yet on most boards; expect no sound.
#   - Wi-Fi/BT: Broadcom — firmware from asahi-fwextract.
#
# Package set: ctxos-profile-core + ctxos-profile-dev only.
