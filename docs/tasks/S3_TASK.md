# S3 任务书:聊天+会话列表+红角标(DreamLanding iOS App)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-27 深夜。
> 仓库:/Users/potato/土小豆/系统代码/DreamLanding(git=main @ 513df32)

## 0. 背景(先读)
- 仓库根三件套 task_plan.md / findings.md / progress.md:**必读 findings.md + task_plan.md**(S1朋友圈/S2故事已上线,本片=把 GaiaNavigation.swift 的 chat 占位页换成真·聊天)
- UI 目标=仿微信 IM:会话列表(五角色)→聊天室(气泡流+输入框+轮询+typing+角色消息多泡切分)
- **后端零改动!** 只读参考:后端 `/Users/potato/土小豆/系统代码/GA家园系统/Chat/chatapp.py`(FastAPI @8789,常驻服务 PID 17883 **严禁重启/kill**)、前端参考 `Chat/web/index.html`(切泡 JS)、文档 `Chat/findings_Chat.md` + `handoff_Chat.md`(API 细节宝库,强烈建议读)

## 1. 后端 API 事实(已侦察核实,疑点用探针再验)
- 基址:与 MomentsService 同主机 `https://macbook-pro.tailbcb960.ts.net`,chat 挂 **/chat/ 路径**(chatapp 自剥 /chat 前缀,chatapp.py L89)。**动手前先探针 `GET /chat/api/health` 确认通**;鉴权疑似无 token(与家园 7842 不同),探针确认,勿乱加 header
- 五角色 char_id:`xiazhou/shenxinghui/qiyu/qinche/lishen`
- `GET /chat/api/chars` → `{chars:[{char_id,name,avatar,last_seq,last_kind,preview,last_ts,typing}]}`(preview 40字,图片/语音已占位)——**会话列表+红角标数据源**
- `GET /chat/api/history?char_id=&before_seq=&limit=&mode=chat` → `{msgs:[...]}`,游标分页(before_seq=0 取最新 limit≤100 条,seq 升序);**mode=chat 必传**(过滤 meet 行/横幅,否则聊天史被见面内容污染)
- `GET /chat/api/poll?char_id=&since=<maxSeq>&full=0` → `{msgs:[],typing:bool,err_seqs:[{seq,error}]}` 增量轮询,进入聊天室 2.5s 一轮,列表页 15s 一轮
- `POST /chat/api/msg` body `{char_id,text,image_seqs?}` → worker 异步生成,回复靠 poll 收;text=`/new` 特殊指令=重置短期记忆(返回 is_new,后端插系统提示行)
- 消息 _msg_dict:`{seq,char_id,role(user|assistant|system),kind(text|image_in|image_out|voice|system),content,media_path,meta,ts}`
- `POST /chat/api/retry` 失败重试(参数自查 chatapp.py L2526)

## 2. 功能清单(全原生 SwiftUI)
1. **ChatService.swift**:上述端点封装,基址/错误处理对齐 MomentsService 风格
2. **会话列表页**(GaiaNavigation chat 占位替换):五角色行=头像+名字+preview+相对时间+**红角标**( UserDefaults `dl_chat_read_seq_<char_id>` 对比 digest.last_seq;点进聊天室即清)
3. **聊天室页**:微信式气泡(用户右/角色左,角色带头像);历史加载(首次 50 条+上滑加载更早);输入框+发送(乐观 UI:本地立即显示用户消息);typing 气泡("正在输入…");err_seqs 渲染红色感叹号⚠️点击调 retry;`/new` 直接当文本发送
4. **角色消息切泡(仿微信体验精髓)**:按句末标点切多泡,<8字并入下段,≤6泡,300ms 逐泡弹出;**括号段原子化单泡+灰斜体**(意识/动作描写,勿按句号切);参照 web/index.js 现成实现移植 Swift
5. **voice 消息**:角色语音条渲染,点击播放(AVAudioPlayer,URL=基址+media_path,**先探针看真实 media_path 格式再定拼接规则**)
6. **image_out 消息**:角色图片缩略图+点击全屏查看
7. **avatar**:digest.avatar 同理探针定 URL 规则

## 3. 纪律(红线)
- **禁止一切 POST 实弹**(msg/retry/mode/upload):发消息会真触发 LLM 生成+落库+入记忆宫殿,污染主人聊天记录!发送链路只做编译+静态审计,真机由主人验收
- GET 探针随便做(chars/history/poll/mode/health 全只读)
- pbxproj 手动注册新文件(勿跑 gen_pbxproj.py,已落后)
- 勿 git commit(上游统一)

## 4. 完成流程
1. 编译自检:xcodebuild(同 S1/S2 命令,-derivedDataPath /tmp/dl_dd_s3 -disable-sandbox)
2. 只读探针验证(live API)
3. 派独立子 agent 审计(对照本清单,clean 复验)
4. 执行摘要+遗留 append 到 progress.md;task_plan.md S3 → done;任务书归档 docs/tasks/
