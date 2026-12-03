#!/bin/bash
set -eo pipefail
#### Pre-flight script to ensure that CAAPIM Charts have been versioned correctly before the release pipeline gets run.

# $1: target branch to diff changed charts against (unused by this script -
#     the diff below is tag-based - kept as a positional for parity with the
#     other stages that take --target-branch).
# $2: OCI registry host charts are published to, e.g.
#     apim-docker-release-local.usw1.packages.broadcom.com. Charts moved from
#     a classic (gh-pages-backed) Helm repo to Artifactory OCI, so "is this
#     version already published" is now an OCI lookup, not `helm search repo`.
registry="${2:?usage: version-check.sh <target-branch> <oci-registry-host>}"

# Check if Charts have Changed
charts=(gateway portal druid seaweedfs kafka intelligence)

err=()
for chart in ${charts[@]}; do
  changed=$(git diff --quiet HEAD "$(git describe --tags --abbrev=0 HEAD)" -- ./charts/${chart} || echo true)
  if [[ -n ${changed} ]]; then
    echo "changes detected in ${chart} chart, determining version increment"
    commit=$(cat ./charts/${chart}/Chart.yaml | grep -e ^version: | awk '{print $2}' | cut -d ':' -f 2)
    echo "commit version: $commit"
    if helm pull "oci://${registry}/${chart}" --version "${commit}" -d "$(mktemp -d)" >/dev/null 2>&1; then
      echo "${chart} ${commit} is already published to ${registry}"
      err+=(${chart})
    fi
  fi
done

if [ -z $err ]; then
  echo "completed with no errors"
  exit 0
else
  echo "error: ${err[@]} chart(s) version have not been incremented"
  exit 1
fi
