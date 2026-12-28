# S6 任务书:总审计+验收清单(DreamLanding 收官片)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-28。
> 仓库:/Users/potato/土小豆/系统代码/DreamLanding(git=main @ 782e614,S5 刚 commit)
> 定位:**收官终审**。不写新功能(发现缝只允许极小补丁修复,大问题报主人停手),产出=主人晚上真机验收照单执行的清单。

## 0. 一句话
跨切片横切总审计(接缝矩阵)+红线终检+文档终稿+主人真机验收清单。

## 1. 横切审计(重点:切片间接缝,单切片审计看不到的)
按接缝矩阵逐项核:
- **S3P2 定位×S5 秒同步**:scenePhase active 立即触发时 SignalCollector 刷新与 SyncScheduler ticker 是否打架/重复请求
- **S4.5 缓存×S5 轮询**:先显后刷与 2.5s/15s 快慢档的合并竞态;进房瞬间缓存+轮询+秒同步三方写同一消息数组是否会闪跳/乱序
- **S4 bg 缓存×S4.5 CacheStore**:两套磁盘缓存路径不冲突、互不误删
- **MeetView×AppRouter**:deep_link 冷启直达见面室链路
- **S5 通知×S4.5 已读基线**:通知去重基线与已读 seq、缓存三者一致性;进房撤销通知后缓存小红点状态
- **通知权限时序**:NotificationGate 首次投递前请求,冷启不弹
- **数据一致性**:CacheStore 六类文件 trim 后与 fetchHistory 分页窗口的衔接(翻页翻到缓存边界时无空洞/重复)
- 逐条给出:实测证据(探针/静态链路)+结论

## 2. 红线终检(逐项硬验证)
- `git diff ef22a55..HEAD -- server/` 必须为空(服务端零改动的最终证据)
- 全仓 grep:无任何 POST 调用路径可达(含注释代码?只查可达代码)
- 无 APNs/p8/token 痕迹;无 *.bak_* 被 commit;pbxproj 注册完整性

## 3. 主人真机验收清单(核心交付,新建 docs/CHECKLIST.md)
按"晚上主人回家场景流"写,每项含:操作步骤+预期现象+失败时症状+失败处置:
- ⌘R 装机本身(**含 wifi-info entitlement 签名风险项:若报 provisioning/capability 错,处置=移除 wifi-info+登记改纯手动输入,立即报告**)
- 首页/朋友圈/书架秒显(S4.5);断网回看
- 定位:到家连 WiFi→"在家";Settings 一键登记家/公司 WiFi;读不到 SSID 时 GPS 围栏降级是否正常
- 聊天:收发+背景图+语音条;见面模式进出+气泡配色;见面切换过渡语
- 通知:权限弹窗时机(首次有未读投递时才弹)、锁屏通知只见角色名+数字、点击冷启/热启直达对应聊天室、进房撤销、后台停
- 通知点击 deep_link 各目标(朋友圈/故事/取件码/见面/设置)
- 小说话题:最近 3 章断网续读
- 已读小红点与通知基线一致

## 4. 交付
- 独立子 agent 交叉复核(审计的审计)
- progress.md append 终稿 + task_plan.md S6 done+全片总结 + 任务书归档 docs/tasks/S6_TASK.md
- 编译自检 /tmp/dl_dd_s6:0 error 0 新 warning
- 勿 git commit(梅菲斯特收尾)

## 5. 红线
只读+审计为主;极小缝补丁需在 progress.md 单列"缝修复"段;禁一切 POST 实弹;服务端零改动
