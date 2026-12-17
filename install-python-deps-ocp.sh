#!/usr/bin/bash

# Install all efs-utils deps. Prefer RPMs, but in the end install the
# remaining ones (= botocore) using pip.
# Make sure pip installs from a local cache in the Red Hat build pipeline.
# Everywhere else, let pip install from the internet.

set -euxo pipefail

yum update -y
# botocore >= 1.43.117 dropped Python 3.9 (requires >= 3.10). RHEL 9 has no 3.10
# and 3.12 lacks python3.12-six, so install Python 3.11.
yum install --setopt=tsflags=nodocs -y nfs-utils stunnel python3.11 openssl util-linux which make python3.11-pip python3.11-setuptools python3.11-wheel python3.11-urllib3 python3.11-pyyaml python3.11-six.noarch python3.11-packaging
# Point /usr/bin/python3 at 3.11: mount -t efs (libmount) strips PATH before
# spawning /sbin/mount.efs (#!/usr/bin/env python3), so PATH/venv workarounds
# would fall back to 3.9. Safe in this container because yum/dnf-3 invoke
# #!/usr/bin/python3.9 directly and yum update/install have already completed.
alternatives --install /usr/bin/python3 python3 /usr/bin/python3.11 1
yum clean all
rm -rf /var/cache/yum/*

REQS=/src/requirements.txt.ocp

if [[ -v REMOTE_SOURCES ]]; then
    echo "Red Hat build pipeline detected"
    ls -lR "${REMOTE_SOURCES_DIR}/" # DEBUG

    # Load cachito variables and requirements.txt.
    # This re-configures pip to use the build system cache.
    if [[ -d "${REMOTE_SOURCES_DIR}/cachito-gomod-with-deps" ]]; then
        source "${REMOTE_SOURCES_DIR}/cachito-gomod-with-deps/cachito.env"
        REQS="${REMOTE_SOURCES_DIR}/cachito-gomod-with-deps/app/requirements.txt.ocp"
    fi
fi

# Install setuptools-scm first so python-dateutil can resolve its version when built from sdist with --no-build-isolation.
python3 -m pip install "$(grep -E '^setuptools[-_]scm==' "${REQS}")" --no-build-isolation

# Finally, install all remaining requirements, ideally just botocore.
# --no-build-isolation: use system setuptools and /bin/wheel from RPM packages.
python3 -m pip install -r "${REQS}" --no-build-isolation
