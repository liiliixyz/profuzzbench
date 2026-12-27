#!/bin/bash
# AFLNet -c cleanup（容器版 v2，2026-12-27）：sshd -d 单连接模式清理。
# v1 的 `pkill -f "sshd -d -e"` 会匹配 afl-fuzz/timeout 自身命令行（含 "-- sshd -d -e"）
# → 把整个 fuzz 进程树杀掉（fuzz.log "aborted by user"、execs_done=0、~90s 退出实证）
# → 删除该行。只按进程名精确匹配清残留 privsep 会话进程。
pkill -9 -x sshd-session 2>/dev/null
exit 0
