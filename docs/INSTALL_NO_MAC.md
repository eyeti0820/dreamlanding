# 没有 Mac 怎么构建与安装 DreamLanding（iOS）

没有 Mac 也没关系！本仓库已内置 GitHub Actions 云端打包工作流（`.github/workflows/build_ipa.yml`），可以直接借用 GitHub 免费的 macOS Runner 编译出 **未签名的 `.ipa` 安装包**，再配合 Windows / 云电脑 / 手机端签名工具安装到 iPhone。

---

## 一、云端打包未签名 IPA（无需 Mac）

1. 点击本仓库右上角的 **Fork**，把项目复刻到你自己的 GitHub 账号下。
2. （可选，强烈建议）如果你想换成自己的角色名、文案和头像/Q版形象：
   - 修改 `ios/DreamLanding/Models/AppBranding.swift`（名字、Tab 标题、提示文案、Bundle ID、App Group ID）。
   - 替换 `ios/DreamLanding/Assets.xcassets` 与 `ios/DreamLandingWidget/Assets.xcassets` 里的中性占位图。
   - **提示**：仓库里公开的默认资源都是**中性占位图与通用文案**，不包含任何原作者的个人图片或昵称；直接打包安装看到的就是占位图和“伴侣 / TA”。
3. 打开你自己 Fork 后的仓库，点击顶部 **Actions** → 左侧选择 **Build Unsigned iOS IPA** → 点击 **Run workflow**。
4. 可选填参数：
   - `bundle_id`：自定义主 App 的 Bundle ID（默认 `com.example.dreamlanding`，Widget 会自动加 `.widget`）。
   - `app_group_id`：自定义 App Group ID（默认 `group.com.example.dreamlanding`）。
   - `app_display_name`：手机桌面显示的名称（默认 `DreamLanding`）。
   - `build_lite`：默认勾选，会同时打出 **Full 版** 和 **Lite 版**。
5. 等待几分钟构建完成，在本次运行页面的 **Artifacts** 里下载：
   - `DreamLanding-full-unsigned-ipa`：**完整版**，包含 HealthKit（步数、睡眠、心率、经期双向同步）。
   - `DreamLanding-lite-unsigned-ipa`：**Lite 版**，从 entitlements 移除了 `com.apple.developer.healthkit`，适合免费个人 Apple ID / 不支持 HealthKit 权限的签名工具使用（其余状态、纸条、待办、包裹、围栏、排班、智能家居、手机睡眠推断均保留）。

---

## 二、把未签名 IPA 安装到 iPhone 的几种方式

未签名 `.ipa` 不能直接点开安装，需要用签名工具重新签名后安装：

| 方式 | 是否需要 Mac | 有效期 / 说明 |
| :--- | :--- | :--- |
| **Sideloadly（Windows）** | 不需要（Windows 即可） | 免费个人 Apple ID 每 **7 天**续签一次（Wi-Fi 下可自动刷新）；推荐先试 `lite` 版，若有付费开发者账号可用 `full` 版。 |
| **AltStore / SideStore** | 首次配对需 Windows/Mac（SideStore 之后可脱离电脑续签） | 免费 Apple ID 每 **7 天**续签一次；注意部分免费签名环境不支持 HealthKit 权限，遇到报错请换用 `lite` 版。 |
| **TrollStore（仅限兼容系统版本）** | 不需要 | 永久免续签，可直接使用 `full` 版。 |
| **自备个人签名证书 / 企业签** | 不需要 | 需自行持有合法签名证书，建议优先使用自己名下的 Apple 开发者账号（1 年有效）。 |
| **TestFlight** | 仅需作者本人有付费开发者账号（$99/年） | 最省事、免续签；本开源项目作者目前不提供公共 TestFlight，如你有付费账号可自行上传给自己和朋友内测。 |

---

## 三、安装后必做配置

1. 打开 App → 进入「设置」页：
   - 填写你的自托管服务端地址（局域网 IP 或 Tailscale HTTPS/HTTP 地址，**服务端可在 Windows / Linux / NAS / Mac / 云主机上运行**）。
   - 填写 `server/config.json` 里的 `bearer_token`。
2. 授予需要的权限：
   - 位置（建议“始终”以支持后台围栏）；
   - 通知；
   - 如安装的是 `full` 版且想同步步数/睡眠/经期，请同时在 App 内触发一次健康授权，或到 iPhone「设置 → 健康 → 数据访问与设备」里开启读取权限。
3. 桌面小组件依赖主 App 与 Widget 共享相同的 `App Group ID`，如果你在重签工具里改了 Bundle ID 或 App Group ID，务必保持 `DreamLanding` 与 `DreamLandingWidgetExtension` 两端一致。

---

## 四、常见问题

- **Q：直接用仓库打出来的包，里面会有原作者的照片或名字吗？**  
  A：不会。`DreamLanding-OSS` 中的头像/Q版素材已全部替换为中性占位图，所有文案已集中在 `AppBranding.swift` 并改为通用占位文案（“伴侣 / TA”）。
- **Q：没有 Mac 能运行 Python 服务端吗？**  
  A：可以。`server/` 是纯 Python 3 标准库 + SQLite，零第三方依赖，可部署在 Windows、Linux、群晖/威联通 NAS 或云主机上。只有“自动监听 macOS 信息数据库 `chat.db`”这项功能仅限 macOS，其他平台可改用 iOS 快捷指令转发快递短信到 `/api/parcels/ingest_sms`。
- **Q：Sideloadly 提示 `HealthKit` 或 `entitlements` 错误怎么办？**  
  A：改用 Artifacts 里的 `DreamLanding-lite-unsigned-ipa` 即可。
