# Security policy

## Reporting a problem
Please do **not** open a public issue for a security problem. Use GitHub's private
**"Report a vulnerability"** button on the Security tab of this repository instead.
Write which release (for example `e-tab4-nvx1`), which part (install scripts, kernel, TWRP,
secondary U-Boot, Android image) and how to reproduce it. Do not send personal data such as
your GSF ID, device serial number or `logs/` folder.

## Supported releases
Only the newest release of each device gets fixes.

## Known limits of e-tab4-nvx1
- The Android image is signed with AOSP's public test keys (test-keys). An app signed with those
  keys can get system privileges. Install apps only from sources you trust. nvx2 will use private keys.
- USB debugging (ADB) is on after install. Turn it off on shared or school tablets.
- The secondary U-Boot and TWRP have no verified boot; anyone with physical access and a USB cable
  can replace the system.
