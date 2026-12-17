# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

FROM ghcr.io/jdx/mise:2026.12.10@sha256:0749d41c00102a3ae7030fd96789974dab72838b69d013541c651a77b38045ed AS mise

FROM mcr.microsoft.com/devcontainers/typescript-node:26@sha256:fa6520fb01b8971e78312715c39672e7299f6abdb040e4b444b42ea0b7cd44d9

COPY --from=mise /usr/local/bin/mise /usr/local/bin/mise

USER 1000

# Claude Code keeps its settings and conversations here, on a named volume
# from devcontainer.json. Docker gives a new volume the owner of the directory
# it covers, so this directory must belong to node.
ENV CLAUDE_CONFIG_DIR=/home/node/.claude
RUN mkdir "${CLAUDE_CONFIG_DIR}"
