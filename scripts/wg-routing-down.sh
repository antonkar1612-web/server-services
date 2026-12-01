#!/bin/bash
ip rule del fwmark 0x109 lookup wg109 priority 100 2>/dev/null || true
ip route flush table wg109 2>/dev/null || true
iptables -t mangle -D PREROUTING -i eth0 -d 109.172.92.118 -p udp --dport 51820 -j MARK --set-mark 0x109 2>/dev/null || true
iptables -t mangle -D OUTPUT -o eth0 -p udp --sport 51820 -j MARK --set-mark 0x109 2>/dev/null || true
iptables -t nat -D POSTROUTING -o eth0 -m mark --mark 0x109 -j SNAT --to-source 109.172.92.118 2>/dev/null || true
iptables -t nat -D POSTROUTING -s 10.8.0.0/24 -o eth0 -j SNAT --to-source 109.172.92.118 2>/dev/null || true
