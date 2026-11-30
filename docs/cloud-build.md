# 云端构建与云电脑

## 现在已完成

- **Web 构建**：`godot/build/web/`，约 84MB，Godot 4.7.2 导出成功。
- **手机浏览器验证**：已在 Android 夸克中打开本地 Web 版，卡组编辑器实际渲染；竖屏会显示“请横屏”提示。
- **Headless 验证**：74 项规则/效果测试 + 编辑器/战斗 UI smoke 通过。
- **Web 包**：`九霄灵策-Godot-Web-v0.3.zip`。
- **Android APK**：尚未构建。

## 还需要账号/付费的环节

| 事情 | 需要什么 | 是否付费 |
|---|---|---|
| GitHub Actions 构建 Web/APK | GitHub 账号 + 一个仓库 | 公共仓库免费；私有仓库有免费分钟数，超出按量 |
| 云电脑装 Godot/Android SDK | 云桌面账号（阿里云无影/腾讯云桌面/AWS WorkSpaces 等） | 按小时/月付费 |
| Web 静态托管 | Cloudflare Pages / GitHub Pages / Vercel 账号 | 一般有免费额度 |
| Android 正式签名 | keystore + 密码 | 自己生成，不付费 |
| 上架 Google Play | 开发者账号 | 一次性注册费 |

**不需要**把密码/验证码发到聊天里；需要在浏览器里登录时，请你自己操作。

## 已准备好的 CI 文件

- `.github/workflows/godot-web.yml`：Web 构建（已验证思路，尚未在真实仓库跑）。
- `.github/workflows/godot-android.yml`：Android debug APK 构建脚手架（需要 GitHub runner 实际跑一次，可能要按 runner 的 SDK 路径微调）。
- `godot/export_presets.cfg`：已包含 Web 与 Android（debug APK）预设。

## 方案 A：GitHub Actions（推荐，免费）

适合：构建 Web 和 debug APK、跑测试。

**本地已准备好的仓库**：`ci-repo/`，commit `5f50898`，包含 `godot/`、`.github/`、`docs/`、`tests/`。  
打包：`九霄灵策-Godot-CI仓库-v0.4.zip`；Git bundle：`jiuxiao-ci-v0.4.bundle`。

1. 新建一个 GitHub 仓库（public 最简单，免费）。
2. 用已准备好的仓库推送：
   ```bash
   # 方式一：解压 CI 仓库包
   unzip 九霄灵策-Godot-CI仓库-v0.4.zip -d jiuxiao-ci
   cd jiuxiao-ci

   # 方式二：从 bundle 克隆
   git clone jiuxiao-ci-v0.4.bundle jiuxiao-ci
   cd jiuxiao-ci

   git remote add origin <你的仓库地址>
   git push -u origin main
   ```
   这一步需要你的 GitHub 登录/Token，我无法代替你登录。
3. 仓库里的 `.github/workflows/godot-web.yml` 会自动构建 Web；在 Actions 页面下载 `godot-web` artifact。
4. 下一步再加 Android APK 工作流（需要 Android SDK/JDK，CI 可以装）。

## 方案 B：云电脑（适合调 UI/真机）

适合：打开 Godot 编辑器、看布局、导出 Android。

1. 开一台 Windows 云桌面（2D 游戏 4 核 8G 足够，通常不需要 GPU）。
2. 安装 Godot 4.7.2、Android Studio/SDK、JDK。
3. 把 `九霄灵策-Godot重建版-v0.3.zip` 解压，打开 `project.godot`。
4. 在编辑器里调 UI，或用 `export_web.sh` / Android 导出预设。

云电脑需要账号和付费；你开好后我可以给你逐步操作清单，但远程桌面登录需要你自己完成。

## 方案 C：临时公网 Web

如果只是想让别人用手机打开：

1. 解压 `九霄灵策-Godot-Web-v0.3.zip`。
2. 部署到 Cloudflare Pages / GitHub Pages / Vercel。
3. 或在本机 `godot/build/web` 运行：
   ```bash
   python3 -m http.server 8099
   ```
   同一 Wi-Fi 下手机访问 `http://<电脑IP>:8099/`。

Cloudflare Quick Tunnel 当前返回 429（限流），没有账号的临时公网链接暂时不可用。
