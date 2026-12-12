# k-agent-openai

K1762 · 兼容接口适配 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

兼容 Chat Completions 的本机回环 HTTP/1.1 POST。解析 Content-Length、连接关闭或无扩展 chunked 响应，缓冲最多 1 MiB 后解析单行 data 事件，要求单选项、完成标记、至多一个工具和对象参数。只调用传入的工具回调。按请求与工具次数计费，保留 128 条调用状态。不含远程 TLS、认证、并行工具或实时逐令牌回调。

## 使用与验证

在消费项目运行 `k add kense-labs/k-agent-openai` 和 `k lock`，然后在源码中使用 `import agent_openai;`。

[实现](agent_openai.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

请求与工具额度各 0–2、已有记录 126–129，完成、截断及非法事件。对照独立容量判据检查能否预留、回调计费、输出原子性和剩余额度。端到端使用纯 K 回环服务按字节分块发送中文，覆盖拆分工具参数、工具失败与禁止额外连接。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
