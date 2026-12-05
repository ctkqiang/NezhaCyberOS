SHELL := /bin/sh

HOST_ARCH := $(shell uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/')
ISO ?= $(firstword $(wildcard dist/nezha-cyber-os-$(HOST_ARCH).iso) $(wildcard dist/nezha-cyber-os-*.iso))

export NEZHA_ARCH

.PHONY: all help detect check build iso test vm clean

all: help

help:
	@printf '%s\n' \
		'Nezha Cyber OS' \
		'' \
		'  make detect  Detect host OS, architecture, and build strategy' \
		'  make check   Validate the repository without building' \
		'  make build   Auto-detect native vs container and build the ISO' \
		'  make test    Boot an amd64 ISO in QEMU and run guest smoke tests' \
		'  make vm      Create and start a VirtualBox VM from the ISO' \
		'  make clean   Remove the live-build work tree and dist/' \
		'' \
		'On Debian, make build runs live-build natively.' \
		'On macOS or non-Debian Linux, it uses Docker/Podman automatically.' \
		'Override the target with NEZHA_ARCH=amd64 or NEZHA_ARCH=arm64.'

detect:
	@./build/detect.sh

check:
	@./build/verify.sh

build iso:
	@./build/build.sh

test:
	@if [ -z "$(ISO)" ]; then \
		echo "test: no ISO in dist/; run make build first" >&2; \
		exit 1; \
	fi
	@./build/test-qemu.sh "$(ISO)"

vm:
	@if [ -z "$(ISO)" ]; then \
		echo "vm: no ISO in dist/; run make build first" >&2; \
		exit 1; \
	fi
	@./build/virtualbox.sh "$(ISO)"

clean:
	@rm -rf -- .work dist
	@printf 'clean: removed .work and dist\n'
