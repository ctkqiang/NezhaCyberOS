SHELL := /bin/sh
ISO   := dist/nezha-cyber-os-amd64.iso

.PHONY: all help check iso build test clean

all: help

help:
	@printf '%s\n' \
		'Nezha Cyber OS' \
		'' \
		'  make check   Validate the repository without building' \
		'  make iso     Build the Debian live ISO (Debian 13 host)' \
		'  make test    Boot the ISO in QEMU and run guest smoke tests' \
		'  make clean   Remove the live-build work tree and dist/' \
		'' \
		'Full instructions: docs/build.md'

check:
	@./build/verify.sh

iso build:
	@./build/build.sh

test:
	@./build/test-qemu.sh "$(ISO)"

clean:
	@rm -rf -- .work dist
	@printf 'clean: removed .work and dist\n'
