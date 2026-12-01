#!/bin/bash

FUZZER=$1     #fuzzer name (e.g., aflnet) -- this name must match the name of the fuzzer folder inside the Docker container
OUTDIR=$2     #name of the output folder
OPTIONS=$3    #all configured options -- to make it flexible, we only fix some options (e.g., -i, -o, -N) in this script
TIMEOUT=$4    #time for fuzzing
SKIPCOUNT=$5  #used for calculating cov over time. e.g., SKIPCOUNT=5 means we run gcovr after every 5 test cases

strstr() {
  [ "${1#*$2*}" = "$1" ] && return 1
  return 0
}

#Commands for afl-based fuzzers (e.g., aflnet, aflnwe)
if $(strstr $FUZZER "afl"); then

  TARGET_DIR=${TARGET_DIR:-"exim"}
  INPUTS=${INPUTS:-${WORKDIR}"/in-smtp"}

  # Run fuzzer-specific commands (if any)
  if [ -e ${WORKDIR}/run-${FUZZER} ]; then
    source ${WORKDIR}/run-${FUZZER}
  fi

  #Step-1. Do Fuzzing
  #Move to fuzzing folder
  cd $WORKDIR/${TARGET_DIR}
  cp ./src/build-Linux-x86_64/exim /usr/exim/bin/exim

  # 2026-12-01 固化（11-30 冒烟实测命令行，exim-smoke/out-exim/fuzzer_stats）+ v2 no_fork：
  #   -E -m none -t 5000 / -D 10000（daemon 启动等待）/ -K（SIGTERM 优雅终止）/
  #   -c clean（退出清理）/ -C exim.conf（冒烟同款运行时配置，含 keep_environment=ASAN_OPTIONS:AFL_*）
  #   patch v2（no_fork）后：连接由本进程直接处理，每进程恰服务一条连接后自动退出
  timeout -k 0 --preserve-status $TIMEOUT /home/ubuntu/${FUZZER}/afl-fuzz -d -E -m none -t 5000 \
    -i ${INPUTS} -x ${WORKDIR}/smtp.dict -o $OUTDIR \
    -N tcp://127.0.0.1/25 -P SMTP -D 10000 -K -c ${WORKDIR}/clean \
    -- ${WORKDIR}/${TARGET_DIR}/src/build-Linux-x86_64/exim \
    -bd -d -oX 25 -oP ${WORKDIR}/exim.pid -C ${WORKDIR}/exim.conf

  STATUS=$?

  ${WORKDIR}/clean
  killall exim 2>&1
  sleep 1

  #Step-2. Collect code coverage over time
  #Move to gcov folder
  cd $WORKDIR/exim-gcov
  cp ./src/build-Linux-x86_64/exim /usr/exim/bin/exim

  #The last argument passed to cov_script should be 0 if the fuzzer is afl/nwe and it should be 1 if the fuzzer is based on aflnet
  #0: the test case is a concatenated message sequence -- there is no message boundary
  #1: the test case is a structured file keeping several request messages
  if [ $FUZZER = "aflnwe" ]; then
    cov_script ${WORKDIR}/${TARGET_DIR}/${OUTDIR}/ 25 ${SKIPCOUNT} ${WORKDIR}/${TARGET_DIR}/${OUTDIR}/cov_over_time.csv 0
  else
    cov_script ${WORKDIR}/${TARGET_DIR}/${OUTDIR}/ 25 ${SKIPCOUNT} ${WORKDIR}/${TARGET_DIR}/${OUTDIR}/cov_over_time.csv 1
  fi

  gcovr -r . --html --html-details -o index.html
  mkdir ${WORKDIR}/${TARGET_DIR}/${OUTDIR}/cov_html/
  cp *.html ${WORKDIR}/${TARGET_DIR}/${OUTDIR}/cov_html/

  #Step-3. Save the result to the ${WORKDIR} folder
  #Tar all results to a file
  cd ${WORKDIR}/${TARGET_DIR}
  tar -zcvf ${WORKDIR}/${OUTDIR}.tar.gz ${OUTDIR}

  exit $STATUS
fi
