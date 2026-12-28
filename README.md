# HP Designjet T790 44in 在 macOS 上的配置指南与一键脚本

> 面向 HP Designjet T790 / T1300 等已停产的老款大幅面机型（PCL3GUI 光栅，非 PostScript 版）。
> 解决三个高频问题：**HP Smart 搜不到打印机**、**Adobe 软件打印被裁切**、**缺少合并打印与速度档控制**。
> 本仓库不含任何个人身份信息、内网 IP、MAC 地址或设备序列号；打印机地址由使用者运行时输入。

---

## 一、典型现象

| 现象 | 表现 |
|---|---|
| HP Smart 搜不到 | HP Smart 里怎么都发现不了 T790，但 Windows 电脑能正常添加并打印 |
| Adobe 打印被裁 | Illustrator / Acrobat 打印对话框显示的纸张远小于文档尺寸，出图被截断 |
| 功能缺失 | 系统通用 PCL 驱动没有介质/质量/色彩选项，也没有批量合并打印工具 |

---

## 二、为什么会出现这些问题

### 1. HP Smart 搜不到：不是网络不通，是发现协议代差 + 机型已 EOSL

HP Designjet T790 是 2011 年的机型，HP 已于 **2023-04-30 结束全部服务与支持（EOSL）**。它的网络服务能力停留在老一代：

| 项目 | T790 实际状态 | HP Smart 需要的 |
|---|---|---|
| IPP / IPPS（631） | **不开放** | 依赖 IPP/IPPS 做设备发现与能力查询 |
| 现代服务端口（9200 / 9210） | **不开放** | 用于状态、耗材、任务回传 |
| Bonjour 服务 | 仅 `_printer._tcp`、`_pdl-datastream._tcp`、`_http`、`_ftp`、`_telnet` | 通常需 `_ipp._tcp` / `_ipps._tcp` |
| EWS 管理页 | 老固件 | 现代 HTTP API |

HP Smart（`com.hp.SmartMac`）面向支持 IPP/IPPS 的新机型，通过 HTTP API 读取设备能力、耗材与状态。T790 广播了 9100 打印服务，但**无法回报 App 所需的能力信息**，因此不会出现在 HP Smart 的设备列表里。

安装驱动也不会改变这一点 —— **设备发现机制与打印驱动是两套独立的东西**。

### 2. 为什么 Windows 能连

Windows 上装的是 HP Designjet 通用驱动（UPD）或标准 TCP/IP 端口，直接用 **9100（HP JetDirect Raw）** 或 LPR（515）发送 PCL3GUI / HP-GL/2 原始打印数据，根本不经过 HP Smart 的发现流程。macOS 系统打印队列同理，只要队列指向 `socket://<打印机IP>:9100`，打印就正常。

### 3. 为什么 Illustrator / Acrobat 会被裁切

这一类和打印机无关，根因在 **macOS 本机的自定义纸张设置**：

- macOS 的 `com.apple.print.custompapers` 里可能残留一个旧条目（例如一个「未命名」纸张，尺寸 500 × 390 mm）。Adobe 软件读取当前介质时会把它当成纸张，文档大于它就发生裁切。
- 另一个常见坑是**自定义纸张方向与卷筒宽度冲突**：例如把 44 英寸（1117.6 mm）放在宽度方向，而打印机里实际装的是 36 英寸（914.4 mm）卷筒，必然超幅。
- 驱动 PPD 里的原生 `AnsiE` 是 **34 × 44 英寸纵向 = 863.6 mm 宽 × 1117.6 mm 长**。914.4 mm 卷筒扣除左右各 5 mm 边距后可打印宽约 904.4 mm，因此原生 `AnsiE` 纵向恰好可以完整放下，不裁切。

**处理原则**：清掉残留的自定义纸张，让 Adobe 软件回到 PPD 原生纸张；或只建立宽度小于「卷筒宽 − 10 mm」的自定义尺寸。

### 4. 双网络 / VPN 的干扰

如果电脑同时连着有线和 Wi-Fi，且两个路由器使用了相互重叠的私有网段，Bonjour 广播与默认网关的选择容易出错；VPN 虚拟网卡还可能接管默认路由。**把打印队列固定为 IP:9100**，可以彻底绕开自动发现的不确定性。

---

## 三、官方下载链接

本仓库不附带安装包（体积大，且官网直链更可靠）。一键脚本会自动从以下 HP 官方地址下载并校验 SHA-256。

| 组件 | 版本 | 官方直链 | SHA-256 |
|---|---|---|---|
| HP DesignJet Mac Raster Driver（PCL3 光栅，对应 PCL3GUI） | v59 / PPD 58.0 | https://ftp.hp.com/pub/softlib/software13/printers/mac26raster/Universal-Raster26_1.dmg | `37f69d3fa29d99903f959a4bbfedd2089d7bcb7eb8b7cba448968ff37b4a23db` |
| HP Click for Mac（多文件合并、自动排版、速度档） | 4.14.20 | https://ftp.hp.com/pub/softlib/software13/printers/hpdesignjetclick/HPClick-4.14.20.dmg | `1ccb62a037876228cffd15f9c30534283739a311629753110045f1e8657cde91` |

相关官方页面：

- HP Click 产品页：https://hpclick.com/
- HP Click 支持机型列表（含 T790）：https://hpclick.com/supported-printers/
- HP 驱动下载中心：https://support.hp.com/us-en/drivers

> T790 的 HP Smart 不兼容问题同样可用上述官方驱动 + HP Click / HP Utility 覆盖，不必在 HP Smart 上继续尝试。

---

## 四、一键配置（推荐）

1. 确保 Mac 与打印机在**同一个网络**（建议有线直连同一交换机/路由器），并能 `ping` 通打印机 IP、9100 端口可达。
2. 下载本仓库，双击 `setup.command`（若提示无法打开，右键 → 打开）。
3. 按提示输入打印机 IP 地址。
4. 输入两次 macOS 开机密码（分别用于安装驱动、配置打印队列）。

脚本依次完成：

1. 从 HP 官网下载两个安装包并校验 SHA-256（若当前目录已有校验通过的同名文件则直接复用）
2. 安装 HP DesignJet Mac Raster Driver v59
3. 建立/更新打印队列 `HP_Designjet_T790_44in`：端口 `socket://<IP>:9100`、官方 PPD、默认纸张 `AnsiE`、设为系统默认打印机
4. 备份并清理本机冲突的自定义纸张（备份留在 `/tmp`）
5. 安装 HP Click 4.14.20，并按输入的 IP 生成设备配置
6. 启动 HP Click

若 macOS 弹出「允许查找本地网络中的设备」或防火墙提示，请点「允许」。若 HP Click 未自动发现打印机，点「手动添加」输入同一 IP 即可（老机型自动搜索发现不了属正常现象）。

**脚本只修改本机设置，不改动打印机面板，不影响共享同一台打印机的其他人。**

---

## 五、手动配置步骤

1. 从上面的官方直链下载并安装 `Universal-Raster26_1.dmg` 中的 `Universal_Raster.pkg`。
2. 「系统设置 → 打印机与扫描仪 → 添加打印机、扫描仪或传真机」，按住「IP」按钮或点「添加」切到 IP 页：
   - 协议：**HP Jet Direct - Socket**
   - 地址：打印机 IP
   - 端口：**9100**
   - 使用：选择 **HP Designjet Driver - PCL3 raster**（或 `HP Designjet Driver PCL3.ppd.gz`）
3. 在打印机选项里把默认纸张设为 `AnsiE`（纵向 34 × 44 in，863.6 × 1117.6 mm），缩放保持 100%。
4. 若 Adobe 软件仍显示异常尺寸，删除 `~/Library/Preferences/com.apple.print.custompapers.plist` 后完全退出 Adobe 软件重开。
5. 下载 `HPClick-4.14.20.dmg`，把 `HP Click.app` 拖入「应用程序」，首次运行时手动添加打印机 IP。

---

## 六、日常使用

### Adobe（PS / AI / ID / Acrobat）

- **Quality（速度档）**：`Fast`（最快）/ `Normal` / `Best`（最精细最慢）；开启 `EconoMode` 更省墨更快。
- **Paper Type（介质）**：选与机器里实际装纸一致的一项（如 `HP Coated Paper`、`HP Universal Bond Paper`），不要留 `Any` —— 它决定墨水限量、干燥时间和色彩表现。
- **Color Options**：`Color` / `Grayscale` / `Pure Black and White`；灰度可选全墨灰度或仅灰黑墨。
- 缩放保持 100%，不要勾「适应纸张」。

### HP Click（合并打印与批量排版）

- 把多个 PDF / 图片 / HP-GL/2 文件一次拖进「添加文件」区，合并为一个打印作业，按卷筒宽度自动排版预览。
- 右侧「质量」三个图标对应快速 / 正常 / 最佳（默认正常）。
- 「合并 (mm)」是并排拼版省纸功能，与「多文件合并为一个任务」不是同一件事；默认关闭，可设间距。

### HP Utility

随官方驱动安装，用于查看耗材/打印头状态、校准与维护。HP Smart 不适用于此机型。

---

## 七、印前色彩提醒

- 这份官方 PCL3 光栅驱动的 **Color Model 只有 RGB**（Source Profile 默认 `sRGB`），**不接受 CMYK 直接输出**。
- 避免双重色彩管理：在 Photoshop 中选「由 Photoshop 管理颜色」并指定目标配置文件后，驱动侧不再叠加色彩调整；若交给打印机管理，则把 PS 设为「由打印机管理颜色」。
- 用于**合同打样 / 对印刷色彩**时，前提仍是先向印刷厂索取**该厂印刷 ICC 与 TAC（总墨量）上限**，并据此做软打样、GCR 与油墨限量。T790 + PCL3 RGB 驱动不属于 ICC 打样链路，建议只作版面与色彩趋势参考，最终合同样以印刷厂出样为准。

---

## 八、隐私说明

- 本仓库的文档与脚本**不包含**任何个人姓名、账号、设备序列号、MAC 地址、主机名、内网 IP 或网关信息。
- 打印机 IP 由使用者运行 `setup.command` 时自行输入，并在本机生成对应配置。
- 如需修改 IP，重新运行脚本或编辑队列即可。

---

## 九、适用与免责

适用于 HP Designjet T790 / T1300 等使用 PCL3GUI 光栅的老款 Designjet 机型与 macOS 26（及相近版本）。HP 已终止 T790 的官方服务与支持，本文基于公开官方安装包与实测配置整理，不替代 HP 官方支持。
