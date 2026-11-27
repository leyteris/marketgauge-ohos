/** 轻量折线图：Canvas 自绘，网格、轴标签、曲线与末点标记层级清晰。 */
import { HistoryPoint } from '../model/MarketModels';
import { Theme } from '../common/Theme';

export interface ChartSeries {
  name: string;
  color: string;
  points: HistoryPoint[];
}

@Component
export struct TrendChart {
  @Prop @Watch('redraw') series: ChartSeries[] = [];
  @Prop @Watch('redraw') field: string = 't'; // 't' 温度 / 'f' 恐慌
  @Prop chartHeight: number = 230;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasW: number = 0;
  private canvasH: number = 0;

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height(this.chartHeight)
      .backgroundColor(Theme.SURFACE)
      .border({ width: 1, color: Theme.DIVIDER })
      .borderRadius(Theme.RADIUS_MD)
      .onReady(() => {
        this.draw();
      })
      .onAreaChange((oldValue, newValue) => {
        this.canvasW = Number(newValue.width);
        this.canvasH = Number(newValue.height);
        this.draw();
      })
  }

  private redraw(): void {
    this.draw();
  }

  private draw(): void {
    const w: number = this.canvasW;
    const h: number = this.canvasH;
    if (w <= 0 || h <= 0) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.ctx;
    ctx.clearRect(0, 0, w, h);

    const padL: number = 30;
    const padR: number = 12;
    const padT: number = 14;
    const padB: number = 24;
    const cw: number = w - padL - padR;
    const ch: number = h - padT - padB;
    if (cw <= 0 || ch <= 0) {
      return;
    }

    // 网格与 0/25/50/75/100 刻度
    ctx.lineWidth = 1;
    ctx.strokeStyle = '#e9e4db';
    ctx.fillStyle = '#8c857a';
    ctx.font = '10px sans-serif';
    ctx.textAlign = 'right';
    for (let i: number = 0; i <= 4; i++) {
      const y: number = padT + ch * i / 4;
      ctx.beginPath();
      ctx.moveTo(padL, y);
      ctx.lineTo(w - padR, y);
      ctx.stroke();
      ctx.fillText(String(100 - i * 25), padL - 6, y + 3);
    }

    // 曲线与末点
    for (const series of this.series) {
      const points: HistoryPoint[] = TrendChart.downsample(series.points, 160);
      if (points.length === 0) {
        continue;
      }
      ctx.strokeStyle = series.color;
      ctx.lineWidth = 1.8;
      ctx.beginPath();
      let started: boolean = false;
      let lastX: number = 0;
      let lastY: number = 0;
      for (let i: number = 0; i < points.length; i++) {
        const value: number | null = this.field === 'f' ? points[i].f : points[i].t;
        if (value === null || value === undefined) {
          started = false;
          continue;
        }
        const x: number = padL + (points.length === 1 ? 0 : cw * i / (points.length - 1));
        const y: number = padT + ch * (1 - Math.max(0, Math.min(100, value)) / 100);
        if (!started) {
          ctx.moveTo(x, y);
          started = true;
        } else {
          ctx.lineTo(x, y);
        }
        lastX = x;
        lastY = y;
      }
      ctx.stroke();
      ctx.fillStyle = series.color;
      ctx.beginPath();
      ctx.arc(lastX, lastY, 2.5, 0, Math.PI * 2);
      ctx.fill();
    }

    // 起止日期
    if (this.series.length > 0 && this.series[0].points.length > 0) {
      const all: HistoryPoint[] = this.series[0].points;
      ctx.fillStyle = '#8c857a';
      ctx.textAlign = 'left';
      ctx.fillText(all[0].d.slice(5), padL, h - 6);
      ctx.textAlign = 'right';
      ctx.fillText(all[all.length - 1].d.slice(5), w - padR, h - 6);
    }
  }

  private static downsample(points: HistoryPoint[], max: number): HistoryPoint[] {
    if (points.length <= max) {
      return points;
    }
    const result: HistoryPoint[] = [];
    const step: number = (points.length - 1) / (max - 1);
    for (let i: number = 0; i < max; i++) {
      result.push(points[Math.round(i * step)]);
    }
    return result;
  }
}
