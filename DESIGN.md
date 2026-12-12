# 兼容接口适配设计

## 责任范围

在模型应用场景中处理模型请求和调用上下文，仅负责兼容接口适配，向调用方交付结果或操作事件。同领域的其他功能保持独立，见[职责分工](https://github.com/kense-labs/kense/tree/main/ecosystem/tracks/agent.md)。

## 技术路径

- 建议采用互操作适配。先核对 kfik 已提供的能力，记录可以直接复用的接口和缺口。
- 依赖评审建议为「[k-http-client](https://github.com/kense-labs/k-http-client)」。这些引用只用于设计评审，不代表运行时依赖。
- 调用 `send_chat` 时的约束为「预算耗尽时停止后续请求」。资源的归属、失败后的状态和释放时机须写入实现说明。

## 首版完成条件

提交最小调用示例，独立运行[验收用例](ACCEPTANCE.md)，记录 K 编译器版本、平台和失败输出。完成后在主仓库更新成熟度。
