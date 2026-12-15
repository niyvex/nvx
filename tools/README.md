# tools

`build-release-assets.sh <package dir> <assets dir> <name>`: writes `<name>.zip`, `<name>.tar.xz`,
`<name>-scripts.zip`, `<name>-images.zip` (all unpack to one `<name>/` folder), checks each by
unpacking and `SHA256SUMS`, and writes `SHA256SUMS-release.txt` for the release page.
