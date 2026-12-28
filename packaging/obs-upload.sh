#!/bin/sh
# Upload a release to OBS (home:shukaku/koemori): the tag's tarball plus the
# spec, .dsc and debian/ from it. Needs a working osc login.
# Usage: packaging/obs-upload.sh v0.1.0
set -eu
tag=$1
version=${tag#v}
project=${OBS_PROJECT:-home:shukaku}
repo=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cd "$work"
osc checkout -q "$project" koemori
cd "$project/koemori"
rm -f koemori-*.tar.gz debian.tar.gz
git -C "$repo" archive --prefix="koemori-$version/" -o "$PWD/koemori-$version.tar.gz" "$tag"
git -C "$repo" archive "$tag" packaging | tar -x
mv packaging/koemori.spec packaging/koemori.dsc packaging/koemori-rpmlintrc .
tar -C packaging -czf debian.tar.gz debian
rm -rf packaging
osc addremove -q
osc commit -q -m "Update to $version"
