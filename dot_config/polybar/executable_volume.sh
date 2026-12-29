#!/usr/bin/env bash
# Polybar volume module using only pactl (works with PipeWire's pipewire-pulse).
# No args: print status forever. Args: up | down | mute | next.
# PipeWire does not emit pactl subscribe events for Bluetooth hardware volume, so poll.
# shortcut: 0.5s poll; switch to `pactl subscribe` if PipeWire starts sending sink events.
export LC_ALL=C
max=130
step=2

case $1 in
up)
	vol=$(pactl get-sink-volume @DEFAULT_SINK@ | grep -o '[0-9]*%' | head -1)
	if ((${vol%\%} + step > max)); then
		pactl set-sink-volume @DEFAULT_SINK@ "$max%"
	else
		pactl set-sink-volume @DEFAULT_SINK@ "+$step%"
	fi
	exit
	;;
down) exec pactl set-sink-volume @DEFAULT_SINK@ "-$step%" ;;
mute) exec pactl set-sink-mute @DEFAULT_SINK@ toggle ;;
next)
	mapfile -t sinks < <(pactl list short sinks | cut -f2)
	((${#sinks[@]})) || exit 1
	cur=$(pactl get-default-sink)
	for i in "${!sinks[@]}"; do [[ ${sinks[i]} == "$cur" ]] && break; done
	next=${sinks[(i + 1) % ${#sinks[@]}]}
	pactl set-default-sink "$next"
	pactl list short sink-inputs | cut -f1 | while read -r id; do
		pactl move-sink-input "$id" "$next"
	done
	exit
	;;
esac

prev=
while true; do
	sink=$(pactl get-default-sink)
	vol=$(pactl get-sink-volume @DEFAULT_SINK@ | grep -o '[0-9]*%' | head -1)
	mute=$(pactl get-sink-mute @DEFAULT_SINK@)
	cur="$sink $vol $mute"
	if [[ $cur != "$prev" ]]; then
		prev=$cur
		desc=$(pactl list sinks | awk -v s="$sink" '
			$1 == "Name:" { m = ($2 == s) }
			m && $1 == "Description:" { sub(/^[^:]*: /, ""); print; exit }')
		if [[ $mute == *yes ]]; then
			echo " ${desc:-$sink}"
		elif ((${vol%\%} < 50)); then
			echo " $vol  ${desc:-$sink}"
		else
			echo " $vol  ${desc:-$sink}"
		fi
	fi
	sleep 0.5
done
