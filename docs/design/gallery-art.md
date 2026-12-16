# 装备图与宅内换装

装备栏、背包和检视卡共用物品编号。小格从一张透明图集裁取，长条形装备使用更长的画幅，检视卡按等比缩放单独的图。重新绘制时从原始检视母图开始，避免多次压缩。头饰、胸甲、护腿、背包和胸挂按穿戴图的染色表校色，彩色宝石和灯玻璃单独保留。

庄园领主使用五个基本方向。朝左的三个方向在整个人物合成后镜像，所以头饰、肩部、靴子和行囊总是一起转向。侧面头部直接使用战斗版待机帧，正背面按同一顶头饰的轮廓、面罩和用色绘制。住民沿用原画中的玫瑰、蛛足、角、提灯和透明裙摆，换步时保持同一张脸。坐下时以椅面的髋部锚点定位，收起背包，最后绘制椅子扶手。宅内不展示手持装备。

## 重新生成

从项目根目录执行。GODOT_BIN 可设为本机的 Godot 4.7 可执行文件路径。穿戴图和领主基础图须先就绪。

```sh
node tools/pixel_art/gallery.mjs
node tools/pixel_art/manor_cast.mjs
"${GODOT_BIN:-godot}" --headless --import
"${GODOT_BIN:-godot}" --headless res://tests/armor_flow.tscn
"${GODOT_BIN:-godot}" --headless res://tests/manor_interior_test.tscn
```

原始检视图位于 assets/sprites/items/inspection，游戏实际使用的装备图位于 assets/sprites/items/gallery。图集坐标由 scripts/data/gallery_regions.json 记录。人物图集为 assets/sprites/characters/hall_*.png。当前版本的来源、尺寸、文件摘要和检查结果见 [资源清单](gallery.manifest.json)。
