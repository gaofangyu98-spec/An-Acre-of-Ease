# 《一亩闲》v0.2.0 · 草帽与田间小路

`TASK-020-ART-V020-PLACEHOLDER` · YiMuXian-Art · **TEMP_PLACEHOLDER**

## 接入速查

共 **26 张原创占位 PNG**，不是正式资源。命名 `res://assets/placeholders/v020/ph_<ID>.png`。全为 8 位/通道 RGBA，无损；按 Nearest 采样、关闭 Mipmap、保留透明边距，不裁切。每张的 PNG 文本块含 `Status=TEMP_PLACEHOLDER`、`Source`、`AssetID`、`Pivot`，这些是源图说明，不要求运行时读取。

- **小人**：四向静止单图、四向行走横条，每帧 64×64。所有帧的脚底枢轴均为 `(32,54)`，靴底下方有半透明接地影。若将角色世界点对应到该枢轴，绘图左上角为角色点减 `(32,54)`；居中精灵则偏移 `(0,-22)`。不要按整条宽度居中。交互和碰撞仍以角色的逻辑中心计算，不读动画像素。
- **步态**：每方向条带左起第 0、1、2、3 帧（跨步、收步、反侧跨步、收步），无间距，矩形依次为 `(0,0,64,64)`、`(64,0,64,64)`、`(128,0,64,64)`、`(192,0,64,64)`。移动时建议 8 FPS 循环，停步回同方向静止图；初始向右。姿态、朝向和位置不写入存档。
- **地图**：只有两张草地是满幅不透明底图。先铺草地，后画透明道路和围栏。端口 `N/E/S/W` 分别为上/右/下/左，转角默认接右、下（`ES`），各向由中心绕 90° 整数倍转向；路端默认接上（`N`）。丁字路先铺指向支路的路端、再叠直道。相邻图块用同一整数网格定位。所有图块的 `(32,32)` 对应所在格中心。
- **农田**：三种土壤图择一，湿土来自 `watered_today`，不是新增土壤枚举。已种植地块按 `growth_days=0..2` 直接叠用既有 [种子](<../ph_radish_stage_00.png>)、[幼苗](<../ph_radish_stage_01.png>)、[成熟](<../ph_radish_stage_02.png>)；未扩建地块用草地 → 田埂 → [锁](<../ph_locked.png>)。不更名或复制 v0.1.0 源图。工具和成功特效沿用[原清单](<../manifest.md>)。只在当前单一目标叠加金色选框，锁定地块仍应保留锁。
- **提示**：96×96 的环心 `(48,48)` 与目标格中心重合；叠图左上角相对地块左上角为 `(-16,-16)`。环只表示当前目标，不代表 80 px 交互半径，不能拿环的视觉边缘判定距离。键帽未烘焙字，`E` 由客户端绘制；“空格”可在提示行另排或扩宽键帽。苗芽指针可置于目标上方，避免挡住作物和小人，在视口边缘避让 UI。

## 逐图清单

| ID / PNG | 像素尺寸 | 功能与使用位置 | 替换时保留 |
|---|---:|---|---|
| [player_idle_down](<ph_player_idle_down.png>) | 64×64 | 玩家向下静止 | 脚底、正脸 |
| [player_idle_up](<ph_player_idle_up.png>) | 64×64 | 玩家向上静止 | 脚底、背包 |
| [player_idle_left](<ph_player_idle_left.png>) | 64×64 | 玩家向左静止 | 脚底、侧脸向左 |
| [player_idle_right](<ph_player_idle_right.png>) | 64×64 | 玩家向右静止、出生帧 | 脚底、侧脸向右 |
| [player_walk_down](<ph_player_walk_down.png>) | 256×64 | 玩家向下行走 | 4 帧、同静止枢轴 |
| [player_walk_up](<ph_player_walk_up.png>) | 256×64 | 玩家向上行走 | 4 帧、同静止枢轴 |
| [player_walk_left](<ph_player_walk_left.png>) | 256×64 | 玩家向左行走 | 4 帧、同静止枢轴 |
| [player_walk_right](<ph_player_walk_right.png>) | 256×64 | 玩家向右行走 | 4 帧、同静止枢轴 |
| [map_ground_grass_a](<ph_map_ground_grass_a.png>) | 64×64 | 农场草地底色 | 满幅、四边匹配 B |
| [map_ground_grass_b](<ph_map_ground_grass_b.png>) | 64×64 | 小花草地变化 | 满幅、四边匹配 A |
| [map_path_straight_h](<ph_map_path_straight_h.png>) | 64×64 | 农田上下横路 | `WE`，透明外缘 |
| [map_path_straight_v](<ph_map_path_straight_v.png>) | 64×64 | 田列外侧及列间纵路 | `NS`，透明外缘 |
| [map_path_corner](<ph_map_path_corner.png>) | 64×64 | 小路弯角 | `ES`，中心旋转 |
| [map_path_end](<ph_map_path_end.png>) | 64×64 | 路端或丁字支路底层 | `N`，中心旋转 |
| [map_boundary_fence_h](<ph_map_boundary_fence_h.png>) | 64×64 | 地图上、下边界 | `WE`，双轨木篱 |
| [map_boundary_fence_v](<ph_map_boundary_fence_v.png>) | 64×64 | 地图左、右边界 | `NS`，双轨木篱 |
| [map_boundary_fence_corner](<ph_map_boundary_fence_corner.png>) | 64×64 | 地图四角 | `ES`，与直段同宽 |
| [map_obstacle_rock](<ph_map_obstacle_rock.png>) | 64×64 | 备用苔石图；当前布局不新增障碍 | 不占田间通路，不自动生成碰撞 |
| [farm_plot_untilled](<ph_farm_plot_untilled.png>) | 64×64 | 开放未耕地块 | 浅土、石粒、细草 |
| [farm_plot_tilled](<ph_farm_plot_tilled.png>) | 64×64 | 已锄地或收获后的干土 | 纵垄与湿土对齐 |
| [farm_plot_watered](<ph_farm_plot_watered.png>) | 64×64 | 当天浇水的地块 | 深土与浅青水光 |
| [farm_plot_edge](<ph_farm_plot_edge.png>) | 64×64 | 锁地田埂 | 透明中心，位于锁下 |
| [farm_plot_selection](<ph_farm_plot_selection.png>) | 64×64 | 当前目标的亮角框 | 中心透明，不盖住作物 |
| [farm_interact_ring](<ph_farm_interact_ring.png>) | 96×96 | 当前目标外围光环 | 中心 `(48,48)`，不参与距离判定 |
| [interact_keycap](<ph_interact_keycap.png>) | 32×32 | 交互键帽底板 | 中心留白，文字动态排版 |
| [interact_near_field](<ph_interact_near_field.png>) | 32×32 | 农田邻近提示指针 | 苗芽图案，尖端向下 |

## 来源、替换与验证边界

- 用 Pillow 按原创像素轮廓、色板与逐帧姿态绘制，未引入第三方游戏图像或字体。供《一亩闲》使用、修改、替换与本地试玩打包；本文件不授予对外发布权限。
- 同 ID 的占位替换保持以上尺寸、端口、枢轴及帧序；正式素材另行立项并通过资源映射切换，不改存档、碰撞或动作协议。仅 PNG 是候选游戏素材；本清单和 `.preview/` 内美术检查图不入包，预览不代表 24×16 关卡或引擎运行截图。
- 静态核验：26 张清单图；角色 20 姿态，最下不透明像素均为 `y=54`；草地 8、围栏 6、道路 7 个连接边在各自类别内逐像素一致（含逆序）；选框与三个萝卜阶段的非透明像素均无交集。
- `V020-ART-01` 仍需客户端与 QA 在独立副本验证：实际缩放与导入、四向停走切换、角色接地和逻辑碰撞对齐、边界跟随、锁地和可操作提示无遮挡。此清单不代表运行、导出或版本验收。
