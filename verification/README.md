# 有限域契约验证

- 实现提交 `513b07f58e1f01f4ab37dbdb09ab25bacd6b83cc`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为兼容 Chat Completions 的本机回环 HTTP/1.1 POST。解析 Content-Length、连接关闭或无扩展 chunked 响应，缓冲最多 1 MiB 后解析单行 data 事件，要求单选项、完成标记、至多一个工具和对象参数。只调用传入的工具回调。按请求与工具次数计费，保留 128 条调用状态。不含远程 TLS、认证、并行工具或实时逐令牌回调。
- [独立判据及枚举](model.k) 生成 108 个观察值，期望为真的有 8 个，为假的有 100 个。
- 输入边界为请求与工具额度各 0–2、已有记录 126–129，完成、截断及非法事件。对照独立容量判据检查能否预留、回调计费、输出原子性和剩余额度。端到端使用纯 K 回环服务按字节分块发送中文，覆盖拆分工具参数、工具失败与禁止额外连接。
- 契约文件 SHA-256 为 `b0ae03b6b3f1112db03aacca26aee1b68ace5c85c537ea50a59309bad766c18e`。

## 结果

```text
states: 215 generated, 108 distinct, 0 left on queue, depth 2
actions (times enabled): Done=107 Evaluate=107
VERDICT: PASS
states: 217 generated, 109 distinct, 0 left on queue, depth 2
actions (times enabled): Done=108 Evaluate=108
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `client.requests <= 0` 改为 `client.requests < 0` 后，第 0 号观察值出现反例。预期 0，实际 0，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
