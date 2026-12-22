#!/bin/sh
set -eu

printf '%s\n' "$*" >> "$QUEST_ADB_TEST_LOG"
case "$*" in
	'devices -l') printf 'List of devices attached\n%b\n' "$QUEST_ADB_TEST_USB" ;;
	*'shell getprop ro.serialno')
		case "$*" in
			'-s 192.168.'*) echo "${QUEST_REMOTE_ID:-quest}" ;;
			*) echo quest ;;
		esac ;;
	*'shell ip -4 -o addr show wlan0') echo "8: wlan0 inet ${QUEST_TEST_IP:-192.168.4.12}/24 scope global wlan0" ;;
	'connect '*) echo "connected to $2" ;;
	*'shell getprop ro.product.model') echo "${QUEST_MOCK_MODEL:-Quest 3}" ;;
	*'install -r '*) echo "Success" ;;
	version) printf 'Android Debug Bridge mock\n' ;;
	devices) printf 'List of devices attached\n%b\n' "$QUEST_ADB_TEST_DEVICES" ;;
	*'reverse tcp:6010 tcp:6010')
		if [ "${QUEST_ADB_TEST_MODE:-}" = reverse_failure ]; then
			echo 'reverse failed' >&2
			exit 1
		fi ;;
	*'shell am start'*)
		case "${QUEST_ADB_TEST_MODE:-}:$*" in
			launch_failure:*|fallback:*'LAUNCHER com.example.quest')
				echo 'Error: Activity not started' ;;
			*) printf 'Status: ok\n' ;;
		esac ;;
esac
