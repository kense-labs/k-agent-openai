import std;
import agent_openai from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
fn handler(name: const u8[:], args: const u8[:]) -> bool { return name == "demo" && args == "{}"; }
fn main() {
    let event = "data: {\"choices\":[{\"delta\":{\"content\":\"K\",\"tool_calls\":[{\"function\":{\"name\":\"demo\",\"arguments\":\"{}\"}}]}}]}\n\n";
    var k = 0;
    for calls in 3 { for tool in 3 { for used in 4 { for mode in 3 {
        var c = agent_openai::Client { requests: calls, tools: tool, count: 126 + used, .. };
        let ix = agent_openai::reserve_call(c); var out = str("!"); var entry = agent_openai::Entry { .. }; var rc = 2;
        if ix >= 0 {
            let text = str(event, if mode == 0 { "data: [DONE]\n\n" } else { if mode == 1 { "" } else { "data: bad\n\n" } });
            rc = agent_openai::events(text, c.tools, entry, out, handler);
        }
        let accepted = calls > 0 && used < 2; let want = accepted && mode == 0 && tool > 0;
        let cost = if accepted { 1 } else { 0 };
        law(k, want, rc == 0, c.count == 126 + used + cost && c.requests == calls - cost && c.tools == tool - (if want { 1 } else { 0 }) && entry.tool == want && out[..] == (if want { "!K" } else { "!" })); k += 1;
    } } } }
}
