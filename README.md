# firmware-xiaomi-mojito

Firmware for the postmarketOS mainline port of the Xiaomi Redmi Note 10 (mojito / sunny), built **only from Xiaomi's
official fastboot ROM** `mojito_global_images_V14.0.9.0.SKGMIXM_20240616.0000.00_12.0_global`, and only the files the
port loads. Nothing in it comes from a particular phone: no EFS/modem NV data, no persist data, no sensor calibration.

## What is in it

| Path | From (ROM image) | Used by |
|---|---|---|
| `usr/lib/firmware/postmarketos/modem.*`, `adsp.*`, `wlanmdsp.mbn`, `modem_pr/`, `*.jsn` | `NON-HLOS.bin` | modem and ADSP remoteprocs, modem Wi-Fi, carrier configs |
| `usr/lib/firmware/postmarketos/ipa_fws.*`, `a612_zap.*`, `a630_sqe.fw`, `a612_rgmu.bin` | `vendor_a` `/firmware` | IPA, Adreno 612 |
| `usr/lib/firmware/ath10k/WCN3990/hw1.0/board.bin`, `android/{bdf_gl,regdb}.bin` | `NON-HLOS.bin` (`bdwlan.bin`, ...) | Wi-Fi (ath10k) |
| `usr/lib/firmware/qca/cmbtfw12.tlv`, `cmnv12.bin` | `BTFM.bin` | Bluetooth (WCN3950) |
| `usr/share/qcom/sm6150/Xiaomi/mojito/dsp/adsp/` | `dspso.bin` `/adsp` + `vendor_a` `/lib/rfsa/adsp` | ADSP sensor PD (hexagonrpcd) |
| `.../sensors/config/`, `sensors/sns_reg.conf` | `vendor_a` `/etc/sensors` | sensor PD configuration |
| `.../sensors/registry/` | (empty) | the sensor PD builds it from the configuration on first boot |
| `.../socinfo/` | generated (SM6150 IDP values, no serial) | sensor PD |

Left out on purpose: TrustZone applications and DRM (widevine, payment, fingerprint, HDCP, ...), the CDSP, video, camera
and other chips' files.

## Use

`package/APKBUILD` builds the postmarketOS package `firmware-xiaomi-mojito-mainline` from a tagged snapshot of this repository
(the tree under `usr/`). The device package and kernel are in
[mojito-device](https://github.com/258ryan/mojito-device) and [mojito-mainline](https://github.com/258ryan/mojito-mainline);
the build steps are in mojito-mainline's README.

## Rebuild the tree from the ROM

```
tools/build-tree.sh <dir with NON-HLOS.bin BTFM.bin dspso.bin vendor_a.img> tree/
rm -rf usr && cp -a tree/usr .
```
`vendor_a.img` comes from the ROM's `super.img` (`simg2img super.img super.raw; lpunpack -p vendor_a super.raw .`).
Needs mtools and e2fsprogs, no root.

These are Xiaomi's/Qualcomm's proprietary firmware files, redistributed unmodified from the official ROM for use on this
phone only, as postmarketOS firmware packages for other devices do.
