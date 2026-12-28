# Release notes — prepared MVP candidate

## Next project version

- Added a dependency-conscious Lua voucher core for OpenWrt.
- Vouchers now use the exact format `DFN-XXXXXXXX-XXXXXXXX-XXXXXXXX` (24
  random characters from `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`, grouped in three
  blocks of eight); invalid formats are rejected in the core and interface.
- Added digest-only persistence under `/etc/drinkfornet`, atomic writes,
  lock-protected activation, explicit voucher states, 1500-second sessions,
  reconciliation (persisted on `list`/`status`), and audit entries.
- Added a protected, mobile-friendly admin panel (Portuguese UI, DOM-safe
  rendering, copy button and link to the QR generator) and a local CGI
  boundary.
- Added `qrcodes.html` + bundled `vendor/qrcode.js` for offline QR Codes,
  full-screen display on a phone and printable A4 cards. The helper only
  converts existing DFN vouchers; it does not issue or validate them.
- Added init/cron files and an intentionally failing network-enforcement
  adapter.
- Kept the visitor portal static and retained captive placeholders; the
  voucher input placeholder now shows the DFN format.
- Hardened the visitor script so the captive-portal form submit is only
  blocked when the voucher field is empty, and improved gallery focus
  handling.
- Added CI checks for `admin/admin.js`, inline `qrcodes.html` script syntax
  and the Lua core smoke test.

## Validation status

This is **not production-certified**. Physical validation is pending on the
exact Cudy TR1200 hardware revision and firmware that will be used. OpenNDS,
NoDogSplash, stock Cudy firmware, firewall rules, power, radio coverage, and
client disconnect behavior are not claimed compatible by this repository.
