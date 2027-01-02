# S23 任务书:聊天键盘点按收起(私聊+群聊,微信式交互)

- 派单: 总控GA(梅菲斯特); 执行: DSH headless 全新session; 日期: 2027-01-02
- 基线: commit `ef42251`(S22.2); 工作区当前 clean
- 用户痛点: 私聊/群聊输入文字后键盘缩不回去,点屏幕任何空白处无反应,只能退出聊天页重进。微信行为=点键盘上方任意空白处键盘即收起。

## 0. 红线
1. 只改 `ios/DreamLanding/Views/ChatView.swift` 与 `ios/DreamLanding/Views/GroupChatView.swift`(确需第三文件先 stdout 说明理由并最小化)
2. 不改服务端/pbxproj/缓存/发送逻辑; 不 git commit; 不移除既有 `.scrollDismissesKeyboard(.interactively)`
3. 不得破坏既有交互: 气泡长按 contextMenu 删除、图片点按 lightbox、语音点按播放、错误重试 pill、@芯片插入、滚动/回底、发送按钮
4. 临时构建物/截图全落 `_dsh_work/`,完工清理中间物只留报告引用所需

## 1. 根因(侦察已核)
- ChatView.swift: `ChatRoomView` @1200; `@FocusState inputFocused` @1217; messageArea @1346(GeometryReader>ScrollViewReader>ZStack{ScrollView{LazyVStack}+stateOverlay+同步胶囊}); TextField(axis:.vertical) @1748 `.focused($inputFocused)` @1753; **无 keyboard toolbar、无点按收键盘手势**
- GroupChatView.swift: `inputFocused` @1019; keyboard toolbar「完成」@1096-1103(置 inputFocused=false); messageArea ZStack @1211 起, ScrollView `.scrollDismissesKeyboard(.interactively)` @1267; 输入桥 `GroupMentionTextView`(UITextViewRepresentable) isFocused 绑定 @1634, updateUIView @2629 已实现 isFocused=false→resignFirstResponder @2642-2644
- 两边 `.scrollDismissesKeyboard(.interactively)` 只响应拖拽,不响应点按 → 点空白无反应属预期缺失,非系统bug

## 2. 工作包(顺序执行)
- **W1 私聊点按收起**: ChatView messageArea 挂点按手势收键盘(建议 ScrollView 外层 ZStack 上 `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`,确保 stateOverlay 空态区域点按也生效;若实测 simultaneous 与子手势冲突可换方案,但必须满足: 点消息区任意处(含空白/气泡)键盘收起,且红线3全部交互不回归)。手势只收键盘,不做其他副作用
- **W2 私聊键盘工具条**: 仿群聊 @1096-1103 给 ChatRoomView 加 `ToolbarItemGroup(placement:.keyboard){ Spacer(); Button("完成"){ inputFocused=false } }`,样式对齐私聊 ChatPalette(如 accentGreen)
- **W3 群聊点按收起**: GroupChatView messageArea 同款手势置 inputFocused=false(经 updateUIView 桥 resign);保留既有「完成」工具条
- **W4 构建+回归自查**: xcodebuild 0 error、改动文件 0 新 warning(基线9条既有诊断19行);逐项自查红线3;确认手势不影响滚动惯性/回底逻辑(onChange scroll metrics 链路不动)
- **W5 模拟器实弹验收**: iPhone 18 Pro(iOS 27.3, UDID 0403C1A2-2C3E-47DA-ACD9-294A98E88C3C);服务端 127.0.0.1:8795 已在跑勿动。构建命令沿用 S22 workaround:
  `xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath _dsh_work/dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build`
  simctl boot/install/launch 后: 私聊输入文字→点消息区空白→键盘收起;群聊同验;再验点气泡/长按删除菜单/图片lightbox不受影响(只读验收,勿发新消息勿删真实消息)。截图留 `_dsh_work/s23_shots/`(键盘弹起/收起前后对比,私聊群聊各一组)
- **W6 回写**: `docs/tasks/S23_DONE.md`(改动清单+行号/构建结果/验收记录/红线自检)+findings/progress/task_plan 三件套;清理中间构建日志噪音(留最终 build log 与截图)

## 3. 交付物
- 改: ChatView.swift / GroupChatView.swift(预计合计 +40 行以内)
- 新: docs/tasks/S23_DONE.md
- 完成后 stdout 末尾打印 `S23_EXEC_DONE` 标记
