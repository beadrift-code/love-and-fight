# 鸦巢音效目录与来源

## 近战与首领战

在工程根目录运行 `python3 tools/render_impacts.py` 和 `python3 tools/render_arena.py`，分别重建 17 条命中音和 15 条首领音效。两个脚本共用 `render_signals.py` 的合成器。输出为单声道、44.1 kHz、16 位 PCM。保留本目录中既有采样的来源和许可，未引入新的外部录音。

| 文件名（省略 sfx_ 与 .wav） | 条数 | 设计及触发 |
| --- | ---: | --- |
| `impact_cut_01…03`、`impact_pierce_01…02`、`impact_bash` | 6 | 普通斩击、短刺、盾击。斩击与短刺按连击轻微升调 |
| `impact_chop_01…02`、`impact_crush_01…02` | 4 | 重劈保留短促刮擦，钝击保留较长的低频振动 |
| `impact_crit`、`impact_break`、`impact_shatter`、`impact_stun`、`impact_stagger`、`impact_finish`、`impact_execute` | 7 | 暴击、普通与重击的破甲、硬直、处决。每次只选一个主体音 |
| `arena_guard_*`、`arena_hit_*`、`arena_strike_*` | 12 | 织影蛛后 silk、腐菌巨像 spore、猩红大公爵 blood、深渊守坛骑士 storm 各有格挡声、受击回响和大招落点声 |
| `arena_core_01…02`、`arena_fall` | 3 | 核心暴露后命中轮换两种碎响，击倒声在致命一击后 44 毫秒开始 |

近战主体来自 `hit`、`heavy_hit`、`execute`、`heavy_execute`、`heavy_stagger`、`stagger_break`、`heavy_shatter`、`armor` 系列以及 `crate_smash`、`mine_rock` 等原始录音。首领音效再加入项目中的骨片、蛛丝、菌孢、铠甲、雷击和吼声片段。生成脚本列出各层的原始文件名、截取点与衰减。

首次近战接触时，当前挥击余音降低 7 dB。空挥和其他角色的声音保持原音量。每次切换阶段仍按游戏原有时间点触发。首领大招和重击可短暂压低音乐，危险预警与受伤提示的播放优先级更高。

## 宅内生活和矿层材质

`python3 tools/render_foley.py` 可在本地重建这 32 个原创音频文件。合成器沿用 `tools/render_signals.py` 的木质共振、短反射、噪声滤波和瞬态模型。没有外部采样。除 `amb_manor.wav` 外，下表省略文件名前缀 `sfx_` 和编号后缀。

| 名称 | 文件数 | 用途 |
| --- | ---: | --- |
| `amb_manor.wav`、`room_latch` | 2 | 室内空气声正向循环，进出宅门触发锁舌声 |
| `room_floor`、`room_seat`、`room_embers` | 7 | 室内走动、椅子受力、壁炉及炭盆余火。地毯会减弱脚步声 |
| `room_vivian`、`room_arachne`、`room_luna`、`room_ignis`、`room_celine` | 10 | 每名住客两种变化。分别对应藏酒柜、纺丝机、药剂架、藏币匣、星图长桌。到达家具后播放 |
| `step_loam`、`dig_soil`、`dig_crystal` | 9 | 草土及菌岩脚步、松土挖掘、黑曜石与晶矿开裂 |
| `dig_denied`、`dig_scatter` | 4 | 镐力不足、矿石击碎后的散落声 |

新配乐的生成来源和循环位置见 [配乐记录](CREDITS_MUSIC.md)。

## 矿渊预警、撤离和庄园心愿

在项目根目录运行 `python3 tools/render_signals.py` 可重建以下 20 段音效。均为项目原创，使用固定种子的噪声、滤波、衰减共振和短反射合成，不使用外部采样。输出格式为 44.1 kHz、16 位单声道 PCM。表中省略文件名前缀 `sfx_` 和后缀 `.wav`。

| 场合 | 文件 | 触发时机 |
| --- | --- | --- |
| 瘴气 | `miasma_far`、`miasma_near`、`miasma_surge` | 剩余三分钟、一分钟、倒灌开始。跨过多档只播放最紧急的一档。 |
| 战斗 | `storm_warning`、`core_open`、`plate_fail` | 落雷前、首领露出核心、玩家护甲破损。 |
| 契约 | `pact_leap_01`、`pact_leap_02` | 薇薇安契约的空中跳跃。 |
| 撤离 | `extract_tick`、`extract_break`、`extract_done`、`raid_lost` | 最后三秒、进度实际中断、撤离成功、失利。 |
| 庄园 | `sold`、`unsold`、`exhibit` | 成交、流拍、陈列。 |
| 心愿 | `wish_vivian`、`wish_arachne`、`wish_luna`、`wish_ignis`、`wish_celine` | 心愿物交付成功后播放。五段旋律以陈列音的 D、F、A 为共同动机。 |

本次新增 15 段，重制了 `storm_warning`、`extract_tick`、`extract_done`、`sold`、`unsold` 五段。同名旧版在后文保留来源记录。

## 首日引导新增音效

- `sfx_safe_lock.wav` 用两次短促的金属共振和滤波噪声合成锁扣声，用于任务晶核放入随身安全箱。
- `sfx_curio.wav` 用分层衰减的钟琴泛音合成上行和弦，用于首次回收成交后的鉴定揭晓。

两段均为本项目原创合成音，44.1 kHz、16 位单声道，无外部采样。

## 矿井战斗拟音

本组沿用下方 Sonniss GameAudioGDC 许可。近战按轻刃、长柄、重挥与链枷剪出不同的起音和长度。拉弓与近战各有发力和就绪声，重击在伤害结算时选择普通命中、破甲、失衡或处决的录音。参战者共用同一套矿井音乐和音效音量设置。

| 来源与分卷 | 原录音 | 游戏用途 |
| --- | --- | --- |
| SoundBits · Just Whoosh 3 / Whoosh Essentials，2016 第 5 卷 | `Swoosh_Rope_Whip_075`、`Whoosh_Cloth_Leather_Fight_174`、`Whoosh_Rod_Pole_022` | 刀剑与长柄破风、衣袖发力、飞刀、蛛丝、蝠翼 |
| SoundBits · Just Gore / Add On，同卷 | `Stab_Punch_Hit_136`、`Crunch_Rip_024` | 重击的低频撞击、破韧、处决和孢子囊破裂 |
| SoundBits · Screams & Shouts 2 / Monsters，同卷 | `Monster_Roar_Growl_009`、`Monster_Struggle_Grunt_240` | 敌方喉音、唤魔师咏唱、菌岩巨像和守坛骑士的起手 |
| MatiasMacSD · CREATURES ZONE，2017 第 5 卷 | `Creature_Dragon_Roar_01`、`Creature_Monster_Attack_09` | 转阶段吼声、蛛后、猩红公爵和符文发射 |
| Eiravaein Works · Nocked，2019 第 2 卷 | `Nocked,archery,crossbow1,composite,string,functions,bolt,slideintorest,set,drag,nock,remove,clatter,alt`、`Nocked,archery,firing,loose,crossbow1,carbonbolt,atbow,snap,buzz,airy,bright,alt` | 拉弦、松弦、弩机与盾卫的铆钉 |
| Audiobeast · The London Warehouse Firearms Library，2016 第 1 卷 | `Audiobeast_Small_Room_H&K_416_5.56_Assault_Rifle_05m_LS5_001_Single_Shot_x1` | 火器的击发瞬态、短筒炮和落雷的冲击层 |

金属、链甲、铁砧、岩块和木头叠层取自下一节登记的同批来源。最终音效随游戏及同步实机演示使用。

## Sonniss 拟音与历史版本

以下 12 个游戏音效使用 [Sonniss GameAudioGDC 官方合集](https://sonniss.com/gameaudiogdc/) 的 9 段原始素材。通过 [GitHub 文件索引](https://github.com/yansixing/gdc-bundle-finder) 定位年份与分卷，从官方页面所列镜像取样并核对 ZIP 条目。项目内使用裁切、调速、调整立体声宽度与叠层后的版本。下表优先于后文的历史配方。

| 游戏声音 | 提供者、年份与卷号 | 源文件 |
| --- | --- | --- |
| 普通岩石两种、碎矿 | Alexander Kopeikin · *Rocks*，2016 第 1 卷；Mechanical Wave · *Rock, Brick and Dirt – Part 02*，2017 第 5 卷 | `rock impact medium 26.wav`、`rock tumble down debris long 06.wav`、`Hit Rock into Gravel_RBDII 06.wav` |
| 矿脉两种、工坊打铁 | 矿脉取上述石击叠入 Mononeshot · *MEDIEVAL, Smithy*，2017 第 5 卷；打铁取同卷单击 | `MEDIEVAL, Smithy - 08 - Anvil hits - Tree hits.wav` |
| 护甲格挡、半穿、破甲、完美弹反 | Double Trouble Audio · *Medieval Armor and Impacts*，2017 第 3 卷 | `Plate_Impact_Hard_02.wav`、`Chainmail_Impact_Hard_03.wav`、`Weapon_Impact_Parry_01.wav` |
| 旧版拍卖成交和流拍（已替换） | Wav Junction Sound Effects · *Tools*，2020 第 14 卷；Double Trouble Audio · *Wood Impacts and Debris*，2017 第 3 卷 | `0005_Hammer_on_Wood.wav`、`Impacts Hard - Short Wobbly Tail 01.wav` |

本组依据下载时的 [GameAudioGDC 许可 v2.0](https://sonniss.com/gdc-bundle-license/) 用于游戏及同步演示。授权允许在商业游戏中使用和修改；原始和改编录音均不可作为独立音效素材再分发，团队成员可在本项目内协作。其余来源的授权见各自条目。

- `sfx_reforge.wav` 用于重铸完成。落锤由 Mononeshot 的 `MEDIEVAL, Smithy - 08 - Anvil hits - Tree hits.wav` 与 Double Trouble Audio 的 `Plate_Impact_Hard_02.wav` 叠成，开头的轻敲取自 Wav Junction 的 `0005_Hammer_on_Wood.wav`。沿用上表的 Sonniss 分卷及授权。

## 柜台、背包、工坊与护甲拟音初版

本批使用 Kenney 的 [RPG Audio](https://kenney.nl/assets/rpg-audio) 和 [Impact Sounds](https://kenney.nl/assets/impact-sounds)。两包均标注 [CC0](https://creativecommons.org/publicdomain/zero/1.0/)。取样来自 [GitHub 固定版本](https://github.com/Mcamento8/open-game-sfx-index/tree/34bbe8b525b5ceff3804915ea745532af11f6055/audio)，23 个源文件均与该版本的 Git blob 哈希一致。游戏内文件采用单声道 44.1 kHz PCM，裁去首尾静音，依用途调整音高、尾音或叠层。表内省略游戏文件的 `sfx_` 前缀与源文件的 `.ogg` 后缀。

| 游戏文件 | 玩家听到的操作 | 原始录音 |
| --- | --- | --- |
| pack_01、pack_02 | 背包移动、旋转、合堆 | handleSmallLeather、handleSmallLeather2 |
| fit | 装卸配件、扣上装备 | metalLatch、clothBelt |
| reject | 无效放置 | impactSoft_medium_000 |
| page_01、page_02 | 翻拍品目录 | bookFlip1、bookFlip2 |
| auction_open | 拍卖开场 | impactBell_heavy_000 |
| bid | 一笔真实报价入账 | impactWood_light_000 |
| sold | 成交双槌 | impactWood_heavy_000、impactWood_medium_000 |
| unsold | 流拍单槌 | impactWood_medium_000、impactSoft_medium_000 |
| lens | 开始查看鉴定痕迹 | cloth1、metalClick |
| clue | 发现有效线索 | impactGlass_light_000 |
| appraised | 最终验货揭晓 | bookClose、impactGlass_light_000 |
| armor_block | 护甲挡下攻击 | impactPlate_heavy_000 |
| armor_graze | 部分穿透 | impactPunch_medium_000、impactMetal_light_000 |
| armor_break | 护甲破碎 | impactMetal_heavy_000、impactPlate_light_000、metalLatch |
| forge | 重铸、制作 | impactMining_000、impactMetal_light_000 |
| gate | 石门、撤离闸启动 | metalLatch、creak2 |
| unlock | 撬锁、保险箱开锁 | metalClick、metalLatch |
| storm_warning | 深渊守卫锁定落雷位置 | impactPlate_light_000 |
| treasure | 六阶藏品首次揭晓 | handleCoins2、impactGlass_light_000、impactBell_heavy_000 |
| affection | 约会、好感提升、入驻 | impactGlass_light_000 |

### 矿道与柜台的重量感

在原录音上增加以下材质层。石面、木台和金属使用各自的共振，落槌的两次撞击分别对齐。翻页、镜片和线索提示保留短促的起音。此次补层均来自上列固定版本的 Kenney Impact Sounds。

| 游戏文件 | 增加的录音 |
| --- | --- |
| mine_rock_01、mine_rock_02、mine_break | impactMining_000；碎矿另加 impactPunch_medium_000 |
| armor_block、forge | impactMetal_heavy_000 |
| armor_break、armor_graze | impactPunch_medium_000；破甲另加 impactMetal_heavy_000 |
| sold、unsold、gate | impactWood_heavy_000 |
| bid | impactWood_medium_000 |
| pack_01、pack_02、appraised | impactSoft_medium_000 |
| treasure | 末音加入降一个八度的 impactBell_heavy_000 |

SFX 总线在 100 Hz 和 320 Hz 分别提升 2.4 dB 和 2 dB，配合并行压缩抬高声音主体。音乐单独进入主输出，音量滑块继续控制各自的总线。

### 竖井调度、撤离回执与历史旧音 CC0 全量替换

原振荡器合成的 7 条 UI/竖井音（`sfx_lift_selector`、`sfx_lift_latch`、`sfx_lift_descent`、`sfx_survey_pin`、`sfx_haul_return`、`sfx_menu_tune`、`sfx_menu_return`），以及原 LibreQuake/Red Eclipse 遗留的 9 条旧音（`sfx_rummage`、`sfx_arcane`、`sfx_devour`、`sfx_explosion`、`sfx_ricochet`、`sfx_reload`、`sfx_reveal`、`sfx_reveal_high`、`sfx_crate_smash`），现已全部替换为上列同一固定版本 Kenney **RPG Audio / Impact Sounds（CC0 1.0）** 真实录制素材叠层，统一为单声道 44.1 kHz 16-bit PCM，峰值控制于 -1.8 dBFS、零削波。同时已清理爆音冗余旧底（`sfx_hit.wav`、`sfx_slash.wav`、`sfx_step.ogg`）与未调用的科幻/现代枪孤儿文件，并在矿洞 Boss 战中正式接入 `bgm_boss.wav`。

## 播放与验收

- 普通格子操作使用短拟音。钱币声用于资金变化，脚步声按实际地面位移触发。角色受伤、Boss 预警、完美弹反和珍稀揭晓可使用预留声部。
- 单次命中按处决、破甲、失衡、格挡、部分穿透、暴击、普通命中的顺序选择一个主声。距离衰减仍由场景事件决定。
- 音量设置调节 Music 与 SFX 两条总线，主输出限制在 −1 dB。常规回归会加载新素材并测试变体、冷却、声部池及即时静音。
- 试听可通过环境变量 `LAF_SFX_PREVIEW` 指定输出 WAV 的绝对路径，再运行 `res://tests/audio_rehearsal.tscn`。每个事件间隔约 0.75 秒。

## 历史素材登记

以下保留项目原有来源记录。本次逐件核对范围为上表所列新增拟音。

1. **LibreQuake** (https://github.com/MissLav/LibreQuake) — **BSD-3-Clause 开源协议**
   - 枪声 (`sfx_gunshot.wav`)、消音射击 (`sfx_silenced.wav`)、换弹 (`sfx_reload.wav`)、近战斩击 (`sfx_slash.wav`)、命中受击 (`sfx_hit.wav`)、金属弹反 (`sfx_parry.wav`)、护甲跳弹 (`sfx_ricochet.wav`)、油桶爆炸 (`sfx_explosion.wav`)、高压雷电 (`sfx_shock.wav`)、吞噬 (`sfx_devour.wav`)、秘法 (`sfx_arcane.wav`)、开箱门闩 (`sfx_rummage.wav`)、拾取 (`sfx_reveal.wav`)。
2. **Red Eclipse Sounds** (https://github.com/redeclipse/sounds) — **CC-BY-SA 3.0 协议**
   - 石板脚步 (`sfx_step.ogg`)、腐酸腐蚀 (`sfx_acid.ogg`)、高压蒸汽 (`sfx_steam.ogg`)、货箱砸碎 (`sfx_crate_smash.ogg`)、出大金奖励 (`sfx_reveal_high.ogg`)。
3. **wyzowl/sfx-kit** (https://github.com/wyzowl/sfx-kit) — **CC0 1.0 Public Domain**
   - 钱币倾泻 (`sfx_coin.wav`)、铜铃 (`sfx_bell.wav`)。
4. **OpenGameArt 真实录制纯干声 CC0 音效库（仅做 0ms 静音裁切与峰值归一，零虚假混响）** — **全部 CC0 1.0 Public Domain**
   - **Fantozzi's Footsteps (Grass/Sand & Stone)** (https://opengameart.org/content/fantozzis-footsteps-grasssand-stone)：真实石板/沙土靴步 (`sfx_step_01..04`、`sfx_land_light`、`sfx_land_heavy`、`sfx_meteor_slam`)。
   - **RPG Sound Pack by artisticdude** (https://opengameart.org/content/rpg-sound-pack)：真实拔刀/挥剑/布甲跳跃翻滚/铁链钩爪/药水瓶/金属弹反鸣响/开箱/UI 点击 (`sfx_jump`、`sfx_dodge`、`sfx_weapon_swap`、`sfx_grapple_*`、`sfx_slash_01..03`、`sfx_parry_perfect`、`sfx_stagger_break`、`sfx_heal`、`sfx_mine_rock_*`、`sfx_place_*`、`sfx_chest_open`、`sfx_ui_click`)，以及史莱姆/甲虫/兽吼/巨人怪物拟声 (`sfx_mob_*`、`sfx_boss_attack`)。
   - **Swishes Sound Pack** (https://opengameart.org/content/swishes-sound-pack)：真实挥击破风干声 (`sfx_slash_light_01..03`、`sfx_spear_thrust`、`sfx_whip_crack`、`sfx_heavy_swing_01..02`)。
   - **5 Hit Sounds (+ Dying)** (https://opengameart.org/content/5-hit-sounds-dying)：干脆动作受击/暴击/处决/受伤 (`sfx_hit_01..03`、`sfx_hit_crit`、`sfx_execute`、`sfx_player_hurt_01..02`、`sfx_mine_break`)。
   - **Monster Sound Pack Volume 1/2 by Ogrebane** (https://opengameart.org/content/monster-sound-pack-volume-1)：Boss 咆哮与倒地 (`sfx_boss_roar`、`sfx_boss_die`)。
5. **背景音乐 (BGM)**
   - `bgm_hub.wav`：用户账号在 Google Flow Music 生成。
   - `bgm_raid.wav`、`bgm_boss.wav`：用户自主提供。

### 拍卖报告与回收日结

- `sfx_counter_unfold.wav` 使用 Beussa 在 Freesound 发布的 [Page turned（749880）](https://freesound.org/people/Beussa/sounds/749880/)，作品标注 CC0。采用公开的高质量 Ogg 试听版，裁去首尾静音，转为单声道 44.1 kHz PCM。

## 战斗、弓弩与移动拟音全量重制（100% 纯 CC0 1.0 Public Domain 实录母带）

以下 **53 条**核心近战、远程弓弩、重武、破韧处决、护甲弹反、受击与脚步落地音效，全部经过三轮人工试听筛选与实机混音频段精调，**100% 采用 CC0 1.0 Universal（公有领域，无任何附加限制，可直接用于 Steam 商业发行）** 专业拟音工作室实录素材，零合成器噪音、零 `dynaudnorm` 动态抽吸失真，统一输出为单声道 44.1 kHz 16-bit PCM WAV：

- **刀剑、轻刃、弯刀、匕首、长枪、大剑、战斧、重锤、盾击与连枷挥击**（`sfx_slash_01..03`、`sfx_slash_light_01..03`、`sfx_wpn_blade_swing`、`sfx_wpn_dagger_swing`、`sfx_spear_thrust`、`sfx_heavy_swing_01..02`、`sfx_wpn_axe_swing`、`sfx_wpn_mace_swing`、`sfx_shield_swing`、`sfx_chain_swing`）：Freesound CC0 `Wenpire · Slash1 (574821)`、`Danjocross · Clean fast Swoosh (507466)`、`velcronator · Whoosh 03 (733890)`、`EminYILDIRIM · Combat Whooshes (535359)`、`ethanchase7744 · sword slash (441666)`、`DigPro120 · Arrows Fly By (394004)`、`Sadiquecat · Stick Reverse Whooshes (802449)`、`Nox_Sound · Foley_Clothes_Jacket_Whoosh (495390)`，以及 Soundkit CC0 `light-rope-whoosh` / `bamboo-swing-transition` 与 OpenGameArt `Ogrebane` CC0 `swish_2`。
- **利刃斩肉、穿刺、暴击、重劈、钝击、破韧失衡、处决与角色受击**（`sfx_hit_01..03`、`sfx_hit_pierce`、`sfx_hit_crit`、`sfx_heavy_hit_01..02`、`sfx_hit_blunt`、`sfx_stagger_break`、`sfx_heavy_stagger`、`sfx_execute`、`sfx_heavy_execute`、`sfx_player_hurt_01..02`）：Freesound CC0 `sillygrizzlies · Flesh Slice and Slash (635046)`、`NeoSpica · Slicing through flesh (504615)`、`Kreastricon62 · Bloody Blade (323525)`、`Glitchedtones · Freezer Ice Stab Knife 06 (380271)`、`EminYILDIRIM · Lettuce Crushing Gore Sound (535360)`，Warfork CC0 `blade_hitflsh1..3`，Kenney RPG Audio CC0 `chop` 与 `bb - Toolbox Rummaging` CC0 `Good Thunk`（2.4 kHz 频段避让处理，确保高速连斩时挥刀破风与切肉入肉层次分明）。
- **拉弓上弦、短弓、重型战长弓、哥特重弩与箭矢命中**（`sfx_draw_string`、`sfx_string_ready`、`sfx_brace`、`sfx_wpn_shortbow`、`sfx_bow_loose`、`sfx_wpn_longbow`、`sfx_crossbow`、`sfx_hit_arrow`）：Freesound CC0 `saturdaysoundguy · Arrow Loose (394185)`、`matthewHoldenSound · OWI_Bow string thwang (542559)` / `OWI_Bow String 2 (542517)`、`EminYILDIRIM · Bow Loading (536067)` / `Bow Impact (536066)`、`MadPanCake · Loading a Ballista (660765)`、`spookymodem · Crossbow Shot (249810)`、`LeMudCrab · Crossbow Shot (163453)`、`cyoung510 · arrow_.hits_target (521242)`，以及 OpenGameArt `Ogrebane` CC0 `Bow.wav`。
- **护甲擦挂、格挡、破甲、重击碎甲、锻钢弹反、闪避翻滚与蓄力就绪**（`sfx_armor_graze`、`sfx_armor_block`、`sfx_armor_break`、`sfx_heavy_shatter`、`sfx_parry`、`sfx_parry_perfect`、`sfx_dodge`、`sfx_weapon_ready`）：Freesound CC0 `velcronator · Sword Impact (733887)`、`Nox_Sound · Foley_Object_Toolbox_Metal_Drop (556648)` / `Foley_Clothes_Jacket_Whoosh (495390)`、`JohnBuhr · Sword_Clash 7 (326868)`、`Amaiguri · SwordClash (518992)`、`Christopherderp · Swords Clash High Quality #3 (364531)`。
- **地牢石地/庄园木地皮革靴步与落地**（`sfx_step_01..04`、`sfx_step_wood_01..02`、`sfx_land_light`、`sfx_land_heavy`；跳跃对标《泰拉瑞亚》采用无声轻盈起跳）：Freesound CC0 专业拟音工作室 `Nox_Sound` 实录 `Footsteps_Boots_Gritty_Ground (530589)`、`Footsteps_Mountain_Boots_Rock_Jump_Sequence (558477)`、`Footsteps_Wood_Walk_Mono (543685)`（64–67 ms 微瞬态精裁，清脆干爽、零纸盒敲击感）。

## 拍卖大厅

`amb_auction_hall.ogg` 使用 CHallSmith 在 Freesound 发布的 [USC Busy Reception Hall, Distant Walla](https://freesound.org/people/CHallSmith/sounds/870659/)与 brunoboselli 的 [Generic Interior Walla](https://freesound.org/people/brunoboselli/sounds/757318/)，两者均为 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)。远景用大厅录音的两个不同段落，第二层稍降调并交换声道。近景加入交谈，削弱低频震动和语音高频，交叉淡化为 27 秒立体声循环。仅在拍卖行打开时播放，跟随环境声总线。

`sfx_sold.wav` 与 `sfx_unsold.wav` 使用 Stefan021 的 [Wooden Gavel Hits](https://freesound.org/people/Stefan021/sounds/798872/) 和 Moulaythami 的 [Judge Hammer Courtroom](https://freesound.org/people/Moulaythami/sounds/735101/)，均为 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)。从不同单击中截取木槌和响板，分频叠加，稍微降调并加入左右墙面反射。成交重音在 122 毫秒处，流拍采用收短的暗音。

## 回收小屋揭晓

用 `python3 tools/render_gatehouse.py` 重建四条原创合成音，沿用项目的 `render_signals.py`，无外部采样。双珍先响一声上扬的金属颤音（counter_glint），第二件出现时叠入双钟与散币（counter_twins）。压价翻盘用由低到高的硬币弹跳（counter_flip），大亏用低沉木响与逐渐停下的碎响（counter_loss）。四条均随界面音量调节。

## 拍卖厅竞价与落槌

运行 `python3 tools/render_auction.py` 重建六条原创合成音。争抢（auction_rush）用三记递进的敲桌声，追价（auction_wait）用两次闷响，接价（auction_answer）用上扬的短钟。撤标（auction_break）用撕裂与坠落声，无人应价（auction_empty）用空厅低鸣，高价成交（auction_gilt）用和弦与散币。落槌录音仍由游戏单独播放，合成层未使用外部采样。
