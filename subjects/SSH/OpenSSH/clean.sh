#!/bin/bash
# AFLNet -c cleanup（容器版）：sshd -d 是单连接模式，preauth 挂起/超时的实例
# 需要在 SUT 重启前清掉，避免占住端口 22。宿主版用 PidFile，容器版无 PidFile 改用 pkill。
pkill -f "sshd -d -e" 2>/dev/null
pkill -9 -f sshd-session 2>/dev/null
exit 0
