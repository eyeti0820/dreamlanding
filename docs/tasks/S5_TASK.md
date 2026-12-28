# S5 任务书:同步+通知集成(DreamLanding iOS App)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-28。
> 仓库:/Users/potato/土小豆/系统代码/DreamLanding(git=main @ eade1f8,S4.5 刚 commit)
> 前置:S1-S4.5 已就位(缓存先显后刷/已读 UserDefaults/UNUserNotificationCenter+deep_link 现有体系/HomeFeedMonitor 现有结构,复用勿重造)

## 0. 一句话
App 打开秒同步、前台分级快轮询、HomeFeedMonitor 未读→本地通知(锁屏可见)、通知点击 App 内直达对应页(不再开 Safari)。后端零改动,**本片不做 APNs 远程推送**(本地通知路线)。

## 1. 需求(来自 task_plan §S5,主人已拍板)
1. **秒同步**:scenePhase 变 active(冷启/回前台)→立即拉各模块增量(chat digest/朋友圈/小说/天气等,按现有 service 能力),不等轮询周期
2. **前台分级快轮询**(参照网页 setInterval 2.5s/15s 分级):
   - 聊天/见面房间页=快档(2.5s 级,对齐现有 poll 逻辑,已有就复用)
   - 列表/其他前台页=慢档(15s 级)
   - 后台=停轮询(省电)
3. **HomeFeedMonitor 扩展**:GET /api/chars digest 的 last_seq 对比本地已读(UserDefaults 既有 key)→有未读→发**本地通知**(锁屏可见;复用现有 UNUserNotificationCenter+deep_link 体系;通知文案=角色名+未读条数,勿泄露消息正文)
4. **deep_link 点击→App 内路由**:现有 deep_link 体系改造——落点从开 Safari 改为 SwiftUI 内部导航(对应聊天页/朋友圈页);App 冷启与热启两条路径都要通
5. **统一编排**:与现有 300s posts/stories 后台轮询合并进同一调度器,避免多套定时器打架/重复请求

## 2. 边界与诚实声明(审计必查)
- **本地通知的能力边界要写清楚**:App 被彻底杀死/长时后台挂起后,本地通知无法主动发(那是 APNs 的活,主人已另行拍板本片不做)。HomeFeedMonitor 有效窗口=前台+刚切后台的短暂期。在 progress.md 诚实声明,不装
- 通知权限请求时机:**首次发通知前请求**,别 App 冷启就弹(打扰)
- 通知去重:同一未读不重复轰炸(已有通知未点+未读数未变→更新同一条而非新发,iOS 用 thread/identifier)
- 轮询在蜂窝网络下的克制(可选加分:Reachability 分级,有则锦上添花无则不做)
- **可选评估项(勿强做)**:BGTaskScheduler 后台刷新申请——若做,Info.plist+注册齐全+失败静默降级,系统不给唤醒就当没有

## 3. 红线(违者即废)
- 服务端**零改动**(家园 chatapp 与 IoT server 都不动;任何"补个端点"的念头→停下报主人)
- **本片不做 APNs**(p8/token/远推全部不碰)
- 禁一切 POST 实弹(纯只读 GET+本地通知)
- 勿 git commit;新文件手动注册 pbxproj
- 编译 `-derivedDataPath /tmp/dl_dd_s5`:新改动 0 error 0 warning

## 4. 交付
- 独立子 agent 审计(重点:秒同步竞态/轮询生命周期与页面切换/通知去重与权限时序/deep_link 冷热两路/统一调度器无重复请求/后台停轮询真的停了)
- progress.md append + task_plan.md 记 S5 + 任务书归档 docs/tasks/S5_TASK.md
