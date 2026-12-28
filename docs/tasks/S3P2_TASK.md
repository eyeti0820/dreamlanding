# S3P2 任务书:定位 WiFi-SSID 加固(DreamLanding iOS App)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-28。
> 仓库:/Users/potato/土小豆/系统代码/DreamLanding(git=main,S3P1 之后)

## 1. 背景与病灶(已侦察定案)
主人手机明明在家,App 频繁误报"外出中"。根因已查实:
- 判定链 = `resolvePlaceSemantic()`(**SignalCollector.swift ~408-426 行**):取 GPS 最新单点 → 是否落在任一围栏圆内 → 不在 = "外出中"
- iPhone 室内/城市峡谷 GPS 单点漂移可达数百米,围栏半径 500 米照样被甩出圆外
- **全项目(App+服务端)没有任何 WiFi SSID 级判定**(78 行 `startNetworkMonitor` 只是 NWPathMonitor 网络类型 wifi/cellular,读不出是谁家的网)

## 2. 方案(主人已拍板:SSID 加固,判定优先级 SSID > GPS 围栏)
### 2.1 SSID 读取
- 用 `CNCopyCurrentNetworkInfo`(SystemConfiguration/CoreWLAN 均可)读当前 WiFi SSID
- 前置条件:定位权限(App 已有 Always 授权,继续依赖现有权限,**勿新增权限申请流程**)
- **降级铁律**:任何情况读不到 SSID(系统限制/无 WiFi 连接/返回 nil)→ 完全回退现有 GPS 围栏判定,行为不劣于现状;读不到绝不报错、不弹窗、不阻塞上报
- 读取时机:①每次 `buildAndSendReport` 判定前 ②`startNetworkMonitor` 的 pathUpdateHandler 网络类型变化时(顺带刷新,78 行钩子)

### 2.2 判定插入点(`resolvePlaceSemantic`)
```
SSID ∈ 已登记"家WiFi"集合 → 直接返回 (家语义, 取 isHome 围栏的名字;无家围栏则"家")
SSID ∈ 已登记"公司WiFi"集合 → 返回公司围栏语义(无公司围栏则"公司")
其他(读不到/未登记/蜂窝) → 走现有 GPS 围栏判定(原逻辑不动)
```
- 上报 payload 结构**不变**(不加字段,服务端零改动);App 端判定结果即生效

### 2.3 设置 UI(SettingsView)
- 新增"家庭 WiFi / 公司 WiFi"管理区:
  - 显示**当前连接的 WiFi 名**(实时读)+ 两个按钮:"登记为家 WiFi" / "登记为公司 WiFi"(一键登记,免打字)
  - 已登记列表:每条显示 SSID + 标签(家/公司),可左滑/点按删除
  - 底部手动输入兜底:TextField 输入 SSID + 选标签添加(防 CNCopy 读不到时还能手动配)
- 存储:沿用 `DreamConfigStore`(UserDefaults 持久化,看现有 fences 的存法照搬风格);需要新模型结构就放 DreamModels.swift(手动注册 pbxproj 若新增文件)

## 3. 纪律红线(沿用前例)
- xcodebuild 编译:`-derivedDataPath /tmp/dl_dd_s3p2 ... build`,新改动 0 error 0 warning
- 模拟器无真实 WiFi 环境,SSID 读取**无法模拟器验证**——审计仅做静态审查+编译验证,运行时行为留主人真机验收(任务书明确,勿声称"已验证读取成功")
- 降级路径是审计重点:穷举 SSID 读取失败的所有分支,证明每条都回落 GPS 且不崩溃不卡死
- 勿 git commit(上游统一)
- 完成后:独立子 agent 审计 → 执行摘要+遗留 append progress.md → task_plan.md 记 S3P2 → 任务书归档 docs/tasks/
