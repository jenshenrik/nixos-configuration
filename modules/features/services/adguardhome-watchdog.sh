# The rewrite is answered locally, so an upstream/Internet outage does not
# trigger restarts. Check both transports on loopback and the LAN address.
check_dns() {
  local server transport answer
  for server in 127.0.0.1 "$DNS_ADDRESS"; do
    for transport in +notcp +tcp; do
      if ! answer=$(dig "@$server" "$DNS_NAME" A "$transport" +short +time=2 +tries=1 2>&1); then
        printf 'DNS probe failed: server=%s transport=%s: %s\n' "$server" "$transport" "$answer"
        return 1
      fi
      if [[ "$answer" != "$DNS_ADDRESS" ]]; then
        printf 'Unexpected DNS answer: server=%s transport=%s: %s\n' "$server" "$transport" "$answer"
        return 1
      fi
    done
  done
}

state="$RUNTIME_DIRECTORY"
diagnostics="$LOGS_DIRECTORY/latest.log"

# Respect intentional stops and allow systemd's normal startup to finish.
if ! systemctl is-active --quiet adguardhome.service && ! systemctl is-failed --quiet adguardhome.service; then
  rm -f "$state/failures"
  exit 0
fi

if check_dns; then
  if [[ -f "$state/failures" ]]; then
    printf 'AdGuard Home DNS recovered; clearing consecutive failures.\n'
  fi
  rm -f "$state/failures"
  exit 0
fi

failures=0
if [[ -f "$state/failures" ]]; then
  read -r failures < "$state/failures"
fi
failures=$((failures + 1))
printf '%s\n' "$failures" > "$state/failures"
printf 'AdGuard Home DNS health check failed (%s consecutive failures).\n' "$failures"
if (( failures < 3 )); then
  exit 0
fi

# /proc/uptime is monotonic; the runtime directory is cleared on reboot.
read -r uptime_seconds _ < /proc/uptime
now=${uptime_seconds%%.*}
last_restart=0
if [[ -f "$state/last-restart" ]]; then
  read -r last_restart < "$state/last-restart"
  if (( now - last_restart < 600 )); then
    printf 'Restart cooldown active; retaining failure count.\n'
    exit 0
  fi
fi

# Keep the latest incident on disk as well as the summary in the journal.
# Diagnostic failures must not prevent recovery.
(
  set +e
  date --iso-8601=seconds
  printf '\nDNS probes\n'
  check_dns
  printf '\nAdGuard Home service\n'
  systemctl status adguardhome.service --no-pager
  systemctl show adguardhome.service -p MainPID -p NRestarts -p MemoryCurrent -p MemoryPeak -p TasksCurrent -p Result
  printf '\nSystem resources\n'
  uptime
  free -h
  df -h / /var/log /var/lib/AdGuardHome
  ps -eo pid,comm,stat,pcpu,pmem,rss --sort=-rss
  printf '\nNetwork\n'
  ip -s link
  ip route
  ss -lntup
  printf '\nRecent AdGuard Home logs\n'
  journalctl -u adguardhome.service --since '-15min' -n 200 --no-pager
  printf '\nRecent kernel and OOM logs\n'
  journalctl -k --since '-15min' -n 100 --no-pager
  journalctl -u systemd-oomd.service --since '-15min' -n 100 --no-pager
  true
) > "$diagnostics" 2>&1

printf '%s\n' "$now" > "$state/last-restart"
printf 'Diagnostics saved to %s; restarting AdGuard Home.\n' "$diagnostics"
if ! timeout 90 systemctl restart adguardhome.service; then
  printf 'AdGuard Home restart failed or timed out.\n' | tee -a "$diagnostics"
  exit 1
fi

# systemd reports running before AdGuard has finished loading its filters.
for attempt in {1..10}; do
  sleep 2
  if check_dns >> "$diagnostics" 2>&1; then
    rm -f "$state/failures"
    printf 'AdGuard Home DNS recovered after restart (check %s).\n' "$attempt" | tee -a "$diagnostics"
    exit 0
  fi
done
printf 'AdGuard Home DNS is still unhealthy after restart.\n' | tee -a "$diagnostics"
exit 1
