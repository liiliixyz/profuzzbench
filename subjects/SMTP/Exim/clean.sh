#!/bin/bash

# 2026-12-01：pidfile 移到 ${WORKDIR}/exim.pid（run.sh -oP 参数同源；11-30 冒烟 clean.sh 同款逻辑）
pkill -F ${WORKDIR}/exim.pid 2>/dev/null
exit 0
