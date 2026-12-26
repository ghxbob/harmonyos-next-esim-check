# HarmonyOS Next eSIM Checker

A minimal, zero-permission HarmonyOS NEXT demo app that detects whether the current device supports **eSIM**, using the standard Telephony Kit API `eSIM.isSupported(slotId)` (available since API 18 / HarmonyOS 5.1.0). The canonical check is a single short-circuit OR expression: `eSIM.isSupported(0) || eSIM.isSupported(1)`.

一个最小化的 HarmonyOS NEXT 示例应用：调用 OpenHarmony Telephony Kit 标准接口 `eSIM.isSupported`，以规范写法 `eSIM.isSupported(0) || eSIM.isSupported(1)` 判断本机是否支持 eSIM。**无需任何权限**，结论以整机一句呈现（`本机支持 eSIM` / `本机不支持 eSIM`）。

## Features

- Detects eSIM support with the canonical expression `eSIM.isSupported(0) || eSIM.isSupported(1)` (short-circuit OR) and reports **one whole-device conclusion**: `本机支持 eSIM` / `本机不支持 eSIM` / `无法确认本机是否支持 eSIM（检测有失败项，见明细）`.
- Shows the expression and its boolean result in a single line — no per-slot rows, because eSIM is independent of physical SIM slots.
- Strictly distinguishes "not supported" from "call failed" (invalid parameter, service connection failure, system internal error).
- One-tap **重新检测** (re-check) and **复制检测结果** (copy result text) placed in a single row.
- Built-in links to the OpenHarmony eSIM API definition and the HarmonyOS developer reference, plus an explicit warning that **`eSIM.isSupported()` always returns `false` in Debug builds** — you must verify with a **Release** build.
- No `requestPermissions` declared. Does not touch `eSIM.addProfile()` (restricted permission) or system APIs such as `eSIM.getEid()`.

## Requirements

| Item | Value |
|---|---|
| SDK | HarmonyOS SDK, `compatibleSdkVersion 5.1.0(18)`, `targetSdkVersion 6.0.0(20)` |
| Toolchain | DevEco Studio or HarmonyOS Command Line Tools (`hvigorw`, `hdc`, `ohpm`) |
| Device | HarmonyOS NEXT phone with Developer mode enabled |

## Project structure

```text
.
├── AppScope/app.json5                     # bundleName: com.ghx.eSimCheck
├── build-profile.json5                    # signingConfigs left EMPTY — configure your own signing
├── entry/src/main/
│   ├── module.json5                       # no permissions declared
│   └── ets/
│       ├── entryability/EntryAbility.ets
│       ├── esim/EsimChecker.ets           # ★ core detection logic
│       └── pages/Index.ets                # conclusion + expression result + links + copy
├── docs/
│   ├── DEVELOPER_GUIDE.md                 # 开发者接入指南（解剖麻雀版）
│   └── agc-beginner-guide.md              # 新手指导手册：开发→调试→发布全流程
├── LICENSE                                # MIT
└── README.md
```

## Quick start

1. Clone this repository and open it with DevEco Studio, or build from the command line:

   ```bash
   # hvigorw is in <Command Line Tools>/bin; hdc is in sdk/default/openharmony/toolchains
   hvigorw assembleHap --mode module -p product=default -p buildMode=debug
   ```

2. Configure signing in DevEco Studio (**File → Project Structure → Signing Configs**, automatic signing with your Huawei ID) or fill `app.signingConfigs` in `build-profile.json5` manually:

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

   Also add `"signingConfig": "default"` to the `default` product. Signing material is intentionally excluded from this repository (see `.gitignore`).

3. Build, install and launch:

   ```bash
   hdc uninstall com.ghx.eSimCheck   # if an old build with a different signature is installed
   hdc install entry/build/default/outputs/default/entry-default-signed.hap
   hdc shell aa start -a EntryAbility -b com.ghx.eSimCheck
   hdc shell hilog -x | grep A00003  # runtime logs, tag eSIMChecker
   ```

## ⚠️ Important: Debug build always returns `false`

| Build | `eSIM.isSupported()` |
|---|---|
| Debug (debug certificate + debug profile) | **Always `false`** — regardless of the real hardware capability |
| Release (release certificate + DeviceRelease / Release profile) | Returns the actual capability of the device |

Verified on the same physical phone (HUAWEI Pura X View, `VOL-AL00`):

- Debug build → conclusion `本机不支持 eSIM`, `isSupported(0) || isSupported(1) = false`
- Release build (release cert + DeviceRelease profile with the device UDID whitelisted) → conclusion `本机支持 eSIM`, `isSupported(0) || isSupported(1) = true`

To verify real eSIM support you must:

1. Configure **Release** signing (release certificate + DeviceRelease profile, or Release profile for distribution);
2. `hvigorw assembleHap --mode module -p product=default -p buildMode=release`;
3. **Uninstall** the debug build first (same bundle name with a different signature cannot be updated in place), then `hdc install` the release HAP;
4. Check `hdc shell "bm dump -n com.ghx.eSimCheck | grep appProvisionType"` → expect `"release"`.

## Notes & caveats

- `eSIM.isSupported(slotId)` is **synchronous** and throws `BusinessError` on failure: `401` invalid parameter, `3120001` service connection failed, `3120002` system internal error.
- Only `slotId` values `0` and `1` are valid. To decide whether the device supports eSIM, use the OR expression `eSIM.isSupported(0) || eSIM.isSupported(1)`; because `||` short-circuits, the second call is skipped when the first already returns `true`.
- `isSupported` tells whether the device supports eSIM — it does **not** mean an eSIM profile is provisioned or active. Use `sim.hasSimCard(slotId)` / `sim.isSimActive(slotId)` as auxiliary signals.
- `eSIM.addProfile()` requires restricted permission `ohos.permission.SET_TELEPHONY_ESIM_STATE_OPEN` (requires AGC review); `eSIM.getEid()` is a system API unavailable to third-party apps.
- Typical signing/installation errors seen during development:
  - `11111002 Certificates Error` on `SignHap` — certificate does not match the private key in the `.p12`, or the certificate chain is invalid.
  - `9568423 device is unauthorized` on install — the device UDID is not listed in the profile.

## Documentation

- [Developer guide (中文)](docs/DEVELOPER_GUIDE.md) — how to add eSIM support detection to your own HarmonyOS app, step by step, with notes and checklist.
- [新手指导手册 (中文)](docs/agc-beginner-guide.md) — 从 0 到 1 走完开发、调试与发布：AGC 建应用、登记设备、证书与 Profile、Debug 固定 false 的根因与 Release 验证、上架路径，附报错速查与 checklist。
- OpenHarmony API definition: <https://gitcode.com/openharmony/telephony_core_service/blob/master/interfaces/kits/js/%40ohos.telephony.esim.d.ts>
- HarmonyOS developer reference: <https://developer.huawei.com/consumer/cn/doc/doccenter-references/api/js-apis-esim>

## License

[MIT](LICENSE)
