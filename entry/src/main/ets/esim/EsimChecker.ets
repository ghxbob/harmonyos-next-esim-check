/**
 * EsimChecker —— 检测本机是否支持 eSIM（OpenHarmony Telephony Kit 标准接口）
 *
 * 核心接口（@ohos.telephony.esim，API 18 起）：
 *   import { eSIM } from '@kit.TelephonyKit';
 *   eSIM.isSupported(slotId: number): boolean
 *   同步返回，无需申请权限。错误码：401 参数无效、
 *   3120001 服务连接失败、3120002 系统内部错误（以 BusinessError 抛出）。
 *
 * 规范写法：判断整机是否支持 eSIM，用
 *   eSIM.isSupported(0) || eSIM.isSupported(1)
 * 任一入参返回 true 即支持；|| 为短路求值，前一个为 true 时不再调用后一个。
 * eSIM 独立于实体 SIM 卡槽，slotId 仅为接口入参，结论按整机一句话输出。
 *
 * 刻意不调用、不声明的：
 *   - eSIM.addProfile() 需要受限权限
 *     ohos.permission.SET_TELEPHONY_ESIM_STATE_OPEN，
 *     未经 AGC 审核声明会导致安装失败；本应用只检测、不写卡。
 *   - eSIM.getEid() 等为系统接口（system API），三方应用调用会被拒
 *     （202 Non-system applications use system APIs），不在检测范围。
 *   - 不声明 ohos.permission.GET_TELEPHONY_STATE，避免触碰
 *     ICCID/号码等不对三方开放的敏感信息。
 *
 * 接口定义来源：
 *   https://gitcode.com/openharmony/telephony_core_service/blob/master/interfaces/kits/js/%40ohos.telephony.esim.d.ts
 */
import { eSIM } from '@kit.TelephonyKit';
import { bundleManager } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'eSIMChecker';
const DOMAIN: number = 0x0003;

/** 一次检测的结果 */
export interface EsimCheckResult {
  /** eSIM.isSupported(0) || eSIM.isSupported(1) 的结果；调用抛错时为 false 且 error 非空 */
  deviceSupportsEsim: boolean;
  /** 本应用包类型：'debug'（调试签名，isSupported 固定返回 false）/ 'release' / 'unknown' */
  provisionType: string;
  checkedAt: number;
  /** 调用失败信息，空串表示调用成功 */
  error: string;
}

export class EsimChecker {
  /**
   * 判断本机是否支持 eSIM。
   * 同步接口，异常统一收敛到 error 字段，不向调用方抛出，
   * 以便界面严格区分「不支持」与「调用失败」，不把异常误报为不支持。
   */
  static check(): EsimCheckResult {
    let deviceSupportsEsim: boolean = false;
    let error: string = '';
    try {
      // 规范写法：两个合法入参取逻辑或，短路求值
      deviceSupportsEsim = eSIM.isSupported(0) || eSIM.isSupported(1);
    } catch (err) {
      const be = err as BusinessError;
      error = `eSIM.isSupported 调用失败 code=${be.code}, message=${be.message}`;
      hilog.error(DOMAIN, TAG, '%{public}s', error);
    }

    const provisionType: string = EsimChecker.getProvisionType();
    const result: EsimCheckResult = {
      deviceSupportsEsim: deviceSupportsEsim,
      provisionType: provisionType,
      checkedAt: Date.now(),
      error: error
    };
    hilog.info(DOMAIN, TAG, 'check done: isSupported(0) || isSupported(1) = %{public}s, provisionType=%{public}s',
      `${deviceSupportsEsim}`, provisionType);
    return result;
  }

  /**
   * 读取本应用包类型（debug / release）。
   * Debug 版下 isSupported 固定返回 false，用于区分「不支持」与「Debug 结果不可信」。
   */
  private static getProvisionType(): string {
    try {
      const info: bundleManager.BundleInfo =
        bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      return info.appInfo.appProvisionType;
    } catch (err) {
      const be = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'get appProvisionType failed: code=%{public}d, message=%{public}s',
        be.code, be.message);
      return 'unknown';
    }
  }
}
