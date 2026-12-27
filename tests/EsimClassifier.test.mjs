import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { classify, EsimConclusion } from '../entry/src/main/ets/esim/EsimClassifier.ts';

const { SUPPORTED, NOT_SUPPORTED, UNKNOWN_CALL_FAILED, UNKNOWN_DEBUG_UNTRUSTED } = EsimConclusion;

describe('EsimClassifier.classify（纯函数，零系统依赖）', () => {
  it('supported=true 且无错误 → SUPPORTED', () => {
    assert.equal(classify(true, '', 'release'), SUPPORTED);
    assert.equal(classify(true, '', 'debug'), SUPPORTED);
    assert.equal(classify(true, ''), SUPPORTED);
  });

  it('supported=true 时不被 error / provisionType 覆盖', () => {
    assert.equal(classify(true, 'code=3120001', 'release'), SUPPORTED);
    assert.equal(classify(true, 'code=3120001', 'debug'), SUPPORTED);
  });

  it('release 版调用成功返回 false → NOT_SUPPORTED', () => {
    assert.equal(classify(false, '', 'release'), NOT_SUPPORTED);
    assert.equal(classify(false, '', 'unknown'), NOT_SUPPORTED);
    assert.equal(classify(false, ''), NOT_SUPPORTED);
  });

  it('【核心边界】调用失败 ≠ 不支持 → UNKNOWN_CALL_FAILED', () => {
    assert.equal(classify(false, 'code=3120001', 'release'), UNKNOWN_CALL_FAILED);
    assert.equal(classify(false, 'code=401', 'release'), UNKNOWN_CALL_FAILED);
    assert.equal(classify(false, 'code=3120002', 'unknown'), UNKNOWN_CALL_FAILED);
  });

  it('调用失败优先于 Debug 不可信（给出更具体的失败原因）', () => {
    assert.equal(classify(false, 'code=3120001', 'debug'), UNKNOWN_CALL_FAILED);
  });

  it('Debug 版返回 false → UNKNOWN_DEBUG_UNTRUSTED', () => {
    assert.equal(classify(false, '', 'debug'), UNKNOWN_DEBUG_UNTRUSTED);
  });

  it('相同输入恒定得到相同输出（确定性）', () => {
    for (let i = 0; i < 20; i++) {
      assert.equal(classify(false, 'code=3120001', 'release'), UNKNOWN_CALL_FAILED);
      assert.equal(classify(false, '', 'debug'), UNKNOWN_DEBUG_UNTRUSTED);
      assert.equal(classify(true, '', 'release'), SUPPORTED);
    }
  });
});
