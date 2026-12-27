/**
 * Index —— HarmonyOS Next eSIM Checker 演示页
 * 包名 com.ghx.eSimCheck。
 *
 * 示例调用 OpenHarmony Telephony Kit 的 eSIM.isSupported，
 * 规范写法：eSIM.isSupported(0) || eSIM.isSupported(1)，任一为 true 即支持。
 * 结论按整机一句话输出（eSIM 独立于实体 SIM 卡槽），下方给出表达式与返回值、
 * debug/release 返回差异提示、参考链接，并可一键复制结果文本。
 */
import { common } from '@kit.AbilityKit';
import { BusinessError, deviceInfo, pasteboard } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { EsimCheckResult, EsimChecker } from '../esim/EsimChecker';
import { classify, EsimConclusion } from '../esim/EsimClassifier';

const TAG: string = 'eSIMChecker';
const DOMAIN: number = 0x0003;

const API_URL: string = 'https://gitcode.com/openharmony/telephony_core_service/blob/master/interfaces/kits/js/%40ohos.telephony.esim.d.ts';
const DOC_URL: string = 'https://developer.huawei.com/consumer/cn/doc/doccenter-references/api/js-apis-esim';
const MODELS_URL: string = 'https://consumer.huawei.com/cn/support/content/zh-cn16073553/?source=weknow';

@Entry
@Component
struct Index {
  @State private result: EsimCheckResult | null = null;
  @State private copied: boolean = false;

  aboutToAppear(): void {
    this.runCheck();
  }

  private runCheck(): void {
    this.copied = false;
    this.result = EsimChecker.check();
  }

  /** 判定逻辑全部由纯函数 EsimClassifier.classify 完成，页面只做枚举→文案映射 */
  private conclusion(): EsimConclusion | null {
    if (this.result === null) {
      return null;
    }
    return classify(this.result.deviceSupportsEsim, this.result.error, this.result.provisionType);
  }

  private conclusionText(): string {
    const c: EsimConclusion | null = this.conclusion();
    switch (c) {
      case EsimConclusion.SUPPORTED:
        return '本机支持 eSIM';
      case EsimConclusion.NOT_SUPPORTED:
        return '本机不支持 eSIM';
      case EsimConclusion.UNKNOWN_CALL_FAILED:
        return '无法确认本机是否支持 eSIM（接口调用失败）';
      case EsimConclusion.UNKNOWN_DEBUG_UNTRUSTED:
        return '无法确认本机是否支持 eSIM（Debug 版结果不可信）';
      default:
        return '正在检测…';
    }
  }

  private conclusionColor(): string {
    const c: EsimConclusion | null = this.conclusion();
    switch (c) {
      case EsimConclusion.SUPPORTED:
        return '#1A7F37';
      case EsimConclusion.NOT_SUPPORTED:
        return '#C7000B';
      case EsimConclusion.UNKNOWN_CALL_FAILED:
      case EsimConclusion.UNKNOWN_DEBUG_UNTRUSTED:
        return '#8A5A00';
      default:
        return '#666666';
    }
  }

  /** 结论卡片内的补充说明：解释「为什么无法确认」 */
  private conclusionHint(): string {
    const c: EsimConclusion | null = this.conclusion();
    if (c === EsimConclusion.UNKNOWN_CALL_FAILED && this.result !== null) {
      return this.result.error;
    }
    if (c === EsimConclusion.UNKNOWN_DEBUG_UNTRUSTED) {
      return 'Debug 版本下 eSIM.isSupported 固定返回 false，不能据此判定本机不支持；请以 Release 版本实测为准。';
    }
    return '';
  }

  private expressionText(): string {
    const ret: string = this.result === null ? '…' :
      (this.result.error.length > 0 ? '调用失败' : `${this.result.deviceSupportsEsim}`);
    return `eSIM.isSupported(0) || eSIM.isSupported(1) = ${ret}`;
  }

  private badgeText(): string {
    if (this.result === null) {
      return '…';
    }
    return this.result.error.length > 0 ? '调用失败' : `${this.result.deviceSupportsEsim}`;
  }

  private badgeColor(): string {
    if (this.result === null || this.result.error.length > 0) {
      return '#666666';
    }
    return this.result.deviceSupportsEsim ? '#1A7F37' : '#666666';
  }

  /** 设备信息行：机型 / 系统版本 / 包类型 */
  private deviceText(): string {
    const market: string = deviceInfo.marketName.length > 0 ? deviceInfo.marketName : deviceInfo.brand;
    const model: string = deviceInfo.productModel.length > 0 ? `（${deviceInfo.productModel}）` : '';
    return `${market}${model}`;
  }

  private osText(): string {
    const os: string = deviceInfo.osFullName.length > 0 ? deviceInfo.osFullName : deviceInfo.displayVersion;
    return `${os}（API ${deviceInfo.sdkApiVersion}）`;
  }

  private provisionText(): string {
    if (this.result === null) {
      return '';
    }
    switch (this.result.provisionType) {
      case 'debug':
        return 'Debug（调试签名）';
      case 'release':
        return 'Release（发布签名）';
      default:
        return 'unknown';
    }
  }

  private summaryText(): string {
    if (this.result === null) {
      return '';
    }
    const lines: string[] = [];
    lines.push('HarmonyOS Next eSIM Checker 检测结果');
    lines.push(`设备：${this.deviceText()}`);
    lines.push(`系统：${this.osText()}`);
    lines.push(`包类型：${this.provisionText()}`);
    lines.push(`检测时间：${new Date(this.result.checkedAt).toLocaleString()}`);
    lines.push(`结论：${this.conclusionText()}`);
    lines.push(this.expressionText());
    if (this.result.error.length > 0) {
      lines.push(`错误：${this.result.error}`);
    }
    return lines.join('\n');
  }

  private copySummary(): void {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.summaryText());
    pasteboard.getSystemPasteboard().setData(data);
    this.copied = true;
    hilog.info(DOMAIN, TAG, 'summary copied to pasteboard');
  }

  private openLink(url: string): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    ctx.startAbility({ action: 'ohos.want.action.viewData', uri: url })
      .catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'open link failed: code=%{public}d, message=%{public}s',
          err.code, err.message);
      });
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Text('HarmonyOS Next eSIM Checker')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#111111')
          .textAlign(TextAlign.Center)
        Text('调用 OpenHarmony Telephony Kit 的 eSIM.isSupported(0) || eSIM.isSupported(1) 判断本机是否支持 eSIM')
          .fontSize(13)
          .fontColor('#666666')
          .textAlign(TextAlign.Center)

        Column({ space: 8 }) {
          Text(this.conclusionText())
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.conclusionColor())
            .textAlign(TextAlign.Center)
          if (this.result !== null) {
            Text(`检测时间：${new Date(this.result.checkedAt).toLocaleTimeString()}`)
              .fontSize(12)
              .fontColor('#888888')
              .textAlign(TextAlign.Center)
            if (this.conclusionHint().length > 0) {
              Text(this.conclusionHint())
                .fontSize(12)
                .fontColor('#8A5A00')
                .textAlign(TextAlign.Center)
            }
            Text(`${this.deviceText()} · ${this.osText()}`)
              .fontSize(11)
              .fontColor('#999999')
              .textAlign(TextAlign.Center)
          }
        }
        .width('100%')
        .padding(18)
        .backgroundColor('#F5F5F5')
        .borderRadius(12)

        Column({ space: 8 }) {
          Row() {
            Text('eSIM.isSupported(0) || eSIM.isSupported(1)')
              .fontSize(13)
              .fontColor('#333333')
              .layoutWeight(1)
            Text(this.badgeText())
              .fontSize(13)
              .fontColor('#FFFFFF')
              .backgroundColor(this.badgeColor())
              .borderRadius(6)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          }
          .width('100%')
          Text('任一入参返回 true 即判定支持；|| 为短路求值，前者已为 true 时不再调用后者。')
            .fontSize(12)
            .fontColor('#888888')
            .width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor('#F5F5F5')
        .borderRadius(12)

        Row({ space: 16 }) {
          Button('重新检测')
            .layoutWeight(1)
            .enabled(this.result !== null)
            .onClick(() => {
              this.runCheck();
            })
          Button(this.copied ? '已复制 ✓' : '复制检测结果')
            .layoutWeight(1)
            .enabled(this.result !== null)
            .onClick(() => {
              this.copySummary();
            })
        }
        .width('100%')
        .padding({ left: 20, right: 20 })

        Column({ space: 4 }) {
          Text('注意：Debug 版本下 eSIM.isSupported 固定返回 false；Release 版本下根据设备实际支持情况返回。')
            .fontSize(13)
            .fontColor('#8A5A00')
            .fontWeight(FontWeight.Medium)
            .textAlign(TextAlign.Start)
          Text('请以 Release 版本（发布签名）实测结果为准；Debug 版返回 false 不能作为「本机不支持 eSIM」的依据。')
            .fontSize(12)
            .fontColor('#8A5A00')
            .textAlign(TextAlign.Start)
        }
        .width('100%')
        .padding(12)
        .backgroundColor('#FFF7E6')
        .borderRadius(10)
        .alignItems(HorizontalAlign.Start)

        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
          Text('OpenHarmony eSIM API')
            .fontSize(14)
            .fontColor('#0A59F7')
            .decoration({ type: TextDecorationType.Underline })
            .margin({ left: 10, right: 10, top: 4, bottom: 4 })
            .onClick(() => {
              this.openLink(API_URL);
            })
          Text('开发文档')
            .fontSize(14)
            .fontColor('#0A59F7')
            .decoration({ type: TextDecorationType.Underline })
            .margin({ left: 10, right: 10, top: 4, bottom: 4 })
            .onClick(() => {
              this.openLink(DOC_URL);
            })
          Text('华为支持 eSIM 机型')
            .fontSize(14)
            .fontColor('#0A59F7')
            .decoration({ type: TextDecorationType.Underline })
            .margin({ left: 10, right: 10, top: 4, bottom: 4 })
            .onClick(() => {
              this.openLink(MODELS_URL);
            })
        }
        .width('100%')

        Text('说明：isSupported 为同步接口，API 18 起，无需权限；eSIM 独立于实体 SIM 卡槽，入参 slotId 仅为接口参数，' +
          '判断整机是否支持用 isSupported(0) || isSupported(1)。' +
          'addProfile 写卡需受限权限 SET_TELEPHONY_ESIM_STATE_OPEN，本应用不调用、不声明。' +
          'getEid 等为系统接口，三方应用不可用。')
          .fontSize(12)
          .fontColor('#888888')
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .padding(20)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}
