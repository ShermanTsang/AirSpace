# AirSpace 小红书封面（第一期）

第一期推广封面：强调 AirSpace 为 AeroSpace 带来一套图形界面（GUI），以及更好用的增强功能。

## 成品

| 文件 | 尺寸 | 说明 |
| --- | --- | --- |
| `cover-01.png` / `cover-01@2x.png` | 1080×1440 / 2160×2880 | 主封面，标题「做了一套图形界面」 |
| `cover-02.png` / `cover-02@2x.png` | 1080×1440 / 2160×2880 | 备选，标题「做了一套 GUI」 |

- 画布：3:4 竖版（小红书封面标准比例），1080×1440；`@2x` 为超采样母版。
- 品牌：logo（由 `portal/images/app-icon.png` 裁切）+ AirSpace 名称；界面截图来自 `portal/images/settings-layout.png`。
- 配色：品牌蓝 `#0260CC`、图标橙 `#F8B048`、墨色 `#0B1B33`，浅蓝白渐变背景 `#FAFCFF → #E9F1FC`。

## 重新渲染

```sh
NODE_PATH=/Users/sherman/.config/magpie/mcp-npm/1b491aa4633d80d1/node_modules \
  node render.js cover-01.html /tmp/cover-01@2x.png
# 用 Pillow LANCZOS 或 sips 将 2160×2880 缩到 1080×1440
sips -z 1440 1080 /tmp/cover-01@2x.png --out cover-01.png
```

`render.js` 使用 Playwright headless Chromium 在 1080×1440 @2x 下渲染 HTML 并输出 PNG。
（本机缓存的 WebKit 浏览器 revision 与 playwright-core 不匹配，不要改用 WebKit。）
