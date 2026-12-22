"""Launch the gate's stdio MCP server as a real MCP client would, and list its tools.
Run from a project04_gate_aN folder with its .venv active. No banking backend needed."""
import anyio, sys
from mcp import ClientSession
from mcp.client.stdio import stdio_client, StdioServerParameters

async def main():
    params = StdioServerParameters(command=sys.executable, args=["-m", "gateway.server"])
    async with stdio_client(params) as (r, w):
        async with ClientSession(r, w) as s:
            init = await s.initialize()
            tools = (await s.list_tools()).tools
            print(f"Server: {init.server_info.name if hasattr(init,'server_info') else init.serverInfo.name}")
            print(f"Tools discovered: {len(tools)}")
            for t in tools:
                print(f"  - {t.name}: {t.description}")
            bad = [t.name for t in tools if any(k in t.name.lower() for k in ("transfer_", "post", "write", "sql", "update", "delete"))]
            print("Write/SQL-style tools:", bad or "none")
anyio.run(main)
