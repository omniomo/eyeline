#!/bin/bash
# 打一个发给别人的 Eyeline：
#   Release 编译（Apple 芯片和 Intel 都能跑）→ Developer ID 签名（hardened runtime + 时间戳）
#   → 装进 dmg（窗口里一张背景图，蓝点箭头指着「应用程序」，见 scripts/make-dmg.sh）→ 交给 Apple 公证 → 把公证票据钉在 dmg 上。
# 结果在 dist/Eyeline-<版本>.dmg 和 dist/appcast.xml（自动更新用）。加 --publish 再发到 GitHub Release（omniomo/eyeline）。
# 每次发版前把 project.yml 里的 MARKETING_VERSION 和 CURRENT_PROJECT_VERSION 都往上加：自动更新比的是后面那个数。
# 更新说明（用户在更新窗口里看到的）写在 NOTES 里：NOTES="修好了…" scripts/release.sh --publish
#
# 第一次用之前（各做一次）：
#   1. 由 Apple Developer 团队的账户持有人创建「Developer ID Application」证书，并把证书和私钥放在本机钥匙串里。
#   2. 公证用的凭据存进钥匙串（会让你输入 App 专用密码，在 account.apple.com › 登录与安全 › App 专用密码 里生成）：
#      xcrun notarytool store-credentials eyeline-notary --apple-id "<Apple ID>" --team-id 88D7C437XC
#   3. 自动更新的签名私钥在本机钥匙串里（Sparkle 的 generate_keys 生成的，公钥在 Info.plist 的 SUPublicEDKey）。
#      第一次给 dmg 签名时钥匙串会问一下，点「始终允许」。私钥丢了以后的版本就没法自动更新，备份一份：
#      .build/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys -x ~/eyeline-sparkle-key（存进密码管理器后删掉这个文件）
set -euo pipefail
cd "$(dirname "$0")/.."

TEAM=88D7C437XC
PROFILE=${NOTARY_PROFILE:-eyeline-notary}
REPO=${RELEASE_REPO:-omniomo/eyeline}
VERSION=$(awk -F '"' '/^[[:space:]]*MARKETING_VERSION:/ { print $2; exit }' project.yml)
BUILD_NUMBER=$(awk -F '"' '/^[[:space:]]*CURRENT_PROJECT_VERSION:/ { print $2; exit }' project.yml)
NOTES=${NOTES:-"macOS 13 及以上，Apple 芯片和 Intel 都能用。"}
BUILD=.build/release
APP=$BUILD/Build/Products/Release/Eyeline.app
DMG=dist/Eyeline-$VERSION.dmg

step() { printf '\n▶ %s\n' "$*"; }

step "检查证书"
IDENTITY=$(security find-identity -v -p codesigning | awk -F '"' -v team="$TEAM" '
  $2 ~ /^Developer ID Application: / && $2 ~ ("\\(" team "\\)$") && !found { print $2; found = 1 }
')
if [ -z "$IDENTITY" ]; then
  echo "钥匙串里没有 Developer ID Application 证书（团队 ${TEAM}）。先按文件开头第 1 步导入。"; exit 1
fi
echo "$IDENTITY"
if ! xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null; then
  echo "无法使用公证凭据「${PROFILE}」，请检查上方的 Apple 错误。"; exit 1
fi

# 自动更新比的是 build 号：比已经发出去的那版小或者一样，装了旧版的人就收不到这一版
published=$(curl -sfL "https://github.com/$REPO/releases/latest/download/appcast.xml" | sed -n 's:.*<sparkle\:version>\([0-9]*\)</sparkle\:version>.*:\1:p' | head -1 || true)
if [ -n "$published" ] && [ "$BUILD_NUMBER" -le "$published" ]; then
  echo "CURRENT_PROJECT_VERSION 是 $BUILD_NUMBER，已经发出去的是 $published：先在 project.yml 里往上加。"; exit 1
fi

step "编译 ${VERSION}（${BUILD_NUMBER}，Release，arm64 + x86_64）"
mkdir -p .dev
xcodegen generate --quiet
xcodebuild -project Eyeline.xcodeproj -scheme Eyeline -configuration Release -derivedDataPath "$BUILD" \
  -destination 'generic/platform=macOS' ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$IDENTITY" DEVELOPMENT_TEAM=$TEAM \
  OTHER_CODE_SIGN_FLAGS="--timestamp --requirements $PWD/tools/eyeline.req" ENABLE_HARDENED_RUNTIME=YES CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  clean build > .dev/release-xcodebuild.log 2>&1 || { tail -n 40 .dev/release-xcodebuild.log; exit 1; }

step "给 Sparkle 里的小程序签名"
# 公证要求每个可执行文件都是 Developer ID 签的（hardened runtime + 时间戳）；Sparkle 带进来的这几个是 ad-hoc 签的。
# 从里往外签：里面的小程序 → Sparkle.framework → 整个 App（App 保留原来的权限、designated requirement 和 runtime）。
SPARKLE_PACKAGE="$BUILD/SourcePackages/artifacts/sparkle/Sparkle"
FW="$APP/Contents/Frameworks/Sparkle.framework"
install -m 0644 "$SPARKLE_PACKAGE/LICENSE" "$APP/Contents/Resources/Sparkle-LICENSE.txt"
for item in "$FW/Versions/B/XPCServices/Installer.xpc" "$FW/Versions/B/XPCServices/Downloader.xpc" \
            "$FW/Versions/B/Autoupdate" "$FW/Versions/B/Updater.app"; do
  [ -e "$item" ] && codesign --force --sign "$IDENTITY" --options runtime --timestamp --preserve-metadata=entitlements "$item"
done
codesign --force --sign "$IDENTITY" --options runtime --timestamp "$FW"
codesign --force --sign "$IDENTITY" --options runtime --timestamp --preserve-metadata=entitlements,requirements,flags "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
ENTITLEMENTS=$(codesign -d --entitlements - "$APP")
if [[ "$ENTITLEMENTS" == *get-task-allow* ]]; then
  echo "Release 版不该带 get-task-allow"; exit 1
fi
lipo "$APP/Contents/MacOS/Eyeline" -verify_arch arm64 x86_64
lipo -archs "$APP/Contents/MacOS/Eyeline"

step "装进 dmg"
mkdir -p dist
WORK=$(mktemp -d dist/.eyeline-release.XXXXXX)
trap 'rm -rf "$WORK"' EXIT
STAGE=$WORK/stage
IMAGE=$WORK/$(basename "$DMG")
mkdir "$STAGE"
cp -R "$APP" "$STAGE/"
bash scripts/make-dmg.sh "$STAGE/Eyeline.app" "$IMAGE"
codesign --sign "$IDENTITY" --timestamp "$IMAGE"

step "公证（一般几分钟）"
if ! xcrun notarytool submit "$IMAGE" --keychain-profile "$PROFILE" --wait | tee .dev/release-notary.log \
  || ! grep -qE '^[[:space:]]*status: Accepted[[:space:]]*$' .dev/release-notary.log; then
  id=$(awk '/^[[:space:]]*id:/ { print $2; exit }' .dev/release-notary.log)
  if [ -n "$id" ]; then
    xcrun notarytool log "$id" --keychain-profile "$PROFILE"
  fi
  exit 1
fi
xcrun stapler staple "$IMAGE"
xcrun stapler validate "$IMAGE"
spctl --assess --type open --context context:primary-signature --verbose=2 "$IMAGE"
mv -f "$IMAGE" "$DMG"
shasum -a 256 "$DMG"
ls -lh "$DMG"

step "自动更新：给 dmg 签名，写 appcast.xml"
SIGNATURE=$("$SPARKLE_PACKAGE/bin/sign_update" "$DMG")
[[ "$SIGNATURE" == *edSignature* ]] || { echo "sign_update 没签上：$SIGNATURE"; exit 1; }
cat > dist/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Eyeline</title>
    <item>
      <title>Eyeline $VERSION</title>
      <pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
      <sparkle:version>$BUILD_NUMBER</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>13.0</sparkle:minimumSystemVersion>
      <description><![CDATA[<p>$NOTES</p>]]></description>
      <enclosure url="https://github.com/$REPO/releases/download/v$VERSION/Eyeline-$VERSION.dmg" type="application/octet-stream" $SIGNATURE/>
    </item>
  </channel>
</rss>
XML
cat dist/appcast.xml

if [ "${1:-}" = "--publish" ]; then
  step "发到 GitHub Release（$REPO v$VERSION）"
  gh release create "v$VERSION" "$DMG" --repo "$REPO" --title "Eyeline $VERSION" --notes "$NOTES 下载 dmg，把 Eyeline 拖进「应用程序」。"
  # 官网的下载按钮直接下 releases/latest/download/Eyeline.dmg：再传一份不带版本号的同一个 dmg
  latest="$(mktemp -d)/Eyeline.dmg"
  cp "$DMG" "$latest"
  gh release upload "v$VERSION" "$latest" --repo "$REPO" --clobber
  # 装了的 Eyeline 每天看 releases/latest/download/appcast.xml，有新版就提示更新
  gh release upload "v$VERSION" dist/appcast.xml --repo "$REPO" --clobber
fi
