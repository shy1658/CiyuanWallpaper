import { router } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { WallpaperItem } from '../model/WallpaperItem';
import { localResFor } from './WallpaperGrid';
import { ImageByteCache } from '../utils/ImageByteCache';
import { Logger } from '../utils/Logger';

/**
 * 单张壁纸卡片（瀑布流单元）。
 * 统一通过 http 模块下载字节 → 解码 PixelMap 渲染（而非 ArkUI Image(URL) 组件），
 * 与详情页/保存复用同一套网络栈，规避 Image 组件加载图床直链的不确定性。
 * - 本地预置图：直接渲染资源；
 * - 网络图（稳定源/易变源）：进入即按地址预下载字节并渲染；
 *   易变源（随机图/自定义随机）网格与详情用同一 URL，命中同一缓存即同一张图。
 */
@Component
export struct WallpaperCard {
  @Prop item: WallpaperItem = {
    id: '', url: '', thumbUrl: '', source: '', width: 0, height: 0, tags: [], local: false, volatile: false
  };
  @Prop index: number = 0;
  /** 预下载解码出的像素图 */
  @State pixelMap: image.PixelMap | undefined = undefined;
  /** 加载失败标记（显示可见占位，便于定位） */
  @State loadFailed: boolean = false;

  aboutToAppear(): void {
    if (!this.item.local) {
      // 预览走多候选回退链：缩略图优先，失败退原图，再退 hdslb 小图。
      // 官方源实测：thumbUrl 与 url 仅 12% 同主机，任一方都可能单独失效，
      // 只请求缩略图会让这批条目在网格里显示"加载失败"（点开却能正常显示）。
      const candidates = ImageByteCache.previewCandidates(this.item.thumbUrl, this.item.url);
      ImageByteCache.toPixelMapWithFallback(this.item.id, candidates, WallpaperCard.PREVIEW_MAX_SIDE)
        .then((pm: image.PixelMap) => {
          this.pixelMap = pm;
        })
        .catch((e: Error) => {
          this.loadFailed = true;
          Logger.e('WallpaperCard', `预览图加载失败 @ ${this.item.source}`, e);
        });
    }
  }

  /**
   * 预览解码长边上限（像素）。
   * 网格卡片实际显示宽度远小于此值，取 1600 兼顾清晰度与资源占用：
   * - 原图回退时可能达 1~10MB，全尺寸解码会超出 GPU 纹理上限而失败；
   * - 1600 长边约 6MB RGBA 内存，滚动流畅。
   * 仅影响预览渲染，保存始终使用原始字节，画质不受影响。
   */
  private static readonly PREVIEW_MAX_SIDE: number = 1600;

  private heightFor(index: number): number {
    const heights: number[] = [220, 260, 300, 240, 280, 200, 320, 250];
    return heights[index % heights.length];
  }

  build() {
    Stack({ alignContent: Alignment.BottomStart }) {
      if (this.item.local) {
        Image(localResFor(this.item.localRes))
          .width('100%')
          .height(this.heightFor(this.index))
          .objectFit(ImageFit.Cover)
          .borderRadius(14)
      } else if (this.pixelMap) {
        Image(this.pixelMap)
          .width('100%')
          .height(this.heightFor(this.index))
          .objectFit(ImageFit.Cover)
          .borderRadius(14)
      } else if (this.loadFailed) {
        // 加载失败：可见占位（不再是静默灰块，便于判断是“没图”还是“加载失败”）
        Column() {
          Text('加载失败')
            .fontSize(11)
            .fontColor($r('app.color.placeholder_text'))
        }
        .width('100%')
        .height(this.heightFor(this.index))
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.skeleton_background'))
        .borderRadius(14)
      } else {
        // 字节下载中占位
        Column()
          .width('100%')
          .height(this.heightFor(this.index))
          .backgroundColor($r('app.color.input_background'))
          .borderRadius(14)
      }
      // 底部来源标签
      Row() {
        Text(this.item.source)
          .fontSize(9)
          .fontColor('#FFFFFFFF')
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .backgroundColor($r('app.color.overlay_scrim'))
          .borderRadius(6)
          .margin({ left: 8, bottom: 8 })
      }
      .width('100%')
    }
    .width('100%')
    .onClick(() => {
      router.pushUrl({ url: 'pages/DetailPage', params: { item: JSON.stringify(this.item) } })
        .catch(() => { });
    })
  }
}
