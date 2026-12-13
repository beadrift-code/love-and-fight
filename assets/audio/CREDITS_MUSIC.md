# 《鸦巢》配乐制作记录

2026 年 12 月 13 日在 Google Flow Music 中生成下列三首纯器乐曲。录音室显示的模型为 Lyria 3.5。原曲保留在创建它们的账户中，项目包含经过乐句对齐和循环处理的游戏版本。

| 位置 | 原曲及下载文件名 | 游戏文件 | 首次播放长度 | 回到 |
| --- | --- | --- | ---: | ---: |
| 主菜单 | [When the Rooks Return.m4a](https://www.flowmusic.app/song/53c825a8-54fb-4097-8c4c-0a4595ba9993) | `bgm_title.ogg` | 163.190 秒 | 3.196 秒 |
| 领主宅室内 | [A Light Left On.m4a](https://www.flowmusic.app/song/18fa7c19-07f1-4fca-8475-dc72622ad523) | `bgm_manor.ogg` | 153.507 秒 | 6.849 秒 |
| 矿井撤离阶段 | [The Last Cage.m4a](https://www.flowmusic.app/song/eb83bd08-ab0b-4ca5-8e8a-a54a77935270) | `bgm_escape.ogg` | 142.269 秒 | 20.087 秒 |

在项目根目录运行 `python3 tools/prepare_flow_loops.py <原曲目录>` 可从这三份原始 M4A 重建 44.1 kHz 双声道 Ogg Vorbis 文件。需要 FFmpeg，可通过环境变量 `FFMPEG` 指定可执行文件。保留配套的 Godot 导入文件，循环从第二遍起跳过前奏。换用其他版本的歌曲时需重新匹配乐句，不能直接沿用这些秒数。

主菜单独立播放主题曲。庄园街道沿用原有配乐，进出领主宅或参加拍卖会记住街道播放位置。矿内剩余时间到达 60 秒时切换撤离曲，先响瘴气警钟，音乐用 1.55 秒淡入。首领战优先。首领战结束后，按剩余时间和所在矿层继续选择配乐。
