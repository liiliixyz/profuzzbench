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
RUN apt-get -y update && \
    apt-get -y install \
    bison \
    flex \
    autotools-dev autoconf automake libtool gettext gawk \
    gperf antlr3 libantlr3c-dev libconfuse-dev libunistring-dev libsqlite3-dev \
    libavcodec-dev libavformat-dev libavfilter-dev libswscale-dev libavutil-dev \
    libasound2-dev libmxml-dev libgcrypt20-dev libavahi-client-dev zlib1g-dev \
    libevent-dev libplist-dev libsodium-dev libjson-c-dev libwebsockets-dev \
    libcurl4-openssl-dev avahi-daemon
USER ubuntu

# 2026-12-01 固化（11-29 遗留事项①）：OwnTone 29.4（原 forked-daapd，上游已改名 owntone/owntone-server）。
# 源码适配 = owntone-29.4.patch（VM 工作树 vs 29.4 官方 tarball，11 文件：
# ffmpeg 7 API 兼容、sqlext 静态链接、随机源固定、单线程解码、HTTP body CRLF 等）。
# 38903fb/2ca10d9 时代的旧 patch（forked-daapd.patch 等）保留在目录中供旧版构建，本镜像不再使用。
# 容器内依赖走 apt（免 root 的 VM 环境才需要 ~/targets-latest/deps 解包库——见 run.sh 的 DEPS_LIB 变量）。
COPY --chown=ubuntu:ubuntu owntone-29.4.patch ${WORKDIR}/owntone-29.4.patch
COPY --chown=ubuntu:ubuntu owntone.conf ${WORKDIR}/owntone.conf

# Set up environment variables for ASAN
env ASAN_OPTIONS='abort_on_error=1:symbolize=0:detect_leaks=0:detect_stack_use_after_return=1:detect_container_overflow=0:poison_array_cookie=0:malloc_fill_byte=0:max_malloc_fill_size=16777216'

# Download, compile and install OwnTone 29.4 for fuzzing
# configure 参数对齐 VM 实测（owntone-29.4/build-config.done 时代 config.log）：
#   --prefix/--sysconfdir/--localstatedir + --with-owntone-user/group；旧版的 --disable-* 系列与
#   静态链接为 2ca10d9 时代依赖缺口的 workaround，29.4 全功能依赖 apt 可满足，不再携带。
COPY --chown=ubuntu:ubuntu owntone-29.4.tar.gz ${WORKDIR}/owntone-29.4.tar.gz
RUN cd ${WORKDIR} && \
    mkdir -p owntone-29.4 && tar -xzf owntone-29.4.tar.gz -C owntone-29.4 --strip-components=1 && \
    cd owntone-29.4 && \
    patch -p1 < ${WORKDIR}/owntone-29.4.patch && \
    autoreconf -i && \
    CC=$AFLNET/afl-clang-fast ./configure \
      --prefix=${WORKDIR}/owntone-29.4/install \
      --sysconfdir=${WORKDIR}/owntone-29.4/install/etc \
      --localstatedir=${WORKDIR}/owntone-29.4/install/var \
      --with-owntone-user=ubuntu --with-owntone-group=ubuntu && \
    AFL_USE_ASAN=1 make $MAKE_OPT

# Download and compile OwnTone 29.4 for coverage analysis
RUN cd ${WORKDIR} && \
    mkdir -p owntone-29.4-gcov && tar -xzf owntone-29.4.tar.gz -C owntone-29.4-gcov --strip-components=1 && \
    cd owntone-29.4-gcov && \
    patch -p1 < ${WORKDIR}/owntone-29.4.patch && \
    autoreconf -i && \
    CFLAGS="-fprofile-arcs -ftest-coverage" LDFLAGS="-fprofile-arcs -ftest-coverage" ./configure \
      --prefix=${WORKDIR}/owntone-29.4-gcov/install \
      --sysconfdir=${WORKDIR}/owntone-29.4-gcov/install/etc \
      --localstatedir=${WORKDIR}/owntone-29.4-gcov/install/var \
      --with-owntone-user=ubuntu --with-owntone-group=ubuntu && \
    make $MAKE_OPT

# 运行时数据目录（owntone.conf 中 db_path/logfile 指向 ${WORKDIR}/db、${WORKDIR}/log）
USER ubuntu
RUN mkdir ${WORKDIR}/db ${WORKDIR}/log

# 2026-12-01：去掉旧版 dbus/avahi-daemon 启动依赖——11-30 冒烟（daap-smoke，3689 直连）
# 已验证 DAAP 端口直连无需 mDNS 发现；sudo NOPASSWD 与 /var/log、/var/run touch 段随之移除。

COPY --chown=ubuntu:ubuntu in-daap ${WORKDIR}/in-daap
COPY --chown=ubuntu:ubuntu cov_script.sh ${WORKDIR}/cov_script
COPY --chown=ubuntu:ubuntu run.sh ${WORKDIR}/run
COPY --chown=ubuntu:ubuntu MP3 ${WORKDIR}/MP3
