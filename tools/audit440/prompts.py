"""由 manifest.json 生成每个例行任务的提示词与 RemoteTrigger create 请求体（bodies/<job>.json）。"""
import json
from pathlib import Path

HERE = Path(__file__).parent
M = json.loads((HERE / "manifest.json").read_text(encoding="utf-8"))
U = {u["name"]: u for u in M["units"]}
BRANCH = {"7fd5fce98": "origin/integ-contract-1210", "3567d55fa": "origin/main"}


def prompt(job):
    c = job["commit"]
    rows = []
    for un in job["units"]:
        u = U[un]
        x0 = u["cmds"][0]
        th = "deep_sea" if "deep_sea" in x0["extra"] else "sami"
        ct = "-" if u["contract"] is None else (u["contract"] or "空")
        rows.append(f'{un}|{th}|{x0["seeds"]}|{",".join(str(x["seed0"]) for x in u["cmds"])}|{ct}')
    n = sum(len(U[un]["cmds"]) for un in job["units"])
    name = job["name"]
    return f"""一次性云端批跑「{name}」（危机合约数值复测 docs/440，项目所有者委托）。只跑测试、只提交结果，不改代码。命令全部前台跑（Bash timeout 600000），不用后台 / nohup / send_later。

1. git fetch origin && git checkout -B cc-run {c} ；git rev-parse --short=9 HEAD 须为 {c}，否则停下回复原因。然后 bash tools/cloud/setup_linux.sh
2. 下表每行「名|主题|SEEDS|S0 列表|合约」，对 S0 列表第 i 个值（i 从 0 起）各跑一条，共 {n} 条 {job["games"]} 局，每条单独一次 Bash 调用：
source tools/cloud/env.sh && python3 tools/balance_run.py --preset starts --bot expert --seeds SEEDS --seed0 S0 --jobs "$GODOT_MAX_PROCS" --nocache --tag 名-i --out build/cloud/cca/名-i --extra="--maxt=1000 --theme=主题 --meta=0 CT" > /tmp/b.log 2>&1; echo rc=$?; tail -2 /tmp/b.log
CT：合约列为「-」时什么都不加；为「空」时写 --contract= （等号后为空）；否则写 --contract=合约列原样。失败记下退出码继续。
""" + "\n".join(rows) + f"""
3. mkdir -p cloud-results/{name} && cp -r build/cloud/cca cloud-results/{name}/ && git checkout -b cloud-results/{name} && git add cloud-results/{name} （只 add 这个目录），提交信息 "cloud {name} results"（照常带尾注），git push origin cloud-results/{name}（不加 -f）。
最后一句回复：核对结果、跑完几条、有无失败、分支名。"""


def body(job, when):
    p = prompt(job)
    return {
        "name": job["name"],
        "run_once_at": when,
        "clear_mcp_connections": True,
        "enabled": True,
        "job_config": {"ccr": {
            "environment_id": "env_013k2Yzs5QQ2jwQXbaP8xaVj",
            "events": [{"data": {"message": {"content": p, "role": "user"}, "type": "user"}}],
            "session_context": {
                "allowed_tools": ["Bash", "Read", "Write", "Edit", "Glob", "Grep"],
                "model": "claude-sonnet-5",
                "sources": [{"git_repository": {"url": "https://github.com/cryus-2000/ArknightsSurvivors"}}],
            },
        }},
    }


if __name__ == "__main__":
    import sys
    when = sys.argv[1]
    out = HERE / "bodies"
    out.mkdir(exist_ok=True)
    for j in M["jobs"]:
        (out / f'{j["name"]}.json').write_text(json.dumps(body(j, when), ensure_ascii=False), encoding="utf-8")
    print(prompt(M["jobs"][26])[:3000])
