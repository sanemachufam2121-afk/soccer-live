#!/bin/bash
set -euo pipefail

xcodebuild -resolvePackageDependencies -project Moblin.xcodeproj -scheme Moblin -derivedDataPath build \
  -skipPackagePluginValidation -skipMacroValidation | tail -5
file=build/SourcePackages/checkouts/VRMKit/Sources/VRMRealityKit/Loading/GLTFSceneBuilder.swift
chmod u+w "$file"
sed -i '' 's/{ try skeleton(withSkinIndex: \$0) }/{ try self.skeleton(withSkinIndex: $0) }/' "$file"
grep -n 'try self.skeleton(withSkinIndex: \$0)' "$file"
