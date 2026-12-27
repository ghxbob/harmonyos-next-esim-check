# HarmonyOS Next eSIM Checker

一个最小化的 HarmonyOS NEXT 示例应用：调用 Telephony Kit 标准接口 `eSIM.isSupported`，以规范写法 `eSIM.isSupported(0) || eSIM.isSupported(1)` 判断本机是否支持 eSIM。**无需任何权限**，结论以整机一句呈现。接口自 API 18（HarmonyOS 5.1.0）起可用。判定逻辑抽成纯函数并配 PC 端单元测试，`npm test` 即可验证。

<p align="center"><img src="docs/ui.jpeg" alt="eSIM Checker 运行效果（Release 版真机）" width="320"></p>

> 上图为 Release 版真机效果。**Debug 版下 `eSIM.isSupported()` 固定返回 `false`**（官方文档原文），本应用会识别包类型并显示「无法确认（Debug 版结果不可信）」，不会误报「不支持」。验证真实结论必须用 Release 版，见下文。

## 功能

- 一行表达式 `eSIM.isSupported(0) || eSIM.isSupported(1)`（短路求值）判定整机是否支持 eSIM，不按卡槽拆分——eSIM 独立于实体 SIM 卡槽。
- 四态结论，严格区分「不支持」与「无法确认」：
  - `本机支持 eSIM`
  - `本机不支持 eSIM`（Release 版、调用成功、结果 `false`）
  - `无法确认本机是否支持 eSIM（接口调用失败）`（接口抛 `BusinessError`）
  - `无法确认本机是否支持 eSIM（Debug 版结果不可信）`（`appProvisionType` 为 `debug`，`isSupported` 恒为 `false`）
- 页面显示表达式与布尔结果、机型与系统版本；「重新检测」「复制检测结果」一排两钮，复制的纯文本报告含机型（市场名+产品型号）、系统版本与 API 级别、包类型（Debug/Release）、检测时间、结论与表达式结果。
- 内置三条链接：OpenHarmony eSIM API 定义、华为开发文档、华为官方支持 eSIM 机型清单；并显性提示 Debug 固定返回 `false`。
- 不声明任何权限；不调用需要受限权限的 `eSIM.addProfile()`，也不调用系统接口 `eSIM.getEid()`。

## 环境要求

| 项目 | 要求 |
|---|---|
| SDK | HarmonyOS SDK，`compatibleSdkVersion 5.1.0(18)`，`targetSdkVersion 6.0.0(20)` |
| 工具链 | DevEco Studio，或 HarmonyOS Command Line Tools（`hvigorw`、`hdc`、`ohpm`）；跑单元测试需 Node.js ≥ 22.6 |
| 设备 | 已开启开发者模式的 HarmonyOS NEXT 手机 |

## 工程结构

```text
.
├── AppScope/app.json5                     # bundleName: com.ghx.eSimCheck
├── build-profile.json5                    # signingConfigs 留空，签名材料自备
├── entry/src/main/
│   ├── module.json5                       # 未声明任何权限
│   └── ets/
│       ├── entryability/EntryAbility.ets
│       ├── esim/
│       │   ├── EsimClassifier.ts          # 纯函数分类器（零系统依赖，有单元测试）
│       │   └── EsimChecker.ets            # 只调系统接口：isSupported + appProvisionType
│       └── pages/Index.ets                # 结论、表达式结果、链接、复制报告
├── tests/
│   └── EsimClassifier.test.mjs            # PC 端单元测试，无需真机
├── docs/
│   ├── DEVELOPER_GUIDE.md                 # 开发者接入指南
│   └── ui.jpeg                            # 运行效果截图
├── package.json                           # npm test 入口
├── LICENSE                                # MIT
└── README.md
```

## 快速开始

1. 克隆仓库，用 DevEco Studio 打开，或命令行编译：

   ```bash
   # hvigorw 在 Command Line Tools 的 bin 目录，hdc 在 sdk/default/openharmony/toolchains
   hvigorw assembleHap --mode module -p product=default -p buildMode=debug
   ```

2. 配置签名：在 DevEco Studio 里走 **File → Project Structure → Signing Configs** 自动签名，或手动填 `build-profile.json5` 的 `app.signingConfigs`，并给 `default` product 加上 `"signingConfig": "default"`：

   ```json5
   "signingConfigs": [{
     "name": "default",
     "type": "HarmonyOS",
     "material": {
       "certpath":  "/path/to/your-cert.cer",
       "profile":   "/path/to/your-profile.p7b",
       "storeFile": "/path/to/your-keystore.p12",
       "keyAlias":  "debugKey",
       "signAlg":   "SHA256withECDSA",
       "keyPassword":   "<password>",
       "storePassword": "<password>"
     }
   }]
   ```

   签名材料不进仓库（见 `.gitignore`），每人用自己的。

3. 构建、安装、启动：

   ```bash
   hdc uninstall com.ghx.eSimCheck   # 若装过不同签名的旧包，先卸载
   hdc install entry/build/default/outputs/default/entry-default-signed.hap
   hdc shell aa start -a EntryAbility -b com.ghx.eSimCheck
   hdc shell hilog -x | grep A00003  # 运行日志，tag 为 eSIMChecker
   ```

## 纯函数分类器与单元测试

判定逻辑隔离在 `entry/src/main/ets/esim/EsimClassifier.ts`，是纯函数：不调系统接口、不读外部状态、不写日志，输入定死输出就定死。

```ts
classify(supported: boolean, error: string, provisionType: string): EsimConclusion
// 'supported' | 'not_supported' | 'unknown_call_failed' | 'unknown_debug_untrusted'
```

`EsimChecker.ets` 只从系统采集原始事实，`Index.ets` 只把结论枚举映射成文案与颜色。7 个测试用例在电脑上直接跑（Node.js ≥ 22.6，无需真机/模拟器）：

```bash
npm test
```

测试锁死核心纪律——**`classify(false, 'code=3120001', 'release') === 'unknown_call_failed'`**（调用失败绝不能报成「不支持」），外加 Debug 不可信与优先级用例。真机上构造不出的抛错分支，在电脑上就能验。

## 注意：Debug 版固定返回 false

| 构建 | `eSIM.isSupported()` |
|---|---|
| Debug（调试证书 + 调试 Profile） | **固定 `false`**，与硬件实际能力无关 |
| Release（发布证书 + 指定设备发布/发布 Profile） | 按设备实际支持情况返回 |

同一台真机（HUAWEI Pura X View，VOL-AL00）实测：Debug 版表达式结果 `false`（应用显示「无法确认（Debug 版结果不可信）」）；Release 版（发布证书 + 指定设备发布 Profile，设备 UDID 在白名单内）显示「本机支持 eSIM」，表达式结果 `true`。

要验证真实结论：

1. 配发布签名（发布证书 + 指定设备发布 Profile；对外分发用发布 Profile）；
2. `./hvigorw assembleHap --mode module -p product=default -p buildMode=release`；
3. 先卸载 Debug 版（同包名换签名不能覆盖安装），再 `hdc install` Release 包；
4. `hdc shell "bm dump -n com.ghx.eSimCheck | grep appProvisionType"`，应看到 `"release"`。

## 说明

- `eSIM.isSupported(slotId)` 是同步接口，失败抛 `BusinessError`：`401` 参数无效，`3120001` 服务连接失败，`3120002` 系统内部错误。
- `slotId` 只允许 `0`、`1`。判定整机是否支持就用逻辑或表达式；`||` 短路求值，前者为 `true` 时不再调用后者。
- `isSupported` 只回答设备支不支持 eSIM，不代表已开通号码。是否插卡、是否激活可用 `sim.hasSimCard(slotId)`、`sim.isSimActive(slotId)` 辅助判断。
- `eSIM.addProfile()` 需要受限权限 `ohos.permission.SET_TELEPHONY_ESIM_STATE_OPEN`（需 AGC 审核）；`eSIM.getEid()` 是系统接口，三方应用不可用。
- 开发中实际遇到的两个报错：
  - 签名阶段 `11111002 Certificates Error`：证书与 `.p12` 私钥不是同一把，或证书链有问题；
  - 安装阶段 `9568423 device is unauthorized`：设备 UDID 不在 Profile 白名单里。

## 文档

- [开发者接入指南](docs/DEVELOPER_GUIDE.md)：把 eSIM 支持检测接进自己应用的完整说明，含注意事项与排查清单。
- OpenHarmony API 定义：<https://gitcode.com/openharmony/telephony_core_service/blob/master/interfaces/kits/js/%40ohos.telephony.esim.d.ts>
- 华为开发文档：<https://developer.huawei.com/consumer/cn/doc/doccenter-references/api/js-apis-esim>
- 华为支持 eSIM 机型清单（中国）：<https://consumer.huawei.com/cn/support/content/zh-cn16073553/?source=weknow>

## 协议

[MIT](LICENSE)
