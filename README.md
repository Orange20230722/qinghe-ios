# 青禾账本 iOS 15.4+ · SwiftUI 毛玻璃版（源码工程）

这是与 Android「青禾账本 1.0.0」功能对应的 iOS 原生工程，为自用、离线、iOS 15.4+ / arm64 / TrollStore 安装设计。**本工程源码与构建工作流已在 GitHub macOS runner 实际编译、通过 XCTest 并生成过 IPA；真机首次安装时发现手头设备实际是 iOS 15.4，已做下面的兼容修复，修复版需重新云端构建确认。**

## 为什么需要 GitHub Actions

开发者只有 Windows，没有 macOS/Xcode。Apple 的 iOS 编译器、SwiftUI 绑定和 SDK 不能在 Windows 上生成 arm64 iOS App，因此本包附带 `.github/workflows/build-ios.yml`，在自己的 GitHub 仓库中由 **macOS 云主机**：

1. `brew install xcodegen`，用 `project.yml` 生成 `.xcodeproj`；
2. 在 iPhone 模拟器跑 XCTest；
3. `xcodebuild` 用 Release SDK 编译 arm64、deployment target iOS 15.4，关闭代码签名；
4. 生成 `output/Payload/QingheLedger.app` 并 zip 成 `QingheLedger-1.0.0-unsigned.ipa`；
5. 上传 Actions Artifact 供 Windows 浏览器下载。

App 运行时不联网：仅使用 Apple 系统框架 SwiftUI、UIKit、Vision、PhotosUI，Info.plist 没有网络权限或 ATS 配置。GitHub Actions 只是编译服务，不会运行在手机上，也不接收账目或票据。

## 给没有 GitHub 账号的你：操作步骤

1. 用浏览器打开 <https://github.com/signup>，用邮箱注册免费账号并完成邮箱验证。只需自己记得用户名/密码，不要把密码发给我。
2. 登录后点右上 `+` → **New repository**。
3. Repository name 例如 `qinghe-ios`；选择 **Public**（公开仓库可用 macOS runner；不要放真实账目或票据，这个仓库只有源码）；不必勾选 README/.gitignore；点 **Create repository**。
4. 在新仓库页面选择 **Add file → Upload files**。把 Windows 上传用 ZIP `QingheLedger-iOS16-Source.zip` **解压后的文件夹内容**拖进网页：应该直接看到 `project.yml`、`Sources`、`Tests`、`Resources`、`.github`、`README.md`。浏览器上传文件夹时请确保隐藏的 `.github` 目录也被包含；如果网页上传漏掉点开头的目录，推荐用 GitHub Desktop：安装 → Add local repository → 选择解压目录 → Publish repository。
   - 另一种可靠方式：解压后在该目录打开 PowerShell，使用 GitHub Desktop 的 “Add existing repository / create repository” 选择此目录并 Publish；或安装 Git 后按 GitHub 新仓库页面的 “push an existing repository” 命令推送。
5. 进入仓库顶部 **Actions** 标签，若提示启用 Actions 点启用；左侧选 **Build unsigned iOS IPA** → 右侧 **Run workflow** → Branch 选 `main` → 绿按钮 **Run workflow**。
6. 等任务变绿（通常首次几分钟，主要耗时安装 XcodeGen/模拟器测试/编译）。点进该次任务，页面底部 **Artifacts** 下载 **QingheLedger-1.0.0-unsigned-ipa**，解压得到 `QingheLedger-1.0.0-unsigned.ipa`。
7. 将 IPA 传到 iOS 16 手机（文件 app、AirDrop 替代如 iCloud/本地传输均可），用 TrollStore 打开安装。手机上不需要联网。

如果 Actions 或 Artifact 因账号/仓库权限不可用：把失败日志里的第一个 `error:` 发来；或使用任何可用的 macOS + Xcode 环境按下面构建。公开仓库请只公开源码，不要提交生成的 IPA 以外的私人数据。

## 在 macOS 上手动构建（备选）

```bash
brew install xcodegen
cd qinghe-ios
xcodegen generate
# 可选：模拟器测试
xcodebuild test -project QingheLedger.xcodeproj -scheme QingheLedger \
  -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO
# 无签名 arm64 Release
xcodebuild build -project QingheLedger.xcodeproj -scheme QingheLedger \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" ARCHS=arm64 ONLY_ACTIVE_ARCH=NO -derivedDataPath build-release
mkdir -p output/Payload
cp -R build-release/Build/Products/Release-iphoneos/QingheLedger.app output/Payload/
(cd output && zip -qry QingheLedger-1.0.0-unsigned.ipa Payload)
```

## 功能

- **拍照记账**：`UIImagePickerController(sourceType: .camera)` → 照片保存应用私有 Application Support/receipts → Vision OCR → 编辑确认。
- **相册识别**：`UIImagePickerController(sourceType: .photoLibrary)`，只读取用户选中的一张；不再导入 iOS16 才有的 `PhotosUI.PhotosPicker` / `CoreTransferable`。
- **手动记账**：金额、日期、11种分类、备注。
- **本地 OCR**：Apple `VNRecognizeTextRequest` `.accurate`，`zh-Hans` + `en-US`，`usesLanguageCorrection = true`。无需网络、API Key 或第三方模型；OCR 文字、排序与保存的图片方向先在设备端归一。
- **规则解析**：Swift 1:1 移植已验证的金额/日期/分类/商户规则：合计/实付优先、原价/优惠/找零降权；日期标签优先/跨年短日期；11类关键词透明分类；金额缺失就提示手动补全，结果永远先给确认页修改。
- **明细与筛选**：月/日支出摘要、按日期分组、按11种类型横向筛选、编辑/删除、空状态。
- **本周/本月统计**：周一至周日/自然月、前后周期、未来禁用；周期总支出/笔数/日均；周每日柱与月每日柱；分类金额、占比、笔数、进度条。
- **私有存储**：Codable 账目写 `Application Support/QingheLedger/ledger.json`；照片保存在相邻 receipts/，只引用相对文件名；整文件原子写入 + `.completeFileProtectionUntilFirstUserAuthentication`。无网络、账号、广告、统计SDK、云同步、第三方库。删除账目同时删自己的票据；取消未保存的识别照片同样删除。
- **iOS 27 毛玻璃风近似**：iOS 15.4 没有未来系统的 Liquid Glass API，本工程用 iOS15 可用的 `.ultraThinMaterial`、多层半透明染色、白色渐变高光描边、大圆角与柔和阴影做原创玻璃质感；全屏柔和青/香槟/紫光背景，浮动玻璃胶囊底部导航，不调用私有 API、不依赖越狱、没有复制 Apple 图标/资源。已移除 iOS16-only 的 PhotosPicker、Transferable、`.presentationDetents`、`.presentationDragIndicator`。

## 目录

```text
project.yml                   XcodeGen 配置（arm64 iPhone, deployment target 16.0）
.github/workflows/build-ios.yml  macOS 自动编译/测试/打包/上传 Artifact
Resources/Info.plist          显示名青禾账本、相机/相册用途说明、仅竖屏、无网络配置
Resources/Assets.xcassets     原创绿色小票+金币 AppIcon（9个尺寸）
Sources/Models.swift          账目/分类/统计数据类型
Sources/Money.swift           文本归一与 Int 分金额解析/格式化
Sources/CategoryClassifier.swift  11类本地关键词
Sources/ReceiptParser.swift   NSRegularExpression 金额/日期/商户抽取（Android规则的Swift移植）
Sources/LedgerStats.swift     周一为始的周/自然月/每日/分类聚合
Sources/LedgerStore.swift     JSON 持久化、OCR状态机、票据生命周期、账目CRUD
Sources/ReceiptOCR.swift      Vision 中文离线 OCR、方向归一
Sources/GlassTheme.swift      毛玻璃Modifier/背景/颜色/原创柱状图
Sources/HomeStatsViews.swift  首页、月摘要、快捷入口、明细、分类筛选、统计、分类占比
Sources/EntryEditorView.swift 拍照确认/手动/编辑、金额校验、日期图历、分类网格、删除确认、OCR原文
Sources/QingheLedgerApp.swift App入口、ContentView、玻璃Tab栏、识别中/失败界面、相机Picker
Tests/QingheLedgerTests.swift 15个 XCTest（金额/收据/周月统计）
```

## 真机崩溃修复记录（1.0.0 兼容修订）

第一次云构建（macos-15 arm64 pool）连续两次没拿到 runner；切换到 `macos-15-intel` 后 #2 成功，XCTest 与 Release 编译全部通过。TrollStore 安装后首次打开闪退。真机日志（iPhone OS **15.4 (19E241)**，不是原先以为的 iOS16）：

```text
Termination Reason: DYLD, Library missing
Library not loaded: /System/Library/Frameworks/CoreTransferable.framework/CoreTransferable
Reason: tried ... CoreTransferable.framework/CoreTransferable (no such file)
```

根因：`PhotosPickerItem.loadTransferable` 链接了 iOS16 才存在的 CoreTransferable；旧工程 deployment target 16.0。修订：最低版本改15.4（XcodeGen deployment target、IPHONEOS_DEPLOYMENT_TARGET、测试target）；移除 PhotosUI/CoreTransferable/PhotosPicker 与 onChange，改用 UIImagePickerController 相册选择；Info.plist 增加 NSPhotoLibraryUsageDescription；移除 iOS16 专用 sheet detents/dragIndicator。修复版首次重新编译需在 Actions 成功并重新安装验证，尚未获得修复版真机日志。

## 测试与诚实边界

- XCTest 共15个：Money格式/有效输入/非法输入3；餐饮/超市/支付截图/跨年短日期/折扣对抗/日期标签/空文本/11类与全角8；周跨年/周汇总排序/月汇总/周期换算等4（合计15）。测试和 App 目标在 XcodeGen scheme 中。
- **本工程在 Windows 上编写，当前环境没有 Swift/iOS SDK；实际 `xcodegen`、模拟器 XCTest、arm64 Release 编译、IPA打包由 GitHub Actions 的 macos-15-intel 完成并通过。** 15.4 兼容修订仍需新的云端构建验证；无法用 Windows 本地测试。
- GitHub 云端 runner 的模拟器/系统版本可能更新；若测试模拟器查询失败，App Release 编译通常仍可单独运行。不要修改 `CODE_SIGNING_ALLOWED=NO` 为自动签名（没有 Apple 开发者证书）。
- TrollStore 只负责安装未签名 App；它不改变 iOS 权限模型。相机和相册仍会弹出系统权限请求；标准隐私规则照常。TrollStore 的具体支持范围取决于机型的 iOS 小版本，安装前自行确认。
- 首次真机需验证：相机调用、Vision 识别准确度、分类解析、编辑/保存/删除、JSON 持久化、XCTest 是否全绿。OCR 对褪色热敏纸/手写/反光可能失败，失败页允许保留照片手动填写。
