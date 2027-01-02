#!/bin/sh
# Read-only: hash the phone's partitions over USB SSH (Linux r25 running)
# and compare them with the private TWRP backup manifest.
# Usage: PHONE=user@host check-partitions.sh /path/to/backup-from-twrp
# Asks for the phone's sudo password once. Prints SAME, DIFF or MISSING per
# partition; no hashes are printed. Reading super (11 GB) takes minutes.
set -eu
: "${PHONE:?set PHONE=user@host for USB SSH}"
B=${1:?backup directory with SHA256SUMS}
[ -f "$B/SHA256SUMS" ] || { echo "STOP: manifest missing" >&2; exit 1; }

# Partitions that Android or Linux rewrite in normal use; a DIFF there is expected.
volatile=' boot recovery userdata metadata misc para expdb frp cache nvdata nvram nvcfg persist protect1 protect2 proinfo param oplusreserve1 oplusreserve2 oplusreserve3 oplusreserve5 oplusreserve6 oplus_custom otp seccfg flashinfo boot_para '

names=$(awk '{n=$2; sub(/\.img$/,"",n); if (n !~ /^(sda|sdb|sdc-gpt-)/) print n}' "$B/SHA256SUMS" | tr '\n' ' ')
live=$(mktemp)
trap 'rm -f "$live"' EXIT

# One remote root shell; the TWRP block numbers are not reused, so resolve by
# GPT label. Results go to the phone's /tmp (tmpfs) so the sudo prompt stays
# visible, then are copied back and removed.
r=/tmp/denniz-parthash.txt
ssh -t "$PHONE" "sudo sh -c 'for n in $names; do h=\$(sha256sum /dev/disk/by-partlabel/\$n 2>/dev/null | cut -d\" \" -f1); echo \"\$n \${h:-none}\"; done > $r; chown \$SUDO_USER $r'"
ssh "$PHONE" "cat $r && rm -f $r" > "$live"

while read -r sum file; do
	name=${file%.img}
	case $name in sda|sdb|sdc-gpt-*) continue ;; esac
	h=$(awk -v n="$name" '$1 == n {print $2}' "$live")
	if [ -z "$h" ] || [ "$h" = none ]; then r=MISSING
	elif [ "$h" = "$sum" ]; then r=SAME
	else r=DIFF; fi
	case $volatile in *" $name "*) kind=volatile ;; *) kind=firmware ;; esac
	printf '%-8s %-9s %s\n' "$r" "$kind" "$name"
done < "$B/SHA256SUMS"
