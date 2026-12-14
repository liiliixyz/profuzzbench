#!/bin/bash
# AFLNet -c cleanup（容器版，2026-12-09）。
# ⚠ 不能 pkill -f（会把 AFLNet forkserver/SUT 子进程一起杀掉，execs 归零实测）。
# 只精确杀 standalone 残留（comm 匹配，不含参数），并清 ftpshare 登录态。
pkill -x pure-ftpd 2>/dev/null
rm -rf /home/ubuntu/ftpshare/* 2>/dev/null
exit 0

