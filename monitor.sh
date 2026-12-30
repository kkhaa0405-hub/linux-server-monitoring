#!/usr/bin/env bash
# monitor.sh : 앱과 서버 상태를 점검하고 monitor.log 에 한 줄을 남긴다.
#   작성자: agent-dev   /   실행자: agent-admin (cron 매분)
#   종료 코드: 0 = 정상(경고 포함), 1 = 앱이 죽었거나 기록 불가

set -u                       # 정의하지 않은 변수를 쓰면 바로 알려준다
export LC_ALL=C              # 명령 출력 형식을 영어로 고정
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin   # cron 은 PATH 가 짧다
umask 007                    # 새 파일은 주인과 그룹만 읽고 쓴다

# 0) 환경 변수 (cron 은 로그인 설정을 읽지 않으므로 직접 읽는다)
ENV_FILE=/etc/profile.d/agent-app.sh
if [ -z "${AGENT_HOME:-}" ] && [ -r "$ENV_FILE" ]; then . "$ENV_FILE"; fi

PORT="${AGENT_PORT:-15034}"
LOG_DIR="${MONITOR_LOG_DIR:-${AGENT_LOG_DIR:-/var/log/agent-app}}"   # MONITOR_* 는 시험용
LOG_FILE="$LOG_DIR/monitor.log"
MAX_BYTES="${MONITOR_MAX_BYTES:-10485760}"   # 10MB
MAX_FILES=10                                 # monitor.log + .1 ~ .9
UFW_CONF="${UFW_CONF:-/etc/ufw/ufw.conf}"

echo "====== SYSTEM MONITOR RESULT ======"
echo
echo "[HEALTH CHECK]"

# 1) 앱 프로세스 (실패하면 종료)
printf "Checking process 'agent-app'... "
PID="$(pgrep -n '^agent-app' || pgrep -n -f 'python[0-9.]* .*agent_app\.py')"
if [ -z "$PID" ]; then
    echo "[FAIL]"
    echo "[ERROR] app process is not running" >&2
    exit 1
fi
echo "[OK] (PID: $PID)"

# 2) 포트 LISTEN (실패하면 종료)
printf "Checking port %s... " "$PORT"
if ! ss -ltn | awk '{print $4}' | grep -qE ":${PORT}\$"; then
    echo "[FAIL]"
    echo "[ERROR] TCP $PORT is not listening" >&2
    exit 1
fi
echo "[OK]"

# 3) 방화벽 (경고만)
#    'ufw status' 는 root 만 실행할 수 있어서, 누구나 읽을 수 있는 설정 파일을 확인한다
printf "Checking firewall... "
if grep -qs '^ENABLED=yes' "$UFW_CONF"; then
    echo "[OK] (active)"
else
    echo "[WARN]"
    echo "[WARNING] Firewall (UFW) is inactive"
fi

# 4) 자원 수집
#    CPU: /proc/stat 는 '부팅 후 누적값'이라 1초 간격으로 두 번 읽어 차이를 계산한다
read_cpu() {
    awk '/^cpu /{t=0; for(i=2;i<=9;i++) t+=$i; printf "%.0f %.0f\n", t, $5+$6; exit}' /proc/stat
}
read -r t1 i1 <<< "$(read_cpu)"
sleep 1
read -r t2 i2 <<< "$(read_cpu)"
CPU="$(awk -v t=$((t2 - t1)) -v i=$((i2 - i1)) 'BEGIN{ if (t <= 0) print "0.0"; else printf "%.1f", (t - i) * 100 / t }')"
MEM="$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{printf "%.1f", (t - a) * 100 / t}' /proc/meminfo)"
DISK="$(df -P / | awk 'NR==2{sub("%","",$5); print $5}')"

echo
echo "[RESOURCE MONITORING]"
echo "CPU Usage : ${CPU}%"
echo "MEM Usage : ${MEM}%"
echo "DISK Used : ${DISK}%"
echo

# 5) 임계값 경고 (경고만)
over() { awk -v v="$1" -v l="$2" 'BEGIN{ exit !(v > l) }'; }
if over "$CPU" 20;  then echo "[WARNING] CPU threshold exceeded (${CPU}% > 20%)"; fi
if over "$MEM" 10;  then echo "[WARNING] MEM threshold exceeded (${MEM}% > 10%)"; fi
if over "$DISK" 80; then echo "[WARNING] DISK_USED threshold exceeded (${DISK}% > 80%)"; fi

# 6) 로그 용량 관리: 이번 줄을 쓰면 10MB 를 넘을 때 파일 번호를 하나씩 뒤로 민다
rotate_if_needed() {
    [ -f "$LOG_FILE" ] || return 0
    local size i
    size="$(stat -c %s "$LOG_FILE")"
    [ $((size + $1 + 1)) -gt "$MAX_BYTES" ] || return 0
    i=$((MAX_FILES - 1))
    rm -f "$LOG_FILE.$i"                 # 가장 오래된 파일 삭제
    while [ "$i" -gt 1 ]; do
        if [ -f "$LOG_FILE.$((i - 1))" ]; then mv -f "$LOG_FILE.$((i - 1))" "$LOG_FILE.$i"; fi
        i=$((i - 1))
    done
    mv -f "$LOG_FILE" "$LOG_FILE.1"
}

# 7) 로그 한 줄 기록
LINE="[$(date '+%Y-%m-%d %H:%M:%S')] PID:$PID CPU:${CPU}% MEM:${MEM}% DISK_USED:${DISK}%"
rotate_if_needed "${#LINE}"
if ! echo "$LINE" >> "$LOG_FILE"; then
    echo "[ERROR] cannot write $LOG_FILE" >&2
    exit 1
fi
echo "[INFO] Log appended: $LOG_FILE"
