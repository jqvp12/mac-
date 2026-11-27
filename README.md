# Paster for macOS

把 Windows 版 [Paster](https://github.com/wed0n/Paster)（MIT, © 2023 Wed0n）移植到 macOS 的原生实现。
原理与 Windows 版一致：读取剪贴板，用「基本延迟 + 随机浮动」的节奏逐字符模拟键盘输入，用于绕过禁止粘贴的输入框。
直接将文件夹下载即可使用

- 原生 Swift + AppKit，无 Electron / Tauri 运行时，安装包约 360 KB
- 界面、默认值（基本延迟 10、浮动值 5）、3 秒倒计时、错误提示均与原版一致
- 支持中文、emoji 等 Unicode 字符；`\r` 忽略，`\n` 用 Return 发送

## 系统要求

- macOS 11 Big Sur 或更高
- 当前构建为 Apple Silicon (arm64)；Intel Mac 需按下方说明改成 `x86_64` 重新编译

## 使用

1. 打开 `Paster.app`（本地构建无隔离属性，可直接双击）
2. 复制要输入的文字
3. 在 Paster 里设置：
   - **基本延迟**：每个字符之间的固定延迟（毫秒，默认 10）
   - **浮动值**：在基本延迟上叠加的随机延迟，实际延迟为 `基本延迟 + [0, 浮动值)`（默认 5）
4. 点击 **粘贴**，出现 3 → 2 → 1 倒计时
5. **在 3 秒内点击目标输入框**，倒计时结束后 Paster 会把剪贴板内容逐字符“敲”进去

> 窗口默认置顶，可能会挡住目标输入框；按住标题栏拖到旁边即可。

### 首次运行：辅助功能权限（必须）

macOS 不允许普通应用模拟键盘，必须授权：

1. 第一次点击 **粘贴** 时，系统会弹出授权提示，选择「打开系统设置」
2. 在 **系统设置 → 隐私与安全性 → 辅助功能** 中勾选 **Paster**
3. 回到 Paster 再点一次 **粘贴**

如果列表里没有 Paster，点列表下方的 `+`，选择 `Paster.app` 添加。
若之前已授权、移动过 App 或重新编译过，请先取消勾选再重新勾选（ad-hoc 签名的授权与二进制哈希绑定）。

## 参数范围

两个输入框都只接受 `1`–`999999` 的整数；失焦时非法内容会回退到上一次的有效值（与原版一致）。

## 从源码构建

需要 Xcode Command Line Tools（`swiftc`）：

```bash
cd Paster-mac
./build.sh                 # 生成 build/Paster.app
cp -R build/Paster.app /Applications/
```

`build.sh` 使用 ad-hoc 签名（`codesign --force --sign -`），这样 macOS 才能把 App 记录进辅助功能列表。

Intel Mac：把 `build.sh` 里的 `-target arm64-apple-macos11.0` 改成 `-target x86_64-apple-macos11.0`；
如需通用二进制，分别编译两个架构后用 `lipo -create` 合并。

> 重新编译会改变二进制哈希，已授予的辅助功能权限会失效，需要在系统设置里重新勾选。

## 文件结构

```
Paster-mac/
├── Sources/
│   ├── main.swift        # AppKit 界面、倒计时、剪贴板读取、权限检查
│   └── Keyboard.swift    # CGEvent Unicode 注入与节奏控制
├── Info.plist            # bundle 元数据（com.wed0n.paster, 0.1.4）
├── Resources/
│   └── AppIcon.icns      # 原版图标
├── build.sh              # 构建脚本
└── README.md
```

## 已知限制

- 目标应用启用 **Secure Input**（密码框、部分终端/游戏）时，系统会丢弃模拟按键
- 需要「辅助功能」权限；未授权时只能看到红色提示
- 与原版一样，倒计时结束后才读取剪贴板

## 许可

原项目 MIT License，Copyright (c) 2023 Wed0n。
本移植基于同一许可发布，见 [LICENSE](LICENSE)。
