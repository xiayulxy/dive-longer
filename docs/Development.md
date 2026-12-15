# 开发与验证

主程序只有 Swift 和 macOS 系统框架。构建、测试脚本均在项目根目录调用。主程序由 macOS 登录用户运行，无需管理员权限。

## 输入如何到达 Skydive

1. `Sources/Keys.swift` 用 Carbon 注册两个独立快捷键。每个快捷键独立处理按下、重复与松开。系统录入器仅在编辑键位时接收本窗口的键盘事件。
2. `Sources/Gesture.swift` 在单调时钟上识别手势。长按阈值 380 ms，单击会等 290 ms 排除双击。分步模式处理只会发脉冲的映射设备。
3. `Sources/Controller.swift` 在主线程处理 Fn 按下和释放，辅助功能调用由串行队列执行。一次听写只允许发起它的入口结束。失去焦点、暂停、睡眠、超时、正常退出时释放 Fn。断连没有独立的蓝牙通知，依赖 60 秒保护。
4. `Sources/Skydive.swift` 读取原生的 Session 菜单和文字框。运行中和草稿预热可能显示相同的 Stop 菜单项，检查草稿和焦点后才能发送，收起时坚持只处理空闲空框。不调用 Stop、不清除用户文字、不自动重发。
5. `Sources/Settings.swift` 和 `Sources/main.swift` 负责菜单栏、配置和提示。GUI 设置保存在本机 UserDefaults。

## 验证命令

```sh
./Tools/test.sh
./Tools/build.sh
./Tools/integration.sh
exe="dist/Dive Longer.app/Contents/MacOS/DiveLonger"
"$exe" --check-bindings
"$exe" --doctor
```

- 第一条检查手势、输入保护并对 App 全量类型检查。构建脚本用本机架构编译，可通过环境变量 SIGNING_IDENTITY 指定已有签名身份。
- 普通集成测试注册两组临时组合键，在测试进程内部投递 Carbon 事件。不会触发全局键盘、听写或 Skydive。请在有图形登录会话的 Mac 上运行。
- `--check-bindings` 短暂注册两个默认快捷键并释放，不改偏好。若另一个实例正在运行可能报告冲突。
- `--doctor` 只读检查当前进程的辅助功能和原生菜单状态。通过终端执行与从 Finder 启动时，macOS 对权限的归属可能不同。
- `"$exe" --preview docs/settings.png -AppleLanguages '(en)'` 和 `"$exe" --preview docs/settings-zh.png -AppleLanguages '(zh-Hans)'` 分别离屏渲染英文和简体中文默认设置图，授权提示为固定示例。
- App 使用 macOS 的语言匹配机制。界面字符串用 `L("English copy")` 包装，两份 `Resources/*.lproj/Localizable.strings` 须保持相同键集。Skydive 的辅助功能标识不参与翻译。

### 可选的原生窗口测试

只在你能暂时让出输入焦点时运行 `./Tools/integration.sh --live`。先关闭实时语音，确保没有任务、未发送的文字或敏感内容，收起原生文字框，保持 Skydive 在后台。测试需要当前启动进程的辅助功能权限，期间不要切换页面。

它依次打开并收起文字框，验证两种输入路径，再填入固定的测试文本确认双击会保留草稿。它仅在仍是同一输入框、内容和焦点都匹配时清除测试文字。禁用 Fn 和提交。输入文字本身可能开始计量并导致短暂忙碌，测试最多等待约 70 秒恢复空闲，超时会保留窗口。此测试不在 CI 中运行。

### 发布前还要实测

- 从 Finder 启动签名后的 App，验证首次授权、重新启动和设置持久化。
- 键盘与真实按钮分别测试快捷键录入、冲突回退、重复按键、撤销录入、Fn 听写、修改转写、发送一次及第二轮输入。
- 用只发脉冲的设备验证分步模式。断连或睡眠时确认不会误提交、持续按住 Fn 或吞掉普通回车。
- 若原生 App 更新了标识，优先更新文字框定位和测试。无法确认目标时应拒绝执行。
- 公开日志前移除草稿、账号、屏幕内容和私人路径。不要上传本地签名材料、第三方 App 或个人设备配置。

## 打包

运行 `./Tools/package.sh` 会先执行离线检查，再构建本机架构的 App、源码压缩包及 SHA-256 清单，输出在 dist 目录。默认使用本地签名。源码包不包含 Git 历史、构建缓存或设备配置。GitHub Actions 工作流只编译和测试，无发布步骤。
