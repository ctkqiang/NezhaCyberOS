# Security Policy

Nezha Cyber OS is a privacy-first live operating system, so security reports
are handled with priority.

## Reporting a vulnerability

Do not open a public issue for an unfixed vulnerability. Send a private report
to the maintainer, 钟智强 (ctkqiang), at `johnmelodymel@qq.com` with:

- affected component and revision,
- reproduction steps,
- expected and observed impact,
- a suggested fix if you have one.

You will receive an acknowledgement after triage. Please allow time for a
coordinated fix before disclosure.

## Scope

In scope: build configuration, hooks, shipped shell utilities, systemd units,
network hardening defaults, Firefox policies, and the live image.

Out of scope: vulnerabilities in upstream Debian packages, Hyprland, the Linux
kernel, or Firefox itself. Report those upstream; this project will pull fixed
versions through Debian.

## Live-image defaults

The live session intentionally boots into a known, documented local account so
that a freshly written USB stick is usable without provisioning. That account
uses a documented default password. Do not reuse it, and change it before
storing any real engagement data. Encrypted persistence is available but is
opt-in, and the root filesystem is amnesic by default.
