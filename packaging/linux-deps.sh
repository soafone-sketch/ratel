#!/bin/sh
# Installe de quoi compiler RATEL sur Ubuntu. Change de miroir si le premier
# est trop lent, ce qui arrive sur les machines de GitHub.
set -u

for attempt in 1 2 3; do
    if sudo timeout 60 apt-get update -q &&
        sudo timeout 180 apt-get install -y -q --no-install-recommends \
            clang cmake ninja-build pkg-config libgtk-3-dev libmpv-dev; then
        exit 0
    fi
    echo "Essai $attempt interrompu, changement de miroir."
    sudo sed -i 's#http://azure.archive.ubuntu.com#http://archive.ubuntu.com#g' \
        /etc/apt/sources.list /etc/apt/sources.list.d/* /etc/apt/apt-mirrors.txt 2>/dev/null
    sudo dpkg --configure -a
done
exit 1
