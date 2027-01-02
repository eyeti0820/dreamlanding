# S24 任务书 — 见面模式点空白收键盘

## 背景
S23 已为群聊/私聊隔屏模式实现"点键盘上方空白处收键盘"。主人实测发现见面模式(MeetRoomView)仍缺失:软键盘弹出后点消息区空白不收起。

## 需求
MeetRoomView 的 messageArea 补齐与 S23 同款手势:`.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`,挂在消息区 ZStack 收口(含 stateOverlay 覆盖层),点空白即失焦收键盘。

## 红线
- 源码改动面=仅 ios/DreamLanding/Views/MeetView.swift;server/、其他 Views、工程配置零 diff。
- server 8795 常驻服务不动;实弹不发送真实消息。
- 不引入调试残留(print/#if DEBUG/seed)。

## 验收
1. xcodebuild 模拟器构建 0 error,warning 无新增。
2. 实弹:进见面房→点输入框软键盘弹出→点屏内消息区空白→键盘收起;输入框再点可重新弹出;子视图按钮(返回/菜单/气泡长按等)不受手势干扰。
3. DSH 子 agent 独立审计回归项,VERDICT: PASS 级。
4. 主人人工验收。
