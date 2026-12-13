# 鸦巢 · 门别闩

「新的领地」播放 94 秒全程配乐版，播完直接进入第一天「东井的灯」。Esc、手柄 B 或右上角按钮可以跳过。沿用存档中的 prologue_seen。薇薇安和片尾歌为英文，排版按简体、繁体、英语、日语分别制作。

## 当前开场

- 游戏读 assets/cinema/unbolted.res 和 opening_music、opening_effects、opening_dialogue 三条 94 秒 MP3。原有 return_gate.png 和重逢音效仍用于实机救援。片中对白与环境音走 Signals，背景配乐走 Music。
- scripts/ui/prologue_cinematic.gd 控制播放、切换语言与跳过。engraved_opening.gd 按音频时钟驱动 12 幅画和两层着色器。四种语言共用画面，只切换字迹。减闪或减震模式保留字幕和点灯，关闭浮尘、动态雨丝、火光明灭。
- unbolted 目录保存排版、铜版画母版和声画制作代码。typeset.py 里的竖线标记停顿。仅使用游戏成品时无需安装制作工具。
- 如需重建，在 macOS 上运行 bash tools/opening/unbolted/build.sh。使用环境变量 GODOT 和 FF 指定可执行文件。需要 Godot 4.7、支持 libmp3lame 的 FFmpeg、C++17、zlib、Python 3.9–3.12、Pillow 11 和系统字体宋体、Baskerville、Hiragino Mincho ProN。脚本会写入当前的游戏片头和三条音轨。用 tests/opening_flow.tscn 检查播放器，用 tests/first_day_flow.tscn 检查救援流程。

## 历史版本 · 深渊也在凝视你

下文保留 62 秒旧剪辑和短预告片的制作记录。旧版 sound.py 会覆盖与当前版本同名的音轨，复刻时请在独立副本中运行。

旧版从「新的领地」进入互动版。开场按键为鼠标左键、E、空格、回车或手柄 A。门前无人操作时等待 7 秒。Esc、手柄 B 和右上角按钮可跳过。字幕、等待和跳过由游戏控制。宣传片独立剪辑，画面不包含操作提示。

## 画面规范

全部镜头以「月下露台」和「大宴会厅」为基准。夜景用靛蓝和淡青，角色保留酒红天鹅绒、银发与旧黄铜。每个镜头在 640×360 画布上分层合成，再按 320×180 采样。片名、道具、战斗特效与人物共享一套色表。用 48 帧代表画面提取全片的基准色，混入三成左右的基准色以保留肤色和照明渐变。成片和游戏均用整数倍最近邻放大。

- stage.py 管理布景、镜头、光雾、地面反射和天气。场景来自 assets/sprites/terrace、backgrounds 等项目内图集。
- cast.py 只从 terrace/residents.png 读取薇薇安和领主的脸、头发与服装。跑动时用 tools/pixel_art/masters/manor_walk.png 的脚步帧。嘴型读取对白振幅，眨眼和转头以角色图集的坐标定位。
- reel.py 调度镜头、四个 Boss 的部件动作、片名和两种动态强度。跨场景用玫瑰花窗、胸针、矿灯和门扉连接。地面与人物视线在四场交锋中保持连续。render 输出无损 WebP 帧，return_gate.png 是救援重逢时复用的门扉底图。
- 修改人物或全片调色后，使用干净的 W 目录重建普通和减闪帧。两次渲染共用 stage_colors.png，防止切换减闪时变色。检查门厅的对话镜头、矿井奔逃、三秒倒数和片名。旧版加载时由 opening_reel.gd 校验尺寸，兼容上一版的 640×360 资源。

## 运行与编辑

- 旧版直接使用 assets/cinema/second_moon.res 和三个 MP3 分轨。无须安装生成工具。WebP 按帧索引读取，在开启减震或减闪时使用对应的替换帧。整卷只在播放期间载入。
- 62 秒版与游戏共用 30 fps 的画面。门前暂停在 13.33 秒，三个分轨暂停，独立雨声继续。音乐走 Music 总线，音效与对白走 Signals 总线。重逢对白与倒数声音各自单独保存在 assets/audio。
- sound.py 生成音乐、音效、英文对白和口型轨道。先生成声音，再渲染画面。改动字幕时同步检查 trailer.py、游戏序幕脚本和三份本地化词典。
- 22 秒剪辑由 trailer.py 的 SHOTS 与 teaser_sound.py 共同控制。时间以 30 fps 的帧号和秒数记录。
- sources 中保留 Flow Music 的四条英文制作素材。moon 是 The Second Moon，home 是 Bring Me Home，whis 是 A Knock at Midnight，en 用了 Vivian – Come Back for Me 的换气片段。制作素材不随 Godot 游戏导出。

## 本地重建

使用 Godot 4.7、Python 3.9 至 3.12、支持 WebP 的 Pillow 11.3 和 FFmpeg。从项目根目录执行。下列命令会更新游戏的序幕资源。保持 W 指向同一处可写的临时目录。影片输出需要支持 libx264 与 AAC 的 FFmpeg。

```sh
export W="$(mktemp -d)"
export FF="ffmpeg"
export GODOT="godot"
python3 -B tools/opening/sound.py
python3 -B tools/opening/teaser_sound.py
python3 -B tools/opening/reel.py
CROW_CALM=1 python3 -B tools/opening/reel.py
cp "$W/return_gate.png" assets/cinema/return_gate.png
"$GODOT" --headless --editor --path . --import
"$GODOT" --headless --path . --script res://tools/opening/pack.gd
"$GODOT" --headless --path . --fixed-fps 60 res://tests/opening_flow.tscn
```

默认读取 macOS 的宋体、Baskerville 和 Georgia。中文字幕使用游戏的 fusion_pixel_12.ttf。可设置 CROW_FONT_DIR 指向包含 Songti.ttc、Baskerville.ttc、Georgia.ttf 的目录。

```sh
python3 -B tools/opening/trailer.py 62 zh | "$FF" -f rawvideo -pix_fmt rgb24 -s 1280x720 -r 30 -i - -i "$W/mix.wav" -pix_fmt yuv420p -c:v libx264 -crf 17 -c:a aac -b:a 256k -movflags +faststart "$W/CrowsNest-Opening-ZH.mp4"
python3 -B tools/opening/trailer.py 62 en | "$FF" -f rawvideo -pix_fmt rgb24 -s 1280x720 -r 30 -i - -i "$W/mix.wav" -pix_fmt yuv420p -c:v libx264 -crf 17 -c:a aac -b:a 256k -movflags +faststart "$W/CrowsNest-Opening-EN.mp4"
python3 -B tools/opening/trailer.py 22 en | "$FF" -f rawvideo -pix_fmt rgb24 -s 1280x720 -r 30 -i - -i "$W/teaser.wav" -pix_fmt yuv420p -c:v libx264 -crf 17 -c:a aac -b:a 256k -movflags +faststart "$W/CrowsNest-Teaser-EN.mp4"
```
