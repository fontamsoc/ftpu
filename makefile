# SPDX-License-Identifier: GPL-2.0-only
# (c) William Fonkou Tambe

NPROC ?= $(shell nproc)

SUDO := $(shell test $$(id -u) -eq 0 || echo -n sudo)

PROJ := ftpu

# Directory holding this makefile, wherever (and under whatever name) the repository was cloned.
SRCDIR := $(realpath $(dir $(lastword ${MAKEFILE_LIST})))

# The build must not happen inside the repository.
ifeq ($(abspath ${CURDIR}),${SRCDIR})
$(error Run this from a separate build directory: mkdir ../$(notdir ${SRCDIR})-build && cd ../$(notdir ${SRCDIR})-build && make -f ${SRCDIR}/makefile)
endif

.PHONY: all
all: ${PROJ}-toolchain.tar.xz

stamps/prereq: ${SRCDIR}
	${SUDO} apt -y install build-essential bsdmainutils fakeroot genext2fs mtools dosfstools e2fsprogs squashfs-tools genimage parted wget rsync cpio unzip dejagnu gettext autoconf automake autotools-dev curl libncurses-dev python3 python3-pip python-is-python3 libelf-dev libmpc-dev libmpfr-dev libgmp-dev gawk bison flex texinfo gperf libtool patchutils bc zlib1g-dev libexpat-dev ninja-build cmake libglib2.0-dev libslirp-dev
	${SUDO} mkdir -p /opt/${PROJ}-toolchain
	${SUDO} chown "$$(id -u)" /opt/${PROJ}-toolchain
	mkdir -p $(dir $@) && touch $@

stamps/riscv-gnu-toolchain-build: ${SRCDIR}/sw/riscv-gnu-toolchain
	if [ ! -e $(notdir $@) ]; then mkdir -p $(notdir $@) && cd $(notdir $@) && \
		$</configure --prefix=/opt/${PROJ}-toolchain --with-arch=rv32ima_zicsr_zifencei --with-abi=ilp32 --with-cmodel=medlow --enable-debug-info; fi
	if [ -e $(notdir $@) ]; then cd $(notdir $@) && make -j${NPROC} newlib; fi
	if [ -n "${USEGIT}" ]; then cd /opt/${PROJ}-toolchain/; if [ ! -d .git ]; then git init; fi; git add .; git commit -m "$@"; fi
	mkdir -p $(dir $@) && touch $@

${PROJ}-toolchain.tar.xz: \
	stamps/prereq \
	stamps/riscv-gnu-toolchain-build
	if [ -n "${USETAR}" ]; then tar -caf $@ --owner=0 --group=0 -C /opt/ --exclude ${PROJ}-toolchain/.git ${PROJ}-toolchain && ls -lh $@ >&2; fi

.PHONY: clean
clean:
	rm -rf stamps riscv-gnu-toolchain-build ${PROJ}-toolchain.tar.xz
