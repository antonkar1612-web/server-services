#!/bin/bash
set -e
ip route replace default via 109.172.92.1 dev eth0 src 109.172.92.118 table wg109
ip rule add fwmark 0x109 lookup wg109 priority 100 2>/dev/null || true
iptables -t mangle -C PREROUTING -i eth0 -d 109.172.92.118 -p udp --dport 51820 -j MARK --set-mark 0x109 2>/dev/null || \
  iptables -t mangle -A PREROUTING -i eth0 -d 109.172.92.118 -p udp --dport 51820 -j MARK --set-mark 0x109
iptables -t mangle -C OUTPUT -o eth0 -p udp --sport 51820 -j MARK --set-mark 0x109 2>/dev/null || \
  iptables -t mangle -A OUTPUT -o eth0 -p udp --sport 51820 -j MARK --set-mark 0x109
iptables -t nat -C POSTROUTING -o eth0 -m mark --mark 0x109 -j SNAT --to-source 109.172.92.118 2>/dev/null || \
  iptables -t nat -A POSTROUTING -o eth0 -m mark --mark 0x109 -j SNAT --to-source 109.172.92.118
iptables -t nat -C POSTROUTING -s 10.8.0.0/24 -o eth0 -j SNAT --to-source 109.172.92.118 2>/dev/null || \
  iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o eth0 -j SNAT --to-source 109.172.92.118
