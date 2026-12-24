# YASB 3 Widgets

由 AI 生成的 [YASB 3](https://github.com/amnweb/yasb/) 定制组件。

## Widgets

将 yasb/widgets 中要使用的组件，复制到 `%USERPROFILE%\.config\yasb\widgets` 目录下。

### 新增

- `DeepSeekBalance` 显示 DeepSeek 余额等信息。需要配置 DeepSeek API，从环境变量 `DEEPSEEK_API_KEY` 获得，界面上配置会保存到 `%USER%\.config\yasb\.env` 文件中
- `Reminder` 定时提醒通知

### 原组件基础上修改

- `ChineseClock` 增加农历日期
- `NetworkTrafficBytes` 实时显示单位改成字节等

## 其他文件和目录

仅供参考。

- `config.yaml` 左侧信息组件，中间软件标题，右侧托盘通知等
- `themes\yasb.qml` 主题文件字体由 `Segoe UI` 替换成了 `Microsoft YaHei UI`
- `layouts\islands.qml` 未做过多配置
