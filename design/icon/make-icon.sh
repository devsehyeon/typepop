#!/bin/zsh
# 앱 아이콘 원본 그림(design/icon/app-icon-source.png, 1024×1024, 모서리를 깎지 않은 그림)을
# Icon Composer 문서 TypePop/AppIcon.icon으로 감싸고, README용 미리보기 docs/images/icon.png를 그린다.
# 모서리 둥글리기와 그림자는 macOS가 붙이므로 원본은 네모 그대로 둔다. Xcode의 Icon Composer(ictool)가 필요하다.
set -euo pipefail
cd "$(dirname "$0")/../.."
src=design/icon/app-icon-source.png
doc=TypePop/AppIcon.icon
ictool="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"

rm -rf "$doc"
mkdir -p "$doc/Assets" docs/images
sips -z 1024 1024 "$src" --out "$doc/Assets/art.png" >/dev/null
cat > "$doc/icon.json" <<'JSON'
{
  "fill" : {
    "solid" : "srgb:0.94118,0.13333,0.30196,1.00000"
  },
  "groups" : [
    {
      "layers" : [
        {
          "glass" : false,
          "image-name" : "art.png",
          "name" : "art"
        }
      ],
      "shadow" : {
        "kind" : "none",
        "opacity" : 0
      },
      "specular" : false,
      "translucency" : {
        "enabled" : false,
        "value" : 0
      }
    }
  ],
  "supported-platforms" : {
    "squares" : [
      "macOS"
    ]
  }
}
JSON
"$ictool" "$doc" --export-image --output-file docs/images/icon.png --platform macOS --rendition Default --width 512 --height 512 --scale 1 >/dev/null
echo "아이콘: $doc, 미리보기: docs/images/icon.png"
