# 图标

- `icon-1024.png`：App 图标母版（1024×1024，无透明通道），黑底、暖白 8 字、细方框与四角小方块，与游戏内左上角品牌标记一致。
- `make_icons.py`：生成母版与 iPhone 全部尺寸（20/29/40/60 的 @2x/@3x + 1024）。
- `preview.png`：游戏界面预览（1440×900）。

重新生成：

```bash
python Design/make_icons.py
```
