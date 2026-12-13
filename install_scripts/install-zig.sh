#!/bin/bash
## Install Zig on Debian (x86_64)
##
## Usage:
##   install-zig.sh           # install + use the latest stable
##   install-zig.sh 0.17.1    # install + use a specific version
##                                   # (no download if already installed)
##
## Versions live in /usr/local/lib/zig/<version>
## /usr/local/bin/zig points to the one in use

## https://ziglang.org/download/
## https://ziglang.org/documentation/master/
## https://ziglang.org/learn/getting-started/
## https://zig.guide/build-system/build-modes/
## https://zig.guide/
## https://github.com/C-BJ/awesome-zig
## https://github.com/zigzap/zap
## https://github.com/karlseguin/http.zig

set -e

ZIG_DIR=/usr/local/lib/zig

## Latest stable = highest x.y.z in index.json
VERSION=${1:-$(curl -s https://ziglang.org/download/index.json |
  grep -oE '"[0-9]+\.[0-9]+\.[0-9]+"' | tr -d '"' | sort -V | tail -n1)}
FILE=zig-x86_64-linux-${VERSION}

if [ -d ${ZIG_DIR}/${VERSION} ]; then
  echo "Zig ${VERSION} already installed"
else
  echo "Installing Zig ${VERSION}"
  cd /tmp
  wget -q --show-progress https://ziglang.org/download/${VERSION}/${FILE}.tar.xz
  tar xf ${FILE}.tar.xz
  rm -f ${FILE}.tar.xz
  sudo mkdir -p ${ZIG_DIR}
  sudo mv ${FILE} ${ZIG_DIR}/${VERSION}
fi

## Use this version
sudo ln -sf ${ZIG_DIR}/${VERSION}/zig /usr/local/bin/zig

zig version
echo "Installed versions: $(ls ${ZIG_DIR} | tr '\n' ' ')"
