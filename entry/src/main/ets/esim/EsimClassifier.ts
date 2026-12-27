/**
 * EsimClassifier —— 纯函数判定（不调系统接口、不读外部状态、不写日志）
 *
 * 输入定死、输出就定死，可在 PC 上直接写单元测试覆盖所有边界，
 * 尤其是「调用失败 ≠ 不支持」这条核心纪律：
 *   classify(false, 'code=3120001', 'release') === 'unknown_call_failed'
 *
 * 系统调用只负责采集原始事实（supported / error / provisionType），
 * 由本文件统一决定结论枚举；页面只负责把枚举映射成文案与颜色。
 */

export const EsimConclusion = {
  SUPPORTED: 'supported',
  NOT_SUPPORTED: 'not_supported',
  UNKNOWN_CALL_FAILED: 'unknown_call_failed',
  UNKNOWN_DEBUG_UNTRUSTED: 'unknown_debug_untrusted'
} as const;

export type EsimConclusion = (typeof EsimConclusion)[keyof typeof EsimConclusion];

/**
 * 判定整机 eSIM 支持结论。
 * @param supported eSIM.isSupported(0) || eSIM.isSupported(1) 的原始布尔结果
 * @param error 调用抛错信息，空串表示调用成功
 * @param provisionType 应用包类型：'debug' / 'release' / 'unknown'
 */
export function classify(
  supported: boolean,
  error: string,
  provisionType: string = 'unknown'
): EsimConclusion {
  if (supported) {
    return EsimConclusion.SUPPORTED;
  }
  if (error.length > 0) {
    return EsimConclusion.UNKNOWN_CALL_FAILED;
  }
  if (provisionType === 'debug') {
    return EsimConclusion.UNKNOWN_DEBUG_UNTRUSTED;
  }
  return EsimConclusion.NOT_SUPPORTED;
}
