# Ubuntu 22.04 fault-injection target for AgenticOps Ubuntu RCA verification.
# Runs isolated from the agenticops compose stack (own network, no agenthub-edge).
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive \
    LC_ALL=C.UTF-8 \
    TZ=UTC

RUN apt-get update && apt-get install -y --no-install-recommends \
        procps sysstat stress-ng iproute2 iptables iputils-ping net-tools \
        curl ca-certificates python3 rsyslog nginx postgresql redis-server \
        e2fsprogs util-linux psmisc \
    && rm -rf /var/lib/apt/lists/*

# Dedicated small filesystem for inode-exhaustion and disk-full scenarios so
# injections never fill the container root or the Docker host.
RUN mkdir -p /opt/rca/faults /var/cache/batch /var/log/nginx \
    && truncate -s 64M /opt/rca/inode.img \
    && mkfs.ext4 -F -q -N 512 -O ^has_journal /opt/rca/inode.img \
    && truncate -s 512M /opt/rca/disk.img \
    && mkfs.ext4 -F -q /opt/rca/disk.img

COPY entrypoint.sh /opt/rca/entrypoint.sh
COPY faults/ /opt/rca/faults/
COPY app.py /opt/rca/app.py
RUN chmod 0755 /opt/rca/entrypoint.sh /opt/rca/faults/*.sh /opt/rca/app.py

EXPOSE 80 8080
ENTRYPOINT ["/opt/rca/entrypoint.sh"]
CMD ["supervise"]
