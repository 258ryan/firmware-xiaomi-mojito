#!/bin/sh
# Build the firmware tree for the postmarketOS mainline port of the Xiaomi Redmi Note 10 (mojito/sunny) from the
# OFFICIAL Xiaomi fastboot ROM only (no file from any particular phone), containing only what the port loads.
#
# Usage: tools/build-tree.sh <dir with NON-HLOS.bin BTFM.bin dspso.bin vendor_a.img> <output dir>
#   NON-HLOS.bin, BTFM.bin, dspso.bin: images/ of the fastboot ROM (mojito_global_images_V14.0.9.0.SKGMIXM_..._global)
#   vendor_a.img: from that ROM's super.img (simg2img super.img super.raw; lpunpack -p vendor_a super.raw .)
# Needs mtools (mcopy) and e2fsprogs (debugfs); no root.
set -eu
IN=$(realpath "$1"); OUT=$(realpath -m "$2")
for f in NON-HLOS.bin BTFM.bin dspso.bin vendor_a.img; do [ -f "$IN/$f" ] || { echo "missing $IN/$f" >&2; exit 1; }; done
rm -rf "$OUT"; mkdir -p "$OUT"
FW=$OUT/usr/lib/firmware; PM=$FW/postmarketos; SH=$OUT/usr/share/qcom/sm6150/Xiaomi/mojito
mkdir -p "$PM" "$FW/ath10k/WCN3990/hw1.0/android" "$FW/qca" "$SH/dsp/adsp" "$SH/sensors/config" "$SH/sensors/registry" "$SH/socinfo"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

# modem partition (NON-HLOS.bin, FAT): modem, ADSP, Wi-Fi firmware for the modem, Wi-Fi board data, carrier configs
mcopy -s -n -i "$IN/NON-HLOS.bin" ::/image "$T/"
for p in modem adsp; do cp "$T"/image/$p.mdt "$T"/image/$p.b[0-9][0-9] "$PM/"; done
cp "$T"/image/wlanmdsp.mbn "$PM/"
cp "$T"/image/adsp*.jsn "$T"/image/modem*.jsn "$PM/"	# protection-domain lists (generic; for a userspace pd-mapper)
cp -r "$T"/image/modem_pr "$PM/"
cp "$T"/image/bdwlan.bin "$FW/ath10k/WCN3990/hw1.0/board.bin"
cp "$T"/image/bdf_gl.bin "$T"/image/regdb.bin "$FW/ath10k/WCN3990/hw1.0/android/"

# bluetooth partition (BTFM.bin, FAT): WCN3950 Bluetooth firmware
mcopy -n -i "$IN/BTFM.bin" ::/image/cmbtfw12.tlv ::/image/cmnv12.bin "$FW/qca/"

# vendor partition: IPA and GPU zap shader (signed for this phone model), sensor configuration, ADSP libraries
mkdir -p "$T/vfw"
for f in $(debugfs -R "ls /firmware" "$IN/vendor_a.img" 2>/dev/null | tr -s ' ' '\n' | grep -E '^(ipa_fws\.|a612_zap\.|a630_sqe\.fw$|a612_rgmu\.bin$)'); do
	debugfs -R "dump /firmware/$f $PM/$f" "$IN/vendor_a.img" 2>/dev/null
done
debugfs -R "rdump /etc/sensors/config $T" "$IN/vendor_a.img" >/dev/null 2>&1 || true
cp "$T"/config/*.json "$SH/sensors/config/"
debugfs -R "dump /etc/sensors/sns_reg_config $SH/sensors/sns_reg.conf" "$IN/vendor_a.img" 2>/dev/null
debugfs -R "rdump /lib/rfsa/adsp $T" "$IN/vendor_a.img" >/dev/null 2>&1 || true
find "$T"/adsp -maxdepth 1 -type f -exec cp {} "$SH/dsp/adsp/" \;

# dsp partition (dspso.bin, ext4): ADSP libraries
mkdir -p "$T/dsp"; debugfs -R "rdump /adsp $T/dsp" "$IN/dspso.bin" >/dev/null 2>&1 || true	# (chown fails without root: harmless)
find "$T"/dsp/adsp -maxdepth 1 -type f -exec cp -n {} "$SH/dsp/adsp/" \;

# socinfo the sensor PD reads (SM6150 IDP; the same on every unit: no serial number)
printf 'IDP\n' > "$SH/socinfo/hw_platform"; printf 'Unknown\n' > "$SH/socinfo/platform_subtype"
printf '0\n' > "$SH/socinfo/platform_subtype_id"; printf '65536\n' > "$SH/socinfo/platform_version"
printf '1.1\n' > "$SH/socinfo/revision"; printf '355\n' > "$SH/socinfo/soc_id"
# sensors/registry stays EMPTY: the sensor PD builds it from sensors/config on first boot (the stock registry is per-unit
# persist data with factory calibration and is not part of the ROM)

# sanity: every group the port loads is there
for c in "$PM/a630_sqe.fw" "$PM/a612_rgmu.bin" "$PM/modem.mdt" "$PM/adsp.mdt" "$PM/ipa_fws.mdt" "$PM/a612_zap.mdt" "$PM/wlanmdsp.mbn" "$PM/modem_pr/mcfg" \
	"$FW/ath10k/WCN3990/hw1.0/board.bin" "$FW/qca/cmbtfw12.tlv" "$SH/sensors/sns_reg.conf"; do
	[ -e "$c" ] || { echo "MISSING: $c" >&2; exit 1; }
done
[ "$(ls "$SH/dsp/adsp" | wc -l)" -ge 70 ] || { echo "dsp/adsp incomplete" >&2; exit 1; }
[ "$(ls "$SH/sensors/config" | wc -l)" -ge 40 ] || { echo "sensors/config incomplete" >&2; exit 1; }
chmod -R u=rwX,go=rX "$OUT"
echo "built $OUT: $(find "$OUT" -type f | wc -l) files, $(du -sh "$OUT" | cut -f1)"
