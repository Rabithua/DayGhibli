# 0.7.0 验证记录

验证日期：2026-12-07。环境：Apple Silicon，macOS 27.2。

## 本版变更

新增「保存壁纸到桌面」：菜单把 macOS 当前正在显示的壁纸文件按官网原文件名复制到 `~/Desktop`，并在访达中选中。

- 复制来源是显示器实际使用的文件，不是缓存目录：缓存每块屏只保留当前和上一张，换图即清理。
- 多屏各存一份，同图去重；重复保存覆盖同名文件，不会叠加副本。
- 先写临时文件再替换，复制失败不会留下截断文件或删掉已有导出。
- 当前桌面不是图库图片（例如用户自己的照片）时菜单项不可用；文件缺失时报错并提示重新换图。

## 构建与签名

- `swift test` 全绿（39 项，新增 `SaveToDesktopTests` 4 项：单屏复制与重复保存、无壁纸报错、多屏各存一份、源文件缺失不写盘）。
- Developer ID 签名（Team SSK4KVR5FN），hardened runtime + secure timestamp；`codesign --verify --deep --strict` 通过。
- 公证：asc notarization submit，状态 Accepted（提交 `ae4b5649-fc27-46cd-9586-fbf63f7f5b06`）；`stapler staple` 后 `stapler validate` 与 `spctl -a -vv` 均通过（source=Notarized Developer ID）。
- 发布包 `DayGhibli-0.7.0-arm64.zip` 共 2,504,652 字节，SHA-256 `407c9fc73cabf97a3967662754a5e82fe873fccd52923a75b2ec954423fae61c`。

## 远端核验

- Release 下载 URL 公开可访问（302 → 200）；回下载包与本地 SHA-256 一致。
- `sign_update --account me.dayghibli.mac --verify` 校验 enclosure 签名与 feed 签名均通过（退出码 0）。
- `appcast.xml` 本地文件、推送后 blob、raw feed 三者 SHA-256 一致（`0c8a3516e2b0416be91584682fb19cfbce748c5cec66a4bffd691b30421a69da`）；推送后先用 curl 取一次 raw feed，规避上轮记录的 CDN 缓存问题。
- generate_appcast 本轮移除 0.6.0 条目并把其归档移入 `old_updates`，feed 现含 0.7.0 / 0.6.2 / 0.6.1，与上一轮的三条目窗口一致。

## 更新实测（0.6.2 → 0.7.0）

- 用备份的 0.6.2 正式包复制到隔离目录，将 `SULastCheckTime` 提前后启动：06:57:04 完成检查、下载与暂存（`Installation/…/…-0.7.0-arm64.zip`，build 14）。
- 当次运行内未换装，退出应用后即完成替换，与 0.6.2 记录中的退出/重启续装行为一致。
- 换装后核验：0.7.0 / build 14，Developer ID 签名与公证票据保留（`stapler validate`、`spctl` 通过）；`state.json` 15 键完好；登录项仍为 `enabled, allowed, notified`；二进制含新菜单文案。
- 菜单点击流程本次未做自动化（辅助功能未授权），功能行为由上面的自动测试覆盖，界面路径由本机人工确认。
