# 鸿蒙应用检测本机是否支持 eSIM —— 开发者指南（解剖麻雀版）

> 适用对象：需要在 HarmonyOS NEXT 应用中内置「本机是否支持 eSIM」检测能力的开发者
> 配套样例：`eSIMChecker`（包名 `com.ghx.eSimCheck`，纯 ArkTS，零权限）
> 环境：HarmonyOS SDK API 18+（`compatibleSdkVersion 5.1.0(18)`，`targetSdkVersion 6.0.0(20)`）
> 参考链接：
> - OpenHarmony eSIM API（`@ohos.telephony.esim.d.ts`）：https://gitcode.com/openharmony/telephony_core_service/blob/master/interfaces/kits/js/%40ohos.telephony.esim.d.ts
> - 开发文档（JS API 参考）：https://developer.huawei.com/consumer/cn/doc/doccenter-references/api/js-apis-esim

---

<p align="center"><img src="ui.jpeg" alt="eSIM Checker 运行效果（Release 版真机）" width="320"></p>


## 0. 一页结论（TL;DR）

| 问题 | 答案 |
|---|---|
| 用哪个接口？ | `import { eSIM } from '@kit.TelephonyKit'; eSIM.isSupported(slotId)` |
| 返回值 | 同步 `boolean`，不抛 Promise |
| 需要什么权限？ | **无需任何权限**，`module.json5` 的 `requestPermissions` 可留空 |
| 规范写法？ | `eSIM.isSupported(0) \|\| eSIM.isSupported(1)`，一行短路求值，任一为 `true` 即支持；不要写成两行分别判定 `slotId=0` / `slotId=1` |
| 从哪个版本可用？ | API 18（HarmonyOS 5.1.0）起 |
| 怎么表述结论？ | 只输出**整机一句**：`本机支持 eSIM` / `本机不支持 eSIM`；eSIM 独立于实体 SIM 卡槽，**不要**写成「卡槽1不支持 / 卡槽2不支持」 |
| 无法确认怎么写？ | 分两种：① `无法确认本机是否支持 eSIM（接口调用失败）`——`isSupported` 抛 `BusinessError`；② `无法确认本机是否支持 eSIM（Debug 版结果不可信）`——本应用是 Debug 包（`appProvisionType=debug`）且返回 `false`，该值恒为 false，不能当作不支持 |
| 最大的坑？ | **Debug 版本下 `isSupported` 固定返回 `false`**；必须用 Release 版本（发布签名 + Release/DeviceRelease Profile）实测 |
| 出错怎么办？ | `try/catch` 捕获 `BusinessError`，错误码 `401` / `3120001` / `3120002`；「调用失败」与「Debug 版固定 false」都不得当成「不支持」 |
| 报告带什么？ | 复制出的文本报告包含：机型（市场名 + 产品型号）、系统版本 + API 级别、包类型（Debug/Release）、检测时间、结论、表达式结果，便于跨机型核对 |
| 怎么验证判定逻辑？ | 把判定抽成纯函数 `EsimClassifier.classify()`（不调系统接口、不读外部状态、不写日志），配 PC 端单元测试 `npm test`，真机不可用时也能锁死「失败≠不支持」等边界 |

---

## 1. 接口语义：`isSupported` 到底判断什么

```typescript
/**
 * 判断指定卡槽是否支持 eSIM 功能
 * @param slotId 卡槽ID，取值 0 或 1
 * @returns true 表示支持，false 表示不支持
 * @throws BusinessError 401/3120001/3120002
 * @since 18
 */
function isSupported(slotId: number): boolean;
```

要点：

1. **同步返回**。它不是 Promise，也不需要 `await`；调用方无异步竞态问题。
2. **入参 `slotId` 只是接口参数**（0 / 1），用于适配双卡位硬件形态。eSIM 是独立于实体 SIM 卡槽的能力，因此：
   - 规范写法是一行逻辑或：`eSIM.isSupported(0) || eSIM.isSupported(1)`，任一返回 `true` 即判定本机支持；
   - 结论按整机输出：「本机支持 eSIM」，不要写「卡槽1不支持 eSIM，卡槽2不支持 eSIM」；
   - 界面上不需要、也不应分别列出 `slotId=0`、`slotId=1` 两行原始结果；`||` 为短路求值，`isSupported(0)` 已为 `true` 时第二个调用不会执行。
3. **无权限门槛**。`isSupported` 属于开放能力；真正需要权限的是写卡相关接口：
   - `eSIM.addProfile()` 等需要受限权限 `ohos.permission.SET_TELEPHONY_ESIM_STATE_OPEN`，三方应用不要在未审核时声明，否则会安装失败；
   - `eSIM.getEid()` 等为系统接口，三方应用调用会被拒绝（错误码 202）。
4. **`isSupported` ≠ 已开通 eSIM 号码**。它回答的是「这台设备的这个入参位是否具备 eSIM 能力」；是否已激活、是否有卡，用 `sim.hasSimCard(slotId)` / `sim.isSimActive(slotId)` 辅助判断。

---

## 2. 最小实现（三步接入）

### 第一步：工程配置（无需权限）

`entry/src/main/module.json5` 的 `requestPermissions` 留空即可（本功能不涉及敏感权限）；确认 `build-profile.json5` 中 `compatibleSdkVersion` ≥ `5.1.0(18)`：

```json5
// build-profile.json5（product 级）
"compatibleSdkVersion": "5.1.0(18)",
"targetSdkVersion": "6.0.0(20)",
"runtimeOS": "HarmonyOS"
```

### 第二步：写检测逻辑（推荐封装为独立类）

`entry/src/main/ets/esim/EsimChecker.ets`：

```typescript
import { eSIM } from '@kit.TelephonyKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'eSIMChecker';
const DOMAIN = 0x0003;

export interface EsimCheckResult {
  deviceSupportsEsim: boolean;   // eSIM.isSupported(0) || eSIM.isSupported(1)
  provisionType: string;         // appInfo.appProvisionType：'debug' / 'release' / 'unknown'
  checkedAt: number;
  error: string;                 // 空串表示调用成功
}

export class EsimChecker {
  static check(): EsimCheckResult {
    let deviceSupportsEsim = false;
    let error = '';
    try {
      // 规范写法：两个合法入参取逻辑或，短路求值
      deviceSupportsEsim = eSIM.isSupported(0) || eSIM.isSupported(1);
    } catch (err) {
      const be = err as BusinessError;
      error = `eSIM.isSupported 调用失败 code=${be.code}, message=${be.message}`;
    }

    // 包类型用于区分「Debug 恒 false」与真实的「不支持」
    let provisionType = 'unknown';
    try {
      provisionType = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION).appInfo.appProvisionType;
    } catch (err) {
      // 读取失败保持 'unknown'
    }

    hilog.info(DOMAIN, TAG, 'check done: isSupported(0) || isSupported(1) = %{public}s',
      `${deviceSupportsEsim}`);
    return { deviceSupportsEsim, provisionType, checkedAt: Date.now(), error };
  }
}
```

> 说明：`eSIM.isSupported` 是同步接口，封装层也保持同步即可；异常收敛到 `error` 字段，不向界面抛出。`bundleManager` 从 `@kit.AbilityKit` 导入，`appProvisionType` 位于 `bundleInfo.appInfo` 下（不是 `bundleInfo` 顶层）。

### 第三步：把判定抽成纯函数，再做文案映射

判定逻辑不要和系统调用、页面文案缠在一起。`EsimClassifier.ts` 是纯函数：不调系统接口、不读外部状态、不写日志，输入定死输出就定死。

```typescript
// entry/src/main/ets/esim/EsimClassifier.ts
export const EsimConclusion = {
  SUPPORTED: 'supported',
  NOT_SUPPORTED: 'not_supported',
  UNKNOWN_CALL_FAILED: 'unknown_call_failed',
  UNKNOWN_DEBUG_UNTRUSTED: 'unknown_debug_untrusted'
} as const;

export type EsimConclusion = (typeof EsimConclusion)[keyof typeof EsimConclusion];

export function classify(
  supported: boolean,
  error: string,
  provisionType: string = 'unknown'
): EsimConclusion {
  if (supported) return EsimConclusion.SUPPORTED;
  if (error.length > 0) return EsimConclusion.UNKNOWN_CALL_FAILED;          // 失败≠不支持
  if (provisionType === 'debug') return EsimConclusion.UNKNOWN_DEBUG_UNTRUSTED;
  return EsimConclusion.NOT_SUPPORTED;
}
```

`EsimChecker.check()` 只喂原始事实（`deviceSupportsEsim` / `error` / `provisionType`），页面只做「枚举 → 文案/颜色」映射：

```typescript
private conclusionText(): string {
  if (this.result === null) return '正在检测…';
  switch (classify(this.result.deviceSupportsEsim, this.result.error, this.result.provisionType)) {
    case EsimConclusion.SUPPORTED:               return '本机支持 eSIM';
    case EsimConclusion.NOT_SUPPORTED:           return '本机不支持 eSIM';
    case EsimConclusion.UNKNOWN_CALL_FAILED:     return '无法确认本机是否支持 eSIM（接口调用失败）';
    case EsimConclusion.UNKNOWN_DEBUG_UNTRUSTED: return '无法确认本机是否支持 eSIM（Debug 版结果不可信）';
  }
}
```

配套 PC 单元测试（`tests/EsimClassifier.test.mjs`，Node.js >= 22.6，无需真机）：

```javascript
import assert from 'node:assert/strict';
import { classify, EsimConclusion } from '../entry/src/main/ets/esim/EsimClassifier.ts';

assert.equal(classify(true, '', 'release'), EsimConclusion.SUPPORTED);
assert.equal(classify(false, '', 'release'), EsimConclusion.NOT_SUPPORTED);
assert.equal(classify(false, 'code=3120001', 'release'), EsimConclusion.UNKNOWN_CALL_FAILED); // 核心边界
assert.equal(classify(false, '', 'debug'), EsimConclusion.UNKNOWN_DEBUG_UNTRUSTED);
```

直接跑 `npm test`，7 个用例覆盖四态判定、优先级和确定性；改坏「失败≠不支持」会立刻红灯，不必逐台真机回归。真机上无法构造的 `3120001` / `3120002` 抛错分支，也能在电脑上锁死。

界面中间用一行表达式 + 返回值徽标展示原始结果，不按卡槽拆行：

```typescript
// eSIM.isSupported(0) || eSIM.isSupported(1)   [ true ]
// 任一入参返回 true 即判定支持；|| 为短路求值，前者已为 true 时不再调用后者。
```

复制报告（`复制检测结果`）同时带上设备与环境信息，便于跨机型核对：

```typescript
// HarmonyOS Next eSIM Checker 检测结果
// 设备：HUAWEI Pura X View（VOL-AL00）           ← deviceInfo.marketName / productModel
// 系统：HarmonyOS 6.0.0（API 20）                 ← deviceInfo.osFullName / sdkApiVersion
// 包类型：Release（发布签名）                     ← EsimCheckResult.provisionType
// 检测时间：2026/12/27 23:30:00
// 结论：本机支持 eSIM
// eSIM.isSupported(0) || eSIM.isSupported(1) = true
```

界面下方建议固定放可点击链接（原文 + URL）与显性提示：

```typescript
private openLink(url: string): void {
  const ctx = getContext(this) as common.UIAbilityContext;
  ctx.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch((err: BusinessError) => {
    hilog.error(DOMAIN, TAG, 'open link failed: %{public}s', err.message);
  });
}

// Text('OpenHarmony eSIM API').onClick(() => this.openLink(API_URL))
// Text('开发文档').onClick(() => this.openLink(DOC_URL))
// Text('华为支持 eSIM 机型').onClick(() => this.openLink(MODELS_URL))
//   MODELS_URL = 'https://consumer.huawei.com/cn/support/content/zh-cn16073553/?source=weknow'
// 显性提示：Debug 版本下 eSIM.isSupported 固定返回 false；Release 版本下根据设备实际支持情况返回。
```

### 为什么「第二次」操作不要写在 `aboutToAppear`

`aboutToAppear` 里可以发起首次检测；`EsimChecker.check()` 为同步方法，直接赋值即可。若封装成异步（例如后续追加异步接口），注意回调时先做 `this.result !== null` 判空。

---

## 3. 注意事项（按踩坑概率排序）

| # | 事项 | 说明 / 正确做法 |
|---|---|---|
| 1 | **Debug 固定返回 false** | Debug 构建（调试签名/调试 Profile）下 `eSIM.isSupported()` 恒为 `false`。同一台 VOL-AL00/Pura X View：debug 版报「本机不支持 eSIM」，改用 Release 版后报「本机支持 eSIM」，`isSupported(0) \|\| isSupported(1) = true`。**验证支持能力必须以 Release 版本实测为准**。 |
| 2 | **Release 版本要装得上** | 需要「Release 证书 + Release Profile（release 或 device-release 类型）」。设备调测用 `DeviceRelease` Profile（需在 AGC 把设备 UDID 加入白名单）；对外分发/上架用 Release Profile（无需 UDID）。 |
| 3 | **证书与私钥必须同源** | `.cer`（或 `.cer` 证书链）必须由 `build-profile.json5` 里 `storeFile` 指向的 `.p12` 中 `keyAlias` 对应私钥签发。可用下面方法自检：`openssl x509 -in cert.pem -noout -pubkey` 的 SHA-256 应等于 p12 内私钥公钥；若不一致，`SignHap` 会报 `11111002 Certificates Error`。 |
| 4 | **换证书/Profile 要卸载旧包** | Debug 版与 Release 版同包名不同签名，直接覆盖安装通常失败；先 `hdc uninstall com.xxx`，再 `hdc install`。 |
| 5 | **`isSupported` 失败≠不支持** | 用 `try/catch` 捕获 `BusinessError`；调用失败输出「无法确认本机是否支持 eSIM（接口调用失败）」；Debug 包返回 `false` 输出「无法确认本机是否支持 eSIM（Debug 版结果不可信）」；仅当 `appProvisionType=release` 且返回 `false` 才输出「本机不支持 eSIM」。 |
| 6 | **错误码含义** | `401` 参数无效（slotId 只允许 0/1）；`3120001` 服务连接失败；`3120002` 系统内部错误。 |
| 7 | **不要声明写卡权限** | `ohos.permission.SET_TELEPHONY_ESIM_STATE_OPEN` 需 AGC 审核，仅做检测不要声明；`getEid()` 等系统接口三方不可用（202）。 |
| 8 | **API 版本兼容** | `isSupported` 自 API 18 起；`compatibleSdkVersion` 低于 18 的工程调用会编译或运行期失败。 |
| 9 | **文案与写法口径** | 只输出整机结论（「本机支持 eSIM」/「本机不支持 eSIM」）；统一写 `eSIM.isSupported(0) \|\| eSIM.isSupported(1)`，不要写成两行分别判定 `slotId=0` / `slotId=1`，也不要写成「卡槽1不支持 eSIM、卡槽2不支持 eSIM」。 |
| 10 | **签名密码别硬拷** | `build-profile.json5` 中 `keyPassword`/`storePassword` 可能是本机加密串，换机器需在本机重新配置签名；不要提交真实密钥库到代码仓。 |

---

## 4. 发布签名与真机验证流程（速查）

### 4.1 AGC 准备

1. 新建/进入项目 → 创建 HarmonyOS 应用（包名如 `com.ghx.eSimCheck`）。
2. 「用户与访问 → 设备」登记调试设备 UDID（获取：`hdc shell bm get --udid`）。
3. 生成/上传 CSR（`keytool -certreq -alias debugKey -keystore xxx.p12` 或 DevEco 签名配置生成），申请 **Release 证书**（`.cer`）与 **DeviceRelease Profile**（`.p7b`，选中全部调试设备）。
4. 下载 `*.cer`、`*.p7b` 放到 `~/.ohos/config/`（路径随工程 `build-profile.json5` 引用即可）。

### 4.2 工程配置（`build-profile.json5`）

```json5
"products": [{ "name": "default", "signingConfig": "default", /* ... */ }],
"signingConfigs": [{
  "name": "default",
  "type": "HarmonyOS",
  "material": {
    "certpath":  "/Users/<you>/.ohos/config/<Release证书>.cer",
    "profile":   "/Users/<you>/.ohos/config/<DeviceRelease Profile>.p7b",
    "storeFile": "/Users/<you>/.ohos/config/<keystore>.p12",
    "keyAlias":  "debugKey",
    "signAlg":   "SHA256withECDSA",
    "keyPassword":   "<本机密码串或明文>",
    "storePassword": "<本机密码串或明文>"
  }
}]
```

### 4.3 构建与安装

```bash
# Release 构建
./hvigorw assembleHap --mode module -p product=default -p buildMode=release

# 设备侧
hdc list targets
hdc uninstall com.ghx.eSimCheck          # 若已装 debug 版
hdc install entry/build/default/outputs/default/entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.ghx.eSimCheck

# 日志
hdc shell hilog -x | grep A00003
```

### 4.4 判定安装形态

```bash
hdc shell "bm dump -n com.ghx.eSimCheck | grep -E 'appProvisionType|appId'"
# 期望看到 "appProvisionType": "release"
```

### 4.5 样例真机结果（VOL-AL00 / Pura X View，Release 版）

| 项 | 值 |
|---|---|
| 结论 | 本机支持 eSIM |
| 表达式 | `eSIM.isSupported(0) \|\| eSIM.isSupported(1)` = `true` |
| Debug 版对照 | 同一台机器结论「本机不支持 eSIM」，表达式结果 `false` |

> Debug 与 Release 结论相反，是本次「解剖麻雀」最关键的实证：**返回 false 不一定代表设备不支持，先确认包是 Release 版。**

---

## 5. 排查清单（Checklist）

- [ ] 包是 Release 构建吗？`bm dump` 看 `appProvisionType` 是否为 `release`
- [ ] Release Profile 是否把当前设备 UDID 加进 `debug-info.device-ids`？（DeviceRelease 必须）
- [ ] `.cer` 叶子公钥与 p12 私钥匹配吗？（不一致报 `11111002`）
- [ ] 判定是否在纯函数 `classify()` 中，并跑过 `npm test`（锁死「失败≠不支持」）？
- [ ] 页面结论是否为整机一句、未写「卡槽X不支持」？
- [ ] 判断写法是否为 `eSIM.isSupported(0) || eSIM.isSupported(1)` 一行，而不是分两行判定？
- [ ] 调用失败与 Debug 版固定 false 是否分别给出不同的「无法确认」文案？
- [ ] 复制报告是否带机型 / 系统版本 / 包类型 / 时间？
- [ ] 是否误声明了受限权限 / 误调系统接口？
- [ ] 换签名后是否卸载了旧包？
- [ ] (可选) 日志：`hilog -x | grep A00003` 或自设 tag `eSIMChecker`

---

## 6. 附：本文涉及的开源/官方资料

- OpenHarmony eSIM API：https://gitcode.com/openharmony/telephony_core_service/blob/master/interfaces/kits/js/%40ohos.telephony.esim.d.ts
- 开发文档：https://developer.huawei.com/consumer/cn/doc/doccenter-references/api/js-apis-esim
- 华为国内支持 eSIM 机型列表：https://consumer.huawei.com/cn/support/content/zh-cn16073553/?source=weknow
- 样例工程：`eSIMChecker/`（含 `EsimChecker.ets` 封装、`Index.ets` 页面、`README.md`）
- AGC 控制台操作（新建项目、添加设备 UDID、申请证书与 Profile）请参考华为开发者联盟 AppGallery Connect 官方文档
