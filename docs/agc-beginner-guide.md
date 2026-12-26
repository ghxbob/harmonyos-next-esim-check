---
title: 从 0 到 1：HarmonyOS NEXT eSIM 检测应用开发、调试与发布新手指导手册
audience: 第一次接触 HarmonyOS NEXT / DevEco Studio / AppGallery Connect 的开发者
target_sdk: HarmonyOS SDK API 18+（compatibleSdkVersion 5.1.0(18)，targetSdkVersion 6.0.0(20)）
date: 2026-12-26
companion_doc: DEVELOPER_GUIDE.md
---

# 从 0 到 1：HarmonyOS NEXT eSIM 检测应用开发、调试与发布新手指导手册

> 本手册的最终目标：带你把一个 HarmonyOS NEXT 应用从**写代码（开发）→ 装到真机（调试）→ 签出发布包并分发（发布）**完整走一遍。样例工程就是本仓库的 eSIM Checker（包名示例 `com.ghx.eSimCheck`，零权限），核心功能是调用 `eSIM.isSupported(0) || eSIM.isSupported(1)` 判断本机是否支持 eSIM。
>
> 先记住全手册最重要的一句话：**Debug 版本下 `eSIM.isSupported()` 固定返回 `false`，Release 版本下才根据设备实际支持情况返回。** 这是华为官方文档原文。同一台支持 eSIM 的真机，Debug 版报「本机不支持 eSIM」，Release 版报「本机支持 eSIM」。所以本手册把「调试」和「发布验证」分成两个阶段：调试阶段验证流程通不通，发布阶段才验证结论真不真。
>
> 截图说明：每步都有截图占位与「📷 截图指引」。标注【待补图】的是需要你在自己账号界面截取补上的图（AGC 界面随版本变化，菜单名以你账号实际界面为准）；本手册不伪造截图。涉及邮箱、密码、完整证书序列号、他人设备 UDID 的截图必须打码。

## 0. 全景路线图

| 阶段 | 做什么 | 产物 | 用什么签名 |
|---|---|---|---|
| 开发 | 导入工程、看懂检测代码、改包名 | 能编译的工程 | 无（未签名包只能装模拟器） |
| 调试 | AGC 建应用、登记设备、申请调试证书与调试 Profile、装真机 | 真机能跑的 Debug 包（结论恒为「不支持」，属正常） | 调试证书 + 调试 Profile（绑设备白名单） |
| 发布验证 | 申请发布证书与指定设备发布 Profile、签 Release 包、装真机 | 真机返回真实结论的 Release 包 | 发布证书 + 指定设备发布 Profile（绑设备白名单） |
| 正式发布 | 发布 Profile 打包、AGC 提交版本、审核、上架/分发 | 应用市场可下载的版本 | 发布证书 + 发布 Profile（无设备白名单） |

四个容易混的概念，先分清：

- **密钥库 `.p12`**：你本地生成的私钥容器，配一个别名（keyAlias）和密码。私钥永远不离开你的电脑，不要提交到代码仓。
- **CSR `.csr`**：从 `.p12` 导出的证书申请文件，只含公钥，可以上传给 AGC。
- **证书 `.cer`**：AGC 用你的 CSR 签发的数字证书，证明「这把公钥是谁的」。分调试证书与发布证书两种。
- **Profile `.p7b`**：AGC 生成的授权文件，写明包名、绑定的证书、允许申请的权限、（调试/指定设备发布时）允许安装的设备 UDID 白名单。分调试、指定设备发布、发布三种。

铁律：**`.cer` 必须由 `.p12` 里那把私钥对应的 CSR 签发**，三者同源。证书和私钥不是同一把，签名阶段直接报 `11111002 Certificates Error`。本项目实测踩过这个坑：AGC 里早先签发的一张发布证书来自另一份 CSR，与本地 `.p12` 不匹配，用原 `.p12` 的 CSR 重新签发后才通过。

---

## 1. 开发：环境准备与导入工程

**本章目标**：工程能在本机编译出未签名包，看懂核心检测代码。

**前置条件**：一台能装 DevEco Studio 的电脑；华为开发者账号（实名认证后证书有效期更长）；一台 HarmonyOS NEXT 真机（调试阶段用）。

| 步骤 | 操作 | 界面位置 | 预期结果 | 截图编号 |
|---|---|---|---|---|
| 1-1 | 安装 DevEco Studio，首次启动按向导下载 HarmonyOS SDK（API 18 以上） | DevEco Studio 欢迎页 | SDK Manager 里能看到 API 18+ | 图 1-1【待补图】 |
| 1-2 | 克隆本仓库，用 DevEco Studio 打开工程根目录 | File → Open | 工程树出现 AppScope、entry 两个模块 | 图 1-2【待补图】 |
| 1-3 | 打开 `AppScope/app.json5`，确认 `bundleName`；如要改成你自己的包名，现在就改，并记住它 | 工程文件 | 包名与后面 AGC 建应用时填的一致 | 图 1-3【待补图】 |
| 1-4 | 打开 `entry/src/main/ets/esim/EsimChecker.ets`，通读检测逻辑 | 工程文件 | 看到核心一行 `eSIM.isSupported(0) \|\| eSIM.isSupported(1)` | 无需截图 |
| 1-5 | 命令行或 IDE 里编译一次 | 终端 / Build 菜单 | BUILD SUCCESSFUL，产出未签名 hap | 图 1-5【待补图】 |

![图 1-1 DevEco Studio SDK 管理界面](images/agc/01-01-deveco-sdk.png)
> 📷 **截图指引**【待补图】：位置（DevEco Studio 设置/SDK Manager）｜ 操作（展开 HarmonyOS SDK 列表）｜ 红框标注（API 18 及以上版本行）｜ 预期看到什么（已安装标记）｜ 需打码（本机用户名路径）

![图 1-2 用 DevEco Studio 打开工程](images/agc/01-02-open-project.png)
> 📷 **截图指引**【待补图】：位置（工程树）｜ 操作（展开到 entry/src/main/ets）｜ 红框标注（AppScope 与 entry）｜ 预期看到什么（无红色报错标记）｜ 需打码（无）

核心代码只有一行，务必这样写，不要拆成两行分别判定：

```typescript
import { eSIM } from '@kit.TelephonyKit';

// 规范写法：两个合法入参取逻辑或，短路求值；任一为 true 即本机支持 eSIM
const deviceSupportsEsim: boolean = eSIM.isSupported(0) || eSIM.isSupported(1);
```

- `slotId` 只允许 `0` 和 `1`，它只是接口入参；eSIM 独立于实体 SIM 卡槽，结论只输出整机一句「本机支持 eSIM / 本机不支持 eSIM」，不要写「卡槽1不支持、卡槽2不支持」。
- 接口同步返回 `boolean`，无需权限，`module.json5` 的 `requestPermissions` 留空。不要声明写卡用的受限权限 `ohos.permission.SET_TELEPHONY_ESIM_STATE_OPEN`，未审核声明会导致安装失败；`eSIM.getEid()` 是系统接口，三方应用调不了。
- 调用可能抛 `BusinessError`（`401` 参数无效、`3120001` 服务连接失败、`3120002` 系统内部错误），必须 `try/catch`，且「调用失败」不能当成「不支持」。

**踩坑提示**：包名一旦在 AGC 建好应用就不要乱改，改包名等于换一个应用，证书/Profile 全部要重配；`compatibleSdkVersion` 低于 `5.1.0(18)` 时 `eSIM.isSupported` 不可用。

**本章验收**：

- [ ] 工程能编译成功
- [ ] 能说清 `.p12`、`.csr`、`.cer`、`.p7b` 各是什么
- [ ] 包名已定，并与工程 `bundleName` 一致

---

## 2. 在 AGC 新建项目并创建 HarmonyOS 应用

**本章目标**：在 AppGallery Connect（AGC）里建好项目与应用，拿到 APP ID。

**前置条件**：华为开发者账号已登录；已定好包名（与工程 `bundleName` 逐字一致，含大小写）。

概念关系：**项目（Project）**是容器，**应用（App）**挂在项目下，一个项目可含多个应用。签名材料（证书、设备、Profile）在「证书、APP ID 和 Profile」一类入口里管理（不同版本界面位置可能不同，以你账号实际界面为准）。

| 步骤 | 操作 | 界面位置 | 预期结果 | 截图编号 |
|---|---|---|---|---|
| 2-1 | 登录华为开发者网站，进入 AppGallery Connect 控制台 | 开发者中心首页 | 右上角显示你的账号 | 图 2-1【待补图】 |
| 2-2 | 新建项目，填项目名称 | 我的项目 → 新建项目 | 项目出现在列表中 | 图 2-2【待补图】 |
| 2-3 | 在项目下添加 HarmonyOS 应用，填应用名、包名、类别、设备类型（手机） | 项目 → 添加应用 | 应用状态「准备提交」 | 图 2-3【待补图】 |
| 2-4 | 打开应用基础信息，记下 APP ID 与包名 | 应用 → 基础信息 | APP ID 为一串数字 | 图 2-4【待补图】 |

![图 2-3 在项目下添加 HarmonyOS 应用](images/agc/02-03-create-app.png)
> 📷 **截图指引**【待补图】：位置（添加应用表单）｜ 操作（填应用名、包名、类别）｜ 红框标注（包名输入框）｜ 预期看到什么（创建成功、状态准备提交）｜ 需打码（账号邮箱）

**踩坑提示**：不要误进「应用发布/上架」流程，现在只是建应用、配签名，不提交审核；包名与工程不一致时，后面 Profile 绑定的包名对不上，装机必失败。

**本章验收**：

- [ ] AGC 里能看到你的应用，包名与工程一致
- [ ] 记下了 APP ID

---

## 3. 添加调试设备：拿到 UDID 并加入 AGC

**本章目标**：把要装包的真机登记进 AGC 设备列表，后面建 Profile 时能勾选它。

**前置条件**：真机已开启开发者模式与 USB 调试，数据线连接电脑；`hdc` 工具可用（在 HarmonyOS SDK 的 toolchains 目录下，DevEco Studio 自带）。

| 步骤 | 操作 | 界面位置 | 预期结果 | 截图编号 |
|---|---|---|---|---|
| 3-1 | 终端执行 `hdc list targets` | 电脑终端 | 列出已连接设备 | 图 3-1【待补图】 |
| 3-2 | 执行 `hdc shell bm get --udid`，复制输出的 64 位 UDID | 电脑终端 | 得到一串十六进制 UDID | 图 3-2【待补图】 |
| 3-3 | 在 AGC 设备管理里新增设备：填设备名（如机型代号）、粘贴 UDID、选手机 | 证书、APP ID 和 Profile → 设备 | 设备出现在列表中 | 图 3-3【待补图】 |
| 3-4 | 其余要调试的手机重复 3-1 至 3-3 | 同上 | 每台设备一条记录 | 无需截图 |

![图 3-3 在 AGC 添加调试设备](images/agc/03-03-add-device.png)
> 📷 **截图指引**【待补图】：位置（设备列表/新增设备弹窗）｜ 操作（填设备名、粘贴 UDID）｜ 红框标注（UDID 输入框与确定按钮）｜ 预期看到什么（新设备出现在列表）｜ 需打码（完整 UDID 只露首尾、账号邮箱）

**踩坑提示**：UDID 粘贴时去掉首尾空格，不要把「型号+序列号+UDID」连写串整段粘进去，UDID 是末尾 64 位十六进制；装机报 `9568423 device is unauthorized`，就是这台设备的 UDID 不在当前 Profile 白名单里，要么没登记设备，要么建 Profile 时没勾它（见第 4 章）；`hdc list targets` 为空，先查开发者模式、USB 调试授权弹窗和数据线。

**本章验收**：

- [ ] 每台调试机都在 AGC 设备列表里
- [ ] UDID 与 `hdc shell bm get --udid` 输出逐字一致

---

## 4. 生成证书与 Profile：cer / p7b 从哪来、放哪、怎么配

**本章目标**：备齐调试签名与发布签名两套材料，并正确写进工程配置。

**前置条件**：第 2 章应用已建、第 3 章设备已登记；本机有 JDK 的 `keytool` 或 DevEco Studio。

### 4.1 先有密钥库与 CSR

方式 A（命令行，推荐新手理解原理）：

```bash
# 1) 生成密钥库 .p12（别名与密码自己定，务必记牢；已有 .p12 则跳过）
keytool -genkeypair -alias debugKey -keyalg EC -keystore mykey.p12 -storetype PKCS12

# 2) 从 .p12 导出 CSR（只含公钥，可上传 AGC）
keytool -certreq -keystore mykey.p12 -alias debugKey -file mykey.csr
```

方式 B：DevEco Studio 的签名配置向导（File → Project Structure → Signing Configs）里生成密钥与 CSR，或直接勾选自动签名让 IDE 代办调试签名。自动签名省事，但发布签名仍建议手动走一遍本章，原理一致。

### 4.2 在 AGC 申请证书（.cer）

| 步骤 | 操作 | 界面位置 | 预期结果 | 截图编号 |
|---|---|---|---|---|
| 4-1 | 新建证书，类型选「调试证书」，上传 CSR，填证书名 | 证书、APP ID 和 Profile → 证书 | 证书状态生效 | 图 4-1【待补图】 |
| 4-2 | 下载调试证书 `.cer` 到本机（如 `~/.ohos/config/`） | 证书列表 → 下载 | 本地得到 .cer 文件 | 图 4-2【待补图】 |
| 4-3 | 同法再新建一张「发布证书」，**上传同一份 CSR**，下载 `.cer` | 同上 | 第二张证书生效 | 图 4-3【待补图】 |

![图 4-1 在 AGC 新建证书并上传 CSR](images/agc/04-01-create-cert.png)
> 📷 **截图指引**【待补图】：位置（新建证书弹窗）｜ 操作（选证书类型、上传 CSR、填名称）｜ 红框标注（类型选择与 CSR 上传项）｜ 预期看到什么（提交后证书出现在列表、状态生效）｜ 需打码（账号邮箱、完整证书序列号）

调试证书与发布证书的区别：

| | 调试证书 | 发布证书 |
|---|---|---|
| 用途 | 真机调试 | 发布验证与正式上架 |
| 有效期 | 实名开发者约 1 年 | 实名开发者约 3 年 |
| 数量 | 按需申请 | 每账号最多 3 张 |
| 配的 Profile | 调试 Profile | 指定设备发布 / 发布 Profile |

### 4.3 在 AGC 创建 Profile（.p7b）

三种 Profile 一次分清：

| Profile 类型 | 绑证书 | 绑设备白名单 | 能否 hdc 直装 | 用途 |
|---|---|---|---|---|
| 调试 | 调试证书 | 必须勾设备 | 能（白名单内） | 日常调试；本项目结论恒为「不支持」 |
| 指定设备发布 | 发布证书 | 必须勾设备 | 能（白名单内） | **发布验证：拿到真实结论**；有效期较短（实测约半年） |
| 发布 | 发布证书 | 无 | 不能（应用市场分发） | 正式上架 |

| 步骤 | 操作 | 界面位置 | 预期结果 | 截图编号 |
|---|---|---|---|---|
| 4-4 | 新建 Profile：选你的应用、类型「调试」、选调试证书、勾选全部调试设备、不勾受限权限 | 证书、APP ID 和 Profile → Profile | 调试 Profile 生效 | 图 4-4【待补图】 |
| 4-5 | 下载调试 `.p7b` 到 `~/.ohos/config/` | Profile 列表 → 下载 | 本地得到 .p7b | 图 4-5【待补图】 |
| 4-6 | 同法新建「指定设备发布」Profile：选发布证书、勾全部设备，下载 `.p7b` | 同上 | 指定设备发布 Profile 生效 | 图 4-6【待补图】 |
| 4-7 | （正式发布时）新建「发布」Profile：选发布证书，下载 `.p7b` | 同上 | 发布 Profile 生效 | 图 4-7【待补图】 |
| 4-8 | 在应用基础信息里确认证书指纹已与应用关联（建 Profile 后通常自动关联） | 应用 → 基础信息 | 指纹列表含你的证书 | 图 4-8【待补图】 |

![图 4-6 创建指定设备发布 Profile 并勾选设备](images/agc/04-06-device-release-profile.png)
> 📷 **截图指引**【待补图】：位置（新建 Profile 表单）｜ 操作（类型选指定设备发布、证书选发布证书、勾选设备）｜ 红框标注（类型、证书、设备勾选区）｜ 预期看到什么（保存成功、状态生效、显示失效日期）｜ 需打码（完整 UDID、账号邮箱）

### 4.4 写进工程配置

下载的 `.cer`、`.p7b` 与 `.p12` 放同一目录（如 `~/.ohos/config/`），工程根目录 `build-profile.json5` 这样配（口令用占位符，真实密码只留在本机，不要提交代码仓）：

```json5
"products": [{ "name": "default", "signingConfig": "default", /* 其余字段不变 */ }],
"signingConfigs": [{
  "name": "default",
  "type": "HarmonyOS",
  "material": {
    "certpath":  "/Users/<you>/.ohos/config/<证书>.cer",
    "profile":   "/Users/<you>/.ohos/config/<Profile>.p7b",
    "storeFile": "/Users/<you>/.ohos/config/<keystore>.p12",
    "keyAlias":  "debugKey",
    "signAlg":   "SHA256withECDSA",
    "keyPassword":   "<你的密码>",
    "storePassword": "<你的密码>"
  }
}]
```

调试与发布切换，只换 `certpath` 与 `profile` 两行（前提是两张证书同源于同一把密钥，`storeFile/keyAlias/密码` 不变）。

**踩坑提示**：证书与 `.p12` 不同源是新手第一大坑，签名报 `11111002`；自检方法是比对公钥指纹——证书叶子公钥的 SHA-256 应与 `.p12` 私钥对应公钥一致，不一致就用 `.p12` 的 CSR 重新申请证书，不要换密钥硬凑；Profile 过期（尤其指定设备发布只有约半年）后装机/签名会失败，记下失效日期，过期重建 Profile 即可，证书不用重申请。

**本章验收**：

- [ ] 调试证书 + 调试 Profile、发布证书 + 指定设备发布 Profile 两套材料齐全
- [ ] 两张证书同源于同一份 CSR
- [ ] `build-profile.json5` 路径与本地文件一一对应

---

## 5. 调试：装 Debug 包到真机（结论恒为「不支持」，别慌）

**本章目标**：Debug 包装上真机并跑起来，理解此时结论不可信的原因。

**前置条件**：第 4 章调试材料齐全，配置已指向调试证书 + 调试 Profile；真机已连接。

| 步骤 | 操作 | 界面位置 | 预期结果 | 截图编号 |
|---|---|---|---|---|
| 5-1 | 构建 Debug 包 | 终端 | BUILD SUCCESSFUL | 图 5-1【待补图】 |
| 5-2 | 安装到真机 | 终端 | install 成功 | 图 5-2【待补图】 |
| 5-3 | 拉起应用，点「重新检测」 | 真机 | 显示「本机不支持 eSIM」 | 图 5-3（已有实拍，见下） |
| 5-4 | 看日志确认调用无异常 | 终端 | 日志有 check done 记录 | 图 5-4【待补图】 |

```bash
./hvigorw assembleHap --mode module -p product=default -p buildMode=debug
hdc install entry/build/default/outputs/default/entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.ghx.eSimCheck
hdc shell hilog -x | grep A00003
```

![图 5-3 Debug 版真机实拍：结论恒为「本机不支持 eSIM」](images/agc/06-02-debug-always-false.png)
> 📷 **截图指引**（已附真实截图）：这是支持 eSIM 的真机跑 Debug 版的结果，`isSupported(0)`、`isSupported(1)` 均为 false。你的截图应能看到整机结论一句与表达式结果；无需打码（无个人信息）。

**踩坑提示**：这一步看到「不支持」**不是代码写错，也不是手机不支持**，是 Debug 版的固定行为；此时只验收「装得上、跑得起、无异常日志」。装机报 `9568423` 回第 3/4 章查白名单；签名报 `11111002` 回第 4 章查证书同源。

**本章验收**：

- [ ] Debug 包装机成功、应用能打开
- [ ] 能解释为什么此时结论恒为「不支持」

---

## 6. 发布验证：签 Release 包，拿到真实结论

**本章目标**：用发布证书 + 指定设备发布 Profile 签 Release 包，装到同一台真机，看到真实结论。

**前置条件**：第 4 章发布材料齐全；真机 UDID 已勾进指定设备发布 Profile。

| 步骤 | 操作 | 界面位置 | 预期结果 | 截图编号 |
|---|---|---|---|---|
| 6-1 | `build-profile.json5` 的 `certpath/profile` 换成发布证书与指定设备发布 Profile | 工程文件 | 其余字段不变 | 无需截图 |
| 6-2 | 构建 Release 包 | 终端 | BUILD SUCCESSFUL | 图 6-2【待补图】 |
| 6-3 | 先卸载 Debug 版，再安装 Release 包 | 终端 | install 成功 | 图 6-3【待补图】 |
| 6-4 | 拉起应用，点「重新检测 / 复制检测结果」 | 真机 | 支持 eSIM 的机器显示「本机支持 eSIM」 | 图 6-4【待补图】 |
| 6-5 | 验证安装形态 | 终端 | `appProvisionType` 为 `release` | 图 6-5【待补图】 |

```bash
./hvigorw assembleHap --mode module -p product=default -p buildMode=release
hdc uninstall com.ghx.eSimCheck        # 同包名换签名，必须先卸旧包
hdc install entry/build/default/outputs/default/entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.ghx.eSimCheck
hdc shell "bm dump -n com.ghx.eSimCheck | grep appProvisionType"   # 期望 "release"
```

![图 6-4 Release 版真机结果：本机支持 eSIM](images/agc/06-04-release-true.png)
> 📷 **截图指引**【待补图】：位置（真机应用首页）｜ 操作（点重新检测后截图）｜ 红框标注（整机结论与表达式结果 true）｜ 预期看到什么（「本机支持 eSIM」）｜ 需打码（状态栏个人信息如有）

实测对照（同一台 VOL-AL00 / Pura X View）：Debug 版结论「本机不支持 eSIM」，表达式结果 `false`；Release 版结论「本机支持 eSIM」，`isSupported(0) || isSupported(1) = true`。**返回 false 不一定代表设备不支持，先确认包是 Release 版。**

什么时候用哪套签名：

| 场景 | 证书 | Profile | buildMode |
|---|---|---|---|
| 日常开发调试、看 UI 与日志 | 调试证书 | 调试 | debug |
| 验证 eSIM 真实结论、给小团队真机试用 | 发布证书 | 指定设备发布 | release |
| 上架应用市场 | 发布证书 | 发布 | release |

**踩坑提示**：不卸载旧包直接覆盖装，换签名后通常失败；发布 Profile（应用市场类型）签的包不能 hdc 直装，真机验证要用指定设备发布 Profile；指定设备发布 Profile 有效期短（约半年），过期重建。

**本章验收**：

- [ ] Release 包装机成功，`appProvisionType` 为 `release`
- [ ] 支持 eSIM 的真机结论为「本机支持 eSIM」

---

## 7. 正式发布：从发布包到上架分发

**本章目标**：知道正式发布与发布验证的差别，以及上架的大致路径。

**前置条件**：第 6 章验证通过；应用图标、名称、隐私政策等上架素材备齐（以 AGC 实际要求为准）。

| 步骤 | 操作 | 界面位置 | 预期结果 | 截图编号 |
|---|---|---|---|---|
| 7-1 | 建「发布」Profile（第 4 章步骤 4-7），配置指向发布证书 + 发布 Profile | AGC / 工程文件 | 配置切换完成 | 图 7-1【待补图】 |
| 7-2 | 构建发布包（上架提交的是 `.app` 聚合包） | 终端 | 产出签名 `.app` | 图 7-2【待补图】 |
| 7-3 | 在 AGC 应用下创建版本，上传 `.app`，填版本信息、隐私政策等 | AGC 应用 → 版本 | 版本进入待提交/审核 | 图 7-3【待补图】 |
| 7-4 | 提交审核，按审核反馈整改后重新提交 | AGC 版本页 | 审核通过后上架 | 图 7-4【待补图】 |

```bash
./hvigorw assembleApp --mode project -p product=default -p buildMode=release
```

说明：上架字段、素材规格与审核口径随 AGC 版本变化，本手册不编造具体菜单与承诺，操作时以你账号实际界面与官方文档为准。不想公开上架、只给小范围试用，可继续用指定设备发布（白名单直装）或官方测试分发通道（邀请测试等），细节查官方文档。

**踩坑提示**：上架包必须用发布证书 + 发布 Profile，调试材料签的包会被拒；版本号每次提交要递增；换发布证书时 Profile 与指纹关联要同步更新。

**本章验收**：

- [ ] 能说清指定设备发布与正式发布的区别
- [ ] 发布包构建命令与产物类型正确

---

## 8. 常见报错速查表

| 报错 | 阶段 | 含义 | 处理 |
|---|---|---|---|
| `11111002 Certificates Error` | 签名 SignHap | 证书与 `.p12` 私钥不匹配，或证书链错误 | 用 `.p12` 导出的 CSR 重新申请证书；比对公钥指纹 |
| `9568423 device is unauthorized` | 安装 | 设备 UDID 不在 Profile 白名单 | AGC 登记设备并在 Profile 勾选后重建/重下 Profile |
| 覆盖安装失败 | 安装 | 同包名换了签名 | 先 `hdc uninstall <包名>` 再装 |
| `401` | 运行期 | `isSupported` 参数无效 | slotId 只传 0/1 |
| `3120001` / `3120002` | 运行期 | 服务连接失败 / 系统内部错误 | 捕获后显示「无法确认」，不要报「不支持」 |
| 结论恒为「本机不支持 eSIM」 | 运行期 | 大概率装的是 Debug 版 | 按第 6 章换 Release 签名验证 |
| Profile 过期 | 签名/安装 | Profile 超过失效日期（指定设备发布约半年） | AGC 重建 Profile 并下载替换 |
| `hdc list targets` 为空 | 连接 | 未开开发者模式/USB 调试，或线缆问题 | 真机设置里开启并授权，换线重试 |

## 9. 一页速查 Checklist

开发：

- [ ] SDK API 18+，工程能编译
- [ ] 核心写法 `eSIM.isSupported(0) || eSIM.isSupported(1)`，整机一句结论
- [ ] 无权限声明，未声明受限权限

调试：

- [ ] AGC 应用包名与工程一致
- [ ] 设备 UDID 已登记
- [ ] 调试证书 + 调试 Profile（勾设备）装机成功
- [ ] 知道 Debug 版结论恒为「不支持」属正常

发布验证：

- [ ] 发布证书与 `.p12` 同源（同一份 CSR）
- [ ] 指定设备发布 Profile 勾全部设备，未过期
- [ ] Release 构建、先卸载旧包、装机成功
- [ ] `appProvisionType` 为 `release`，结论真实

正式发布：

- [ ] 发布证书 + 发布 Profile，`assembleApp` 出 `.app`
- [ ] 版本号递增，素材与隐私政策齐备，按 AGC 实际界面提交审核

安全：

- [ ] `.p12` 与密码不进代码仓（`.gitignore` 已排除 `*.p12/*.p7b/*.cer/*.csr`）
- [ ] 截图打码：邮箱、密码、完整序列号、他人 UDID

## 10. 待补截图清单

| 编号 | 文件路径 | 所在步骤 | 需要拍什么 | 打码点 |
|---|---|---|---|---|
| 图 1-1 | images/agc/01-01-deveco-sdk.png | 1-1 | DevEco SDK Manager 中 API 18+ 已安装 | 本机路径 |
| 图 1-2 | images/agc/01-02-open-project.png | 1-2 | 工程树 AppScope/entry | 无 |
| 图 1-3 | images/agc/01-03-bundle-name.png | 1-3 | app.json5 的 bundleName | 无 |
| 图 1-5 | images/agc/01-05-build-success.png | 1-5 | 终端 BUILD SUCCESSFUL | 本机路径 |
| 图 2-1 | images/agc/02-01-agc-console.png | 2-1 | AGC 控制台首页 | 账号邮箱 |
| 图 2-2 | images/agc/02-02-create-project.png | 2-2 | 新建项目表单 | 账号邮箱 |
| 图 2-3 | images/agc/02-03-create-app.png | 2-3 | 添加 HarmonyOS 应用表单 | 账号邮箱 |
| 图 2-4 | images/agc/02-04-app-id.png | 2-4 | 应用基础信息 APP ID/包名 | 账号邮箱 |
| 图 3-1 | images/agc/03-01-hdc-targets.png | 3-1 | hdc list targets 输出 | 设备序列号 |
| 图 3-2 | images/agc/03-02-get-udid.png | 3-2 | bm get --udid 输出 | UDID 只露首尾 |
| 图 3-3 | images/agc/03-03-add-device.png | 3-3 | AGC 新增设备弹窗 | 完整 UDID、邮箱 |
| 图 4-1 | images/agc/04-01-create-cert.png | 4-1 | 新建证书上传 CSR | 邮箱、证书序列号 |
| 图 4-2 | images/agc/04-02-download-cert.png | 4-2 | 证书列表下载入口 | 邮箱 |
| 图 4-3 | images/agc/04-03-release-cert.png | 4-3 | 新建发布证书 | 邮箱、证书序列号 |
| 图 4-4 | images/agc/04-04-debug-profile.png | 4-4 | 新建调试 Profile 勾设备 | 完整 UDID、邮箱 |
| 图 4-5 | images/agc/04-05-download-profile.png | 4-5 | Profile 列表下载入口 | 邮箱 |
| 图 4-6 | images/agc/04-06-device-release-profile.png | 4-6 | 指定设备发布 Profile 表单 | 完整 UDID、邮箱 |
| 图 4-7 | images/agc/04-07-release-profile.png | 4-7 | 新建发布 Profile | 邮箱 |
| 图 4-8 | images/agc/04-08-fingerprint.png | 4-8 | 基础信息指纹关联 | 完整指纹可露首尾 |
| 图 5-1 | images/agc/05-01-debug-build.png | 5-1 | Debug 构建成功 | 本机路径 |
| 图 5-2 | images/agc/05-02-debug-install.png | 5-2 | hdc install 成功 | 设备序列号 |
| 图 5-4 | images/agc/05-04-hilog.png | 5-4 | hilog check done 记录 | 无 |
| 图 6-2 | images/agc/06-02-release-build.png | 6-2 | Release 构建成功 | 本机路径 |
| 图 6-3 | images/agc/06-03-release-install.png | 6-3 | 卸载+安装成功 | 设备序列号 |
| 图 6-4 | images/agc/06-04-release-true.png | 6-4 | 真机「本机支持 eSIM」 | 状态栏个人信息 |
| 图 6-5 | images/agc/06-05-provision-type.png | 6-5 | bm dump appProvisionType=release | 无 |
| 图 7-1 | images/agc/07-01-release-signing.png | 7-1 | 发布签名配置 | 密码、路径 |
| 图 7-2 | images/agc/07-02-assemble-app.png | 7-2 | assembleApp 产物 | 本机路径 |
| 图 7-3 | images/agc/07-03-create-version.png | 7-3 | AGC 创建版本上传 | 账号邮箱 |
| 图 7-4 | images/agc/07-04-review.png | 7-4 | 提交审核状态 | 账号邮箱 |

## 附：官方资料

- OpenHarmony eSIM API 定义：https://gitcode.com/openharmony/telephony_core_service/blob/master/interfaces/kits/js/%40ohos.telephony.esim.d.ts
- 华为开发者文档 @ohos.telephony.esim：https://developer.huawei.com/consumer/cn/doc/doccenter-references/api/js-apis-esim
- 配套开发指南：[DEVELOPER_GUIDE.md](DEVELOPER_GUIDE.md)
