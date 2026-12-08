# my-mcp

一个最小的 MCP（Model Context Protocol）服务示例：单个 Python 文件 + Docker 部署，通过 Streamable HTTP 对外提供工具调用能力。

适合用来验证「AI 客户端能否调用我自己的工具」这条链路，也适合作为新项目的起点。

**特点**

- 全部逻辑在 `server.py` 一个文件里，约 15 行
- 工具的 `inputSchema` / `outputSchema` 由 SDK 根据函数签名自动生成，无需手写
- 支持 Docker 部署，也可直接用本地 Python 运行
- 无数据库、无外部依赖，工具函数只用标准库

## 目录结构

```
my-mcp/
├── server.py      # 服务代码，唯一需要维护的文件
├── Dockerfile     # 镜像构建定义
└── README.md      # 本文档
```

## 提供的工具

| 工具 | 参数 | 返回 |
| --- | --- | --- |
| `get_time` | 无 | 服务所在机器的当前时间，格式 `YYYY-MM-DD HH:MM:SS` |

## 快速开始

### 前置条件

- Docker（推荐），或 Python 3.11+
- 能访问 PyPI 或国内镜像源

### 方式一：Docker（推荐）

```powershell
# 构建镜像
docker build -t my-mcp:1.0 .

# 启动容器
docker run -d --name my-mcp `
  --security-opt seccomp=unconfined `
  -e TZ=Asia/Shanghai `
  -p 11000:11000 `
  --restart unless-stopped `
  my-mcp:1.0
```

参数说明：

| 参数 | 作用 |
| --- | --- |
| `--security-opt seccomp=unconfined` | 必需。旧版 Docker 的 seccomp 策略会拒绝 `clone3`，导致线程创建失败 |
| `-e TZ=Asia/Shanghai` | 必需。容器默认 UTC，不加会与宿主时间差 8 小时 |
| `-p 11000:11000` | 宿主端口:容器端口，对外服务入口 |
| `--restart unless-stopped` | 开机自动拉起，避免手工启动 |

如果在 macOS / Linux 上运行，反引号换行可改为单行：

```bash
docker run -d --name my-mcp \
  --security-opt seccomp=unconfined \
  -e TZ=Asia/Shanghai \
  -p 11000:11000 \
  --restart unless-stopped \
  my-mcp:1.0
```

### 方式二：本地 Python

```powershell
py -3 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -i https://pypi.tuna.tsinghua.edu.cn/simple `
  "jsonschema==4.26.0" "rpds-py>=0.25.0" "mcp==2.3.0"
.\.venv\Scripts\python.exe server.py
```

`.venv/` 只用于本地调试，容器化部署时不需要，可以删除。

## 访问地址

服务启动后监听 `0.0.0.0:11000`，接入地址固定以 `/mcp` 结尾。实际填哪个主机名，取决于调用方从哪发起请求：

| 调用方位置 | 接入地址 |
| --- | --- |
| 与服务同一台机器 | `http://localhost:11000/mcp` |
| 内网其他机器 | `http://<服务器内网IP>:11000/mcp`，例如 `http://192.168.1.20:11000/mcp` |
| 经域名 / 反向代理 | `https://<你的域名>/mcp`，例如 `https://mcp.example.com/mcp` |
| 容器内部自测 | `http://127.0.0.1:11000/mcp` |

把 `<服务器内网IP>` 替换为你部署机器的实际地址即可。端口默认 `11000`，如果启动时改了 `-p` 的左侧映射端口，这里要跟着改。

> 注意：容器内部 IP（如 `172.17.0.2`）只在 Docker 网络内有效，对外一律使用宿主机的 IP 与映射端口。

### 使用 HTTPS

如果通过 Nginx 等反向代理提供 HTTPS，需要关闭响应缓冲，避免 SSE 流被截断：

```nginx
location /mcp {
    proxy_pass http://127.0.0.1:11000/mcp;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header Connection "";
    proxy_buffering off;
    proxy_read_timeout 300s;
}
```

若在服务端启用了 Host 白名单（`TransportSecuritySettings`），需把对外域名一并加入允许列表，否则会返回 421。

## 接入方式

在任意支持 MCP 的客户端中新建 MCP Server：

| 字段 | 填写值 |
| --- | --- |
| Server 名称 | `my-mcp` |
| MCP Server URL | `http://<服务器内网IP>:11000/mcp` |
| 认证方式 | 无认证 |

### 调用方要求

本服务对调用方只有一个要求：**能通过 MCP 协议调用 tool**。满足这一点即可接入，其余不做限制。

必须满足：

- 支持 **Streamable HTTP** 传输（MCP 规范中的 `streamable-http`）
- 能解析 `tools/list` 返回的工具清单，并向 `tools/call` 发起调用
- 能访问到上面的接入地址（网络可达即可）

不做要求：

- **语言与框架不限**：Python、Node.js、Java、Go 等均可，使用官方 SDK 或自行实现
- **不要求安装本项目代码**：调用方与服务端完全解耦，无需拷贝 `server.py` 或本目录
- **不要求环境一致**：Python 版本、依赖、操作系统都可以不同
- **本质上只要会发 HTTP POST + JSON-RPC 2.0** 就能调用，不存在必须使用某个客户端的约束

不需要支持（服务端未提供）：

- `resource`（资源）与 `prompt`（提示词）能力，本服务只暴露 tool
- 认证机制，服务端未实现鉴权，任何能访问端口的一方都可调用

补充说明：若某个客户端只支持 **stdio** 传输（常见于部分桌面 AI 工具），则无法直接填写 URL 接入，需要额外的代理程序把 stdio 转换为 Streamable HTTP；这类客户端不在本服务的直接支持范围内。

## 验证

```bash
# 端口连通性：返回 400 即正常（GET 请求缺少 MCP 协议头）
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:11000/mcp

# 容器状态与端口映射
docker ps --filter name=my-mcp
docker port my-mcp
```

完整的 MCP 调用链为 `initialize` → `notifications/initialized` → `tools/list` → `tools/call`。

## 防火墙

首次部署需要放行入站端口（Windows，管理员 PowerShell，一次性操作）：

```powershell
New-NetFirewallRule -DisplayName "MCP MyMcp 11000" -Direction Inbound -Protocol TCP `
  -LocalPort 11000 -RemoteAddress <客户端IP> -Action Allow
```

`<客户端IP>` 建议填调用方的固定地址，而不是开放全网段。

注意 Docker 在发布端口时会自行安装 `Docker Desktop Backend` 相关规则，可能放宽来源限制。如需严格限定访问来源，把端口绑定到指定网卡：

```powershell
-p <服务器内网IP>:11000:11000
```

Linux 上用 firewalld：

```bash
firewall-cmd --add-port=11000/tcp --permanent
firewall-cmd --reload
```

## 已知问题

| 现象 | 原因 | 解决 |
| --- | --- | --- |
| 构建时 `RuntimeError: can't start new thread` | pip 进度条需要启动渲染线程 | Dockerfile 中设置 `PIP_PROGRESS_BAR=off`，并加 `--progress-bar off` |
| 工具调用返回 `Error executing tool` | 容器无法创建线程，SDK 将同步工具函数放入线程池执行 | 启动加 `--security-opt seccomp=unconfined` |
| 返回时间比本机慢 8 小时 | 容器默认 UTC 时区 | 启动加 `-e TZ=Asia/Shanghai` |
| `pip install mcp==2.3.0` 报 `ResolutionImpossible` | 依赖解析回溯到 `rpds-py` 失败 | 同时显式指定 `jsonschema==4.26.0` 与 `rpds-py>=0.25.0` |
| 外部访问 421 | Host 头不在允许列表中（若启用了 `TransportSecuritySettings`） | URL 与允许列表保持一致 |
| 外部访问超时 | 防火墙未放行端口 | 放行入站 TCP 端口并指定来源 |

## 扩展工具

在 `server.py` 中追加函数即可，重启服务后生效：

```python
@mcp.tool()
def your_tool(arg: str) -> str:
    """工具描述，会展示给模型。"""
    return arg
```

如果需要返回结构化数据，可以声明 Pydantic 模型作为返回类型，SDK 会自动生成 `outputSchema`：

```python
from pydantic import BaseModel


class Result(BaseModel):
    ok: bool
    message: str


@mcp.tool()
def your_tool(arg: str) -> Result:
    """带结构化返回的工具。"""
    return Result(ok=True, message=arg)
```

注意：工具的注册发生在进程启动时，**修改代码后必须重启服务**，否则 `tools/list` 返回的仍是旧列表。

## 注意事项

- 本服务**没有任何鉴权**，能访问端口即可调用全部工具。仅限内网使用，不要直接暴露到公网。
- 工具即 API，注册了就意味着开放；避免在工具内执行任意命令或拼接 shell。
- 若要对外提供服务，请在前面加一层带认证的网关，并启用 HTTPS。

## License

[MIT](./LICENSE)

