FROM ubuntu:20.04

# Install common dependencies
ENV DEBIAN_FRONTEND=noninteractive

# 构建工具链（13 Dockerfile 统一层：指令串一致 → BuildKit 内容寻址共享缓存）
RUN apt-get update && apt-get install -y --no-install-recommends     pkg-config autoconf automake libtool m4 libltdl-dev gettext  && rm -rf /var/lib/apt/lists/*
RUN apt-get -y update && \
    apt-get -y install sudo \
    apt-utils \
    build-essential \
    openssl \
    clang \
    graphviz-dev \
    git \
    autoconf \
    libgnutls28-dev \
    libssl-dev \
    llvm \
    python3-pip \
    nano \
    net-tools \
    vim \
    gdb \
    netcat \
    strace \
    libcap-dev \
    wget

# Add a new user ubuntu, pass: ubuntu
RUN groupadd ubuntu && \
    useradd -rm -d /home/ubuntu -s /bin/bash -g ubuntu -G sudo -u 1000 ubuntu -p "$(openssl passwd -1 ubuntu)"

RUN chmod 777 /tmp

RUN pip3 install gcovr==4.2

# Use ubuntu as default username
USER ubuntu
WORKDIR /home/ubuntu

# Import environment variable to pass as parameter to make (e.g., to make parallel builds with -j)
ARG MAKE_OPT

# Set up fuzzers
RUN git clone https://github.com/liiliixyz/aflnet.git && \
    cd aflnet && \
    make clean all $MAKE_OPT && \
    cd llvm_mode && make $MAKE_OPT

RUN git clone https://github.com/profuzzbench/aflnwe.git && \
    cd aflnwe && \
    make clean all $MAKE_OPT && \
    cd llvm_mode && make $MAKE_OPT

# Set up environment variables for AFLNet
ENV WORKDIR="/home/ubuntu/experiments"
ENV AFLNET="/home/ubuntu/aflnet"
ENV PATH="${PATH}:${AFLNET}:/home/ubuntu/.local/bin:${WORKDIR}"
ENV AFL_PATH="${AFLNET}"
ENV AFL_I_DONT_CARE_ABOUT_MISSING_CRASHES=1 \
    AFL_SKIP_CPUFREQ=1 \
    AFL_NO_AFFINITY=1

RUN mkdir $WORKDIR

USER root

RUN apt-get install -y psmisc

RUN apt-get -y install \
    libpcre2-dev \
    libpcre3-dev \
    pkg-config \
    libdb-dev \
    libgdbm-dev

# 2026-12-01 固化（11-29 遗留事项①）+ v2 no_fork（§3.2）：Exim 4.99.1（tag exim-4.99.1）。
# 源码适配 = exim-4.99.1.patch（VM 工作树 git diff：getpid→42、store→malloc、
# message_id 固定、running_status 标记，及 no_fork——daemon-accept 与投递 fork
# 均内联化：连接由 AFL 启动器的直接子进程处理，单连接期间无孙进程，每进程恰
# 服务一条连接后退出；动态观测依据 2026-12-01 pstree 前后对比，已记录于提交说明），
# 取代 38903fb 时代的 exim.patch（Local 增量）与 exim-rand.patch；
# 工作树未改 log.c，故 exim-log-bug.patch 不再应用。
# Local 增量（EXIM_USER / DISABLE_TLS / USE_GDBM）改由 sed+append 生成，
# 容器内依赖走 apt，不依赖 VM 的 ~/targets-latest/deps 解包库。
# 运行时配置改由 run.sh 的 -C ${WORKDIR}/exim.conf 提供（冒烟链路同款 conf），
# exim.configure.patch（38903fb 版 /usr/exim/configure 补丁）不再应用。
COPY --chown=ubuntu:ubuntu exim-4.99.1.patch ${WORKDIR}/exim-4.99.1.patch
COPY --chown=ubuntu:ubuntu exim.conf ${WORKDIR}/exim.conf

# Set up environment variables for ASAN
env ASAN_OPTIONS='abort_on_error=1:symbolize=0:detect_leaks=0:detect_stack_use_after_return=1:detect_container_overflow=0:poison_array_cookie=0:malloc_fill_byte=0:max_malloc_fill_size=16777216'

# Download, compile and install Exim 4.99.1 for fuzzing
# tar 无 .git，src/scripts/reversion 取不到版本号会报
# "Cannot determine the release number"——用环境变量显式给版本。
# USE_GDBM=yes 必须配对 DBMLIB=-lgdbm（EDITME 成对项），否则链接报
# undefined reference to gdbm_store 等一串（ASAN 无关，是缺 -lgdbm）。
# DISABLE_TLS 时 SUPPORT_DANE=yes 会在 transports/smtp.c #error——一并注释。
COPY --chown=ubuntu:ubuntu exim-src.tar ${WORKDIR}/exim-src.tar
ENV EXIM_RELEASE_VERSION=4.99.1
RUN cd ${WORKDIR} && \
    mkdir -p exim && tar -xf exim-src.tar -C exim && \
    cd exim && \
    patch -p1 < ${WORKDIR}/exim-4.99.1.patch && \
    cd src && mkdir Local && cp src/EDITME Local/Makefile && cd Local && \
    sed -i 's/^EXIM_USER=$/EXIM_USER=ubuntu/' Makefile && \
    sed -i 's/^SUPPORT_DANE=yes/# SUPPORT_DANE off (fuzzing local, TLS disabled)/' Makefile && \
    printf '\n# ===== fuzzing local settings (2026-11-30 工作树固化) =====\nDISABLE_TLS=yes\nDISABLE_DANE=yes\nUSE_GDBM=yes\nDBMLIB = -lgdbm\n' >> Makefile && \
    cd .. && \
    AFL_USE_ASAN=1 make CC=afl-clang-fast clean all install $MAKE_OPT

# Download and compile Exim 4.99.1 for coverage analysis
RUN cd ${WORKDIR} && \
    mkdir -p exim-gcov && tar -xf exim-src.tar -C exim-gcov && \
    cd exim-gcov && \
    patch -p1 < ${WORKDIR}/exim-4.99.1.patch && \
    cd src && mkdir Local && cp src/EDITME Local/Makefile && cd Local && \
    sed -i 's/^EXIM_USER=$/EXIM_USER=ubuntu/' Makefile && \
    sed -i 's/^SUPPORT_DANE=yes/# SUPPORT_DANE off (fuzzing local, TLS disabled)/' Makefile && \
    printf '\n# ===== fuzzing local settings (2026-11-30 工作树固化) =====\nDISABLE_TLS=yes\nDISABLE_DANE=yes\nUSE_GDBM=yes\nDBMLIB = -lgdbm\n' >> Makefile && \
    cd .. && \
    make CFLAGS="-fprofile-arcs -ftest-coverage" LDFLAGS="-fprofile-arcs -ftest-coverage" LFLAGS+="-lgcov --coverage" clean all $MAKE_OPT

RUN chmod 1777 /var/mail

ENV PATH="/usr/exim/bin:${PATH}"

COPY --chown=ubuntu:ubuntu in-smtp ${WORKDIR}/in-smtp
COPY --chown=ubuntu:ubuntu smtp.dict ${WORKDIR}/smtp.dict
COPY --chown=ubuntu:ubuntu cov_script.sh ${WORKDIR}/cov_script
COPY --chown=ubuntu:ubuntu run.sh ${WORKDIR}/run
COPY --chown=ubuntu:ubuntu clean.sh ${WORKDIR}/clean
