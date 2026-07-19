class_name GameConstants
extends RefCounted
## 全局常量 - 统一所有游戏数值，所有脚本和场景都引用这些常量
## 修改这里即可全局生效，避免各处数值不一致

# === 世界坐标 ===
const GROUND_Y: float = 520.0              # 地面线Y（角色脚踩位置 = Ground碰撞体顶部）
const SCENE_WIDTH: float = 2560.0          # 场景宽度
const SCENE_HEIGHT: float = 600.0          # 场景高度

# === 摄像机 ===
const SCREEN_GROUND_RATIO: float = 0.85    # 地面线在屏幕的垂直位置（下方15%给UI）
const ZOOM_INDOOR: float = 1.4             # 室内缩放
const ZOOM_OUTDOOR: float = 1.0            # 室外缩放
const CAMERA_Y: float = 520.0              # 相机Y固定值（=地面线）

# === 角色统一配置 ===
const CHAR_BODY_W: float = 24.0            # 身体色块宽度
const CHAR_BODY_H: float = 32.0            # 身体色块高度
const CHAR_COLLIDER_SIZE := Vector2(24.0, 32.0)  # 碰撞体尺寸（与色块一致）
const CHAR_FLOOR_SNAP: float = 8.0         # 落地吸附距离
const CHAR_SPAWN_Y: float = 520.0          # 角色生成Y（原点=脚底=地面线）
const CHAR_SEPARATE_DIST: float = 28.0     # 角色间最小间距（防卡死）

# 身体色块的offset（原点在脚底，身体向上延伸）
const BODY_OFFSET_LEFT: float = -12.0
const BODY_OFFSET_TOP: float = -32.0
const BODY_OFFSET_RIGHT: float = 12.0
const BODY_OFFSET_BOTTOM: float = 0.0

# 碰撞体相对原点的偏移（原点在脚底，碰撞体中心在原点上方16px）
const COLLIDER_OFFSET_Y: float = -16.0

# === 碰撞层（位掩码） ===
const LAYER_GROUND: int = 1                # 地面/墙壁
const LAYER_CHARACTER: int = 8             # 角色互相碰撞层
const LAYER_CHARACTER_FULL: int = 9        # 角色完整层(1+8)，既被Area2D检测又互相碰撞
const LAYER_ATTACK_HITBOX: int = 16        # 攻击判定区
const LAYER_ATTACK_TARGET: int = 4         # 可被攻击目标
const LAYER_TRIGGER: int = 64              # 门/NPC触发器

# === 攻击区域 ===
const ATTACK_AREA_SIZE := Vector2(36.0, 32.0)  # 攻击区域尺寸
const ATTACK_AREA_OFFSET_X: float = 24.0       # 攻击区域X偏移（朝向方向）

# === 重力 ===
const GRAVITY: float = 980.0              # 重力加速度
const JUMP_VELOCITY: float = -420.0        # 跳跃初速度
