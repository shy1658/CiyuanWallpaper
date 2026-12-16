import { image } from '@kit.ImageKit';
import { ImageByteCache } from '../utils/ImageByteCache';
import { Logger } from '../utils/Logger';

/**
 * 通用网络图片组件：通过 http 模块下载字节 → 解码 PixelMap 渲染，
 * 带多候选回退与失败占位，规避 ArkUI Image(URL) 组件加载图床直链的不确定性。
 * 供收藏列表等需要网络缩略图的场景复用。
 */
@Component
export struct NetImage {
  @Prop src: string = '';
  /** 条目 id（可选）：传入后与网格/详情共用同一次下载，保证易变源“所见即所存” */
  @Prop itemId: string = '';
  /** 回退原图地址（可选）：缩略图不可用时改用它，与网格卡片同一套回退策略 */
  @Prop fallbackUrl: string = '';
  @Prop imgWidth: Length = '100%';
  @Prop imgHeight: Length = '100%';
  @Prop imgRadius: number = 8;
  @State pixelMap: image.PixelMap | undefined = undefined;
  @State failed: boolean = false;

  aboutToAppear(): void {
    if (this.src && this.src.length > 0) {
      // 缩略图优先，失败退原图（官方源实测 thumbUrl 与 url 仅 12% 同主机，任一方都可能单独失效）
      const candidates = ImageByteCache.previewCandidates(this.src, this.fallbackUrl);
      ImageByteCache.toPixelMapWithFallback(this.itemId, candidates, NetImage.PREVIEW_MAX_SIDE)
        .then((pm: image.PixelMap) => {
          this.pixelMap = pm;
        })
        .catch((e: Error) => {
          this.failed = true;
          Logger.e('NetImage', '网络图片加载失败', e);
        });
    } else {
      this.failed = true;
    }
  }

  /** 预览解码长边上限（像素）：列表缩略图实际显示尺寸远小于此值 */
  private static readonly PREVIEW_MAX_SIDE: number = 1600;

  build() {
    if (this.pixelMap) {
      Image(this.pixelMap)
        .width(this.imgWidth)
        .height(this.imgHeight)
        .objectFit(ImageFit.Cover)
        .borderRadius(this.imgRadius)
    } else {
      Column()
        .width(this.imgWidth)
        .height(this.imgHeight)
        .backgroundColor(this.failed ? $r('app.color.skeleton_background') : $r('app.color.input_background'))
        .borderRadius(this.imgRadius)
    }
  }
}
