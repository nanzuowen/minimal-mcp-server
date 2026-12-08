"""从零开始的 MCP 服务：一个工具，监听 11000 端口。"""

from datetime import datetime

from mcp.server import MCPServer

mcp = MCPServer("my-server")


@mcp.tool()
def get_time() -> str:
    """返回服务所在机器的当前时间。"""
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


if __name__ == "__main__":
    mcp.run(transport="streamable-http", host="0.0.0.0", port=11000)
