# DrinkForNet prepared MVP architecture

This release adds a small Lua + shell control plane for OpenWrt. It is a
**release candidate / prepared MVP, not production-certified**. The exact Cudy
TR1200 hardware revision and firmware still require physical validation.

```text
visitor portal (unchanged HTML + firmware placeholders)
                 |
                 | captive-portal adapter (not bundled as a working backend)
                 v
       drinkfornet-adapter -> drinkfornet-core.lua
                                  |
                    /etc/drinkfornet/vouchers.tsv + audit.log
                                  ^
             admin/index.html -> protected local CGI
                                  ^
  qrcodes.html + vendor/qrcode.js (offline QR / print, operator side)
```

## Voucher core

`openwrt/usr/libexec/drinkfornet-core.lua` generates random codes in the exact
format `DFN-XXXXXXXX-XXXXXXXX-XXXXXXXX` (24 characters from
`ABCDEFGHJKLMNPQRSTUVWXYZ23456789`, grouped in three blocks of eight). It uses
`/dev/urandom` and the OpenWrt `sha256sum` boundary. It stores only SHA-256
digests, never generated codes. The input is normalized and must match the
exact DFN format and alphabet before hashing. A locked, temporary-file-and-rename
write makes activation a single state transition:

`AVAILABLE -> ACTIVE (1500 seconds) -> EXPIRED`

An operator may move `AVAILABLE` or `ACTIVE` to `REVOKED`. Invalid, expired,
revoked, or already active codes do not consume a new voucher. Reconciliation
runs at init and every minute from cron (and is persisted by `list`/`status`
when state changes), so an interrupted boot does not leave expired sessions
marked active. The state directory defaults to `/etc/drinkfornet` (not tmpfs),
overridable with `DRINKFORNET_STATE_DIR`; in development, if `/etc/drinkfornet`
cannot be created, the core falls back to `/tmp/drinkfornet`.

The audit log records timestamps, voucher IDs, state, and operation; it does
not record voucher values.

## QR Code helper

`qrcodes.html` is a static, offline operator tool that uses the bundled
`vendor/qrcode.js` library (MIT, `qrcode-generator@1.4.4`). It only converts
existing DFN voucher codes into QR Code images and printable cards. It does not
create, validate or activate vouchers; single-use enforcement and expiration
remain exclusively in the Lua core. It accepts only the DFN format, skips
duplicate or malformed lines, and keeps the pasted code list in the browser's
`localStorage` (operator device only).

## Integration boundary

`drinkfornet-adapter` is intentionally a failing stub for network enforcement.
It validates and consumes a code, then revokes it if the unimplemented
`authorize` operation cannot install a firewall/captive-portal session. This
prevents an untested integration from silently granting access. No claim is
made about OpenNDS, NoDogSplash, or Cudy stock firmware compatibility.

## Admin boundary

The static files in `admin/` must be served on the management network, not
copied into the visitor portal. The CGI requires an operator token in
`/etc/drinkfornet/admin.token`, compares it from an HTTP header, and sends
`Cache-Control: no-store`. Put the CGI behind the router's HTTPS/admin
restriction where available; this MVP does not provide TLS or user accounts.
