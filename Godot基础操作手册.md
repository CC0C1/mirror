# Godot 4.7 基础操作手册

> 针对当前横版动作游戏项目，涵盖日常调整所需的所有基础操作。

---

## 目录

1. [界面总览](#1-界面总览)
2. [占位色块大小调整](#2-占位色块大小调整)
3. [锚点位置与UI布局](#3-锚点位置与ui布局)
4. [UI大小调整](#4-ui大小调整)
5. [摄像机调整](#5-摄像机调整)
6. [碰撞层(Layer/Mask)设置](#6-碰撞层layermask设置)
7. [节点可见性与层级](#7-节点可见性与层级)
8. [帧动画制作(AnimatedSprite2D)](#8-帧动画制作animatedsprite2d)
9. [骨骼绑定(Skeleton2D)](#9-骨骼绑定skeleton2d)
10. [运行时调试](#10-运行时调试)
11. [本项目约定速查](#11-本项目约定速查)

---

## 1. 界面总览

打开 Godot 编辑器后，主界面分为 6 个区域：

```
┌─────────────────────────────────────────────────┐
│  顶部工具栏（运行/暂停/锚点预设/对齐工具）          │
├──────────┬──────────────────────┬───────────────┤
│          │                      │               │
│  场景树   │     2D/3D视图        │  检视面板     │
│  (Scene) │   (中间主视图)        │ (Inspector)   │
│          │                      │               │
│  导入     │                      │  节点信号     │
│  (FileSystem)│                   │  (Node)       │
│          │                      │               │
├──────────┴──────────────────────┴───────────────┤
│  底部面板（输出/调试器/动画/Audio）                │
└─────────────────────────────────────────────────┘
```

**关键面板位置**：
- **场景树**：左上，显示节点层级
- **检视面板(Inspector)**：右侧，显示选中节点的所有属性
- **文件系统(FileSystem)**：左下，显示项目文件
- **2D视图**：中间，可视化编辑场景
- **底部面板**：可切换 Output(输出) / Debugger(调试器) / Animation(动画编辑器)

---

## 2. 占位色块大小调整

项目中的角色/怪物用 `ColorRect` 作为占位色块。

### 2.1 在编辑器中调整

1. **场景树**中点击选中目标节点（如 `Player/Body`）
2. **检视面板**(右侧)找到 `ColorRect` 区域
3. 修改 `Offset` 四个值：
   ```
   Offset Left   = -12  （左边距中心点）
   Offset Top    = -16  （上边距中心点）
   Offset Right  =  12  （右边距中心点）
   Offset Bottom =  16  （下边距中心点）
   ```
   - 宽度 = Right - Left = 24
   - 高度 = Bottom - Top = 32
   - 负值=向左/上，正值=向右/下

4. **颜色**：`Color` 属性点击色块可调颜色

### 2.2 直接拖拽

1. 选中场景树中的 ColorRect 节点
2. 在 2D 视图中，色块四角出现**蓝色控制点**
3. 直接拖拽控制点缩放大小

### 2.3 代码中调整

```gdscript
# 在 _ready() 中
body_rect.offset_left = -12.0
body_rect.offset_top = -16.0
body_rect.offset_right = 12.0
body_rect.offset_bottom = 16.0
body_rect.color = Color(0.3, 0.8, 0.3)  # 绿色
```

---

## 3. 锚点位置与UI布局

### 3.1 锚点预设（最常用）

1. 选中 UI 节点（如 HPBar）
2. **顶部工具栏**找到锚点图标（一个带4个角的方形图标）
3. 点击下拉箭头，选择预设：
   ```
   ┌─左上   ┬─顶部居中   ┐
   ├─左中   ┼─正中居中   ┤
   ├─左下   ┼─底部居中   ┤
   └─左上全宽 ┴─底部全宽  ┘
   ```

**常用预设**：
- `Top Wide`：顶部全宽（血条栏）
- `Bottom Wide`：底部全宽（技能栏）
- `Center`：正中
- `Bottom Left`：左下角

### 3.2 手动调整锚点

1. 选中 UI 节点
2. 检视面板 → `Layout` 区域
3. 展开 `Anchor` 选项：
   ```
   Anchor Left   = 0.0  (0=左边缘, 0.5=中间, 1.0=右边缘)
   Anchor Top    = 0.0
   Anchor Right  = 1.0
   Anchor Bottom = 0.0
   ```
4. 调整 `Offset` 精确控制位置：
   ```
   Offset Left   = 20   (距锚点左20像素)
   Offset Top    = -90  (距锚点上90像素，负值=向上)
   Offset Right  = -20
   Offset Bottom = -10
   ```

### 3.3 鼠标拖拽锚点

1. 选中 UI 节点
2. 2D视图中节点周围出现**红色十字锚点线**
3. 直接拖拽红线调整锚点位置

---

## 4. UI大小调整

### 4.1 固定尺寸

1. 选中 UI 节点
2. 检视面板 → `Layout` → `Offset`
3. 设置：
   ```
   Offset Left   = 0      (起始X)
   Offset Top    = 0      (起始Y)
   Offset Right  = 300    (结束X = 宽度300)
   Offset Bottom = 40     (结束Y = 高度40)
   ```
   宽 = Right - Left，高 = Bottom - Top

### 4.2 最小尺寸（容器自适应）

1. 选中 UI 节点
2. 检视面板 → `Control` → `Custom Minimum Size`
3. 输入 `Vector2(200, 20)` = 最小宽度200，最小高度20

### 4.3 拉伸模式（TextureRect）

选中 TextureRect → 检视面板 → `TextureRect` → `Stretch Mode`：
- `Scale`：缩放填充
- `Tile`：平铺
- `Keep`：保持原尺寸
- `Keep Aspect`：保持比例缩放

### 4.4 容器自动布局

用 `HBoxContainer`（水平排列）/ `VBoxContainer`（垂直排列）：
1. 添加容器节点
2. 把子节点拖入容器
3. 子节点自动排列
4. 检视面板调整 `Theme Overrides` → `Constants` → `Separation`（间距）

---

## 5. 摄像机调整

### 5.1 基本属性

选中 `Camera2D` 节点 → 检视面板：

```
Camera2D
├── Position Smoothing
│   ├── Enabled = true/false   (是否平滑跟随)
│   └── Speed = 5.0            (平滑速度)
├── Limit
│   ├── Left = 0               (相机左边界)
│   ├── Top = 0                (相机上边界)
│   ├── Right = 2560           (相机右边界)
│   └── Bottom = 600           (相机下边界)
├── Zoom = Vector2(1.4, 1.4)   (缩放：>1放大, <1缩小)
├── Offset = Vector2(0, -50)   (相机偏移)
└── Anchor Mode                (锚点模式)
    ├── Fixed Top Left         (固定左上)
    └── Drag Center            (拖拽中心，默认)
```

### 5.2 调整缩放(Zoom)

1. 选中 Camera2D
2. 检视面板 → `Zoom`
3. 输入 `Vector2(1.4, 1.4)` = 放大40%
4. 输入 `Vector2(0.8, 0.8)` = 缩小20%

**本项目设置**：
- 室内 zoom = 1.4（角色大，聚焦探索）
- 室外 zoom = 1.0（标准视野，适合战斗）

### 5.3 调整边界限制

1. 选中 Camera2D
2. 检视面板 → `Limit`
3. 设置四个边界值（世界坐标）
4. 勾选 `Limit Smoothed` = 边界过渡平滑

**本项目设置**：
- `Left = 0`，`Right = 2560`（场景宽度）
- 不设 `Top`/`Bottom`（用 offset 固定地面线）

### 5.4 相机偏移(Offset)

检视面板 → `Offset`：
- `X` 正值=右移，负值=左移
- `Y` 正值=下移，负值=上移

**本项目**：用 offset.y 固定地面线在屏幕85%位置

### 5.5 代码控制相机

```gdscript
# 跟随玩家
camera.global_position.x = player.global_position.x
camera.global_position.y = 520  # 固定地面线

# 平滑缩放
camera.zoom = camera.zoom.lerp(Vector2(1.4, 1.4), 3.0 * delta)

# 边界限制
camera.limit_left = 0
camera.limit_right = 2560
```

---

## 6. 碰撞层(Layer/Mask)设置

### 6.1 概念

- **Layer**：这个物体在哪些层（"我是什么"）
- **Mask**：这个物体检测哪些层（"我撞什么"）
- **规则**：A的Mask ∩ B的Layer ≠ 空集 → A检测到B

### 6.2 设置方法

1. 选中物理节点（CharacterBody2D/Area2D/StaticBody2D）
2. 检视面板 → `Collision`
3. `Layer`：勾选这个物体所在的层
4. `Mask`：勾选这个物体要检测的层

### 6.3 本项目层级约定

```
Layer 1  = 地面/墙壁           (StaticBody2D)
Layer 8  = 角色                (Player/Companion互相碰撞)
Layer 9  = 角色(1+8)          (既被Area2D检测，又互相碰撞)
Layer 64 = 门触发器            (DoorTrigger)

Mask 设置：
- Player/Companion:  Layer=9, Mask=9   (检测地面+角色)
- Enemy:             Layer=1, Mask=9   (被角色检测)
- DoorTrigger:       Layer=64, Mask=9  (检测角色)
- NPC:               Layer=64, Mask=9  (检测角色)
- Ground/Wall:       Layer=1, Mask=0   (不被检测，只被撞)
```

### 6.4 数值含义

Layer/Mask 是位掩码，勾选的层相加：
- 勾选 Layer 1 = 1
- 勾选 Layer 8 = 8
- 勾选 Layer 1 + 8 = 9
- 勾选 Layer 1 + 2 + 64 = 67

---

## 7. 节点可见性与层级

### 7.1 可见性

1. 选中节点
2. 检视面板 → `CanvasItem` → `Visible` 勾选框
3. 取消勾选 = 隐藏

**代码控制**：
```gdscript
node.visible = true   # 显示
node.visible = false  # 隐藏
```

### 7.2 透明度(Modulate)

检视面板 → `CanvasItem` → `Modulate`：
- `Color(1, 1, 1, 1)` = 完全不透明
- `Color(1, 1, 1, 0.5)` = 半透明
- `Color(1, 1, 1, 0)` = 完全透明

**代码控制**：
```gdscript
node.modulate.a = 0.5  # Alpha通道
```

### 7.3 Z Index(显示层级)

检视面板 → `CanvasItem` → `Z Index`：
- 0 = 背景
- 5 = 道具
- 10 = 角色
- 100 = UI
- 值越大越在上面

### 7.4 节点顺序

场景树中**越靠下的节点显示在越上层**（同 z_index 时）。拖拽节点调整顺序。

---

## 8. 帧动画制作(AnimatedSprite2D)

### 8.1 准备素材

把帧序列图放到 `art/` 文件夹，例如：
```
art/
├── player_idle_01.png
├── player_idle_02.png
├── player_idle_03.png
├── player_run_01.png
├── player_run_02.png
...
```

### 8.2 创建 SpriteFrames 资源

1. 文件系统(FileSystem) → 右键 `art/` → `New Resource`
2. 搜索 `SpriteFrames` → 创建
3. 保存为 `player_frames.tres`

### 8.3 编辑动画

1. 双击 `player_frames.tres` 打开编辑器
2. 底部出现 `SpriteFrames` 面板：
   ```
   ┌─────────────────────────────────┐
   │  Animations:                    │
   │  ├── default (默认动画)          │
   │  ├── idle    (可添加)            │
   │  ├── run     (可添加)            │
   │  └── attack  (可添加)            │
   ├─────────────────────────────────┤
   │  帧序列: [帧1][帧2][帧3]...      │
   │  FPS: 10   Loop: ✓              │
   └─────────────────────────────────┘
   ```
3. 点击 `Add Animation` 添加新动画（命名 idle/run/attack）
4. 把图片从文件系统**拖入帧序列区**
5. 调整：
   - `FPS`：每秒帧数（8-12适合像素风，15-24适合高清）
   - `Loop`：是否循环（idle/run循环，attack不循环）

### 8.4 在场景中使用

1. 添加 `AnimatedSprite2D` 节点（替代 ColorRect）
2. 检视面板 → `AnimatedSprite2D` → `Sprite Frames`
3. 拖入 `player_frames.tres`
4. 代码播放：
   ```gdscript
   var anim := $AnimatedSprite2D
   anim.play("idle")   # 播放idle
   anim.play("run")    # 播放run
   anim.play("attack") # 播放attack
   
   # 信号：动画播完
   anim.animation_finished.connect(func(name):
       if name == "attack":
           anim.play("idle"))
   ```

### 8.5 精灵图集(Sprite Sheet)拆分

如果是一张含多帧的大图：

1. 选中大图 → 检视面板 → `Animation` → `Hframes`(水平帧数) / `Vframes`(垂直帧数)
2. 例如 6帧横向排列：`Hframes = 6, Vframes = 1`
3. `Frame` 属性选择当前显示第几帧（0开始）

---

## 9. 骨骼绑定(Skeleton2D)

适用于需要平滑变形的角色（如人物跑动时身体扭曲）。

### 9.1 创建骨骼节点

1. 场景树添加 `Skeleton2D` 节点
2. 右键 `Skeleton2D` → `Add Child Node` → 添加 `Bone2D`
3. 第一个 Bone2D 是根骨骼（如"髋部"）

### 9.2 搭建骨骼层级

```
Skeleton2D
└── Bone2D (hip, 髋部)
    ├── Bone2D (torso, 躯干)
    │   ├── Bone2D (head, 头部)
    │   ├── Bone2D (arm_l, 左臂)
    │   └── Bone2D (arm_r, 右臂)
    ├── Bone2D (leg_l, 左腿)
    └── Bone2D (leg_r, 右腿)
```

**操作**：
1. 选中 Bone2D → 2D视图中拖拽末端调整长度
2. 右键 Bone2D → `Add Child Node` → 添加子 Bone2D
3. 每个骨骼有 `Length` 属性（检视面板可精确输入）

### 9.3 绑定网格(Polygon2D)

1. 添加 `Polygon2D` 节点作为 Skeleton2D 的子节点
2. 选中 Polygon2D → 2D视图中点击添加顶点，勾勒角色轮廓
3. 检视面板 → `Polygon2D` → `Skeleton` → 拖入 Skeleton2D 节点
4. 检视面板 → `Bones` → 为每个顶点分配骨骼权重：
   - 选中顶点
   - 在 `Bones` 区域点 `+` 添加骨骼
   - 调整权重值（0-1，影响顶点跟随骨骼的程度）

### 9.4 制作骨骼动画

1. 选中 Skeleton2D
2. 底部面板 → `Animation` → `New Anim` 创建动画
3. 命名（如 "walk"）
4. 选中骨骼 → 在时间轴上添加关键帧：
   - 点击钥匙图标添加关键帧
   - 移动时间指针 → 旋转骨骼 → 再添加关键帧
5. 设置循环：动画编辑器 → `Loop` 勾选

### 9.5 代码播放

```gdscript
var skel := $Skeleton2D
skel.play("walk")    # 需要AnimationPlayer配合
skel.stop()
```

### 9.6 推荐工具

骨骼绑定较复杂，推荐用外部工具：
- **DragonBones**（免费，导出JSON）
- **Spine**（付费，行业标准）
- **Spriter**（免费版够用）

导出后在 Godot 用对应插件加载。

---

## 10. 运行时调试

### 10.1 远程场景树

1. 运行游戏（F5）
2. 编辑器底部切到 `Scene` 标签 → 点击 `Remote` 按钮
3. 实时查看运行中的节点树和属性值

### 10.2 打印调试

```gdscript
print("玩家位置: ", global_position)
print("当前HP: ", current_hp)
push_warning("警告信息")  # 黄色
push_error("错误信息")    # 红色
```

### 10.3 可视化碰撞

运行游戏时 → 编辑器顶部 → `Debug` 菜单：
- `Visible Collision Shapes`：显示碰撞框
- `Visible Navigation`：显示导航区域
- `Visible Paths`：显示路径

### 10.4 性能监控

运行时 → 底部 `Debugger` 标签 → `Performance`：
- FPS
- 内存占用
- 节点数量
- 帧时间

---

## 11. 本项目约定速查

### 节点层级
```
Village (Node2D, 挂VillageScene.gd)
├── OutdoorGroup (Node2D, modulate.a=0初始)
│   ├── Sky, Mountains, Grass (Sprite2D)
│   ├── Tree1, Tree2 (Sprite2D)
│   ├── Shrine, BellTower, Church... (Sprite2D)
│   └── Monster (CharacterBody2D)
├── IndoorGroup (Node2D, modulate.a=1初始)
│   ├── CottageWall, CottageFloor (Sprite2D)
│   ├── Bed, Door (Sprite2D)
│   └── Grandma (Area2D)
├── Ground, LeftWall, RightWall (StaticBody2D)
├── Player (CharacterBody2D)
│   ├── Body (ColorRect)
│   ├── CollisionShape2D
│   └── AttackArea (Area2D)
├── Camera2D
├── DoorTriggerIndoor, DoorTriggerOutdoor (Area2D)
├── GlobalUI (CanvasLayer)
└── UI (CanvasLayer, 挂WordUI.gd)
```

### 关键数值

| 项目 | 值 | 位置 |
|:---|:---|:---|
| 地面线 Y | 520 | Player.gd `GROUND_Y` |
| 地面碰撞 Y | 540 | Village.tscn Ground节点 |
| 屏幕地面比例 | 0.85 | Player.gd `SCREEN_GROUND_RATIO` |
| 室内 Zoom | 1.4 | Player.gd `ZOOM_INDOOR` |
| 室外 Zoom | 1.0 | Player.gd `ZOOM_OUTDOOR` |
| 场景宽度 | 2560 | Village.tscn Ground节点 |
| 门位置 X | 1180 | Village.tscn DoorTrigger节点 |
| 怪物位置 | (1900, 500) | Village.tscn Monster节点 |
| Player色块 | 24×32 绿色 | Village.tscn Player/Body |
| Companion色块 | 28×56 粉色 | Companion.gd `_build_visual` |
| Monster色块 | 28×36 红色 | Village.tscn Monster/Body |

### 碰撞层

| 节点 | Layer | Mask | 说明 |
|:---|:---|:---|:---|
| Player | 9 | 9 | 角色(1+8) |
| Companion | 9 | 9 | 角色(1+8) |
| Monster | 1 | 9 | 被角色检测 |
| Ground/Wall | 1 | 0 | 只被撞 |
| DoorTrigger | 64 | 9 | 检测角色 |
| NPC | 64 | 9 | 检测角色 |
| AttackArea | 16 | 4 | 攻击检测 |

### 常用快捷键

| 快捷键 | 功能 |
|:---|:---|
| F5 | 运行项目 |
| F6 | 运行当前场景 |
| F8 | 停止运行 |
| Ctrl+S | 保存场景 |
| Ctrl+Z | 撤销 |
| Ctrl+Shift+Z | 重做 |
| Ctrl+D | 复制节点 |
| Delete | 删除节点 |
| Ctrl+G | 组合选中节点 |
| Ctrl+A | 添加子节点 |
| Space | 搜索节点/文件 |
| F1/F2/F3 | 切换2D/3D/Script视图 |

---

## 附录：常用问题排查

### Q: 节点看不见？
1. 检查 `Visible` 是否勾选
2. 检查 `Modulate.a` 是否为0
3. 检查 `Z Index` 是否被遮挡
4. 检查父节点是否可见

### Q: 碰撞不生效？
1. 运行时开启 `Debug > Visible Collision Shapes`
2. 检查 Layer/Mask 是否匹配
3. 检查 CollisionShape2D 是否有 shape
4. Area2D 检查 `Monitoring` 是否开启

### Q: UI位置不对？
1. 检查锚点预设
2. 检查 Offset 数值
3. 运行时用 Remote 查看实际位置

### Q: 相机超出画面？
1. 检查 `Limit` 四个边界值
2. 检查场景实际尺寸
3. 开启 `Limit Smoothed`

---

*文档版本：2026-07-13 | Godot 4.7.stable | 项目：横版动作游戏*
