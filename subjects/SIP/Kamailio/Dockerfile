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
RUN apt-get -y install \
    bison \
    flex
USER ubuntu

COPY --chown=ubuntu:ubuntu kamailio-6.1.6.patch ${WORKDIR}/kamailio-6.1.6.patch
COPY --chown=ubuntu:ubuntu pjsip.patch ${WORKDIR}/pjsip.patch

# Set up environment variables for ASAN
env ASAN_OPTIONS='abort_on_error=1:symbolize=0:detect_leaks=0:detect_stack_use_after_return=1:detect_container_overflow=0:poison_array_cookie=0:malloc_fill_byte=0:max_malloc_fill_size=16777216'

# Download and compile Kamalio for fuzzing
COPY --chown=ubuntu:ubuntu kamailio-6.1.6.tar.gz ${WORKDIR}/kamailio-6.1.6.tar.gz
COPY --chown=ubuntu:ubuntu pjproject-bba95b8.tar ${WORKDIR}/pjproject-bba95b8.tar
RUN cd $WORKDIR && \
    mkdir -p kamailio && tar -xzf kamailio-6.1.6.tar.gz -C kamailio --strip-components=1 && \
    cd kamailio && \
    patch -p1 < $WORKDIR/kamailio-6.1.6.patch && \
    CC=afl-clang-fast make MEMPKG=sys cfg && \
    AFL_USE_ASAN=1 CC=afl-clang-fast make all $MAKE_OPT

# Build SIP client to simulate the callee
# pjproject tar 顶层无包裹目录（直接是 pjsip/ aconfigure 等），不能 --strip-components
RUN cd $WORKDIR && \
    mkdir -p pjproject && tar -xf pjproject-bba95b8.tar -C pjproject && \
    cd pjproject && \
    patch -p1 < $WORKDIR/pjsip.patch && \
    ./configure && \
    make dep && make clean && make $MAKE_OPT

# Download and compile Kamalio for code coverage analysis
RUN cd $WORKDIR && \
    mkdir -p kamailio-gcov && tar -xzf kamailio-6.1.6.tar.gz -C kamailio-gcov --strip-components=1 && \
    cd kamailio-gcov && \
    patch -p1 < $WORKDIR/kamailio-6.1.6.patch && \
    make CC_EXTRA_OPTS="-fprofile-arcs -ftest-coverage" LD_EXTRA_OPTS="-fprofile-arcs -ftest-coverage" MEMPKG=sys cfg && \
    make CC_EXTRA_OPTS="-fprofile-arcs -ftest-coverage" LD_EXTRA_OPTS="-fprofile-arcs -ftest-coverage" all $MAKE_OPT

COPY --chown=ubuntu:ubuntu in-sip ${WORKDIR}/in-sip
COPY --chown=ubuntu:ubuntu cov_script.sh ${WORKDIR}/cov_script
COPY --chown=ubuntu:ubuntu run.sh ${WORKDIR}/run
COPY --chown=ubuntu:ubuntu run_pjsip.sh ${WORKDIR}/run_pjsip
COPY --chown=ubuntu:ubuntu kamailio-basic.cfg ${WORKDIR}/kamailio-basic.cfg
COPY --chown=ubuntu:ubuntu StarWars3.wav ${WORKDIR}/StarWars3.wav
