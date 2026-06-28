# 星界前哨 (Stellar Outpost)

基于 **Godot 4.4** 的科幻游戏 Demo，融合**文字分支剧情**与**殖民地模拟经营**玩法。

题材灵感来自阿西莫夫《基地》系列（心理史学、文明存续）与《星球大战》（银河帝国、反抗军、超空间贸易），内容为原创剧情，不涉及官方 IP。

## 玩法简介

你扮演泰拉边缘星殖民前哨的管理员，在帝国衰落的银河边缘建立「知识保存会」基地。

- **剧情阶段**：每回合触发分支事件，你的选择影响资源、稳定度与后续剧情走向
- **建设阶段**：消耗信用点建造/升级设施（档案馆、反应堆、贸易港等）
- **回合制推进**：共 20 回合，在第 20 回合面临「谢顿危机」终局考验

### 资源

| 资源 | 说明 |
|------|------|
| 信用点 | 建设与日常开销 |
| 人口 | 殖民地规模，过低则失败 |
| 科技 | 解锁高级选项与胜利路线 |
| 影响力 | 外交与终局谈判 |
| 稳定度 | 殖民地秩序，归零则失败 |
| 能源 | 支撑设施运转 |

### 建筑

- 知识档案馆 — 提升科技
- 聚变反应堆 — 增加能源
- 超空间贸易港 — 增加信用点
- 穹顶居住区 — 增加人口
- 全息广播塔 — 提升影响力与稳定度
- 心理史学实验室 — 大幅加速科技（需档案馆）

## 运行方式

### 方式一：Godot 编辑器

1. 安装 [Godot 4.4+](https://godotengine.org/download)
2. 打开 Godot，选择「导入」，指向本目录下的 `project.godot`
3. 按 F5 运行

### 方式二：命令行（已内置 Linux 二进制）

```bash
# 若已下载 Godot 到 tools/
./tools/godot --path . res://scenes/main_menu.tscn

# 或使用系统安装的 godot
godot --path . 
```

### 无头验证（检查项目能否加载）

```bash
./tools/godot --headless --path . --quit-after 1
```

## 项目结构

```
├── project.godot          # Godot 项目配置
├── data/
│   ├── buildings.json     # 建筑定义
│   └── events.json        # 剧情事件与分支
├── scenes/
│   ├── main_menu.tscn     # 主菜单
│   └── game.tscn          # 主游戏场景
└── scripts/
    ├── autoload/
    │   ├── game_state.gd  # 资源、建筑、回合逻辑
    │   └── story_manager.gd # 剧情事件调度
    └── ui/
        ├── main_menu.gd
        └── game_ui.gd
```

## 扩展建议

- 在 `data/events.json` 中添加新事件与 `requires_flags` 条件分支
- 在 `data/buildings.json` 中添加新建筑
- 替换 UI 主题为更精美的科幻风素材
- 增加音效、背景音乐与角色立绘

## 许可证

本项目为演示用途的原创游戏 Demo，可自由修改与扩展。
